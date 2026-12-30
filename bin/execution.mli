open Domain

(* The moment an observation is made. *)
val now : unit -> int

(* The time a check is allowed to take. The protocol and the price arm of the
   measurer share one limit, so the measurer cannot cut short a check that the
   protocol lets finish. *)
val verifier_timeout : float

(* The time a negative control is allowed to take. *)
val control_timeout : float

(* The time the whole protocol run of a specification may take. It is derived
   from the limits above, so the measurer never cuts a legitimate run short. *)
val protocol_timeout : int -> float

(* A declared environment is a prefix for the whole command. The measurer
   compares the full protocol with the same commands, so it has to run them in
   the same environment. *)
val command_in_environment : string option -> string -> string

(* The observation a check produces, bound to the subject it was made against. *)
val evidence_for :
  ?files:string list -> ?twin_reach:string option -> string -> claim -> requirement ->
  string -> outcome -> string option -> evidence

(* The price of the run, in words: what the machine spent and where. The
   slowest claims come first, because that is what a consumer has to see to
   know which check to look at. *)
val cost_words : at_a_time:int -> Run_log.priced_claim list -> string

(* A resolved environment profile: the run resolved the environment prefix once
   into a sourceable script; a copy whose flake inputs still match the profile
   sources it, any other tree runs the prefix per command. *)
type profile = { path : string; flake_digest : string }

(* The digest of the flake inputs of a tree: flake.nix and flake.lock. *)
val flake_digest : string -> string

(* The execution of one branch of a claim. The flag tells the execution that
   the run may be asked to stop: the check in flight is stopped with it. *)
val execute_requirement :
  ?files:string list -> ?quiet:bool -> ?profile:profile -> environment:string option -> cancel:bool ref ->
  ?copy_excludes:string list option ->
  string -> claim -> (evidence -> unit) -> requirement -> outcome
