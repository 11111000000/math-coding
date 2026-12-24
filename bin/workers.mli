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

(* The space in MiB the machine wants kept free behind the copies of the
   run: MATHC_MIN_FREE_MB, 0 when the machine names nothing. *)
val read_min_free_mb : unit -> (int, string) result

(* Ok when the disk fits the copies of the tree at this worker count plus
   the machine's reserve; Error names the numbers when it does not. *)
val disk_room :
  workers:int -> tree_bytes:int64 -> artifact_bytes:int64 -> free_bytes:int64 -> min_free_mb:int ->
  (unit, string) result

(* The check a run makes at its door, over the real tree and the real disk. *)
val check_disk_room : artifact_bytes:int64 -> workers:int -> root:string -> (unit, string) result

val run :
  workers:int -> stop:bool ref -> limit:float -> started:float ->
  claim list -> (int -> Run_log.priced_claim) -> Run_log.priced_claim list
