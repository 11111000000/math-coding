open Unix
open Helpers

(* The runner waits for a child without adding a delay of its own. The pause
   between the polls starts short and grows, so a child that ends at once is
   noticed at once and a child that runs long is still polled rarely. The
   timeout and the outcome of the child are untouched by this.

   The measure must survive a loaded machine, so the runner is compared with
   the same children started right beside it. Spawning a child and waiting
   for it without any pause gives the cost of the machine at this moment;
   the runner must not cost more than a little on top of that. A fixed pause
   of fifty milliseconds would add exactly that much to every child. *)
let () =
  let root = Sys.getcwd () in
  let spawn_without_pause () =
    let channel = Unix.open_process_args "/bin/sh" [| "/bin/sh"; "-c"; "true" |] in
    ignore (Unix.close_process channel)
  in  let differences =
    List.init 20 (fun _ ->
        let reference_started = Unix.gettimeofday () in
        spawn_without_pause ();
        let reference_elapsed = Unix.gettimeofday () -. reference_started in
        let runner_started = Unix.gettimeofday () in
        let result = Process.run ~root "true" in
        let runner_elapsed = Unix.gettimeofday () -. runner_started in
        check "a child that ends at once is a pass" (result.code = 0);
        check "a child that ends at once says nothing" (result.stdout = "");
        runner_elapsed -. reference_elapsed)
  in
  (* The smallest difference is the luckiest pair of children, so a busy
     machine cannot hide the pause of the runner behind its own noise. *)
  let smallest =
    List.fold_left (fun a b -> if a < b then a else b) infinity differences
  in
  let largest = List.fold_left (fun a b -> if a > b then a else b) 0.0 differences in
  if Sys.getenv_opt "MATHC_TEST_TIMING" <> None then
    Printf.printf "timing: smallest %.4f largest %.4f\n" smallest largest;
  (* A fixed pause of fifty milliseconds would put every difference over thirty
     milliseconds. The runner must stay far below that, and the measure is a
     difference between two neighbours, so a busy machine slows both sides
     alike. *)
  check "a child that ends at once is noticed at once" (smallest < 0.02);
  (* The pause must not grow without bound either: a child that runs for a
     while is still waited for without a busy loop. *)
  let started = Unix.gettimeofday () in
  let result = Process.run ~timeout:5.0 ~root "sleep 0.2" in
  let elapsed = Unix.gettimeofday () -. started in
  check "a child that runs a while is still a pass" (result.code = 0);
  check "a child that runs a while is waited for" (elapsed >= 0.2 && elapsed < 2.0);
  print_endline "process-wait: PASS"

(* The sweep removes the copies of killed runs by age. A directory that
   pretends to be two days old is a leftover: it goes. A fresh directory
   belongs to a live run: it stays. *)
let () =
  let root = Filename.get_temp_dir_name () in
  let old_dir = Filename.concat root "mathc-v5-swept-dead-run" in
  let fresh_dir = Filename.concat root "mathc-v5-swept-live-run" in
  Io.remove_tree old_dir;
  Io.remove_tree fresh_dir;
  Unix.mkdir old_dir 0o700;
  Unix.mkdir fresh_dir 0o700;
  let now = Unix.gettimeofday () in
  Unix.utimes old_dir now (now -. (48.0 *. 60.0 *. 60.0));
  Io.sweep_stale ();
  check "a leftover copy of a killed run is swept" (not (Sys.file_exists old_dir));
  check "a fresh copy of a live run is kept" (Sys.file_exists fresh_dir);
  Io.remove_tree fresh_dir;
  print_endline "process-sweep: PASS"

(* A stale entry that is only a link is itself the leftover. The sweep unlinks
   the link, but its target is somebody else's tree: no file inside it moves. *)
let () =
  let root = Filename.get_temp_dir_name () in
  let target = Filename.concat root (Printf.sprintf "mathc-sweep-safe-target-%d" (Unix.getpid ())) in
  let inside = Filename.concat target "safe.txt" in
  let stale_link = Filename.concat root "mathc-v5-swept-stale-link" in
  let fresh_link = Filename.concat root "mathc-v5-swept-fresh-link" in
  let link_exists path =
    match (try Some (Unix.lstat path) with _ -> None) with
    | Some stat -> stat.Unix.st_kind = Unix.S_LNK
    | None -> false
  in
  Io.remove_tree target;
  (try Unix.unlink stale_link with _ -> ());
  (try Unix.unlink fresh_link with _ -> ());
  Io.mkdir_p target;
  let out = open_out_bin inside in
  output_string out "safe\n";
  close_out out;
  Unix.symlink target stale_link;
  let now = Unix.gettimeofday () in
  (* `Unix.utimes` follows a symlink; `touch -h` names the link itself. *)
  let touched =
    Process.run ~root
      (Printf.sprintf "touch -h -d '2 days ago' %s" (Filename.quote stale_link))
  in
  check "the test can age a symlink itself" (touched.code = 0);
  Io.sweep_stale ();
  check "a stale symlink is unlinked" (not (link_exists stale_link));
  check "the target of a stale symlink survives" (Sys.file_exists inside);
  Unix.symlink target fresh_link;
  Io.sweep_stale ~now ();
  check "a fresh symlink survives" (link_exists fresh_link);
  check "the target of a fresh symlink survives" (Sys.file_exists inside);
  (try Unix.unlink fresh_link with _ -> ());
  Io.remove_tree target;
  print_endline "process-sweep-symlink: PASS"

(* The budget of the output is declared by the caller. A stream larger than
   the budget marks the observation truncated; a caller that names a larger
   budget reads the whole stream; a smaller budget caps it. The default
   stays a mebibyte, so the protection of the verifier evidence does not
   move with this. *)
let () =
  let root = Sys.getcwd () in
  let pour = "head -c 2097152 /dev/zero" in
  let default_run = Process.run ~root pour in
  check "a stream over the default budget is truncated" default_run.truncated;
  let named_run = Process.run ~limit:(4 * 1024 * 1024) ~root pour in
  check "a named budget holds the whole stream" (not named_run.truncated);
  check "the named budget reads every byte" (String.length named_run.stdout = 2097152);
  let capped_run = Process.run ~limit:1024 ~root pour in
  check "a smaller budget caps the stream"
    (String.length capped_run.stdout = 1024 && capped_run.truncated);
  print_endline "process-limit: PASS"
