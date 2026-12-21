open Domain

let ( let* ) result next = match result with Ok value -> next value | Error error -> Error error

type map_output = {
  json : Yojson.Safe.t;
  text : string;
  exit_code : int;
}

let spec_path root = Filename.concat root "spec.json"

let load_spec root =
  let path = spec_path root in
  if not (Sys.file_exists path) then
    Error "there is no standing specification here (run from the project root or use --root)"
  else
    let text = Io.read_file path in
    match Spec.version_of_string text with
    | Error error -> Error ("the standing specification is not readable: " ^ error)
    | Ok version when version = Migration.previous_version ->
        Error
          "the standing specification is of the previous version of the format; run `mathc migrate` to bring this project to the version of this method"
    | Ok version when version > Spec.version ->
        Error
          (Printf.sprintf
             "the standing specification is of a newer format (v%d) than this tool reads (v%d); you need a newer mathc before this project can be read"
             version Spec.version)
    | Ok _ -> (
        match Spec.parse_string text with
        | Ok spec -> Ok spec
        | Error error -> Error ("the standing specification is not readable: " ^ error))

let save_spec root spec =
  let text = Yojson.Safe.pretty_to_string (Spec.to_json spec) ^ "\n" in
  match Spec.parse_string text with
  | Error error -> failwith ("refusing to write an invalid specification: " ^ error)
  | Ok _ -> Io.write_atomic (spec_path root) text

let goal_scope_words spec =
  match spec.goal with
  | Some goal when goal.scope <> [] -> String.concat " " goal.scope
  | _ -> "none"

let state_of states id =
  match List.find_opt (fun (item : Evaluation.evaluated_state) -> item.id = id) states with
  | Some item -> Some item.state
  | None -> None

let high_risk_states active states =
  List.filter
    (fun (item : Evaluation.evaluated_state) ->
      match List.find_opt (fun (claim : claim) -> claim.id = item.id) active with
      | Some claim -> claim.risk = High && item.state <> Holds
      | None -> false)
    states

(* A dormant claim is stale when the tree moved on while it was frozen:
   its source changed or its evidence no longer binds. The ordinary map
   counts them so the freeze does not hide decay. *)
let stale_dormant_count states =
  List.length
    (List.filter
       (fun (item : Evaluation.evaluated_state) ->
         item.lifecycle = Dormant && (item.changed || item.state = Outdated))
       states)

(* A waiver is in force only while the claim needs it and time has not run
   out. A claim that holds on its own, or whose gap closed by other means,
   keeps a dead record in the specification: the map names it, so the debt
   is removable instead of silent. The verdict does not change - a stale
   waiver waives nothing - but "nothing to do" over a dead record would. *)
let stale_waivers_of claims states =
  List.filter_map
    (fun (claim : claim) ->
      if claim.waiver = None then None
      else
        match state_of states claim.id with
        | Some Waived -> None
        | Some _ -> Some claim.id
        | None -> None)
    claims

(* The map of one change carries a bounded number of claims: a change that
   needs more is several changes, and the budget names the line where the
   split happens. The number binds a change, not a repository - the home of
   the method carries the whole map of the tool on purpose. The line is the
   project's own: spec.json names it through claim_budget, and the tool
   carries only the default. The decisions of 2026-12-02, 2026-12-07 and
   2026-12-19 raised the tool's line before the setting moved to the
   project: docs/decisions/2026-12-21-claim-budget-per-project.md. *)
let default_claim_budget = 60

let claim_budget_of (spec : spec) =
  match spec.claim_budget with Some value -> value | None -> default_claim_budget

let next_text root spec =
  match Evaluation.evaluate root spec with
  | Error error -> Error error
  | Ok evaluation ->
      let claim_budget = claim_budget_of spec in
      let* uncovered = Evaluation.uncovered root spec in
      let high_risk = high_risk_states (Lifecycle.active_claims spec) evaluation.states in
      let active = Lifecycle.active_claims spec in
      let claim_excess = max 0 (List.length active - claim_budget) in
      let profile_states =
        List.filter (fun (item : Evaluation.evaluated_state) -> item.lifecycle = Active) evaluation.states
      in
      let stale_dormant = stale_dormant_count evaluation.states in
      let stale_waivers =
        List.length (stale_waivers_of (Lifecycle.active_claims spec) evaluation.states)
      in
      Ok
        (Next_action.next_of_states profile_states uncovered evaluation.damaged
           ~high_risk ~claim_budget ~claim_excess ~stale_dormant ~stale_waivers)

