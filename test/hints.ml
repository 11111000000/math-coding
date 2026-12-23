open Domain

let check label condition = if not condition then failwith label

let state id value reason : Evaluation.evaluated_state =
  { id; state = value; lifecycle = Active; changed = false;
    reason; materials = None; open_branches = [] }

let find hints id = List.find_opt (fun hint -> hint.Hints.id = id) hints

let () =
  let stale = [ state "one" Outdated Why_materials_changed; state "two" Outdated Why_environment_changed ] in
  let definition =
    `Assoc
      [ "id", `String "one";
        "fields",
        `List [ `Assoc [ "field", `String "requirements"; "was", `String "old"; "now", `String "new" ] ] ]
  in
  let hints =
    Hints.of_context
      ~states:stale
      ~damaged:[ { Trail.line = 7; reason = "broken json" } ]
      ~uncovered:[ "new/file.ml" ]
      ~stale_waiver_ids:[ "waived-one" ]
      ~high_risk:[]
      ~claim_budget:50
      ~claim_excess:0
      ~definition_changes:[ definition ]
  in
  (match find hints "freshness.batch" with
   | Some hint ->
       check "the batch hint names stale claims" (hint.claims = [ "one"; "two" ]);
       check "the batch hint needs no human" (not hint.needs_human);
       check "the batch hint closes with changed run" (hint.command = Some "mathc run --changed")
   | None -> failwith "the batch hint is missing");
  (match find hints "definition-delta.one" with
   | Some hint -> check "the delta hint names the moved field" (hint.trigger = [ "field:requirements" ])
   | None -> failwith "the definition hint is missing");
  (match find hints "coverage.new/file.ml" with
   | Some hint -> check "uncovered file needs human scope decision" hint.needs_human
   | None -> failwith "the uncovered hint is missing");
  (match find hints "waiver.stale.waived-one" with
   | Some hint -> check "stale waiver needs an owner decision" hint.needs_human
   | None -> failwith "the stale waiver hint is missing");
  (match find hints "evidence-trail.damaged" with
   | Some hint -> check "damaged trail is an action hint" (hint.severity = "action")
   | None -> failwith "the damaged trail hint is missing");
  let infrastructure =
    [ state "blocked" Inconclusive Why_not_run; state "halted" Inconclusive Why_infrastructure_error ]
  in
  let hints =
    Hints.of_context
      ~states:infrastructure
      ~damaged:[]
      ~uncovered:[]
      ~stale_waiver_ids:[]
      ~high_risk:[]
      ~claim_budget:50
      ~claim_excess:0
      ~definition_changes:[]
  in
  (match find hints "infrastructure.blocked" with
   | Some hint ->
       check "the not-run cause names the missing tool"
         (hint.cause = "the check could not start: the tool it calls is missing where the check runs");
       check "the not-run hint closes with the environment declaration"
         (hint.closure = "declare the environment the check needs (mathc environment ENV, or --environment on the claim), then re-run the declared check");
       check "the not-run hint names where to read" (hint.command = Some "mathc help environment")
   | None -> failwith "the not-run hint is missing");
  (match find hints "infrastructure.halted" with
   | Some hint ->
       check "the infrastructure hint keeps its own cause"
         (hint.cause = "the check was stopped by infrastructure");
       check "the infrastructure hint closes with the environment declaration"
         (hint.closure = "declare the environment the check needs (mathc environment ENV, or --environment on the claim), then re-run the declared check")
   | None -> failwith "the infrastructure hint is missing");
  (match Hints.to_json hints with
   | `List values -> check "hints serialize as JSON objects" (values <> [])
   | _ -> failwith "hints did not serialize as a list");

  let observed = [ state "checked" Observed Why_observed ] in
  let hints =
    Hints.of_context
      ~states:observed
      ~damaged:[]
      ~uncovered:[]
      ~stale_waiver_ids:[]
      ~high_risk:[]
      ~claim_budget:50
      ~claim_excess:0
      ~definition_changes:[]
  in
  (match find hints "proof.observed.checked" with
   | Some hint -> check "an observed claim asks for proof" hint.needs_human
   | None -> failwith "the observed hint is missing");

  let refuted = [ state "broken" Refuted Why_refuted ] in
  let hints =
    Hints.of_context
      ~states:refuted
      ~damaged:[]
      ~uncovered:[]
      ~stale_waiver_ids:[]
      ~high_risk:[]
      ~claim_budget:50
      ~claim_excess:0
      ~definition_changes:[]
  in
  (match find hints "refutation.broken" with
   | Some hint -> check "refutation is not only a rerun" (not hint.needs_human)
   | None -> failwith "the refutation hint is missing");

  (* A malformed definition delta is not invented into evidence advice. *)
  let hints =
    Hints.of_context
      ~states:[]
      ~damaged:[]
      ~uncovered:[]
      ~stale_waiver_ids:[]
      ~high_risk:[]
      ~claim_budget:50
      ~claim_excess:0
      ~definition_changes:[ `String "broken" ]
  in
  check "a malformed definition delta makes no hint" (hints = []);
  print_endline "hints: PASS"
