open Domain

let ( let* ) result next = match result with Ok value -> next value | Error error -> Error error

(* Editing spec.json by hand is the everyday way around the method: the text,
   the scope or the control of a claim changes, and no one records who decided
   it or why - yet the definition digest silently moves under the evidence.
   `amend` is the same edit with the decision in the open: the owner, the
   reason and the named fields. The definition digest moves either way, so the
   evidence of the claim becomes stale either way; the difference is that the
   change now has an author. *)

let fail code message = Printf.eprintf "mathc: %s\n" message; exit code

let run ~root ~id ~text ~scope ~requirements ~control ~artifact ~environment ~risk ~risks ~catches ~control_twin ~by ~reason =
  let spec =
    match Project.load_spec root with
    | Ok spec -> spec
    | Error error ->
        Printf.eprintf "mathc: %s\n" error;
        if Sys.file_exists (Project.spec_path root) then exit Exit_code.internal_failure
        else exit Exit_code.vacant
  in
  match List.find_opt (fun claim -> claim.id = id) spec.claims with
  | None -> fail Exit_code.usage ("there is no claim " ^ id)
  | Some claim when claim.status = Archived -> fail Exit_code.usage ("the claim " ^ id ^ " is archived: revive it in a new claim instead")
  | Some claim ->
      if by = "" || reason = "" then fail Exit_code.usage "amend needs --by and --reason";
      let named =
        [ Option.is_some text; Option.is_some scope; Option.is_some requirements;
          Option.is_some control; Option.is_some artifact; Option.is_some environment; Option.is_some risk;
          Option.is_some risks; Option.is_some catches; Option.is_some control_twin ]
        |> List.exists Fun.id
      in
      if not named then fail Exit_code.usage "amend names no change: give --text, --scope, --requirement, --control, --environment, --risk, --risks, --catches or --control-twin";
      Option.iter
        (fun risk_name ->
          match risk_of_string risk_name with
          | Some _ -> ()
          | None -> fail Exit_code.usage "risk must be low, medium or high")
        risk;
      let parsed_requirements =
        match requirements with
        | None -> None
        | Some texts ->
            let parsed = List.map Requirements.parse texts in
            let bad =
              List.filter_map
                (fun (parsed_requirement : (requirement, string) result) ->
                  match parsed_requirement with Ok _ -> None | Error error -> Some error)
                parsed
            in
            match bad with
            | error :: _ -> fail Exit_code.usage error
            | [] -> Some (List.map (function Ok requirement -> requirement | Error _ -> assert false) parsed)
      in
      (match scope with
       | Some paths when not (List.for_all Spec.valid_path paths) ->
           fail Exit_code.usage "scope contains an invalid path"
       | _ -> ());
      let scope_in_aim =
        match spec.goal, scope with
        | Some goal, Some paths ->
            List.for_all
              (fun path -> List.exists (fun allowed -> Git.path_contains ~dir:allowed ~path) goal.scope)
              paths
        | _ -> true
      in
      if not scope_in_aim then fail Exit_code.usage "the scope is outside the aim";
      let new_risks =
        match risks with
        | None -> None
        | Some labels ->
            (match Spec.risks_of_json (`List (List.map (fun label -> `String label) labels)) with
             | Ok value -> Some value
             | Error error -> fail Exit_code.usage error)
      in
      let new_catches =
        match catches with
        | None -> None
        | Some value ->
            if value = "" then Some None
            else
              (match Spec.environment_value "claim.catches" (`String value) with
               | Ok text -> Some (Some text)
               | Error error -> fail Exit_code.usage error)
      in
      let new_control_twin =
        match control_twin with
        | None -> None
        | Some value ->
            if value = "" then Some None
            else
              (match Spec.environment_value "claim.control_twin" (`String value) with
               | Ok text -> Some (Some text)
               | Error error -> fail Exit_code.usage error)
      in
      let new_risk = Option.bind risk risk_of_string in
      let artifact =
        match artifact with
        | None -> claim.artifact
        | Some "" -> None
        | Some road -> (
            match Artifact.digest_of_path road with
            | Error error -> fail Exit_code.usage error
            | Ok digest -> Some { path = road; digest })
      in
      let amended =
        { claim with
          text = Option.value ~default:claim.text text;
          scope = Option.value ~default:claim.scope scope;
          requirements = Option.value ~default:claim.requirements parsed_requirements;
          control = Option.map (fun value -> if value = "" then None else Some value) control
                    |> Option.value ~default:claim.control;
          artifact;
          environment = Option.map (fun value -> if value = "" then None else Some value) environment
                        |> Option.value ~default:claim.environment;
          risk = Option.value ~default:claim.risk new_risk;
          risks = Option.value ~default:claim.risks new_risks;
          catches = Option.value ~default:claim.catches new_catches;
          control_twin = Option.value ~default:claim.control_twin new_control_twin }
      in
      if (amended.catches = None) <> (amended.control_twin = None) then
        fail Exit_code.usage "catches and control_twin must be declared together";
      if amended.risk = High && amended.control = None then
        fail Exit_code.usage "a high-risk claim needs a negative control";
      if amended.risk = High && amended.catches <> None && amended.control = None then
        fail Exit_code.usage "a high-risk attributed claim needs a negative control";
      if amended = claim then fail Exit_code.usage "the change names the values the claim already has";
      if amended.risk = High && amended.control = None then
        fail Exit_code.usage "a high-risk claim needs a negative control";
      let claims =
        List.map (fun current -> if current.id = id then amended else current) spec.claims
      in
      Project.save_spec root { spec with claims };
      Printf.printf "claim %s amended by %s: %s\nthe definition changed, so its evidence is stale: next: mathc run --changed\n"
        id by reason;
      Exit_code.ok