let text_of verdict (states : Evaluation.evaluated_state list) goal_scope uncovered next damaged tool
    ~claim_budget ~profile ~active ~dormant ~stale_dormant ~stale_waivers ~archived ~low ~medium ~high
    ~high_open ~observed ~file_uncovered =
  String.concat ""
    ([ Printf.sprintf "verdict: %s\n" (verdict_to_string verdict) ]
    @ List.map
        (fun (item : Evaluation.evaluated_state) ->
          Printf.sprintf "  %-28s %s (%s)\n" item.id (state_to_string item.state)
            (Verdict.reason_to_words item.reason))
        states
    @ [ Printf.sprintf "tool: %s %s\n" tool.class_ tool.fingerprint ]
    @ (if List.exists (fun (item : Evaluation.evaluated_state) -> item.reason = Why_tool_changed) states
       then [ "the tool changed: the tool that produced the evidence is not the tool that reads it\n" ]
       else [])
    @ [ Printf.sprintf "goal scope: %s\n" goal_scope ]
    @ [ (if profile then "profile: active and dormant\n" else "profile: active\n");
        Printf.sprintf "coverage: active %d, dormant %d, archived %d, low %d, medium %d, high %d; high-risk open %d; observed %d\n"
          active dormant archived low medium high high_open observed ]
    @ (if stale_dormant > 0 then
         [ Printf.sprintf "stale dormant: %d claim(s) went stale while frozen; mathc map --all names them\n" stale_dormant ]
       else [])
    @ (if stale_waivers <> [] then
         Printf.sprintf "stale waivers: %d claim(s) keep a waiver that no longer applies\n"
           (List.length stale_waivers)
         :: List.map (fun id -> Printf.sprintf "  %s\n" id) stale_waivers
       else [])
    @ (if active > claim_budget then
         [ Printf.sprintf "claim budget: %d active claim(s) exceed the budget of %d\n"
             (active - claim_budget) claim_budget ]
       else [])
    @ [ Printf.sprintf "uncovered files (advisory): %d\n" file_uncovered ]
    @ List.map (fun file -> Printf.sprintf "  %s\n" file) uncovered
    @ (match damaged with
      | [] -> []
      | _ -> [ Printf.sprintf "damaged records: %s\n" (Next_action.damage_words damaged) ])
    @ [ next ^ "\n" ])

