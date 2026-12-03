open Domain

(* The journal of evidence of this version of the format. *)
let path root = Filename.concat root ".math/v7/evidence.jsonl"

(* The journal of the previous version. It stays where it is - it is the
   evidence of what happened - and the migration reads it. *)
let previous_path root = Filename.concat root ".math/v6/evidence.jsonl"

(* The damaged original of a journal is kept beside it, so the fact of the
   damage stays visible and nothing that can be read is lost. *)
let damaged_path root stamp =
  Filename.concat root (Printf.sprintf ".math/v7/evidence.damaged.%d.jsonl" stamp)

type damage = { line : int; reason : string }

type journal = { records : evidence list; damaged : damage list }

let append root evidence =
  let file = path root in
  Io.mkdir_p (Filename.dirname file);
  let channel = open_out_gen [ Open_append; Open_creat; Open_wronly ] 0o600 file in
  output_string channel (Yojson.Safe.to_string (Evidence.to_json evidence));
  output_char channel '\n';
  close_out channel

(* A damaged record is not a reason to lose the journal. The records that can be
   read still stand and are returned; the ones that cannot are named with their
   line numbers, so the caller can say what it was not able to read. *)
let read_with file of_json =
  if not (Sys.file_exists file) then Ok { records = []; damaged = [] }
  else
    try
      let rec lines channel acc =
        match input_line channel with
        | line -> lines channel (line :: acc)
        | exception End_of_file -> close_in channel; Ok (List.rev acc)
      in
      match lines (open_in file) [] with
      | Error error -> Error error
      | Ok values ->
          let rec convert records damaged = function
            | [] -> Ok { records = List.rev records; damaged = List.rev damaged }
            | (number, line) :: rest -> (
                if String.trim line = "" then convert records damaged rest
                else
                  match Yojson.Safe.from_string line with
                  | exception Yojson.Json_error error ->
                      convert records ({ line = number; reason = error } :: damaged) rest
                  | json -> (
                      match of_json json with
                      | Ok evidence -> convert (evidence :: records) damaged rest
                      | Error error -> convert records ({ line = number; reason = error } :: damaged) rest))
          in
          convert [] [] (List.mapi (fun index line -> (index + 1, line)) values)
    with Sys_error error -> Error ("evidence trail: " ^ error)

(* The journal of this version, read with the reader of this version. *)
let read root = read_with (path root) Evidence.of_json

(* The journal read as a stream. The map needs one record per condition - the
   latest one - and the journal of a project that runs every day carries
   thousands it will never look at again. Holding the whole past in memory to
   throw most of it away is the price of every map, every doctor and the end
   of every run; the stream pays one record per condition instead. The rule
   of the winner is the rule the map already applies: the latest issue, and
   on the same timestamp the later position. A line the reader refuses is
   named as the full read names it, with its physical line. *)
let read_latest root =
  let file = path root in
  if not (Sys.file_exists file) then Ok { records = []; damaged = [] }
  else
    try
      let best = Hashtbl.create 64 in
      let issued_of = Hashtbl.create 64 in
      let damaged = ref [] in
      let channel = open_in_bin file in
      let physical = ref 0 in
      let handle line =
        incr physical;
        if String.trim line <> "" then (
          let named reason = damaged := { line = !physical; reason } :: !damaged in
          match Yojson.Safe.from_string line with
          | exception Yojson.Json_error reason -> named reason
          | json -> (
              match Evidence.of_json json with
              | Error reason -> named reason
              | Ok (record : evidence) ->
                  let key = (record.claim_id, record.requirement) in
                  let wins =
                    match Hashtbl.find_opt issued_of key with
                    | Some issued -> record.issued_at >= issued
                    | None -> true
                  in
                  if wins then (
                    Hashtbl.replace issued_of key record.issued_at;
                    Hashtbl.replace best key record)))
      in
      (try
         while true do
           handle (input_line channel)
         done
       with End_of_file -> ());
      close_in channel;
      Ok
        { records = Hashtbl.fold (fun _ record acc -> record :: acc) best [];
          damaged = List.rev !damaged }
    with Sys_error error -> Error ("evidence trail: " ^ error)

(* The journal of the previous version, read with the reader of that version: a
   record of the previous format cannot be read as a record of this one. *)
let read_previous root = read_with (previous_path root) Migration.read_evidence

(* The journal is written with the records it holds. *)
let write root (records : evidence list) =
  let file = path root in
  Io.mkdir_p (Filename.dirname file);
  let text =
    records
    |> List.map (fun record -> Yojson.Safe.to_string (Evidence.to_json record))
    |> String.concat "\n"
  in
  Io.write_atomic file (if text = "" then "" else text ^ "\n")

(* The journal is written again with the records that can be read. The damaged
   original is kept beside it. *)
let rewrite root (journal : journal) stamp =
  if journal.damaged = [] then Ok None
  else
    let original = path root in
    let backup = damaged_path root stamp in
    try
      Io.copy_file original backup;
      write root journal.records;
      Ok (Some backup)
    with
    | Sys_error error -> Error ("evidence trail: " ^ error)
    | Unix.Unix_error (code, fn, argument) ->
        Error (Printf.sprintf "evidence trail: %s failed: %s (%s)" fn (Unix.error_message code) argument)
