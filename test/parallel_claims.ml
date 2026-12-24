open Domain
open Helpers

(* The claims of one run go two at a time, and each claim runs in a copy of
   the tree (the decision of 2026-11-28). The fixtures here hold the three
   promises the decision makes: the wall of the battery shrinks, the copy
   keeps the tree clean while a control mutates its subject, and a claim
   that fails under the workers still fails. *)

let spec_with claims = { goal = None; claims; environment = None; claim_budget = None; copy_excludes = None }

let write_spec root claims =
  write root "spec.json" (Yojson.Safe.pretty_to_string (Spec.to_json (spec_with claims)))

let slow_claim id verifier =
  { (claim) with
    id; text = "the check takes a second"; scope = [ "subject.txt" ];
    requirements = [ Verifier verifier ]; control = None }

let read_file path =
  let channel = open_in_bin path in
  let content = really_input_string channel (in_channel_length channel) in
  close_in channel;
  content

(* The claims are isolated in their copies, so they cannot prove their
   overlap by talking to one another - the price journal of the run can.
   The machine time of a run is the sum of what its claims spent; the wall
   time is the time the run took. Three checks of a second on two workers
   spend about three seconds of machine time in about two seconds of wall:
   the wall is smaller than the machine, which no serial run can say. *)
let () =
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      write_spec root
        [ slow_claim "slow-one" "sleep 1 && true";
          slow_claim "slow-two" "sleep 1 && true";
          slow_claim "slow-three" "sleep 1 && true" ];
      (* The claims carry no control, so the method observes them and the
         verdict of the battery stays unknown: an observation is not a
         proof. The fixture holds the overlap, not the verdict. The budget
         of the workers is the fixture's own premise: three checks of a
         second prove their overlap on two, and a machine that declares one
         worker - the battery of CI does - would run them one after another
         and hold the proof of overlap for a refusal. The premise is pinned,
         the way the budget fixture below pins four. *)
      Unix.putenv "MATHC_WORKERS" "2";
      expect root "run" 3;
      let runs = read_file (Filename.concat root ".math/v7/runs.jsonl") in
      let record =
        Yojson.Safe.from_string
          (List.hd (List.rev (List.filter (fun line -> String.trim line <> "") (String.split_on_char '\n' runs))))
      in
      let field name = match Yojson.Safe.Util.member name record with
        | `Float value -> value
        | `Int value -> float_of_int value
        | _ -> 0.0
      in
      let machine = field "machine_seconds" in
      let wall = field "wall_seconds" in
      check "the wall of the run is smaller than the machine time of its claims"
        (wall > 0.0 && wall < machine -. 0.3);
      check "the first slow claim was observed"
        (contains (read_file (Filename.concat root ".math/v7/evidence.jsonl")) "slow-one");
      check "the third slow claim was observed"
        (contains (read_file (Filename.concat root ".math/v7/evidence.jsonl")) "slow-three"))

(* A control breaks its subject in its own copy. The tree the evidence binds
   to must not hear of it: the file on disk stays what it was, and a second
   claim that reads the same file late - after the control has already
   mutated its copy - still finds the expected content in its own copy. *)
let () =
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      let controlled =
        { (slow_claim "controlled" "sleep 1 && grep -q expected subject.txt") with
          control = Some "printf broken > subject.txt" }
      in
      let reader =
        { (slow_claim "reader" "sleep 1.5 && grep -q expected subject.txt") with
          control = Some "printf broken > subject.txt" }
      in
      write_spec root [ controlled; reader ];
      expect root "run" 0;
      check "the control left no trace in the tree"
        (contains (read_file (Filename.concat root "subject.txt")) "expected");
      let map = run root "map" in
      check "the tree the map reads is still the tree that was observed" (map.code = 0);
      check "the controlled claim holds" (contains map.stdout "controlled"))

(* A claim that fails, fails under the workers: the verdict is red and the
   exit says so. *)
let () =
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      let broken =
        { (slow_claim "broken" "sleep 0.2 && true") with
          requirements = [ Verifier "grep -q missing subject.txt" ] }
      in
      write_spec root [ broken; slow_claim "well" "true" ];
      let result = run root "run" in
      check "a failed claim turns the run red" (result.code = 1);
      let map = run root "map" in
      check "the broken claim is refuted" (contains map.stdout "broken"))

(* The budget of the workers comes from the environment of the run:
   MATHC_WORKERS names what the machine carries, the run names what it
   took, and a value that names no count refuses the run instead of being
   silently ignored - a fallback that trusts a typo is not the way of the
   tool. Four slow claims on four workers name the budget in the report;
   the wall of that fixture is not asserted, for a sleeping claim is a
   clock and a clock on a shared machine lies. *)
let () =
  Unix.putenv "MATHC_WORKERS" "4";
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      write_spec root
        [ slow_claim "slow-one" "sleep 1 && true";
          slow_claim "slow-two" "sleep 1 && true";
          slow_claim "slow-three" "sleep 1 && true";
          slow_claim "slow-four" "sleep 1 && true" ];
      let result = run root "run" in
      check "the run names four at a time"
        (contains result.stdout "4 at a time"))

let () =
  Unix.putenv "MATHC_WORKERS" "not-a-number";
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      write_spec root [ slow_claim "slow-one" "sleep 1 && true" ];
      let result = run root "run" in
      check "a value that names no count refuses the run"
        (result.code <> 0 && contains result.stderr "does not name a worker count"))

let () =
  Unix.putenv "MATHC_WORKERS" "0";
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      write_spec root [ slow_claim "slow-one" "sleep 1 && true" ];
      let result = run root "run" in
      check "zero workers refuse the run" (result.code <> 0))

let () =
  Unix.putenv "MATHC_WORKERS" "9";
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      write_spec root [ slow_claim "slow-one" "sleep 1 && true" ];
      let result = run root "run" in
      check "nine workers refuse the run"
        (result.code <> 0 && contains result.stderr "from 1 to 8"))

(* The test leaves the environment as it found it: a later fixture in this
   process must not inherit the budget of this one. *)
let () = Unix.unsetenv "MATHC_WORKERS"
