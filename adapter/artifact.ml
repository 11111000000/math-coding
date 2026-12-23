open Domain

let ( let* ) result next = match result with Ok value -> next value | Error error -> Error error

(* An artifact is a named byte sequence. The specification carries its digest,
   and every use carries the bytes themselves: the check observes the file it
   names, not a symlink or a replacement that happens to stand on the same
   road. *)
let digest_of_path path =
  if not (Sys.file_exists path) then Error (Printf.sprintf "the artifact is absent: %s" path)
  else
    match Unix.lstat path with
    | exception Unix.Unix_error (error, _, _) ->
        Error (Printf.sprintf "cannot read the artifact %s: %s" path (Unix.error_message error))
    | stat when stat.Unix.st_kind = Unix.S_DIR ->
        Error (Printf.sprintf "the artifact is a directory: %s" path)
    | stat when stat.Unix.st_kind = Unix.S_LNK ->
        Error (Printf.sprintf "the artifact is a symlink: %s" path)
    | _ -> (
        try Ok (Subject.digest_string (Io.read_file path))
        with error -> Error (Printf.sprintf "cannot digest the artifact %s: %s" path (Printexc.to_string error)))

let validate artifact =
  match digest_of_path artifact.path with
  | Error error -> Error error
  | Ok digest when digest = artifact.digest -> Ok ()
  | Ok digest ->
      Error
        (Printf.sprintf
           "the artifact does not answer its digest: %s says %s, the specification says %s"
           artifact.path digest artifact.digest)

let copy artifact destination =
  let* () = validate artifact in
  try Ok (Io.copy_file artifact.path destination)
  with error -> Error (Printf.sprintf "cannot copy the artifact %s: %s" artifact.path (Printexc.to_string error))

let composite scope artifact =
  match scope, artifact with
  | None, None -> None
  | Some scope, None -> Some scope
  | scope, artifact ->
      Some
        (Subject.digest_string
           (String.concat "\n"
              ([ "scope"; Option.value ~default:"absent" scope ]
               @ match artifact with None -> [] | Some value -> [ "artifact"; value ])))
