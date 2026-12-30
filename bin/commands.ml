open Domain
open Run_log

let fail code message = Printf.eprintf "mathc: %s\n" message; exit code

(* An absent specification is vacant; an unreadable one is a tool failure. *)
let load root =
  match Project.load_spec root with
  | Ok spec -> spec
  | Error error ->
      Printf.eprintf "mathc: %s\n" error;
      if Sys.file_exists (Project.spec_path root) then exit Exit_code.internal_failure
      else exit Exit_code.vacant

let init root =
  if Sys.file_exists (Project.spec_path root) then fail Exit_code.usage "there is already a standing specification"
  else (
    Project.save_spec root { goal = None; claims = []; environment = None; claim_budget = None; copy_excludes = None };
    print_endline "the standing specification is created\nnext: state the aim (mathc goal TEXT SCOPE BY)";
    0)

let goal root text scope by reason =
  let spec = load root in
  if text = "" || scope = [] || by = "" then fail Exit_code.usage "goal needs TEXT SCOPE BY"
  else if spec.goal <> None && reason = "" then fail Exit_code.usage "replacing the aim needs --reason"
  else (
    Project.save_spec root { spec with goal = Some { text; scope; by; at = Execution.now (); reason = (if reason = "" then None else Some reason) } };
    print_endline "the aim is set";
    0)

(* The verb delegates the gate decision to the copy-exclude boundary. *)
let copy_excludes root action paths reason =
  Copy_excludes_command.run ~root ~action ~paths ~reason

let rec has_verifier = function Verifier _ -> true | Review _ -> false
  | All requirements | Any requirements -> List.exists has_verifier requirements
let rec has_review = function Verifier _ -> false | Review _ -> true
  | All requirements | Any requirements -> List.exists has_review requirements

