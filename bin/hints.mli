open Domain

(* A derived action hint. It explains an evidence cause and names a closure;
   it never changes the verdict and never replaces `next`. *)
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

val to_json : hint list -> Yojson.Safe.t

val of_context :
  states:Evaluation.evaluated_state list ->
  damaged:Trail.damage list ->
  uncovered:string list ->
  stale_waiver_ids:string list ->
  high_risk:Evaluation.evaluated_state list ->
  claim_budget:int ->
  claim_excess:int ->
  definition_changes:Yojson.Safe.t list ->
  hint list
