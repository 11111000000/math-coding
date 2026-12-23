open Domain

(* The budget of reading the subject. The file list of a repository grows
   with the repository, so a fixed wall of one mebibyte was a wall against
   large projects, not a guard: mathc map refused to observe a subject that
   was merely big. The machine names what it carries through the
   environment - MATHC_GIT_LIMIT in MiB and MATHC_GIT_TIMEOUT in seconds -
   and a name that names neither is refused, not silently ignored. *)
type limits = { output_bytes : int; timeout : float }

let default_output_mib = 64

let max_output_mib = 1024

let default_timeout_seconds = 60

let max_timeout_seconds = 3600

let read_limits () =
  let output =
    match Sys.getenv_opt "MATHC_GIT_LIMIT" with
    | None -> Ok default_output_mib
    | Some raw -> (
        let text = String.trim raw in
        match int_of_string_opt text with
        | Some mib when mib >= 1 && mib <= max_output_mib -> Ok mib
        | _ ->
            Error
              (Printf.sprintf
                 "MATHC_GIT_LIMIT=%s does not name a limit: name a number of MiB from 1 to %d"
                 text max_output_mib))
  in
  let timeout =
    match Sys.getenv_opt "MATHC_GIT_TIMEOUT" with
    | None -> Ok (float_of_int default_timeout_seconds)
    | Some raw -> (
        let text = String.trim raw in
        match int_of_string_opt text with
        | Some seconds when seconds >= 1 && seconds <= max_timeout_seconds ->
            Ok (float_of_int seconds)
        | _ ->
            Error
              (Printf.sprintf
                 "MATHC_GIT_TIMEOUT=%s does not name a timeout: name a number of seconds from 1 to %d"
                 text max_timeout_seconds))
  in
  match output, timeout with
  | Ok mib, Ok seconds -> Ok { output_bytes = mib * 1024 * 1024; timeout = seconds }
  | Error message, _ | _, Error message -> Error message

let ls_files root command =
  match read_limits () with
  | Error message -> Error message
  | Ok limits -> (
      match
        Process.run ~timeout:limits.timeout ~limit:limits.output_bytes ~root command
      with
      | { code = 0; stdout; truncated = true; _ } ->
          Error
            (Printf.sprintf
               "git command %s exceeded the limit: raise MATHC_GIT_LIMIT (MiB) or prune the tree"
               command)
      | { code = 0; stdout; truncated = false; _ } -> Ok stdout
      | { code; stderr; _ } ->
          Error (Printf.sprintf "git command failed (%d) after %s: %s" code command stderr))

let is_repository root =
  match Process.run ~timeout:5.0 ~root "git rev-parse --git-dir" with
  | { code = 0; stdout; _ } -> String.trim stdout <> ""
  | _ -> false

let head_commit root =
  match Process.run ~timeout:5.0 ~root "git rev-parse --verify HEAD" with
  | { code = 0; stdout; _ } -> Some (String.trim stdout)
  | _ -> None

(* The specification as the last commit holds it: the definition a claim
   had before the working tree changed it. None when the project is not a
   repository or the commit holds no specification. The `./` keeps the
   path relative to the given root, not to the top of the repository. *)
let spec_at_head root =
  match Process.run ~timeout:5.0 ~root "git show HEAD:./spec.json" with
  | { code = 0; stdout; _ } when stdout <> "" -> Some stdout
  | _ -> None

(* The files of the repository are its regular files. `git ls-files` names
   every entry of the index, and a submodule is an entry of it too: the
   checkout of the tree leaves a directory at the path of the gitlink, and
   the copy that treated that entry as a file opened the directory with
   `open_out_bin` and died with Sys_error "Is a directory" -- every claim of
   the repository with submodules ended infrastructure-error (the report of
   2026-12-09). The copy and the removal walk files, so the list names only
   files: the gitlink is neither copied nor removed, and the copy keeps the
   directory that git itself made at the submodule path. *)
