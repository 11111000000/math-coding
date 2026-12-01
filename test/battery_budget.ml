open Helpers

(* The price of the gate is a bound of the repository, and the check that
   reads it must refuse a run that outgrows it. The check lives in the tree
   and is read here with a journal of its own: a check that cannot fail is
   not a check. *)

let journal_with wall machine =
  Printf.sprintf
    "{\"schema_version\": 7, \"started_at\": 1, \"finished_at\": 2, \"wall_seconds\": %d, \"machine_seconds\": %d, \"claims\": 33, \"executed\": 33, \"stopped\": false, \"stop_reason\": null}\n"
    wall machine

let price_of root journal =
  Process.run ~timeout:60.0 ~root ("sh test/battery_budget.sh " ^ Filename.quote journal)

let () =
  (match Isolated_run.with_copy (in_repo "") (fun root ->
      (* A run within the budget is accepted. *)
      let within = Filename.concat root "within.jsonl" in
      write root "within.jsonl" (journal_with 300 600);
      let accepted = price_of root within in
      check "a run within the budget is accepted" (accepted.code = 0);
      (* A run that outgrows the budget is refused. *)
      write root "over.jsonl" (journal_with 100000 100000);
      let refused = price_of root (Filename.concat root "over.jsonl") in
      check "a run that outgrows the budget is refused" (refused.code = 1);
      (* A journal without a run cannot be measured, and the check says so
         instead of calling the price zero. *)
      write root "empty.jsonl" "";
      let nothing = price_of root (Filename.concat root "empty.jsonl") in
      check "a journal without a run is not measured" (nothing.code = 127);
      (* A journal that is not a journal cannot be read either. *)
      write root "broken.jsonl" "not a journal\n";
      let unreadable = price_of root (Filename.concat root "broken.jsonl") in
      check "a journal that cannot be read is not measured" (unreadable.code = 3))
    with
    | Ok () -> ()
    | Error error -> failwith error);
  print_endline "battery-budget: PASS"
