open Domain

(* The moment an observation is made. *)
let now () = int_of_float (Unix.time ())

(* The time a check is allowed to take. The protocol and the price arm of the
   measurer run the same check, so they share one limit: a check that the
   protocol lets finish must not be cut short by the measurer, or the measured
   price is not the price of the work. The heaviest honest check of the home
   project is the cold portable build: the static toolchain is not in any
   public binary cache, and the check pays for it once, about half an hour
   under the contention of the battery. A limit that cut that check short
   would turn an honest price into an infrastructure error, so the limit
   holds the heavy case, and a run that needs a second attempt resumes from
   the derivations the first one already built. *)
let verifier_timeout = 1800.0

(* The time a negative control is allowed to take. *)
let control_timeout = 300.0

(* The time the whole protocol run of a specification may take: for every claim
   it runs the check, the control and the check once more, and no check may
   outlast its own limit. The measurer uses this as its limit, so it never cuts
   a legitimate run short and reports a limit as if it were a measurement. *)
let protocol_timeout claims =
  60.0 +. float_of_int claims *. (2.0 *. verifier_timeout +. control_timeout)

(* A declared environment is a prefix for the whole command: the command runs as
   <environment> sh -c <command>, so every part of it is inside the
   environment and not only its first word. Without a declared environment the
   command runs exactly as it is declared. *)
let command_in_environment environment command =
  match environment with
  | None -> command
  | Some prefix -> prefix ^ " sh -c " ^ Filename.quote command

(* A resolved environment profile: the run resolved the environment prefix once
   into a sourceable script and every copy command sources it instead of
   re-invoking the prefix. When the copy's flake inputs changed - a control may
   mutate flake.nix or flake.lock - the profile no longer describes the copy
   and the plain prefix runs instead (ADR 2026-12-29-resolve-environment-once). *)
type profile = { path : string; flake_digest : string }

let flake_digest root =
  let read file = match Git.digest_of_repo_file root file with Some digest -> digest | None -> "" in
  Subject.digest_string (read "flake.nix" ^ ":" ^ read "flake.lock")

let profile_command profile command =
  "bash -c "
  ^ Filename.quote
      (". " ^ Filename.quote profile.path ^ " && exec sh -c " ^ Filename.quote command)

(* The tree decides: a copy whose flake inputs still match the profile sources
   it; any other tree runs the prefix per command. *)
let command_in_tree ?profile root environment command =
  match profile with
  | Some profile when profile.flake_digest = flake_digest root -> profile_command profile command
  | _ -> command_in_environment environment command

let evidence_for ?files ?twin_reach root (claim : claim) requirement command outcome control_reach =
  let binding =
    Artifact.composite
      (Git.digest_of_scope ?files root ~scope:claim.scope)
      (match claim.artifact with None -> None | Some artifact -> Some artifact.digest)
  in
  { claim_id = claim.id; requirement;
    candidate_tree = Option.value ~default:"unborn" (Git.head_commit root);
    materials_digest = Option.value ~default:"absent" binding;
    definition_digest = Subject.definition_digest claim;
    verifier_digest = Subject.verifier_digest claim;
    environment = Evaluation.environment root;
    tool = Evaluation.tool ();
    producer = { class_ = "mathc"; identity = Sys.executable_name; run = Some command };
    independence = Fresh_context; outcome; issued_at = now (); valid_until = None;
    evidence_ref = None; control_reach; twin_reach = Option.join twin_reach }

(* The price of the run, in words: what the machine spent and where. The
   slowest claims come first, because that is what a consumer has to see to
   know which check to look at. *)
let cost_words ~at_a_time (durations : Run_log.priced_claim list) =
  let total =
    List.fold_left (fun sum (priced : Run_log.priced_claim) -> sum +. priced.cost.value) 0.0 durations
  in
  let sorted =
    List.sort (fun (a : Run_log.priced_claim) (b : Run_log.priced_claim) -> compare b.cost.value a.cost.value) durations
  in
  let shown = List.take 10 sorted in
  let header =
    Printf.sprintf "machine time: %.1f s in %d claim(s), %d at a time; the slowest first:"
      total (List.length durations) at_a_time
  in
  let lines =
    List.map (fun (priced : Run_log.priced_claim) ->
        Printf.sprintf "  %.1f s  %s" priced.cost.value priced.claim_id) shown
  in
  let rest =
    match List.length sorted - List.length shown with
    | 0 -> []
    | count -> [ Printf.sprintf "  (%d more claim(s) not shown)" count ]
  in
  String.concat "\n" (header :: lines @ rest)

