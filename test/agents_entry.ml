open Helpers

(* AGENTS.md is the entry point an agent reads before it acts. A file that
   outgrows its bound, or that repeats a rule the canon already holds, is paid
   for by every turn of every agent and lets two copies of one rule drift
   apart. The check lives in the tree and reads the tree it is given, so it can
   be pointed at a copy: the live entry point is checked, and a broken copy of
   it is refused.

   The check of the check below proves that it can fail at all. *)

(* The canon the entry point must not repeat. *)
let canon =
  [ "AXIOMS.md";
    "PHILOSOPHY.md";
    "GOAL.md";
    "README.md";
    "docs/ENGINEERING-PRACTICES.md";
    "skills/math-coding/references/METHODOLOGY.md" ]

(* The bounds of the entry point: a pointer, read before every action. The
   slack is a quarter of the bound, so a new surface asks for a place in the
   canon instead of a paragraph here. The size is counted in characters and
   not in bytes: the cost of the entry point is the tokens an agent reads, and
   a Cyrillic letter costs one token as much as one byte of a path. *)
let max_lines = 100
(* The environment verb of 2026-12-23 grew the page to 3814 characters. The
   bound keeps the room for one verb more, not for a page of prose. *)
let max_chars = 3900

(* The characters of the text: the bytes of a UTF-8 letter are a lead byte and
   continuation bytes, and only the lead byte is a character of its own. *)
let characters_of text =
  String.fold_left
    (fun count byte ->
      if byte >= '\x80' && byte <= '\xBF' then count else count + 1)
    0 text

(* The block the tool writes between its markers. The tool owns its wording, so
   the check does not judge it; it asks that the markers are there. *)
let block_begin = "<!-- math-coding:begin -->"
let block_end = "<!-- math-coding:end -->"

(* Six ordinary words in a row are a rule; three are a coincidence. *)
let window = 6

(* A word is a run of letters and digits. The bytes of a Cyrillic letter are a
   lead byte D0 or D1 and a continuation byte; a Latin letter and a digit are
   one byte each. A space, a comma or a bracket ends the word. *)
let words_of text =
  let acc = ref [] in
  let current = Buffer.create 32 in
  let flush () =
    (if Buffer.length current >= 3 then
       acc := String.lowercase_ascii (Buffer.contents current) :: !acc);
    Buffer.clear current
  in
  let previous_was_cyrillic = ref false in
  String.iter
    (fun raw ->
      let byte = Char.code raw in
      let byte =
        if byte >= Char.code 'A' && byte <= Char.code 'Z' then byte + 32 else byte
      in
      let cyrillic = byte = 0xD0 || byte = 0xD1 in
      let continuation = byte >= 0x80 && byte <= 0xBF && !previous_was_cyrillic in
      let letter =
        (byte >= Char.code 'a' && byte <= Char.code 'z')
        || (byte >= Char.code '0' && byte <= Char.code '9')
        || cyrillic
        || continuation
      in
      if letter then Buffer.add_char current (Char.chr byte) else flush ();
      previous_was_cyrillic := cyrillic)
    text;
  flush ();
  List.rev !acc

(* A path, a command and a file name are named in every document and carry no
   rule: they do not count as words here. *)
let is_word word =
  not (String.contains word '/')
  && not (String.contains word '-')
  && not (String.contains word '_')

(* Every window of the given size, sliding over the words. *)
let windows_of words size =
  let array = Array.of_list words in
  let length = Array.length array in
  if length < size then []
  else
    List.init (length - size + 1) (fun index ->
        String.concat " " (Array.to_list (Array.sub array index size)))

(* The windows as a table: the canon holds tens of thousands of words, and a
   lookup per line of the entry point must not walk them all. *)
let table_of windows =
  let table = Hashtbl.create 4096 in
  List.iter (fun window -> Hashtbl.replace table window ()) windows;
  table

(* The place of the needle in the haystack, or -1 when it is not there. *)
let index_of needle haystack =
  let needle_length = String.length needle in
  let haystack_length = String.length haystack in
  let rec walk index =
    if index + needle_length > haystack_length then -1
    else if String.sub haystack index needle_length = needle then index
    else walk (index + 1)
  in
  walk 0

(* The text of the entry point outside the block the tool writes. *)
let body_of text =
  let begin_at = index_of block_begin text in
  let end_at = index_of block_end text in
  if begin_at < 0 || end_at < begin_at then text
  else
    String.sub text 0 begin_at
    ^ String.sub text (end_at + String.length block_end)
        (String.length text - end_at - String.length block_end)

