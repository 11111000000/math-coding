open Helpers

(* The price of the gate is a bound of the repository, and the check that
   reads it must refuse a run that outgrows it. The check lives in the tree
   and is read here with a journal of its own: a check that cannot fail is
   not a check. A tree with no measured run is the baseline of the first
   run: the gate refuses an overrun, not an empty history. *)

let journal_with wall machine =
  Printf.sprintf
    "{\"schema_version\": 7, \"started_at\": 1, \"finished_at\": 2, \"wall_seconds\": %d, \"machine_seconds\": %d, \"claims\": 33, \"executed\": 33, \"stopped\": false, \"stop_reason\": null}\n"
    wall machine

(* A run that executed nothing names no price: the record of it stands in
   the journal, but it is not a run the gate can measure. *)
let phantom_journal =
  "{\"schema_version\": 7, \"started_at\": 1, \"finished_at\": 2, \"wall_seconds\": 0, \"machine_seconds\": 0, \"claims\": 33, \"executed\": 0, \"stopped\": false, \"stop_reason\": null}\n"

let price_of root journal =
  Process.run ~timeout:60.0 ~root ("sh test/battery_budget.sh " ^ Filename.quote journal)

let () =
  (match Isolated_run.with_copy (in_repo "") (fun ~env:_ root ->
      (* A run within the budget is accepted. *)
      let within = Filename.concat root "within.jsonl" in
      write root "within.jsonl" (journal_with 300 600);
      let accepted = price_of root within in
      check "a run within the budget is accepted" (accepted.code = 0);
      (* A run that outgrows the budget is refused. *)
      write root "over.jsonl" (journal_with 100000 100000);
      let refused = price_of root (Filename.concat root "over.jsonl") in
      check "a run that outgrows the budget is refused" (refused.code = 1);
      (* A run that executed nothing names no price, and a journal without a
         measured run is the first-run baseline: the clean tree of a fresh
         clone has no history, and the gate must not call that a refusal. A
         phantom record must not hide the measured run that stands before it. *)
      write root "phantom-only.jsonl" phantom_journal;
      let phantom = price_of root (Filename.concat root "phantom-only.jsonl") in
      check "a journal without a measured run is the first-run baseline" (phantom.code = 0);
      write root "phantom-last.jsonl" (journal_with 100000 100000 ^ phantom_journal);
      let skipped = price_of root (Filename.concat root "phantom-last.jsonl") in
      check "a phantom record does not hide the run before it" (skipped.code = 1);
      (* An empty journal and a missing journal are the same clean tree. *)
      write root "empty.jsonl" "";
      let nothing = price_of root (Filename.concat root "empty.jsonl") in
      check "an empty journal is the first-run baseline" (nothing.code = 0);
      let missing = price_of root (Filename.concat root "absent.jsonl") in
      check "a missing journal is the first-run baseline" (missing.code = 0);
      (* A journal that is not a journal cannot be read either. *)
      write root "broken.jsonl" "not a journal\n";
      let unreadable = price_of root (Filename.concat root "broken.jsonl") in
      check "a journal that cannot be read is not measured" (unreadable.code = 3))
    with
    | Ok () -> ()
    | Error error -> failwith error);
  print_endline "battery-budget: PASS"
