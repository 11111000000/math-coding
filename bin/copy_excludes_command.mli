open Domain

(* Validate and save the project roads isolated copies must never write. *)
val run : root:string -> action:string -> paths:string list -> reason:string -> int
