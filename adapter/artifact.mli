open Domain

(* The actual sha256 of a regular, non-symlink file. *)
val digest_of_path : string -> (string, string) result

(* Ok when the file exists and carries the digest named by the claim. *)
val validate : artifact -> (unit, string) result

(* A validated byte-for-byte copy of the declared artifact. *)
val copy : artifact -> string -> (unit, string) result

(* One digest over the repository scope and the declared artifact bytes; None
   only when neither part of the subject exists. *)
val composite : string option -> string option -> string option
