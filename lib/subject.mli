val digest_string : string -> string
val definition_digest : Domain.claim -> string
val verifier_digest : Domain.claim -> string
(* The commands of the checks a requirement asks for. *)
val verifier_commands : Domain.requirement -> string list