let repository_files root =
  match ls_files root "git ls-files -z --cached --others --exclude-standard" with
  | Error error -> Error error
  | Ok stdout ->
      Ok (String.split_on_char '\000' stdout
          |> List.filter (fun value ->
            let path = Filename.concat root value in
            value <> "" && Sys.file_exists path
            && (try (Unix.lstat path).Unix.st_kind = Unix.S_REG with _ -> false)))

(* The files the checkout of HEAD does not already carry. The checkout writes
   the content of the last commit, so a clean tracked file is in the copy
   byte for byte; a copy that rewrites it pays for nothing. `git diff
   --name-only` names the tracked files whose worktree or index differs from
   HEAD - a modification, a staged addition or a mode change - and
   `git ls-files --others` names the files HEAD never knew. A deleted file
   has nothing to copy: the removal sweep of the copy takes it out, and the
   filter keeps the set to files that stand in the tree. *)
let materialization_set root =
  let standing value =
    let path = Filename.concat root value in
    value <> "" && Sys.file_exists path
    && (try (Unix.lstat path).Unix.st_kind = Unix.S_REG with _ -> false)
  in
  match ls_files root "git diff --name-only -z HEAD" with
  | Error error -> Error error
  | Ok changed -> (
      match ls_files root "git ls-files -z --others --exclude-standard" with
      | Error error -> Error error
      | Ok untracked ->
          Ok (List.filter standing (String.split_on_char '\000' (changed ^ "\000" ^ untracked))))

(* The mode of the files of a repository, as the repository declares it.
   Git keeps one bit of a file: the one that says it is executable. The
   twelve bits of the filesystem are not the subject of a repository, and a
   checkout or a merge writes the files with the mode of the index: the
   digest of a subject that had not changed moved anyway, and every machine
   evidence in that scope turned outdated for a reason that had nothing to
   do with the subject. *)
(* The index is read through NUL-terminated records. Without `-z`, git quotes
   a path with a newline or a tab, so the quoted word cannot be matched with
   the real path from `ls-files -z`: the declared executable bit was lost and
   the digest fell back to the twelve filesystem bits. The record still uses
   one tab between its metadata and its path, while the path itself may carry
   any byte except NUL. *)
let parse_index_record record =
  match String.index_opt record '\t' with
  | Some tab when tab > 0 && tab < String.length record - 1 -> (
      let metadata = String.sub record 0 tab in
      let path =
        String.sub record (tab + 1) (String.length record - tab - 1)
      in
      match String.split_on_char ' ' metadata with
      | [ mode; hash; stage ] when mode <> "" && hash <> "" && stage <> "" ->
          Ok (path, mode)
      | _ -> Error "git ls-files -s -z returned a malformed index record")
  | _ -> Error "git ls-files -s -z returned a malformed index record"

let index_modes root =
  match ls_files root "git ls-files -s -z" with
  | Error error -> Error error
  | Ok stdout -> (
      let add result record =
        match result with
        | Error _ as error -> error
        | Ok modes ->
            if record = "" then Ok modes
            else (
              match parse_index_record record with
              | Ok item -> Ok (item :: modes)
              | Error _ as error -> error)
      in
      let modes =
        List.fold_left add (Ok []) (String.split_on_char '\000' stdout)
      in
      Result.map List.rev modes)

(* The mode a file would have in the index: git records the bit that says the
   file is executable, and nothing else. *)
let mode_of_file path =
  let executable =
    try (Unix.stat path).Unix.st_perm land 0o100 <> 0 with _ -> false
  in
  if executable then "100755" else "100644"

(* The mode of a file of the subject: the mode the index declares, and for a
   file the index does not know the bit that git would record for it. *)
let mode_of_subject modes file path =
  match List.assoc_opt file modes with
  | Some mode -> mode
  | None -> mode_of_file path

