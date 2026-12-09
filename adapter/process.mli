open Domain

type result = {
  code : int;
  outcome : outcome;
  stdout : string;
  stderr : string;
  truncated : bool;
  (* The process was asked to stop, not that it failed on its own. *)
  interrupted : bool;
}

(* The command runs. The optional flag tells the process that it may be asked
   to stop: the run that started it can change its mind, and the child hears
   it rather than being left behind. The limit is the budget of one stream of
   output in bytes; a stream larger than the budget marks the observation
   truncated, and one mebibyte by default. *)
val run :
  ?timeout:float -> ?limit:int -> ?cancel:bool ref ->
  ?env:(string * string) list -> root:string -> string -> result
