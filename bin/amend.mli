(* A claim is edited the way a decision is made: with an owner, a reason and a
   journal line - never by hand on the file behind the method's back. *)
val run :
  root:string ->
  id:string ->
  text:string option ->
  scope:string list option ->
  requirements:string list option ->
  control:string option ->
  artifact:string option ->
  environment:string option ->
  risk:string option ->
  risks:string list option ->
  catches:string option ->
  control_twin:string option ->
  by:string ->
  reason:string ->
  int
