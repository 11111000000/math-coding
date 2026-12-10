open Domain

(* The definition delta of every claim against the last commit. *)
val changes : string -> spec -> Yojson.Safe.t list