let add root id text scope falsifier register requirements control source_path environment risk risks artifact catches control_twin =
  let spec = load root in
  let inside_aim goal_scope prefix =
    List.exists (fun allowed -> Git.path_contains ~dir:allowed ~path:prefix) goal_scope
  in
  let problem =
    match spec.goal with
    | None -> Some "state the aim first"
    | Some goal ->
        if id = "" || text = "" || falsifier = "" then Some "id, text and falsifier are required"
        else if scope = [] then Some "the scope is empty"
        else if requirements = [] then Some "at least one requirement is required"
        else if List.exists (fun claim -> claim.id = id) spec.claims then Some "the claim id is already used"
        else if risk <> "low" && risk <> "medium" && risk <> "high" then Some "risk must be low, medium or high"
        else if (catches = "") <> (control_twin = "") then
          Some "catches and control_twin must be declared together"
        else if risk = "high" && control = "" then
          Some "a high-risk claim needs a negative control"
        else if risk = "high" && catches <> "" && control = "" then
          Some "a high-risk attributed claim needs a negative control"
        else if not (List.for_all Spec.valid_path scope) then Some "scope contains an invalid path"
        else if not (List.for_all (inside_aim goal.scope) scope) then Some "the scope is outside the aim"
        else None
  in
  match problem with
  | Some error -> fail Exit_code.usage error
  | None ->
      let register =
        match register_of_string register with
        | Some value -> value
        | None -> fail Exit_code.usage "register must be fact, hypothesis, judgment or unknown"
      in
      (if register = Judgment && List.exists has_verifier requirements then
         fail Exit_code.usage "a judgment cannot be established by a machine verifier"
       else if register = Judgment && not (List.exists has_review requirements) then
         fail Exit_code.usage "a judgment needs a human review requirement");
      let source =
        if source_path = "" then None
        else if not (Spec.valid_path source_path) then fail Exit_code.usage "source path must stay inside the project"
        else
          match Git.digest_of_repo_file root source_path with
          | Some digest -> Some { kind = Madr; path = source_path; section = None; digest; review = None }
          | None -> fail Exit_code.usage ("source file not found or not a regular project file: " ^ source_path)
      in
      (* The environment a verifier runs in is a part of the claim: a check that
         needs the toolchain of the project says so, and the run reads it from
         here. The rule is the rule of the format, so the format checks it. *)
      let environment =
        if environment = "" then None
        else
          match Spec.environment_value "claim.environment" (`String environment) with
          | Ok value -> Some value
          | Error error -> fail Exit_code.usage error
      in
      let risks =
        match Spec.risks_of_json (`List (List.map (fun risk -> `String risk) risks)) with
        | Ok value -> value
        | Error error -> fail Exit_code.usage error
      in
      let artifact =
        match Artifact_gate.of_road artifact with
        | Error error -> fail Exit_code.usage error
        | Ok artifact -> artifact
      in
      let catches =
        if catches = "" then None
        else
          match Spec.environment_value "claim.catches" (`String catches) with
          | Ok value -> Some value
          | Error error -> fail Exit_code.usage error
      in
      let control_twin =
        if control_twin = "" then None
        else
          match Spec.environment_value "claim.control_twin" (`String control_twin) with
          | Ok value -> Some value
          | Error error -> fail Exit_code.usage error
      in
      let claim = {
        id; text; scope; source;
        owner = Option.map (fun goal -> goal.by) spec.goal;
        risk = (match risk_of_string risk with Some value -> value | None -> Medium);
        status = Active;
        risks;
        requirements; falsifier; register; control = (if control = "" then None else Some control);
        catches; control_twin; waiver = None; artifact; environment;
      } in
      (match Artifact_gate.problem claim with
       | Some error -> fail Exit_code.usage error
       | None -> ());
      Project.save_spec root { spec with claims = spec.claims @ [ claim ] };
      Printf.printf "claim %s declared\n" id;
      0

(* A claim that has served its change is archived: it leaves the active map and
   the run, but it stays in the specification as history. *)
let archive root id by reason =
  let spec = load root in
  if by = "" || reason = "" then fail Exit_code.usage "archive needs --by and --reason"
  else
    match List.find_opt (fun claim -> claim.id = id) spec.claims with
    | None -> fail Exit_code.usage ("there is no claim " ^ id)
    | Some claim when claim.status = Archived -> fail Exit_code.usage ("the claim " ^ id ^ " is already archived")
    | Some _ ->
        let claims =
          List.map (fun current -> if current.id = id then { current with status = Archived } else current) spec.claims
        in
        Project.save_spec root { spec with claims };
        Printf.printf "claim %s archived by %s: %s\n" id by reason;
        0

(* A dormant claim is still part of the catalogue, but not of the ordinary
   gate: the default map and run leave it alone, and the full run takes it. *)
let dormant root id by reason =
  let spec = load root in
  if by = "" || reason = "" then fail Exit_code.usage "dormant needs --by and --reason"
  else
    match List.find_opt (fun claim -> claim.id = id) spec.claims with
    | None -> fail Exit_code.usage ("there is no claim " ^ id)
    | Some claim when claim.status = Archived -> fail Exit_code.usage ("the claim " ^ id ^ " is archived: revive it in a new claim instead")
    | Some claim when claim.status = Dormant -> fail Exit_code.usage ("the claim " ^ id ^ " is already dormant")
    | Some _ ->
        let claims =
          List.map (fun current -> if current.id = id then { current with status = Dormant } else current) spec.claims
        in
        Project.save_spec root { spec with claims };
        Printf.printf "claim %s dormant by %s: %s\n" id by reason;
        0

(* The opposite move is explicit: a dormant claim becomes active again, and its
   old evidence is not promoted by the change of lifecycle. *)
let activate root id by reason =
  let spec = load root in
  if by = "" || reason = "" then fail Exit_code.usage "activate needs --by and --reason"
  else
    match List.find_opt (fun claim -> claim.id = id) spec.claims with
    | None -> fail Exit_code.usage ("there is no claim " ^ id)
    | Some claim when claim.status = Archived -> fail Exit_code.usage ("the claim " ^ id ^ " is archived: revive it in a new claim instead")
    | Some claim when claim.status = Active -> fail Exit_code.usage ("the claim " ^ id ^ " is already active")
    | Some _ ->
        let claims =
          List.map (fun current -> if current.id = id then { current with status = Active } else current) spec.claims
        in
        Project.save_spec root { spec with claims };
        Printf.printf "claim %s active by %s: %s\n" id by reason;
        0

(* A journal with a damaged record is not whole. The records that can be read
   still stand, so the run rewrites the journal with them and keeps the damaged
   original beside it: nothing that can be read is lost, and the fact of the
   damage stays visible. *)
let repair_trail root =
  match Trail.read root with
  | Error error -> Error error
  | Ok journal -> (
      match Trail.rewrite root journal (Execution.now ()) with
      | Error error -> Error error
      | Ok None -> Ok None
      | Ok (Some backup) -> Ok (Some (List.length journal.damaged, backup)))

(* The run has a limit of its own: the consumer does not have to impose one,
   and a run that is stopped says so instead of falling silent. *)
let default_limit = 3600.0

(* The name of a signal, for the report of a stopped run. *)
let signal_name signal =
  if signal = Sys.sigterm then "SIGTERM"
  else if signal = Sys.sigint then "SIGINT"
  else Printf.sprintf "signal %d" signal

(* A signal from outside is a request to stop, not a reason to vanish. The run
   keeps what it has proven, says that it was stopped and hands over the map
   over what was observed. *)
let install_stop_handler stop reason =
  let handler signal =
    stop := true;
    reason := Some (Printf.sprintf "a signal (%s) asked the run to stop" (signal_name signal))
  in
  (Sys.signal Sys.sigterm (Sys.Signal_handle handler),
   Sys.signal Sys.sigint (Sys.Signal_handle handler))

(* The opt-in of ADR 2026-12-29-resolve-environment-once: the environment
   prefix is resolved once per run into a sourceable profile, and every copy
   command sources it instead of re-invoking the prefix. The default stays off:
   without MATHC_ENV_RESOLVE=once every command runs under its prefix as
   before. Only a nix develop prefix has a profile (nix print-dev-env); any
   other prefix falls back to the prefix for every command. *)
let resolve_environment_once_enabled () =
  match Sys.getenv_opt "MATHC_ENV_RESOLVE" with
  | Some value -> String.trim value = "once"
  | None -> false

let print_dev_env_command prefix =
  let words =
    String.split_on_char ' ' (String.trim prefix) |> List.filter (fun word -> word <> "")
  in
  let rec strip_tail = function
    | [] -> []
    | [ "-c" ] | [ "--command" ] -> []
    | word :: rest -> word :: strip_tail rest
  in
  match words with
  | "nix" :: "develop" :: rest ->
      Some (String.concat " " ("nix" :: "print-dev-env" :: strip_tail rest))
  | _ -> None

let resolve_profiles root spec claims =
  if not (resolve_environment_once_enabled ()) then ([], None)
  else
    let prefixes =
      List.filter_map (fun claim -> effective_environment spec claim) claims
      |> List.sort_uniq String.compare
    in
    match prefixes with
    | [] -> ([], None)
    | _ ->
        let directory = Io.temp_dir "mathc-env" in
        let digest = Execution.flake_digest root in
        let resolved =
          List.filter_map
            (fun prefix ->
              match print_dev_env_command prefix with
              | None -> None
              | Some command -> (
                  let result = Process.run ~timeout:300.0 ~root command in
                  if result.code = 0 && not result.truncated && result.stdout <> "" then (
                    let path =
                      Filename.concat directory ("env-" ^ Subject.digest_string prefix ^ ".sh")
                    in
                    Io.write_atomic path result.stdout;
                    Some (prefix, { Execution.path; flake_digest = digest }))
                  else None))
            prefixes
        in
        if resolved = [] then (
          Io.remove_tree directory;
          ([], None))
        else (resolved, Some directory)

let run ?(changed = false) ?(full = false) ?(all = false) ?(limit = default_limit) root json =
  (* The daily gate is the partial run: the freshness rule of the map selects
     the claims whose binding stopped holding, so nothing stale is skipped.
     The full battery is explicit - --full for active claims, --all for active
     and dormant; --changed stays as a compatible alias of the default
     (ADR 2026-12-29-default-changed-run, accepted 2026-12-30). *)
  if full && changed then
    fail Exit_code.usage "--full and --changed contradict each other: the default is the partial run";
  let changed = (not full) && (changed || not all) in
  (* The budget of the workers is read before anything else: a machine that
     names no count has named a lie, and the run refuses it with the words
     of the interface instead of answering a lie with a default. *)
  let workers = match Workers.read_budget () with
    | Ok count -> count
    | Error error -> fail Exit_code.usage error
  in
  (* The specification is read before anything else: a project of the previous
     version of the format is refused with the instruction to migrate it, and
     nothing of that project is touched. *)
  let spec = load root in
  (match Policy.check root with Ok () -> () | Error error -> fail Exit_code.red_or_protected error);
  (* The journal is repaired before the run: a record that cannot be read
     cannot be kept either, and the records that can be read still stand. *)
  (match repair_trail root with
   | Error error -> fail Exit_code.internal_failure error
   | Ok None -> ()
   | Ok (Some (count, backup)) ->
       let message =
         Printf.sprintf
           "the evidence trail had %d record(s) that could not be read; the journal was rewritten with the records that can be read and the damaged original is kept at %s"
           count backup
       in
       if json then prerr_endline ("mathc: " ^ message) else print_endline ("mathc: " ^ message));
  let files = match Git.repository_files root with Error error -> fail Exit_code.internal_failure error | Ok files -> files in
  let runnable = Lifecycle.runnable_claims spec in
  (* The artifact gate is at the door: bytes, digest and both roads. *)
  (match Artifact_gate.validate_claims runnable with
   | Ok () -> ()
   | Error message -> fail Exit_code.usage message);
  let artifact_bytes = Artifact_gate.bytes_of_claims runnable in
  (* The copies of the claims are written before the first check observes
     anything, and the disk of those copies is the machine's: a run that
     does not fit is refused with the named numbers at the door, instead of
     spending the whole battery on an ENOSPC that binds no observation. *)
  (match Workers.check_disk_room ~artifact_bytes ~workers ~root with
   | Ok () -> ()
   | Error message -> fail Exit_code.usage message);
  (* A partial run takes the claims whose evidence no longer holds. The
     selection is made before the run: the state of a claim is the state of
     the evidence that is in the journal now. *)
  let selection =
    if changed then
      match Evaluation.selection ~all root spec with
      | Error error -> fail Exit_code.internal_failure error
      | Ok selection -> Some selection
    else None
  in
  let claims =
    match selection with None -> if all then Lifecycle.runnable_claims spec else Lifecycle.active_claims spec | Some selection -> selection.to_execute
  in
  let profiles, profile_dir = resolve_profiles root spec claims in
  let emit = Trail.append root in
  let started_at = Execution.now () in
  let started = Unix.gettimeofday () in
  let stop = ref false in
  let stop_reason = ref None in
  let previous_term, previous_int = install_stop_handler stop stop_reason in
  let emit_lock = Mutex.create () in
  let emit_synced evidence = Mutex.protect emit_lock (fun () -> emit evidence) in
  let work_one index =
    let claim = List.nth claims index in
    (* The environment of the claim is its own when it declares one, and the
       environment of the specification otherwise. It covers the check and
       its negative control alike. *)
    let environment = effective_environment spec claim in
    let profile = match environment with Some prefix -> List.assoc_opt prefix profiles | None -> None in
    let claim_started = Unix.gettimeofday () in
    List.iter
      (fun requirement ->
        ignore
          (Execution.execute_requirement ~files ~quiet:json ?profile ~environment ~cancel:stop
             ~copy_excludes:spec.copy_excludes root claim emit_synced requirement))
      claim.requirements;
    (* The price of the claim is measured around all of its work: the check,
       its negative control and the check once more. *)
    let seconds = Unix.gettimeofday () -. claim_started in
    let cost = { scale = Wall_clock_seconds; value = seconds;
                  observed_at = Execution.now (); observed_by = "mathc" } in
    { claim_id = claim.id; cost }
  in
  let durations = Workers.run ~workers ~stop ~limit ~started claims work_one in
  (match profile_dir with Some directory -> Io.remove_tree directory | None -> ());
  (* The run names a limit it reached: a signal names itself in the handler,
     and the pool has no words of its own. *)
  if !stop && !stop_reason = None then
    stop_reason := Some (Printf.sprintf "the limit of the run (%d s) was reached" (int_of_float limit));
  ignore (Sys.signal Sys.sigterm previous_term);
  ignore (Sys.signal Sys.sigint previous_int);
  let machine_seconds =
    List.fold_left (fun sum (priced : Run_log.priced_claim) -> sum +. priced.cost.value) 0.0 durations
  in
  let stopped = !stop in
  let record : run_record =
    { started_at; finished_at = Execution.now ();
      wall_seconds = Unix.gettimeofday () -. started; machine_seconds;
      claims = List.length (if all then Lifecycle.runnable_claims spec else Lifecycle.active_claims spec); executed = List.length durations;
      stopped; stop_reason = !stop_reason; durations }
  in
  (* A run that carried nothing and was not asked to stop observed nothing:
     it names no price, and a record of it would become the last run the
     battery measures - a run of zero seconds that makes every control of
     the price blind. The journal keeps the runs that carried something, and
     a run that was stopped says why it carries nothing. *)
  if record.executed > 0 || record.stopped then Run_log.append root record;
  (match selection with
   | None -> ()
   | Some selection ->
       let words = Evaluation.selection_words selection in
       let blind = match Evaluation.blind_words selection with Some words -> words | None -> "" in
       let report =
         if blind = "" then words else words ^ "; " ^ blind
       in
       if json then prerr_endline ("mathc: " ^ report) else print_endline report);
  let cost = Execution.cost_words ~at_a_time:workers durations in
  if json then prerr_endline ("mathc: " ^ cost) else print_endline cost;
  (* A stopped run says so. The map below is over what was observed, and the
     code of the exit says that the run did not finish. *)
  if stopped then (
    let reason = match !stop_reason with Some reason -> reason | None -> "the run was asked to stop" in
    let words =
      Printf.sprintf
        "the run was stopped after %d of %d claim(s): %s; the map below is over what was observed"
        (List.length durations) (List.length claims) reason
    in
    if json then prerr_endline ("mathc: " ^ words) else print_endline words);
  match Project.map_output ~all root spec with
  | Error error -> fail Exit_code.internal_failure error
  | Ok output ->
      if json then print_endline (Yojson.Safe.pretty_to_string output.json) else print_string output.text;
      if stopped then Exit_code.stopped else output.exit_code

let map ?(all = false) root json =
  let spec = load root in
  match Project.map_output ~all root spec with
  | Error error -> fail Exit_code.internal_failure error
  | Ok output ->
      if json then print_endline (Yojson.Safe.pretty_to_string output.json) else print_string output.text;
      output.exit_code

let next root =
  let spec = load root in
  match Project.next_text root spec with
  | Error error -> fail Exit_code.internal_failure error
  | Ok text -> print_endline text; 0

let context root =
  let spec = load root in
  match Project.map_json root spec with
  | Error error -> fail Exit_code.internal_failure error
  | Ok value ->
    let json =
      match value with
      | `Assoc fields -> `Assoc (fields @ [ ("definition_changes", `List (Definition.changes root spec)) ])
      | other -> other
    in
    print_endline (Yojson.Safe.pretty_to_string json); 0

