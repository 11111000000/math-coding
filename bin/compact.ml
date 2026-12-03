open Domain

let ( let* ) result next = match result with Ok value -> next value | Error error -> Error error

(* The journal of evidence grows without a boundary: every run appends, and a
   project that runs every day carries every observation it has ever made.
   The map reads one record per condition - the latest one - so the page
   turns: for every group of records that share one binding, the newest
   observation stays in the journal, and the rest moves to an archive page
   beside it. A record of another binding is never dropped: if the tree or
   the environment returns to a state it has been in, that record speaks for
   it again.

   The turn is honest only while the map cannot tell that it happened. The
   map is read before the page turns and after it; if it differs, the
   original is restored and the turn refuses. A damaged line is not history -
   the map refuses to be green while it stands - so it stays verbatim where
   it was.

   The journal is read as a stream, twice, and nothing of it is held: the
   memory of the turn is one record per binding, not the whole history. A
   machine that walks the edge of its memory does not pay a spike for
   tidying up. *)

let binding_key (record : evidence) =
  let opt = function None -> "" | Some value -> value in
  String.concat "\000"
    [ record.claim_id;
      Yojson.Safe.to_string (Spec.requirement_to_json record.requirement);
      record.candidate_tree; record.materials_digest; record.definition_digest;
      record.verifier_digest;
      record.environment.class_; record.environment.fingerprint;
      record.tool.class_; record.tool.fingerprint;
      independence_to_string record.independence;
      opt record.control_reach;
      opt (Option.map string_of_int record.valid_until) ]

(* The first pass: the position of the newest record of every binding, and
   the positions the reader refuses. A record dated in the future is not
   decidable yet - its time has not come - so it never competes. *)
let scan path now =
  let best = Hashtbl.create 64 in
  let damaged = Hashtbl.create 16 in
  let parsed = ref 0 in
  let channel = open_in_bin path in
  let physical = ref 0 in
  (try
     while true do
       let line = input_line channel in
       incr physical;
       if String.trim line <> "" then (
         match Yojson.Safe.from_string line with
         | exception _ -> Hashtbl.replace damaged !physical ()
         | json -> (
             match Evidence.of_json json with
             | Error _ -> Hashtbl.replace damaged !physical ()
             | Ok (record : evidence) ->
                 incr parsed;
                 if record.issued_at <= now then (
                   let key = binding_key record in
                   let candidate = (record.issued_at, !physical) in
                   let better (issued_a, index_a) (issued_b, index_b) =
                     issued_a > issued_b || (issued_a = issued_b && index_a > index_b)
                   in
                   match Hashtbl.find_opt best key with
                   | Some current when better current candidate -> ()
                   | _ -> Hashtbl.replace best key candidate)))
     done
   with End_of_file -> ());
  close_in channel;
(best, damaged, !parsed)

(* The second pass decides the fate of one line: a damaged line stays, a
   record dated in the future stays, the newest record of a binding stays,
   the rest moves to the archive. *)
let keeps_line best damaged now physical line =
  if Hashtbl.mem damaged physical then true
  else
    match Yojson.Safe.from_string line with
    | exception _ -> true
    | json -> (
        match Evidence.of_json json with
        | Error _ -> true
        | Ok (record : evidence) ->
            if record.issued_at > now then true
            else (
              match Hashtbl.find_opt best (binding_key record) with
              | Some (_, index) -> index = physical
              | None -> false))

let compact root =
  let path = Trail.path root in
  if not (Sys.file_exists path) then Ok None
  else
    let* spec =
      match Project.load_spec root with
      | Ok spec -> Ok spec
      | Error error -> Error ("the specification cannot be read: " ^ error)
    in
    let* before =
      match Evaluation.evaluate root spec with
      | Ok evaluation -> Ok evaluation
      | Error error -> Error ("the evidence trail cannot be read: " ^ error)
    in
    let now = Execution.now () in
    let best, damaged, parsed = scan path now in
    let droppable = parsed - Hashtbl.length best in
    if droppable = 0 then Ok None
    else
      let backup = path ^ ".compact-backup" in
      let journal_temp = path ^ ".compact-new" in
      Io.copy_file path backup;
      let restore () =
        Io.copy_file backup path;
        try Sys.remove journal_temp with _ -> ()
      in
      let archive_name = Printf.sprintf ".math/v7/evidence-archive-%d.jsonl" (int_of_float (Unix.time ())) in
      let archive_path = Filename.concat root archive_name in
      let kept = ref 0 and dropped = ref 0 in
      let outcome =
        try
          let archive_channel = open_out archive_path in
          let journal_channel = open_out journal_temp in
          let physical = ref 0 in
          let channel = open_in_bin path in
          (try
             while true do
               let line = input_line channel in
               incr physical;
               if String.trim line <> "" then (
                 let keep = keeps_line best damaged now !physical line in
                 if keep then (
                   incr kept;
                   output_string journal_channel line;
                   output_char journal_channel '\n')
                 else (
                   incr dropped;
                   output_string archive_channel line;
                   output_char archive_channel '\n'))
             done
           with End_of_file -> ());
          close_in channel;
          close_out archive_channel;
          close_out journal_channel;
          (* The swap is one rename: the map either sees the whole old journal
             or the whole new one, nothing between. *)
          Sys.rename journal_temp path;
          let after = Evaluation.evaluate root spec in
          let same_map =
            match after with
            | Ok evaluation ->
                evaluation.states = before.states
                && List.map (fun (d : Trail.damage) -> d.Trail.reason) evaluation.damaged
                   = List.map (fun (d : Trail.damage) -> d.Trail.reason) before.damaged
            | Error _ -> false
          in
          if same_map then (
            Sys.remove backup;
            Ok (!kept, !dropped, Hashtbl.length damaged))
          else (
            restore ();
            Error "compaction would change the map; the journal is restored")
        with
        | Sys_error error -> restore (); Error ("evidence trail: " ^ error)
        | Unix.Unix_error (code, fn, argument) ->
            restore (); Error (Printf.sprintf "evidence trail: %s failed: %s (%s)" fn (Unix.error_message code) argument)
    in
    let* (kept, dropped, damaged_count) = outcome in
    Ok (Some (kept, dropped, damaged_count, archive_name))

let run root =
  match Project.load_spec root with
  | Error error ->
      Printf.eprintf "mathc: %s\n" error;
      if Sys.file_exists (Project.spec_path root) then exit Exit_code.internal_failure
      else exit Exit_code.vacant
  | Ok _ -> (
      match compact root with
      | Error error -> Printf.eprintf "mathc: %s\n" error; Exit_code.internal_failure
      | Ok None -> print_endline "nothing to compact"; Exit_code.ok
      | Ok Some (kept, archived, damaged, archive_name) ->
          Printf.printf "compacted: %d record(s) kept, %d archived to %s\n" kept archived archive_name;
          if damaged > 0 then
            Printf.printf "  %d damaged line(s) stay in the journal: the map stays not green while the damage stands\n" damaged;
          Exit_code.ok)
