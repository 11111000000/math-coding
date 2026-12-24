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

(* The disk the copies are written to is the machine's too: the run makes up
   to <workers> full copies of the tree, and the machine names the space it
   wants kept free behind them through MATHC_MIN_FREE_MB. A name that names
   no number of MiB is refused, not silently ignored. *)
let read_min_free_mb () =
  match Sys.getenv_opt "MATHC_MIN_FREE_MB" with
  | None -> Ok 0
  | Some raw -> (
      let text = String.trim raw in
      match int_of_string_opt text with
      | Some mib when mib >= 0 -> Ok mib
      | _ ->
          Error
            (Printf.sprintf
               "MATHC_MIN_FREE_MB=%s does not name a number of MiB" text))

(* The space the disk of the temporary copies still carries, in bytes: the
   copy of every claim is written there, so this is the number a run must
   fit inside. `df -P -k` answers in POSIX columns, and the last line is the
   path's own row. *)
let free_bytes_of path =
  let command = Printf.sprintf "LC_ALL=C df -P -k %s" (Filename.quote path) in
  let result = Process.run ~timeout:10.0 ~root:path command in
  if result.code <> 0 then
    Error
      (Printf.sprintf "cannot read the free space of %s: %s" path
         (String.trim result.stderr))
  else
    let words_of line =
      String.split_on_char ' ' line |> List.filter (fun word -> word <> "")
    in
    match
      String.split_on_char '\n' result.stdout
      |> List.filter (fun line -> String.trim line <> "")
      |> List.rev
    with
    | last :: _ -> (
        match List.nth_opt (words_of last) 3 with
        | Some kilobytes -> (
            match int_of_string_opt kilobytes with
            | Some kilobytes -> Ok (Int64.mul (Int64.of_int kilobytes) 1024L)
            | None ->
                Error
                  (Printf.sprintf "df did not name a number for %s: %s" path
                     last))
        | None -> Error (Printf.sprintf "df answered nothing for %s" path))
    | [] -> Error (Printf.sprintf "df answered nothing for %s" path)

(* The room a run needs before its first check observes anything: up to
   <workers> copies of the tree stand on the disk at once, and the machine's
   reserve must still be free behind them. The estimate is the run's own and
   the reserve is the machine's - a refusal names both numbers instead of
   spending the whole battery on an ENOSPC that binds no observation (the
   field saw that on 2026-12-23, twice). *)
let disk_room ~workers ~tree_bytes ~artifact_bytes ~free_bytes ~min_free_mb =
  let tree = Int64.add tree_bytes artifact_bytes in
  let needed = Int64.mul (Int64.of_int workers) tree in
  let reserve = Int64.mul (Int64.of_int min_free_mb) 1048576L in
  let total = Int64.add needed reserve in
  if Int64.compare free_bytes total >= 0 then Ok ()
  else
    Error
      (Printf.sprintf
         "the run needs %Ld MiB on the disk of its copies (up to %d copies of a %Ld MiB tree) and keeps %Ld MiB free behind them; the disk carries %Ld MiB free: free space or name fewer workers (MATHC_WORKERS)"
         (Int64.div total 1048576L)
         workers
         (Int64.div tree 1048576L)
         (Int64.div reserve 1048576L)
         (Int64.div free_bytes 1048576L))

(* The whole check a run makes at its door: how much the tree weighs, how
   much the disk carries, what the machine keeps free. A tree file that
   vanishes between the listing and the weighing is skipped - the estimate
   tolerates, the refusal never guesses. *)
let check_disk_room ~artifact_bytes ~workers ~root =
  match Git.repository_files root with
  | Error error -> Error error
  | Ok files -> (
      let tree_bytes =
        List.fold_left
          (fun acc file ->
            match Unix.stat (Filename.concat root file) with
            | exception Unix.Unix_error _ -> acc
            | stat -> Int64.add acc (Int64.of_int stat.Unix.st_size))
          0L files
      in
      match read_min_free_mb () with
      | Error error -> Error error
      | Ok min_free_mb -> (
          match free_bytes_of (Filename.get_temp_dir_name ()) with
          | Error error -> Error error
          | Ok free_bytes ->
              disk_room ~workers ~tree_bytes ~artifact_bytes ~free_bytes ~min_free_mb))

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
