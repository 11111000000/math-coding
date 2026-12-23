open Domain

(* The budget of reading the subject: how much of git ls-files the tool reads
   and how long it may run. The machine names what it carries through
   MATHC_GIT_LIMIT (MiB) and MATHC_GIT_TIMEOUT (seconds); a name that names
   neither is refused, not silently ignored. *)
type limits = { output_bytes : int; timeout : float }

val read_limits : unit -> (limits, string) result

val is_repository : string -> bool
val head_commit : string -> string option

(* The specification as the last commit holds it, for the definition delta. *)
val spec_at_head : string -> string option
val repository_files : string -> (string list, string) result
(* The files the checkout of HEAD does not carry already: the changed and the
   untracked files that stand in the tree. *)
val materialization_set : string -> (string list, string) result
val index_modes : string -> ((string * string) list, string) result
val path_contains : dir:string -> path:string -> bool
val files_under : string list -> scope:string list -> string list
val digest_of_repo_file : string -> string -> string option
val digest_of_scope : ?files:string list -> string -> scope:string list -> string option
val binding_of_scope : ?files:string list -> string -> scope:string list -> string
val uncovered : string -> claim list -> goal_scope:string list -> (string list, string) result
val digest_of_file : string -> string option
