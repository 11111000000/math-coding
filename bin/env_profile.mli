(* The resolved environment profile of a run (ADR 2026-12-29-resolve-environment-once):
   for every nix develop prefix of the claims, the profile path and the flake
   digest it was resolved against, plus the temporary directory that owns the
   profile files (None when nothing was resolved). *)
val resolve : root:string -> spec:Domain.spec -> Domain.claim list -> (string * Execution.profile) list * string option
