open Domain

(* The claims of one run go two at a time by default (the decision of
   2026-11-28). Two is what the checks of the console can carry beside their
   own rule of two node processes, so four node processes at once are the
   most the default makes. The workers are threads, not domains: the runtime
   forbids fork after a domain is spawned, and the fork of the runner is
   what lets a check keep its own session and die with its group. The heavy
   work of a claim is the work of its child processes, so the wall of the
   battery still shrinks. The report keeps the order of the claims: the
   results are gathered by position and read back in the order of the
   specification.

   The budget of the workers is a property of the machine, not of the
   specification: the machine names what it can carry through the
   environment, and the run names what it took. A name that names no count
   is a lie, and the tool does not answer a lie with a default - it refuses
   the run and names the lie. *)
let default_workers = 2

let max_workers = 8

let read_budget () =
  match Sys.getenv_opt "MATHC_WORKERS" with
  | None -> Ok default_workers
  | Some raw ->
      let text = String.trim raw in
      match int_of_string_opt text with
      | Some count when count >= 1 && count <= max_workers -> Ok count
      | _ ->
          Error
            (Printf.sprintf
               "MATHC_WORKERS=%s does not name a worker count: name a number from 1 to %d"
               text max_workers)

(* The queue hands every claim to one worker, once. The run stops between
   the claims when it is asked to or when its own limit is reached; the
   claims in flight are stopped through the same flag. A battery of nothing
   or of one needs no helper: the main worker takes the queue and comes back
   at once. *)
let run ~workers ~stop ~limit ~started claims work_one =
  let claims_array = Array.of_list claims in
  let results = Array.make (Array.length claims_array) None in
  let pool_lock = Mutex.create () in
  let next_claim = ref 0 in
  let take_next_claim () =
    Mutex.protect pool_lock (fun () ->
        if !next_claim >= Array.length claims_array then None
        else (
          let index = !next_claim in
          incr next_claim;
          Some index))
  in
  let rec worker () =
    if !stop then ()
    else if Unix.gettimeofday () -. started > limit then stop := true
    else
      match take_next_claim () with
      | None -> ()
      | Some index ->
          (* The claim runs beside the lock: the lock guards the queue and
             the results, not the work - two workers here would be one. *)
          let priced = work_one index in
          Mutex.protect pool_lock (fun () -> results.(index) <- Some priced);
          worker ()
  in
  let workers = min workers (Array.length claims_array) in
  let threads =
    if workers > 1 then List.init (workers - 1) (fun _ -> Thread.create worker ()) else []
  in
  worker ();
  List.iter Thread.join threads;
  Array.fold_left
    (fun acc slot -> match slot with Some priced -> priced :: acc | None -> acc)
    [] results
  |> List.rev