let report_failure label (result : Process.result) =
  if result.code <> 0 || result.truncated then (
    Printf.eprintf "mathc: %s exited %d%s\n%s%s" label result.code
      (if result.truncated then " (output truncated)" else "") result.stdout result.stderr;
    if result.stdout = "" && result.stderr = "" then prerr_newline ())

(* The result of a check that was stopped: no observation, no reach. The
   constructor is named with its type, because the domain has a state of the
   same name and the reader of the code must not guess. *)
let interrupted_result : Domain.outcome * string option = (Inconclusive, None)

(* An observation enters the journal the moment it is made, so an interrupted
   run keeps everything it has already proven. The journal stays append-only
   and the last observation of a claim and requirement is the one that counts.

   A check that was stopped is not an observation: the claim keeps the
   observation it had, and the run says that it was stopped. *)
let rec execute_leaf ?files ?(quiet = false) ?profile ~environment ~cancel ?(copy_excludes = None) root (claim : Domain.claim) emit requirement : Domain.outcome =
  (* An excluded path inside a scope is a subject the copy will never carry.
     Name the road and refuse the claim before it can observe absence. *)
  let excluded_scope_file =
    match copy_excludes with
    | Some excludes when excludes <> [] ->
        List.find_opt
          (fun file ->
            List.exists
              (fun prefix ->
                prefix = file
                || (String.length file > String.length prefix
                    && String.sub file 0 (String.length prefix) = prefix))
              excludes)
          claim.scope
    | _ -> None
  in
  match requirement with
  | Review { authority; _ } ->
      if not quiet then Printf.printf "%s: review by %s is not the method's to do\n" claim.id authority;
      Inconclusive
  | Verifier command when excluded_scope_file <> None -> (
      let path = Option.value excluded_scope_file ~default:"" in
      if not quiet then
        Printf.printf
          "%s: the copy excludes %s the scope names; narrow the scope or drop the exclusion\n"
          claim.id path;
      let evidence = evidence_for ?files ~twin_reach:None root claim requirement command Not_run None in
      emit evidence;
      Not_run)
  | Verifier command -> (
      let scope_digest = Git.digest_of_scope ?files root ~scope:claim.scope in
      let subject =
        match scope_digest with
        | None -> None
        | Some scope -> (
            match claim.artifact with
            | None -> Some scope
            | Some artifact -> (
                match Artifact.validate artifact with
                | Error _ -> None
                | Ok () -> Artifact.composite (Some scope) (Some artifact.digest)))
      in
      match subject with
      | None ->
          if not quiet then Printf.printf "%s: the subject is not whole or does not exist\n" claim.id;
          let evidence = evidence_for ?files ~twin_reach:None root claim requirement command Not_run None in
          emit evidence;
          Inconclusive
      | Some subject ->
          let observed : (Domain.outcome * string option * string option) option =
            match
              Isolated_run.with_copy
                ~copy_excludes:(Option.value copy_excludes ~default:[])
                ~scope:claim.scope
                ~scope_subject:scope_digest
                ~subject:(Some subject)
                ~artifact:claim.artifact
                root
                (fun ~env copy ->
                  let run_in_copy ~timeout command' =
                    Process.run ~timeout ~cancel ~env ~root:copy
                      (command_in_tree ?profile copy environment command')
                  in
                  let artifact_road = List.assoc_opt "MATHC_ARTIFACT" env in
                  let artifact_digest road =
                    match road with
                    | Some road -> (match Artifact.digest_of_path road with Ok digest -> Some digest | Error _ -> None)
                    | None -> None
                  in
                  let subject_at () =
                    Artifact.composite
                      (Git.digest_of_scope copy ~scope:claim.scope)
                      (artifact_digest artifact_road)
                  in
                  let live_result = run_in_copy ~timeout:verifier_timeout command in
                  if live_result.interrupted then None
                  else if live_result.truncated then
                    Some (Domain.Infrastructure_error, None, None)
                  else if live_result.code <> 0 then
                    match live_result.outcome with
                    | Domain.Fail ->
                        let root_env =
                          match claim.artifact with
                          | Some artifact -> [ ("MATHC_ARTIFACT", artifact.path) ]
                          | None -> []
                        in
                        let original =
                          Process.run ~timeout:verifier_timeout ~cancel ~env:root_env ~root
                            (command_in_tree ?profile root environment command)
                        in
                        if original.interrupted then None
                        else (
                          report_failure ("verifier in the original tree: " ^ command) original;
                          if not original.truncated && original.code = 0 then
                            Some (Domain.Inconclusive, Some "copy-failed", None)
                          else Some (Domain.Fail, None, None))
                    | (Domain.Pass | Domain.Inconclusive | Domain.Infrastructure_error | Domain.Not_run) as outcome ->
                        Some (outcome, None, None)
                  else
                    match claim.control with
                    | None -> Some (Domain.Pass, None, None)
                    | Some control -> (
                        let before = subject_at () in
                        let mutation = run_in_copy ~timeout:control_timeout control in
                        if mutation.interrupted then None
                        else (
                          report_failure ("negative control: " ^ control) mutation;
                          let after = subject_at () in
                          let reach = if before = after then "nothing" else "subject" in
                          let check = run_in_copy ~timeout:verifier_timeout command in
                          if check.interrupted then None
                          else (
                            report_failure ("verifier after negative control: " ^ command) check;
                            match reach, check.code with
                            | "subject", 1 -> (
                                match claim.control_twin with
                                | None -> Some (Domain.Pass, Some reach, None)
                                | Some twin -> (
                                    let snapshot = run_in_copy ~timeout:30.0 "git add -A -- ." in
                                    if snapshot.interrupted || snapshot.truncated || snapshot.code <> 0 then
                                      Some (Domain.Inconclusive, Some reach, None)
                                    else (
                                      ignore (run_in_copy ~timeout:30.0 "git reset --hard");
                                      (match claim.artifact, artifact_road with
                                       | Some artifact, Some road -> ignore (Artifact.copy artifact road)
                                       | _ -> ());
                                      let twin_before = subject_at () in
                                      let twin_mutation = run_in_copy ~timeout:control_timeout twin in
                                      if twin_mutation.interrupted then None
                                      else (
                                        report_failure ("control twin: " ^ twin) twin_mutation;
                                        let twin_after = subject_at () in
                                        let twin_reach =
                                          if twin_before = twin_after then "nothing" else "neighbour"
                                        in
                                        let twin_check = run_in_copy ~timeout:verifier_timeout command in
                                        if twin_check.interrupted then None
                                        else if twin_reach <> "neighbour" || twin_check.code <> 0 then
                                          Some (Domain.Inconclusive, Some reach, Some twin_reach)
                                        else Some (Domain.Pass, Some reach, Some twin_reach)))))
                            | "subject", _ -> Some (Domain.Inconclusive, Some reach, None)
                            | _ -> Some (Domain.Inconclusive, Some reach, None)))))
            with
            | Error error ->
                Printf.eprintf "mathc: the copy of the tree failed: %s\n" error;
                Some (Domain.Infrastructure_error, None, None)
            | Ok result -> result
          in
          match observed with
          | None ->
              if not quiet then Printf.printf "%s: the check was stopped\n" claim.id;
              Domain.Inconclusive
          | Some (outcome, reach, twin_reach) ->
              let evidence = evidence_for ?files ~twin_reach root claim requirement command outcome reach in
              emit evidence;
              if not quiet then (
                Printf.printf "%s: %s\n" claim.id (outcome_to_string outcome);
                if outcome = Domain.Pass && reach = Some "subject" then
                  Printf.printf "%s: negative control proven (subject changed; verifier failed)\n" claim.id
                else if reach = Some "copy-failed" then
                  Printf.printf "%s: the copy cannot run the check (copy-failed); declare the environment the check needs (mathc help add)\n" claim.id
                else if outcome = Domain.Not_run then
                  Printf.printf
                    "%s: the check was not run - the tool it calls is missing where the check runs; declare the environment the check needs (mathc help environment)\n"
                    claim.id);
              outcome)
| All requirements | Any requirements ->
      (* The order of the work and the point at which the run stops belong to
         the method, not to this arm: the price arm of the measurer shares
         them, so the two arms cannot disagree about the work the protocol
         does. *)
      Requirements.run ~leaf:(execute_leaf ?files ~quiet ~environment ~cancel ~copy_excludes root claim emit) requirement

(* The requirements of a claim ask for work in an order, and the protocol stops
   at a certain point: the alternatives of a claim stop at the first confirmed
   one, the conjunction stops at the first rejected one and goes on after an
   inconclusive or a failed start, so that a later rejection is not lost. *)
let execute_requirement ?files ?(quiet = false) ?profile ~environment ~cancel ?(copy_excludes = None) root claim emit requirement : Domain.outcome =
  Requirements.run ~leaf:(execute_leaf ?files ~quiet ?profile ~environment ~cancel ~copy_excludes root claim emit) requirement
