open Domain
open Helpers

let write_spec root goal claims =
  write root "spec.json"
    (Yojson.Safe.pretty_to_string (Spec.to_json { goal; claims; environment = None; claim_budget = None; copy_excludes = None }))

let unset_budget () =
  Unix.unsetenv "MATHC_GIT_LIMIT";
  Unix.unsetenv "MATHC_GIT_TIMEOUT"

(* The machine names the budget of reading the subject. The defaults carry a
   middle-sized repository; a valid name is taken; a name that names neither
   is refused with its own words, not silently ignored - a fallback that
   trusts a typo is not the way of the tool. *)
let () =
  unset_budget ();
  let limits_of () =
    match Git.read_limits () with
    | Ok limits -> limits
    | Error message -> failwith message
  in
  let default_limits = limits_of () in
  check "the default budget reads 64 MiB" (default_limits.output_bytes = 64 * 1024 * 1024);
  check "the default budget waits a minute" (default_limits.timeout = 60.0);
  Unix.putenv "MATHC_GIT_LIMIT" "128";
  Unix.putenv "MATHC_GIT_TIMEOUT" "120";
  let named_limits = limits_of () in
  check "a named budget is taken"
    (named_limits.output_bytes = 128 * 1024 * 1024 && named_limits.timeout = 120.0);
  let refuse variable value words =
    (* Each lie stands alone: the other name holds a valid value, so the
       refusal answers the name under test and not the lie before it. *)
    Unix.putenv "MATHC_GIT_LIMIT" "128";
    Unix.putenv "MATHC_GIT_TIMEOUT" "120";
    Unix.putenv variable value;
    match Git.read_limits () with
    | Ok _ -> failwith ("the lie of " ^ variable ^ "=" ^ value ^ " was accepted")
    | Error message -> check ("the lie of " ^ variable ^ "=" ^ value ^ " names itself") (contains message words)
  in
  refuse "MATHC_GIT_LIMIT" "0" "does not name a limit";
  refuse "MATHC_GIT_LIMIT" "1025" "from 1 to 1024";
  refuse "MATHC_GIT_LIMIT" "not-a-number" "does not name a limit";
  refuse "MATHC_GIT_TIMEOUT" "0" "does not name a timeout";
  refuse "MATHC_GIT_TIMEOUT" "3601" "from 1 to 3600";
  refuse "MATHC_GIT_TIMEOUT" "later" "does not name a timeout";
  unset_budget ();
  print_endline "git-limits-parse: PASS"

(* The refusal reaches the door of the tool: any verb answers the lie of the
   budget instead of turning the subject into "absent" somewhere inside a
   digest. *)
let () =
  Unix.putenv "MATHC_GIT_LIMIT" "not-a-number";
  with_repo (fun root ->
      let result = run root "map" in
      check "a verb refuses a budget that names no limit"
        (result.code <> 0 && contains result.stderr "does not name a limit"));
  unset_budget ();
  print_endline "git-limits-door: PASS"

(* The file list of a repository grows with the repository: a subject whose
   ls-files output is larger than the old fixed wall of one mebibyte is
   observed under the default budget, and the same tree behind a budget of
   one mebibyte is refused again - the control proves the knob holds both
   ways. The paths are long on purpose: few files, more than a mebibyte of
   listing. *)
let long_directory = String.make 250 'a' ^ "/" ^ String.make 250 'b'

let long_file counter = String.make 220 'c' ^ Printf.sprintf "-%d.txt" counter

let () =
  unset_budget ();
  with_repo (fun root ->
      Io.mkdir_p (Filename.concat root long_directory);
      for counter = 1 to 1500 do
        write root (long_directory ^ "/" ^ long_file counter) "x\n"
      done;
      let goal =
        { text = "the subject of long names is covered"; scope = [ long_directory ^ "/" ];
          by = "tester"; at = int_of_float (Unix.time ()); reason = Some "issue 12" }
      in
      let observed_claim =
        { (claim) with
          id = "big-subject"; text = "the subject of long names is expected";
          scope = [ long_directory ^ "/" ];
          (* The verifier depends on one file of the subject: it can fail,
             so the negative control - which removes exactly that file -
             reaches it. A verifier that cannot fail proves nothing, and
             the tool answers inconclusive to one. *)
          requirements = [ Verifier ("test -f " ^ Filename.quote (long_directory ^ "/" ^ long_file 1)) ];
          (* High risk: an observation without a negative control stays
             "observed", and the map stays unknown. The control removes one
             file of the subject, so the digest of the subject moves and the
             control reaches it. *)
          risk = High;
          control = Some ("rm " ^ Filename.quote (long_directory ^ "/" ^ long_file 1)) }
      in
      write_spec root (Some goal) [ observed_claim ];
      (* A subject whose ls-files output exceeds the old fixed wall is
         mapped under the default budget: red before the run - the claim has
         no evidence yet - and green after it. The limit knob is only
         parsed here for the timeout; its enforcement is the timeout of
         Process.run, which its own fixtures hold. *)
      let mapped = run root "map" in
      (* Unknown before the run is an answer, not a failure: the tool read
         the subject and asks for its check (3), it did not break on the
         wall (5). *)
      check "a repository of long names is mapped, not refused" (mapped.code = 3);
      let observed = run root "run" in
      check "the subject of long names is observed" (observed.code = 0);
      let green = run root "map" in
      check "the map of the observed subject is green" (green.code = 0);
      (* The control proves the knob holds the other way: the same tree
         behind a budget of one mebibyte is refused again, so the fixture
         would fail if the knob did nothing. *)
      Unix.putenv "MATHC_GIT_LIMIT" "1";
      let refused = run root "map" in
      check "a budget of one MiB refuses the same tree"
        (refused.code = 5 && contains refused.stderr "exceeded the limit");
      unset_budget ();
      print_endline "git-limits-subject: PASS")
