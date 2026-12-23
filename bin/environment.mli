(* Set the environment prefix of the specification: every verifier and
   control of the project runs under it unless a claim names its own. *)
val run : root:string -> value:string -> reason:string -> int
