open Domain
open Helpers

let expect = Helpers.expect

let json_of (result : Process.result) = Yojson.Safe.from_string result.stdout

let verdict_of json = match field "verdict" json with Some (`String value) -> value | _ -> ""

let states_of json = match field "states" json with Some (`List items) -> items | _ -> []

let uncovered_of json = match field "uncovered" json with Some value -> Yojson.Safe.to_string value | _ -> ""

(* The page of the journal turns without moving the map: the newest record of
   every binding stays, the history moves to an archive, a damaged line stays
   verbatim, and a map that would differ restores the original. *)

let trail_path root = Filename.concat root ".math/v7/evidence.jsonl"

let journal_lines root =
  let path = trail_path root in
  if not (Sys.file_exists path) then []
  else String.split_on_char '\n' (Io.read_file path) |> List.filter (fun line -> String.trim line <> "")

(* A record bound like the real evidence of the claim, with a chosen time and
   outcome: exactly what an older page of the journal holds. *)
let older ?(materials = "materials") ?(outcome = Pass) ?(issued = 1) ?(reach) claim =
  let base = evidence claim in
  { base with materials_digest = materials; outcome; issued_at = issued; control_reach = reach }

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      write root "subject.txt" "expected\n";
      expect root
        {|add first "the subject is expected" subject.txt "not expected" fact --requirement "verifier:grep -q expected subject.txt" --risk low|}
        0;
      expect root
        {|add second "the subject still holds" subject.txt "not expected" fact --requirement "verifier:grep -q expected subject.txt" --risk low|}
        0;
      expect root "run" 3;
      let claim = Helpers.claim in
      run root "map" |> ignore;
      let old_journal = Io.read_file (trail_path root) in
      (* Three older pages of the same binding, a record of another binding
         (the tree has been in another state and may return), a record dated
         in the future, and a line the reader refuses. *)
      let additions =
        [ older ~issued:1 ~outcome:Fail claim;
          older ~issued:2 ~outcome:Inconclusive claim;
          older ~issued:3 claim;
          older ~materials:"the-tree-has-been-here" ~issued:4 claim;
          older ~issued:(int_of_float (Unix.time ()) + 1_000_000) claim;
          older ~issued:5 ~reach:"copy-failed" claim ]
        |> List.map (fun record -> Yojson.Safe.to_string (Evidence.to_json record))
        |> String.concat "\n"
      in
      Io.write_atomic (trail_path root) (old_journal ^ additions ^ "\nnot a record at all\n");
      check "the journal carries the history to turn" (List.length (journal_lines root) = 9);
      (* The page turns without moving the map: the verdict, the states and
         the coverage are the same. The number of the damaged line is the
         position in the journal file, and the file legitimately shrinks -
         every rewrite of a journal moves it, as the repair of a run does. *)
      let before_compact = json_of (run root "map --json") in
      expect root "compact" 0;
      let after = json_of (run root "map --json") in
      check "the verdict does not move" (verdict_of before_compact = verdict_of after);
      check "the states do not move" (states_of before_compact = states_of after);
      check "the coverage does not move" (uncovered_of before_compact = uncovered_of after);
      (* Two claims keep their record, another binding keeps its record, the
         future-dated record stays, the damaged line stays. *)
      check
        (Printf.sprintf "the journal keeps one record per binding and the damage (got %d)"
           (List.length (journal_lines root)))
        (List.length (journal_lines root) = 7);
      check "the damaged line is still verbatim"
        (List.exists (fun line -> line = "not a record at all") (journal_lines root));
      check "the archive holds the history"
        (Sys.file_exists (Filename.concat root ".math/v7")
         && (try
               let files = Sys.readdir (Filename.concat root ".math/v7") in
               Array.exists (fun name -> String.starts_with ~prefix:"evidence-archive-" name) files
             with _ -> false));
      (* The doctor still sees the damage: the map refuses to be green while
         it stands. *)
      expect root "doctor" 1;
      (* The second turn has nothing to turn. *)
      expect root "compact" 0;
      check "the second compact moves nothing" (List.length (journal_lines root) = 7);
      print_endline "compact-map-stable: PASS");
  (* A project with no standing specification is vacant, not broken. *)
  with_repo (fun root -> expect root "compact" 3);
  (* A trail that cannot be read at all stops the turn: the tool could not
     answer, and nothing was written. *)
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      Io.mkdir_p (Filename.dirname (trail_path root));
      Sys.mkdir (trail_path root) 0o755;
      expect root "compact" 5;
      check "no archive was written"
        (not
           (try
              Array.exists
                (fun name -> String.starts_with ~prefix:"evidence-archive-" name)
                (Sys.readdir (Filename.concat root ".math/v7"))
            with _ -> false)));
  print_endline "compact-guards: PASS"