let waive root id by reason valid_for recovery =
  let spec = load root in
  match List.find_opt (fun claim -> claim.id = id) spec.claims with
  | None -> fail Exit_code.usage ("there is no claim " ^ id)
  | Some claim -> (
      match Evaluation.states root spec with
      | Error error -> fail Exit_code.internal_failure error
      | Ok states ->
          if by = "" || reason = "" || recovery = "" || valid_for <= 0 then
            fail Exit_code.usage "waive needs --by, --reason, --valid-for DAYS and --recovery"
          else if List.assoc_opt id states = Some Refuted then fail Exit_code.usage "a refuted claim cannot be waived"
          else
            let waiver = {
              gap = id; scope = claim.scope; issuer = by; issued_at = Execution.now ();
              expires_at = Execution.now () + (valid_for * 86400); reason;
              compensating_controls = []; recovery;
            } in
            let claims = List.map (fun current -> if current.id = id then { current with waiver = Some waiver } else current) spec.claims in
            Project.save_spec root { spec with claims };
            Printf.printf "claim %s: waived until %d\n" id waiver.expires_at;
            0)

(* The review requirement that the authority answers, anywhere in the tree of
   the requirements of a claim. *)
let rec review_of_authority authority = function
  | (Review { authority = named; _ } as requirement) when named = authority -> Some requirement
  | All requirements | Any requirements -> List.find_map (review_of_authority authority) requirements
  | _ -> None

