open Domain

(* The definition of a claim moves through `mathc amend` or an edit of the
   specification, the evidence goes stale, and the owner who must re-decide
   sees only "outdated". The delta against the last committed specification
   says what actually changed, field by field, so the re-decision answers
   the real question. A claim the commit does not know is not a change of
   definition: it is a new claim. *)
let changes root (spec : spec) =
  match Git.spec_at_head root with
  | None -> []
  | Some old_text -> (
    match Spec.parse_string old_text with
    | Error _ -> []
    | Ok old ->
      List.filter_map
        (fun (claim : claim) ->
          match
            List.find_opt (fun (old_claim : claim) -> old_claim.id = claim.id) old.claims
          with
          | None -> None
          | Some old_claim ->
            let fields_of value =
              match Spec.claim_to_json value with `Assoc fields -> fields | _ -> []
            in
            let old_fields = fields_of old_claim and new_fields = fields_of claim in
            let changed =
              List.filter_map
                (fun (key, value) ->
                  match List.assoc_opt key old_fields with
                  | Some old_value when old_value <> value ->
                      Some (`Assoc [ "field", `String key; "was", old_value; "now", value ])
                  | _ -> None)
                new_fields
            in
            if changed = [] then None
            else Some (`Assoc [ "id", `String claim.id; "fields", `List changed ]))
        spec.claims)

