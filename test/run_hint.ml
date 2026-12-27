open Helpers

(* A fresh tree carries no evidence of its own: run --changed then executes
   every active claim, which is the full battery wearing a partial name. The
   run says so and names the merge that would have started the tree from
   observations instead of from zero. A tree with evidence stays silent. *)

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      write root "subject.txt" "expected\n";
      expect root
        {|add sample "the subject is expected" subject.txt "not expected" fact --requirement "verifier:grep -q expected subject.txt" --risk low|}
        0;
      let first = run root "run --changed" in
      check "an empty journal is named" (contains first.stdout "carries no evidence");
      check "the hint names the merge that fills the journal"
        (contains first.stdout "mathc bundle");
      let again = run root "run --changed" in
      check "a tree with evidence stays silent" (not (contains again.stdout "carries no evidence")));
  print_endline "run-hint: PASS"