let path_contains ~dir ~path =
  let trim value =
    if String.length value > 1 && value.[String.length value - 1] = '/' then
      String.sub value 0 (String.length value - 1)
    else value
  in
  let norm value = match trim value with "." | "./" -> "" | other -> other in
  let directory = norm dir and file = norm path in
  if directory = "" then true
  else if file = directory then true
  else if String.length file > String.length directory
          && String.sub file 0 (String.length directory) = directory then
    file.[String.length directory] = '/'
  else false

let files_under files ~scope =
  let covered prefix file =
    file = prefix
    || (String.length prefix > 0 && prefix.[String.length prefix - 1] = '/'
        && path_contains ~dir:prefix ~path:file)
    || path_contains ~dir:(prefix ^ "/") ~path:file
  in
  List.filter (fun file -> List.exists (fun prefix -> covered prefix file) scope) files
  |> List.sort_uniq String.compare

let digest_of_file path =
  if not (Sys.file_exists path) || Sys.is_directory path then None
  else
    try Some (Subject.digest_string (Io.read_file path)) with _ -> None

let digest_of_repo_file root path =
  if not (Spec.valid_path path) then None
  else
    let full_path = Filename.concat root path in
    if not (Sys.file_exists full_path) || Sys.is_directory full_path then None
    else if (Unix.lstat full_path).Unix.st_kind = Unix.S_LNK then None
    else digest_of_file full_path

let digest_of_scope ?files root ~scope =
  let repository = match files with Some files -> Ok files | None -> repository_files root in
  match repository with
  | Error _ -> None
  | Ok files -> (
      let covered = files_under files ~scope in
      let complete =
        List.for_all
          (fun prefix -> files_under files ~scope:[ prefix ] <> [])
          scope
      in
      if scope = [] || covered = [] || not complete then None
      else (
        (* The modes of the index are part of the subject. A repository whose
           modes cannot be read is a subject that cannot be described: the
           digest is refused instead of silently reading the twelve bits of
           the filesystem - a subject that changes its definition between two
           readings of one tree is no subject at all. *)
        match index_modes root with
        | Error _ -> None
        | Ok modes ->
            let lines =
              List.map
                (fun file ->
                  let path = Filename.concat root file in
                  match digest_of_file path with
                  | Some digest ->
                      Some (file ^ " " ^ mode_of_subject modes file path ^ " " ^ digest)
                  | None -> None)
                covered
            in
            if List.exists (fun line -> line = None) lines then None
            else Some (Subject.digest_string (String.concat "\n" (List.filter_map (fun x -> x) lines) ^ "\n"))))

(* The digest of the subject as it is now, or the word that says the subject
   is not there. A record with an empty field cannot be read back, so the
   field always says something true: "absent" is a digest of no subject, and
   it never matches the digest of a subject that exists. *)
let binding_of_scope ?files root ~scope =
  Option.value ~default:"absent" (digest_of_scope ?files root ~scope)

let method_files = [
  ".gitignore"; "AGENTS.md"; "AXIOMS.md"; "GOAL.md"; "PHILOSOPHY.md";
  "README.md"; "dune-project"; "flake.lock"; "spec.json";
  "docs/ENGINEERING-PRACTICES.md"; "docs/V5-ARCHITECTURE-AND-PLAN.md";
  "docs/V5-DEFECT-CATALOG.md"; "docs/V5-PRIORITIES-2026-11-19.md";
]

let method_directories = [ ".math/"; "docs/lineage/"; "docs/measurements/" ]

let is_method_file path =
  List.mem path method_files
  || List.exists (fun directory -> path_contains ~dir:directory ~path) method_directories

let uncovered root (claims : claim list) ~goal_scope =
  match repository_files root with
  | Error error -> Error error
  | Ok files ->
      Ok
        (files_under files ~scope:goal_scope
         |> List.filter (fun file ->
           not (is_method_file file)
           && not (List.exists (fun (claim : claim) -> files_under [ file ] ~scope:claim.scope <> []) claims)))
