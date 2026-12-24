open Domain

let fail code message = Printf.eprintf "mathc: %s\n" message; exit code

let load root =
  match Project.load_spec root with
  | Ok spec -> spec
  | Error error ->
      Printf.eprintf "mathc: %s\n" error;
      if Sys.file_exists (Project.spec_path root) then exit Exit_code.internal_failure
      else exit Exit_code.vacant

let run ~root ~action ~paths ~reason =
  let spec = load root in
  if reason = "" then fail Exit_code.usage "copy-excludes needs --reason"
  else if not (List.for_all Spec.valid_path paths) then
    fail Exit_code.usage "copy-excludes contains an invalid path"
  else (
    let current = Option.value ~default:[] spec.copy_excludes in
    let result =
      match action with
      | "add" ->
          if paths = [] then Error "copy-excludes add needs at least one path"
          else
            let fresh = List.filter (fun path -> not (List.mem path current)) paths in
            if fresh = [] then Error "every copy-exclude is already declared"
            else Ok (Some (List.sort_uniq String.compare (current @ fresh)))
      | "remove" ->
          if paths = [] then Error "copy-excludes remove needs at least one path"
          else if List.exists (fun path -> not (List.mem path current)) paths then
            Error "copy-excludes remove names a path that is not declared"
          else (
            let rest = List.filter (fun path -> not (List.mem path paths)) current in
            Ok (if rest = [] then None else Some rest))
      | "replace" -> Ok (if paths = [] then None else Some (List.sort_uniq String.compare paths))
      | "clear" -> Ok None
      | _ -> Error "copy-excludes action must be add, remove, replace or clear"
    in
    match result with
    | Error error -> fail Exit_code.usage error
    | Ok excludes when excludes = spec.copy_excludes ->
        fail Exit_code.usage "the change names the copy-excludes the project already has"
    | Ok excludes ->
        Project.save_spec root { spec with copy_excludes = excludes };
        Printf.printf "copy excludes %s\n"
          (match excludes with None -> "cleared" | Some paths -> "updated");
        0)
