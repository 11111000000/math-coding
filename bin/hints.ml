open Domain

(* Evidence hints are derived, not invented. Every hint names the evidence
   trigger, the causal effect, and a closure that can change the next decision.
   A hint never changes the verdict and never replaces the one next action. *)

type hint = {
  id : string;
  severity : string;
  trigger : string list;
  cause : string;
  consequence : string;
  closure : string;
  command : string option;
  claims : string list;
  needs_human : bool;
}

let json_string_list values = `List (List.map (fun value -> `String value) values)

let json (hint : hint) =
  `Assoc
    [ "id", `String hint.id;
      "severity", `String hint.severity;
      "trigger", json_string_list hint.trigger;
      "cause", `String hint.cause;
      "effect", `String hint.consequence;
      "closure", `String hint.closure;
      "command", (match hint.command with Some command -> `String command | None -> `Null);
      "claims", json_string_list hint.claims;
      "needs_human", `Bool hint.needs_human ]

let to_json hints = `List (List.map json hints)

let private_hint hint = { hint with severity = "warning"; needs_human = true }
let claim_ids items = List.map (fun (item : Evaluation.evaluated_state) -> item.id) items

let damaged_hint = function
  | [] -> []
  | damages ->
      [ { id = "evidence-trail.damaged";
          severity = "action";
          trigger = List.map (fun (damage : Trail.damage) -> Printf.sprintf "line:%d" damage.Trail.line) damages;
          cause = "the evidence trail is not whole";
          consequence = "the map may hide a refutation or an unfinished claim";
          closure = "run mathc run; readable records stay and the damaged original is kept";
          command = Some "mathc run";
          claims = [];
          needs_human = false } ]

let source_hints states =
  List.filter_map
    (fun (item : Evaluation.evaluated_state) ->
      if item.changed then
        Some
          { id = "source-review." ^ item.id;
            severity = "warning";
            trigger = [ "source-changed"; "claim:" ^ item.id ];
            cause = "the decision source digest no longer matches the claim";
            consequence = "old evidence cannot authorize the current decision";
            closure = "the owner reviews the source, then records the review";
            command =
              Some
                (Printf.sprintf "mathc review-source %s --by WHO --reason WHY"
                   item.id);
            claims = [ item.id ];
            needs_human = true }
      else None)
    states

let refuted_hints states =
  List.filter_map
    (fun (item : Evaluation.evaluated_state) ->
      if item.state <> Refuted then None
      else
        let checks = Next_action.refuting_checks item in
        Some
          { id = "refutation." ^ item.id;
            severity = "action";
            trigger = [ "state:refuted"; "claim:" ^ item.id ];
            cause = "a verifier rejected the current subject";
            consequence = "the claim is not accepted and another run cannot fix it";
            closure =
              (if checks = [] then "fix the subject or withdraw the claim"
               else "fix the subject or withdraw the claim, then re-run the refuting check");
            command =
              (match checks with [ check ] -> Some check | _ -> None);
            claims = [ item.id ];
            needs_human = false })
    states

let high_risk_hints high_risk =
  List.map
    (fun (item : Evaluation.evaluated_state) ->
      { id = "high-risk." ^ item.id;
        severity = "action";
        trigger = [ "risk:high"; "state:" ^ state_to_string item.state; "claim:" ^ item.id ];
        cause = "a high-risk claim is not held by current evidence";
        consequence = "the highest-risk gap remains open";
        closure =
          (match Next_action.checks_words item with
           | "" -> "run the declared check"
           | text -> String.sub text 2 (String.length text - 2));
        command =
          (match Next_action.open_checks item with
           | [ command ] -> Some command
           | _ -> None);
        claims = [ item.id ];
        needs_human = false })
    high_risk

let budget_hint ~claim_excess ~claim_budget =
  if claim_excess <= 0 then []
  else
    [ { id = "claim-budget.exceeded";
        severity = "warning";
        trigger = [ Printf.sprintf "excess:%d" claim_excess ];
        cause = "the active map carries more claims than one change should";
        consequence = "review and evidence cost grow without a bounded subject";
        closure = Printf.sprintf "freeze or archive accepted claims, or split the change; budget is %d" claim_budget;
        command = None;
        claims = [];
        needs_human = true } ]

