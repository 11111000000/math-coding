(* [copy_excludes] names paths the copy never materializes: the checkout of
   HEAD writes them and the sweep takes them out before the copy loop runs.
   A check that reads one fails on the copy, and the original answers
   copy-failed - honestly, never as a verdict about the subject. *)
val with_copy :
  ?copy_excludes:string list ->
  string ->
  (env:(string * string) list -> string -> 'a) ->
  ('a, string) result
