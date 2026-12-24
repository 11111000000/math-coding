open Domain

(* None when the verifier and control both use the copy-local artifact road. *)
val problem : claim -> string option
val of_road : string -> (artifact option, string) result
val validate_claims : claim list -> (unit, string) result
val bytes_of_claims : claim list -> int64
