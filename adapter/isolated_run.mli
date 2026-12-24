(* [copy_excludes] never reaches the copy; [subject] and [artifact] are read
   back before a check runs. A copy that disagrees never executes the check. *)
val with_copy :
  ?copy_excludes:string list ->
  ?scope:string list ->
  ?scope_subject:string option ->
  ?subject:string option ->
  ?artifact:Domain.artifact option ->
  string ->
  (env:(string * string) list -> string -> 'a) ->
  ('a, string) result
