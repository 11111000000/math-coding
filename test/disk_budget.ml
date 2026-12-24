open Helpers

(* The copies of the claims are the price the disk pays before the first
   check observes anything. The decision is the machine's: the estimate of
   the copies plus the reserve the machine names, against the space the disk
   carries. A refusal names both numbers, and a lie in the environment is
   refused at the door, not answered with a default. *)

let () =
  check "a run that fits starts"
    (match
       Workers.disk_room ~workers:2 ~tree_bytes:1_000_000_000L
         ~artifact_bytes:0L
         ~free_bytes:4_000_000_000L ~min_free_mb:512
     with
     | Ok () -> true
     | Error _ -> false);
  print_endline "disk-budget-fits: PASS"

let () =
  match
    Workers.disk_room ~workers:2 ~tree_bytes:3_000_000_000L
      ~artifact_bytes:0L
      ~free_bytes:5_500_000_000L ~min_free_mb:0
  with
  | Ok () -> failwith "a starved disk ran the battery"
  | Error error ->
      check "the refusal names the estimate" (contains error "the run needs 5722 MiB");
      check "the refusal names the free space" (contains error "the disk carries 5245 MiB free")

let () =
  match
    Workers.disk_room ~workers:2 ~tree_bytes:1_000_000_000L
      ~artifact_bytes:0L
      ~free_bytes:4_000_000_000L ~min_free_mb:3000
  with
  | Ok () -> failwith "the reserve was ignored"
  | Error error ->
      check "the refusal names the reserve"
        (contains error "keeps 3000 MiB free behind them");
  print_endline "disk-budget-estimate: PASS"

let () =
  match
    Workers.disk_room ~workers:2 ~tree_bytes:1_048_576L
      ~artifact_bytes:1_048_576L ~free_bytes:4_000_000L ~min_free_mb:0
  with
  | Ok () -> failwith "the artifact weight was left out of the budget"
  | Error error ->
      check "the estimate names tree plus artifact"
        (contains error "the run needs 4 MiB");
  print_endline "disk-budget-artifact: PASS"

let () =
  let previous = Sys.getenv_opt "MATHC_MIN_FREE_MB" in
  let restore () =
    match previous with
    | Some value -> Unix.putenv "MATHC_MIN_FREE_MB" value
    | None -> Unix.putenv "MATHC_MIN_FREE_MB" ""
  in
  Fun.protect ~finally:restore (fun () ->
      Unix.putenv "MATHC_MIN_FREE_MB" "not-a-number";
      match Workers.read_min_free_mb () with
      | Error error ->
          check "the lie is named" (contains error "does not name a number of MiB")
      | Ok _ -> failwith "a lying environment was answered with a default");
  print_endline "disk-budget-lie: PASS"

(* The refusal happens at the door of a real run: a machine that names a
   reserve the disk cannot carry gets a usage error with the numbers, and
   no claim executes. *)
let () =
  with_repo (fun root ->
      expect root "init" 0;
      let previous = Sys.getenv_opt "MATHC_MIN_FREE_MB" in
      let restore () =
        match previous with
        | Some value -> Unix.putenv "MATHC_MIN_FREE_MB" value
        | None -> Unix.putenv "MATHC_MIN_FREE_MB" ""
      in
      Fun.protect ~finally:restore (fun () ->
          Unix.putenv "MATHC_MIN_FREE_MB" "99999999";
          let result = run root "run" in
          check "the run is refused at the door" (result.code = 2);
          check "the refusal names the numbers"
            (contains result.stderr "the run needs")));
  print_endline "disk-budget-door: PASS"