let record root id authority by outcome valid_for run_ref =
  let spec = load root in
  match List.find_opt (fun claim -> claim.id = id) spec.claims with
  | None -> fail Exit_code.usage ("there is no claim " ^ id)
  | Some claim ->
      (* The record answers the requirement as the claim declares it: the
         journal finds the evidence by the requirement it belongs to. A record
         is an external attestation, so it satisfies any independence the
         claim asks for. *)
      (match List.find_map (review_of_authority authority) claim.requirements with
       | None -> fail Exit_code.usage "the claim has no such review requirement"
       | Some requirement ->
           if by = "" then fail Exit_code.usage "record needs --by"
           else if Option.exists (fun days -> days <= 0) valid_for then
             fail Exit_code.usage "record --valid-for must be a positive number of days"
           else
             match outcome_of_string outcome with
             | None -> fail Exit_code.usage "record --outcome must be pass, fail, inconclusive, infrastructure-error or not-run"
             | Some outcome ->
                 let evidence =
                   Decision.human_evidence ~root ~claim ~requirement ~by ~outcome ~valid_for
                     ~run:run_ref ~evidence_ref:run_ref
                 in
                 Trail.append root evidence;
                 print_endline "recorded";
                 0)

(* The revision of a human decision. The decision is bound to the decision, not
   to the bytes of the document that carries it, so a growing document does not
   make it stale; the revision is how the person says that the decision
   changed. It carries the form of §12: the author, the reason and the time,
   and the previous decision stays in the journal. *)
