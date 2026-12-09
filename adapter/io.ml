let read_file path = In_channel.with_open_bin path In_channel.input_all

let mkdir_p path =
  let rec loop directory =
    if directory <> "" && directory <> "." && directory <> "/" && not (Sys.file_exists directory) then (
      loop (Filename.dirname directory);
      try Unix.mkdir directory 0o755 with Unix.Unix_error (Unix.EEXIST, _, _) -> ())
  in
  loop path

let write_atomic path content =
  let directory = Filename.dirname path in
  mkdir_p directory;
  let temporary = Filename.concat directory (Printf.sprintf ".%s.tmp-%d" (Filename.basename path) (Unix.getpid ()) ) in
  Out_channel.with_open_bin temporary (fun channel -> output_string channel content);
  Unix.rename temporary path

let temp_dir prefix =
  let base = Filename.get_temp_dir_name () in
  let rec choose n =
    let path = Filename.concat base (Printf.sprintf "%s-%d-%d" prefix (Unix.getpid ()) n) in
    (* Two workers of one run can reach for a directory of the same name at
       the same moment: to look first and to create after is a race, so the
       creation itself is the test, and a name that exists is not taken but
       retried. *)
    match Unix.mkdir path 0o700 with
    | () -> path
    | exception Unix.Unix_error (Unix.EEXIST, _, _) -> choose (n + 1)
  in
  choose 0

let copy_file source destination =
  let stat = Unix.lstat source in
  if stat.Unix.st_kind = Unix.S_LNK then failwith ("refusing to copy a symlink: " ^ source);
  let input = open_in_bin source in
  let output = open_out_bin destination in
  let buffer = Bytes.create 65536 in
  let rec pump () =
    let count = Stdlib.input input buffer 0 (Bytes.length buffer) in
    if count > 0 then (Stdlib.output output buffer 0 count; pump ())
  in
  pump ();
  close_in input;
  close_out output;
  Unix.chmod destination stat.Unix.st_perm

let rec remove_tree path =
  match (try Some (Unix.lstat path) with _ -> None) with
  | None -> ()
  | Some stat -> (
      if stat.Unix.st_kind = Unix.S_DIR then (
        Sys.readdir path
        |> Array.iter (fun name -> remove_tree (Filename.concat path name));
        try Unix.rmdir path with _ -> ())
      else
        try Sys.remove path with _ -> ())

(* The copy of a directory is made file by file: symlinks are refused like
   copy_file refuses them, and a directory is walked, not linked. *)
let rec copy_tree source destination =
  (* The destination may already exist: an overlay that walked the tree
     before us can have made it. Existing files are overwritten in place,
     which is what a copy of the same content does anyway. *)
  (try Unix.mkdir destination 0o700 with Unix.Unix_error (Unix.EEXIST, _, _) -> ());
  Array.iter
    (fun name ->
      let source_child = Filename.concat source name in
      let destination_child = Filename.concat destination name in
      match (Unix.lstat source_child).Unix.st_kind with
      | Unix.S_DIR -> copy_tree source_child destination_child
      | Unix.S_LNK -> failwith ("refusing to copy a symlink: " ^ source_child)
      | _ -> copy_file source_child destination_child)
    (Sys.readdir source)

(* A run killed outright leaves its control copy behind: the cleanup runs in
   a protected handler, and SIGKILL runs no handler. The sweep removes the
   leftovers of dead runs by age and never touches a fresh directory, so a
   concurrent run keeps its own copy. A leftover can also be a symlink left
   by a broken tool or a hostile hand: the sweep looks at the entry itself,
   unlinks a stale link, and never follows it into another directory. The
   sweep is hygiene, not evidence: a failure to clean must never fail the
   run, so every error is ignored. *)
let stale_prefixes = [ "mathc-v5"; "mathc-v7"; "mathc-package-smoke." ]

let stale_after_seconds = 24.0 *. 60.0 *. 60.0

let sweep_stale ?(now = Unix.gettimeofday ()) () =
  let root = Filename.get_temp_dir_name () in
  match Sys.readdir root with
  | exception _ -> ()
  | entries ->
      Array.iter
        (fun entry ->
          if
            List.exists
              (fun prefix -> String.length entry >= String.length prefix
                             && String.sub entry 0 (String.length prefix) = prefix)
              stale_prefixes
          then (
            let path = Filename.concat root entry in
            match Unix.lstat path with
            | exception _ -> ()
            | stat ->
                let stale =
                  now -. stat.Unix.st_mtime > stale_after_seconds
                in
                if stale && stat.Unix.st_kind = Unix.S_LNK then
                  try Sys.remove path with _ -> ()
                else if stale && stat.Unix.st_kind = Unix.S_DIR then
                  try remove_tree path with _ -> ()))
        entries

let with_temp_dir f =
  sweep_stale ();
  let directory = temp_dir "mathc-v7" in
  Fun.protect ~finally:(fun () -> remove_tree directory) (fun () -> f directory)