let map_output ?(all = false) root spec =
  match Evaluation.evaluate ~all root spec with
  | Error error -> Error error
  | Ok evaluation ->
      let claim_budget = claim_budget_of spec in
      let* uncovered = Evaluation.uncovered ~all root spec in
      let active = Lifecycle.active_claims spec in
      let dormant = Lifecycle.dormant_claims spec in
      let archived = Lifecycle.archived_claims spec in
      let archived_count = List.length archived in
      let profile_claims = if all then Lifecycle.runnable_claims spec else active in
      let profile_states =
        if all then evaluation.states
        else List.filter (fun (item : Evaluation.evaluated_state) -> item.lifecycle = Active) evaluation.states
      in
      let stale_dormant = stale_dormant_count evaluation.states in
      let stale_waiver_ids = stale_waivers_of profile_claims evaluation.states in
      let high_risk = high_risk_states profile_claims evaluation.states in
      let claim_excess = max 0 (List.length active - claim_budget) in
      let definition_changes = Definition.changes root spec in
      let hints =
        Hints.of_context
          ~states:profile_states
          ~damaged:evaluation.damaged
          ~uncovered
          ~stale_waiver_ids
          ~high_risk
          ~claim_budget
          ~claim_excess
          ~definition_changes
      in
      let hints_json = Hints.to_json hints in
      let next =
        Next_action.next_of_states profile_states uncovered evaluation.damaged
          ~high_risk ~claim_budget ~claim_excess ~stale_dormant
          ~stale_waivers:(List.length stale_waiver_ids)
      in
      let verdict =
        Verdict.verdict_of_states
          (List.map (fun (item : Evaluation.evaluated_state) -> item.state) profile_states)
      in
      let verdict =
        match evaluation.damaged with
        | [] -> verdict
        | _ -> (match verdict with Green -> Unknown | other -> other)
      in
      let tool = Evaluation.tool () in
      let risk_count risk =
        List.length (List.filter (fun (claim : claim) -> claim.risk = risk) profile_claims)
      in
      let label_claims label =
        List.filter (fun (claim : claim) -> List.mem label (claim_risks claim)) profile_claims
      in
      let label_open label =
        let claims = List.filter (fun (claim : claim) -> List.mem label (claim_risks claim)) profile_claims in
        let is_open (item : Evaluation.evaluated_state) =
          List.exists (fun (claim : claim) -> claim.id = item.id) claims
          && match state_of evaluation.states item.id with
             | Some state -> state <> Holds
             | None -> false
        in
        List.length (List.filter is_open evaluation.states)
      in
      let semantic_risks =
        profile_claims
        |> List.concat_map claim_risks
        |> List.sort_uniq String.compare
        |> List.map
             (fun label ->
               `Assoc
                 [ "label", `String label;
                   "claims", `Int (List.length (label_claims label));
                   "open", `Int (label_open label) ])
      in
      let observed =
        List.length (List.filter (fun (item : Evaluation.evaluated_state) -> item.state = Observed) profile_states)
      in
      let high_risk_open =
        `List (List.map (fun (item : Evaluation.evaluated_state) -> `String item.id) high_risk)
      in
      let coverage =
        `Assoc
          [ "active_claims", `Int (List.length active);
            "dormant_claims", `Int (List.length dormant);
            "archived_claims", `Int archived_count;
            "low", `Int (risk_count Low);
            "medium", `Int (risk_count Medium);
            "high", `Int (risk_count High);
            "high_risk_open", high_risk_open;
            "claim_budget", `Int claim_budget;
            "claim_excess", `Int (max 0 (List.length active - claim_budget));
            "stale_dormant_claims", `Int stale_dormant;
            "stale_waivers", `Int (List.length stale_waiver_ids);
            "observed", `Int observed;
            "file_uncovered", `Int (List.length uncovered);
            "semantic_risks", `List semantic_risks ]
      in
      let states_json =
        List.map
          (fun (item : Evaluation.evaluated_state) ->
            `Assoc
              [ "id", `String item.id;
                "state", `String (state_to_string item.state);
                "source_changed", `Bool item.changed;
                "reason", `String (Verdict.reason_to_string item.reason) ])
          profile_states
      in
      let json =
        `Assoc
          [ "schema_version", `Int 7;
            "verdict", `String (verdict_to_string verdict);
            "exit", `Int (verdict_to_exit verdict);
            "claims", `Int (List.length profile_claims);
            "active_claims", `Int (List.length active);
            "dormant_claims", `Int (List.length dormant);
            "archived_claims", `Int archived_count;
            "tool", `Assoc [ "class", `String tool.class_; "fingerprint", `String tool.fingerprint ];
            "goal", (match spec.goal with None -> `Null | Some goal ->
              `Assoc [ "text", `String goal.text; "scope", `List (List.map (fun p -> `String p) goal.scope);
                       "by", `String goal.by; "at", `Int goal.at; "reason", match goal.reason with Some r -> `String r | None -> `Null ]);
            "states", `List states_json;
            "uncovered", `List (List.map (fun file -> `String file) uncovered);
            "coverage", coverage;
            "risk_coverage", `Assoc
              [ "low", `Int (risk_count Low);
                "medium", `Int (risk_count Medium);
                "high", `Int (risk_count High);
                "high_risk_open", high_risk_open ];
            "hints", hints_json;
            "next", `String next ]
      in
      Ok
        { json;
          text = text_of verdict profile_states (goal_scope_words spec) uncovered next evaluation.damaged tool
                   ~claim_budget ~profile:all ~active:(List.length active) ~dormant:(List.length dormant)
                   ~stale_dormant ~stale_waivers:stale_waiver_ids ~archived:archived_count
                   ~low:(risk_count Low) ~medium:(risk_count Medium) ~high:(risk_count High)
                   ~high_open:(List.length high_risk) ~observed
                   ~file_uncovered:(List.length uncovered);
          exit_code = verdict_to_exit verdict }

let map_json ?(all = false) root spec =
  match map_output ~all root spec with
  | Error error -> Error error
  | Ok output -> Ok output.json