let review_decision root id by reason outcome valid_for =
  let spec = load root in
  match List.find_opt (fun claim -> claim.id = id) spec.claims with
  | None -> fail Exit_code.usage ("there is no claim " ^ id)
  | Some claim ->
      if by = "" || reason = "" then fail Exit_code.usage "review-decision needs --by and --reason"
      else if Option.exists (fun days -> days <= 0) valid_for then
        fail Exit_code.usage "review-decision --valid-for must be a positive number of days"
      else
        match outcome_of_string outcome with
        | None -> fail Exit_code.usage "review-decision --outcome must be pass, fail, inconclusive, infrastructure-error or not-run"
        | Some outcome ->
            match Trail.read root with
            | Error error -> fail Exit_code.internal_failure error
            | Ok journal ->
                (match Decision.revise ~root ~claim ~records:journal.records ~by ~reason ~outcome ~valid_for with
                 | Ok () -> Printf.printf "claim %s: decision revised by %s\n" id by; 0
                 | Error error -> fail Exit_code.usage error)

let install root =
  let path = Filename.concat root "AGENTS.md" in
  let existing = if Sys.file_exists path then Io.read_file path else "" in
  let block = Agent_page.block_begin ^ "\n" ^ Agent_page.entry_page (load root) ^ Agent_page.block_end ^ "\n" in
  Io.write_atomic path (Agent_page.with_block existing block);
  print_endline "the page for agents is written";
  0

