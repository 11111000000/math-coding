open Domain

(* The workers of one run: how many there are, and the pool that hands the
   claims out. The work of one claim is a function from its position in the
   specification to the price of what was executed; the pool gathers the
   prices by position, so the report stays in the order of the
   specification even when the checks come home out of order. *)
(* The budget of the workers: two by default, and the environment of the run
   names what the machine carries through MATHC_WORKERS. A name that names no
   count is refused, not silently ignored. *)
val default_workers : int

val max_workers : int

val read_budget : unit -> (int, string) result

val run :
  workers:int -> stop:bool ref -> limit:float -> started:float ->
  claim list -> (int -> Run_log.priced_claim) -> Run_log.priced_claim list
