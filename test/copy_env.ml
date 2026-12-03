open Domain
open Helpers

let expect = Helpers.expect
let expect_ok = function Ok () -> () | Error error -> failwith error

(* The copy of a claim is a subject of its own: it carries the content of the
   tree, a home of its own and the cause of its own failures. A check that
   fails on the unchanged copy is not a refutation until the original subject
   fails too - §7 asks the original for the cause. *)

let probe_of_home env =
  let home = List.assoc "HOME" env in
  check "the copy carries a home of its own" (home <> Unix.getenv "HOME");
  check "the home of the copy exists" (Sys.file_exists home);
  check "the cache of the copy exists" (Sys.file_exists (List.assoc "XDG_CACHE_HOME" env));
  check "the data of the copy exists" (Sys.file_exists (List.assoc "XDG_DATA_HOME" env));
  let probe = Process.run ~env ~root:"." {|printf probe > "$HOME/probe.txt"|} in
  check "a check writes into its own home" (probe.code = 0)

let () =
  (* The home of the copy is private: a check writes there, not into the home
     of the user. *)
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      expect_ok
        (Isolated_run.with_copy root (fun ~env copy ->
             probe_of_home env;
             check "the probe is in the home of the copy"
               (Sys.file_exists (Filename.concat (List.assoc "HOME" env) "probe.txt"));
             check "the home of the user has no probe"
               (not (Sys.file_exists (Filename.concat (Unix.getenv "HOME") "probe.txt"))))));
  (* The environment a run passes reaches the process. *)
  with_repo (fun root ->
      let command = {|test "$MATHC_TEST_NAME" = copy|} in
      let result = Process.run ~env:[ "MATHC_TEST_NAME", "copy" ] ~root:root command in
      check "the process carries the environment it was given" (result.code = 0));
  (* A check that fails only in the copy is copy-failed: inconclusive, not a
     refutation. The original subject passes where it stands, so the cause is
     the copy - a file the copy does not carry, because git ignores it. *)
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the check runs where its file is\" .gitignore,subject.txt owner" 0;
      write root ".gitignore" "private.env\n";
      write root "subject.txt" "expected\n";
      write root "private.env" "present\n";
      expect root
        {|add needs-env "the check runs where its file is" .gitignore,subject.txt "the subject is not expected" fact --requirement "verifier:test -f private.env && grep -q expected subject.txt" --control "printf broken > subject.txt" --risk high|}
        0;
      expect root "run" 3;
      let map = run root "map" in
      check "a check that fails only in the copy is inconclusive" (contains map.stdout "inconclusive");
      check "the map names copy-failed" (contains map.stdout "copy failed");
      check "a copy-failed claim is not refuted" (not (contains map.stdout "refuted")));
  (* A subject that fails where it stands is refuted: the copy is faithful,
     and the original answers with the same refusal. *)
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      write root "subject.txt" "broken\n";
      expect root
        {|add honest "the subject is expected" subject.txt "not expected" fact --requirement "verifier:grep -q expected subject.txt" --risk low|}
        0;
      expect root "run" 1;
      check "a subject that fails where it stands is refuted" (contains (run root "map").stdout "refuted"));
  print_endline "copy-env: PASS"
