open Domain

let expired ~now = function
  | None -> false
  | Some timestamp -> timestamp <= now

(* Which part of the freshness binding does not hold. The binding is the
   subject and its materials, the definition of the claim, the verifier and the
   environment. The defect names the first binding that fails, so the map can
   say which part of the evidence became stale. *)
type defect =
  | Fresh
  | Materials_changed
  | Definition_changed
  | Verifier_changed
  | Environment_changed
  | Not_applicable

(* The environment and the materials bind the execution of a check, not the
   decision of a human. A review is bound to the definition of the claim and
   to the independence of the reviewer: neither a change of the machine nor a
   change of the bytes of the document that carries the decision makes it
   stale. *)
let rec binds_machine = function
  | Verifier _ -> true
  | Review _ -> false
  | All requirements | Any requirements -> List.exists binds_machine requirements

let defect ?materials ?environment ?(binds_machine = true) claim evidence =
  if evidence.issued_at <= 0 || evidence.producer.identity = "" then Not_applicable
  else if binds_machine && (evidence.candidate_tree = "" || evidence.materials_digest = "") then
    Materials_changed
  else if binds_machine && (match materials with Some digest -> evidence.materials_digest <> digest | None -> false) then
    Materials_changed
  else if evidence.definition_digest <> Subject.definition_digest claim then Definition_changed
  else if evidence.verifier_digest <> Subject.verifier_digest claim then Verifier_changed
  else if
    binds_machine
    && (match environment with
        | Some expected -> evidence.environment <> expected
        | None -> evidence.environment.fingerprint = "")
  then Environment_changed
  else Fresh

let rec requirement_fresh ?materials ?environment claim requirement evidence =
  defect ?materials ?environment ~binds_machine:(binds_machine requirement) claim evidence = Fresh
  && (match requirement with
      | Verifier _ ->
          evidence.control_reach = Some "subject"
          && (claim.control_twin = None || evidence.twin_reach = Some "neighbour")
          && independence_rank evidence.independence >= independence_rank Fresh_context
      | Review { minimum_independence; _ } ->
          independence_rank evidence.independence >= independence_rank minimum_independence
      | All requirements -> List.for_all (fun r -> requirement_fresh ?materials ?environment claim r evidence) requirements
      | Any requirements -> List.exists (fun r -> requirement_fresh ?materials ?environment claim r evidence) requirements)