(* The check of the entry point of one tree. *)
let check_entry root =
  let path = Filename.concat root "AGENTS.md" in
  check "the entry point for agents is there" (Sys.file_exists path);
  let text = Io.read_file path in
  let lines = List.length (String.split_on_char '\n' text) in
  check
    (Printf.sprintf "the entry point for agents has %d lines, the bound is %d" lines max_lines)
    (lines <= max_lines);
  let characters = characters_of text in
  check
    (Printf.sprintf "the entry point for agents has %d characters, the bound is %d"
       characters max_chars)
    (characters <= max_chars);
  check "the block for agents opens" (contains text block_begin);
  check "the block for agents closes" (contains text block_end);
  let canon_words =
    List.concat
      (List.map
         (fun document -> words_of (Io.read_file (Filename.concat root document)))
         canon)
  in
  let canon_windows = table_of (windows_of canon_words window) in
  let offending = ref [] in
  let fenced = ref false in
  List.iter
    (fun line ->
      if String.length line >= 3 && String.sub line 0 3 = "```" then
        fenced := not !fenced
      else if not !fenced then begin
        let words = List.filter is_word (words_of line) in
        let found =
          List.filter (fun w -> Hashtbl.mem canon_windows w) (windows_of words window)
        in
        match found with [] -> () | first :: _ -> offending := first :: !offending
      end)
    (String.split_on_char '\n' (body_of text));
  check
    (Printf.sprintf "the entry point for agents repeats the canon: %s"
       (String.concat "; " (List.rev !offending)))
    (!offending = [])

(* The check refuses a tree: it answers with a failure, and the failure is the
   answer. *)
let refuses root =
  match check_entry root with
  | exception Failure _ -> true
  | () -> false

(* A copy of the entry point and of the canon in a temporary directory: the
   same files, so the copy is a fair subject of the same check. *)
let copy_entry target =
  List.iter
    (fun document ->
      let destination = Filename.concat target document in
      Io.mkdir_p (Filename.dirname destination);
      Io.copy_file (Filename.concat (in_repo "") document) destination)
    ("AGENTS.md" :: canon)

let with_broken_entry break f =
  Io.with_temp_dir (fun target ->
      copy_entry target;
      break target;
      f target)

let entry_of target = Filename.concat target "AGENTS.md"

let append_to_entry target text =
  let channel =
    open_out_gen [ Open_append; Open_creat; Open_wronly ] 0o644 (entry_of target)
  in
  output_string channel text;
  close_out channel

(* A paragraph of the canon lands in the entry point: the entry point repeats a
   rule the canon already holds. *)
let repeat_canon target =
  let text =
    Io.read_file (Filename.concat target "skills/math-coding/references/METHODOLOGY.md")
  in
  let candidate =
    List.find_opt
      (fun line ->
        String.length line > 40
        && not (String.length line >= 3 && String.sub line 0 3 = "```")
        && List.length (List.filter is_word (words_of line)) >= window)
      (String.split_on_char '\n' text)
  in
  match candidate with
  | None -> ()
  | Some line -> append_to_entry target ("\n" ^ line ^ "\n")

(* Twenty-five short lines land in the entry point: it outgrows its bound of
   lines and not its bound of characters. *)
let grow_lines target =
  let line = "x\n" in
  append_to_entry target (String.concat "" (List.init 25 (fun _ -> line)))

(* One long line lands in the entry point: it outgrows its bound of characters
   and not its bound of lines. *)
let grow_characters target =
  append_to_entry target ("\n" ^ String.make 900 'y' ^ "\n")

(* The marker of the end of the block is gone: the block the tool writes is no
   longer marked. *)
let lose_marker target =
  let path = entry_of target in
  let text = Io.read_file path in
  let channel = open_out_gen [ Open_wronly; Open_trunc ] 0o644 path in
  output_string channel
    (String.concat "\n"
       (List.filter (fun line -> line <> block_end) (String.split_on_char '\n' text)));
  close_out channel

let () =
  check_entry (in_repo "");
  with_broken_entry repeat_canon (fun target ->
      check "the check refuses an entry point that repeats the canon" (refuses target));
  with_broken_entry grow_lines (fun target ->
      check "the check refuses an entry point that outgrows its bound of lines" (refuses target));
  with_broken_entry grow_characters (fun target ->
      check "the check refuses an entry point that outgrows its bound of characters"
        (refuses target));
  with_broken_entry lose_marker (fun target ->
      check "the check refuses an entry point without the block of the tool" (refuses target));
  print_endline "agents-entry: PASS"