let definition_hints changes =
  List.filter_map
    (fun change ->
      match change with
      | `Assoc fields -> (
          let value name = List.assoc_opt name fields in
          match value "id", value "fields" with
          | Some (`String id), Some (`List fields) ->
              let names =
                List.filter_map
                  (fun field ->
                    match field with
                    | `Assoc pairs -> (
                        match List.assoc_opt "field" pairs with
                        | Some (`String name) -> Some name
                        | _ -> None)
                    | _ -> None)
                  fields
              in
              Some
                { id = "definition-delta." ^ id;
                  severity = "warning";
                  trigger = List.map (fun name -> "field:" ^ name) names;
                  cause = "the claim definition changed without fresh evidence";
                  consequence = "the old record is bound to the old definition";
                  closure = "inspect the delta, re-decide the claim, then run mathc run (the partial default)";
                  command = Some "mathc context";
                  claims = [ id ];
                  needs_human = true }
          | _ -> None)
      | _ -> None)
    changes

let refresh_hints states =
  let refreshable =
    List.filter (fun (item : Evaluation.evaluated_state) -> Next_action.refreshable item) states
  in
  if List.length refreshable >= 2 then
    let reasons =
      refreshable
      |> List.map (fun (item : Evaluation.evaluated_state) -> Verdict.reason_to_string item.reason)
      |> List.sort_uniq String.compare
    in
    [ { id = "freshness.batch";
        severity = "action";
        trigger = List.map (fun reason -> "reason:" ^ reason) reasons;
        cause = "evidence bindings stopped matching the current subject or environment";
        consequence = "the verdict remains unknown while stale claims cannot authorize work";
        closure = "run the changed claims only; full battery stays before merge/release";
        command = Some "mathc run";
        claims = claim_ids refreshable;
        needs_human = false } ]
  else
    List.filter_map
      (fun (item : Evaluation.evaluated_state) ->
        if not (Next_action.refreshable item) then None
        else
          let reason = Verdict.reason_to_string item.reason in
          Some
            { id = "freshness." ^ item.id;
              severity = "action";
              trigger = [ "reason:" ^ reason; "claim:" ^ item.id ];
              cause = "the evidence binding no longer matches the current subject or environment";
              consequence = "the claim cannot authorize the current work";
              closure = "re-run the declared check";
              command = None;
              claims = [ item.id ];
              needs_human = false })
      refreshable

let stale_dormant_hints states =
  List.filter_map
    (fun (item : Evaluation.evaluated_state) ->
      if item.lifecycle = Dormant && (item.changed || item.state = Outdated) then
        Some
          { id = "dormant.stale." ^ item.id;
            severity = "warning";
            trigger = [ "lifecycle:dormant"; "state:" ^ state_to_string item.state ];
            cause = "the tree moved while the claim was frozen";
            consequence = "the dormant claim no longer describes current work";
            closure = "activate and re-run, archive the history, or keep it dormant by owner decision";
            command = None;
            claims = [ item.id ];
            needs_human = true }
      else None)
    states

let uncovered_hints uncovered =
  List.map
    (fun path ->
      { id = "coverage." ^ path;
        severity = "action";
        trigger = [ "uncovered:" ^ path ];
        cause = "the file is inside the aim but outside every active claim scope";
        consequence = "the aim has a path that no evidence can speak about";
        closure = "add a claim, extend an existing scope honestly, or remove the path";
        command = None;
        claims = [];
        needs_human = true })
    uncovered

let stale_waiver_hints ids =
  List.map
    (fun id ->
      { id = "waiver.stale." ^ id;
        severity = "warning";
        trigger = [ "waiver:stale"; "claim:" ^ id ];
        cause = "the waiver expired or the claim holds without it";
        consequence = "a dead exception remains in the specification";
        closure = "remove the record or obtain a renewed owner decision";
        command = None;
        claims = [ id ];
        needs_human = true })
    ids

let observed_hints states =
  List.filter_map
    (fun (item : Evaluation.evaluated_state) ->
      if item.state <> Observed then None
      else
        Some
          { id = "proof.observed." ^ item.id;
            severity = "warning";
            trigger = [ "state:observed"; "claim:" ^ item.id ];
            cause = "the check passed but no negative control proves sensitivity";
            consequence = "the claim is observed, not held";
            closure = "add a control that reaches the subject or accept only an observation";
            command = None;
            claims = [ item.id ];
            needs_human = true })
    states

let infrastructure_hints states =
  List.filter_map
    (fun (item : Evaluation.evaluated_state) ->
      let reason = item.reason in
      if reason <> Why_not_run && reason <> Why_infrastructure_error && reason <> Why_copy_failed then None
      else
        let cause =
          match reason with
          | Why_not_run -> "the check could not start: the tool it calls is missing where the check runs"
          | Why_infrastructure_error -> "the check was stopped by infrastructure"
          | _ -> "the check failed on the unmodified control copy"
        in
        Some
          { id = "infrastructure." ^ item.id;
            severity = "warning";
            trigger = [ "reason:" ^ Verdict.reason_to_string reason; "claim:" ^ item.id ];
            cause;
            consequence = "this is not a rejection of the subject";
            closure =
              (match reason with
               | Why_copy_failed ->
                   "declare the environment the check needs (mathc environment ENV), then re-run the declared check"
               | _ ->
                   "declare the environment the check needs (mathc environment ENV, or --environment on the claim), then re-run the declared check");
            command = Some "mathc help environment";
            claims = [ item.id ];
            needs_human = false })
    states

let of_context ~states ~damaged ~uncovered ~stale_waiver_ids ~high_risk
    ~claim_budget ~claim_excess ~definition_changes =
  List.concat
    [ damaged_hint damaged;
      source_hints states;
      refuted_hints states;
      high_risk_hints high_risk;
      budget_hint ~claim_excess ~claim_budget;
      definition_hints definition_changes;
      refresh_hints states;
      stale_dormant_hints states;
      uncovered_hints uncovered;
      stale_waiver_hints stale_waiver_ids;
      observed_hints states;
      infrastructure_hints states ]