let version () =
  let build = match Git.digest_of_file Sys.executable_name with Some digest -> digest | None -> "unknown" in
  Printf.printf "mathc %s\nbuild %s\n" Version.version build;
  0

let authorize root by reason =
  match Policy.load root with
  | Error error -> fail Exit_code.usage error
  | Ok None -> fail Exit_code.usage "there is no policy.json; protected transitions are not configured"
  | Ok (Some policy) -> Policy.authorize root policy by reason

(* The approval of the human: the commands that the agent surface may execute
   in this project. Without an explicit command the approval covers the
   commands the specification declares now, so the human approves the checks of
   the project in one step. *)
let approve root by reason commands =
  let commands = if commands <> [] then commands else Approval.commands_of_spec (load root) in
  match Approval.approve root ~by ~reason ~commands with
  | Ok count -> Printf.printf "approved %d command(s)\n" count; 0
  | Error error -> fail Exit_code.usage error

let re_evaluate root =
  let spec = load root in
  match Re_evaluation.pending root spec with
  | Error error -> fail Exit_code.internal_failure error
  | Ok pending -> print_endline (Yojson.Safe.pretty_to_string (`Assoc [ "needs_re_evaluation", `List (List.map (fun id -> `String id) pending) ])); 0

let review_source root id by reason =
  let spec = load root in
  match Decision.review_source ~root ~spec ~id ~by ~reason with
  | Ok () -> 0
  | Error error -> fail Exit_code.usage error

(* The migration of a project of the previous version of the format. It is a
   human action: the agent surface does not move the journals of a project. *)
let migrate root dry_run = Migrate.run root dry_run

let bundle root path import_bundle merge_bundle =
  Bundle.run root path ~import:import_bundle ~merge:merge_bundle
