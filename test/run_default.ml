open Helpers

(* The everyday gate is the partial run: the freshness rule of the map selects
   the claims whose binding stopped holding, so nothing stale is skipped. The
   full battery is explicit --full (active) or --all (active and dormant).
   ADR 2026-12-29-default-changed-run, accepted 2026-12-30. *)

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"two subjects are expected\" subject1.txt,subject2.txt owner" 0;
      write root "subject1.txt" "expected\n";
      write root "subject2.txt" "expected\n";
      expect root
        {|add a1 "the first subject is expected" subject1.txt "not expected" fact --requirement "verifier:grep -q expected subject1.txt" --control "printf broken > subject1.txt" --risk high|}
        0;
      expect root
        {|add a2 "the second subject is expected" subject2.txt "not expected" fact --requirement "verifier:grep -q expected subject2.txt" --control "printf broken > subject2.txt" --risk high|}
        0;
      (* The first run has no evidence: --full binds both claims. *)
      let first = run root "run --full" in
      check "the full battery binds both claims"
        (first.code = 0 && contains first.stdout "a1: pass" && contains first.stdout "a2: pass");
      (* One subject changes: the default runs exactly that claim. *)
      write root "subject1.txt" "expected\nmore\n";
      let partial = run root "run" in
      check "the default runs only the stale claim"
        (partial.code = 0
         && contains partial.stdout "partial run: 1 of 2 claim(s) executed"
         && contains partial.stdout "a1: pass"
         && not (contains partial.stdout "a2: pass"));
      (* The explicit full battery re-runs every active claim, fresh or not. *)
      let full = run root "run --full" in
      check "explicit --full re-runs every claim"
        (full.code = 0
         && contains full.stdout "a1: pass"
         && contains full.stdout "a2: pass"
         && not (contains full.stdout "partial run"));
      (* --changed stays a compatible alias of the default. *)
      let alias = run root "run --changed" in
      check "changed stays a compatible alias"
        (alias.code = 0 && contains alias.stdout "partial run: 0 of 2 claim(s) executed");
      (* --full and --changed contradict each other. *)
      let conflict = run root "run --full --changed" in
      check "full and changed contradict"
        (conflict.code = 2 && contains conflict.stderr "contradict");
      (* --all is the full battery over active and dormant claims. *)
      expect root "dormant a2 --by owner --reason frozen for the schedule" 0;
      let allrun = run root "run --all" in
      check "--all is the full battery over active and dormant"
        (allrun.code = 0 && contains allrun.stdout "a1: pass" && contains allrun.stdout "a2: pass");
      print_endline "run-default: PASS")
