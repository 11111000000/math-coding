(* The copy of a claim is built and read back before a check runs: the size
   of every repository file must match the tree, and when [subject] names
   the digest of [scope], the copy must describe that same subject. A copy
   that disagrees is an infrastructure error and never executes the check. *)
val with_copy :
  ?scope:string list ->
  ?scope_subject:string option ->
  ?subject:string option ->
  ?artifact:Domain.artifact option ->
  string ->
  (env:(string * string) list -> string -> 'a) ->
  ('a, string) result
