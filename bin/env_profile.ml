open Domain

(* The environment profile of ADR 2026-12-29-resolve-environment-once: the
   environment prefix is resolved once per run into a sourceable profile, and
   every copy command sources it instead of re-invoking the prefix. The
   default stays off: without MATHC_ENV_RESOLVE=once every command runs under
   its prefix as before. Only a nix develop prefix has a profile
   (nix print-dev-env); any other prefix falls back to the prefix for every
   command. *)

(* The opt-in of ADR 2026-12-29-resolve-environment-once: the environment
   prefix is resolved once per run into a sourceable profile, and every copy
   command sources it instead of re-invoking the prefix. The default stays off:
   without MATHC_ENV_RESOLVE=once every command runs under its prefix as
   before. Only a nix develop prefix has a profile (nix print-dev-env); any
   other prefix falls back to the prefix for every command. *)
let resolve_environment_once_enabled () =
  match Sys.getenv_opt "MATHC_ENV_RESOLVE" with
  | Some value -> String.trim value = "once"
  | None -> false

let print_dev_env_command prefix =
  let words =
    String.split_on_char ' ' (String.trim prefix) |> List.filter (fun word -> word <> "")
  in
  let rec strip_tail = function
    | [] -> []
    | [ "-c" ] | [ "--command" ] -> []
    | word :: rest -> word :: strip_tail rest
  in
  match words with
  | "nix" :: "develop" :: rest ->
      Some (String.concat " " ("nix" :: "print-dev-env" :: strip_tail rest))
  | _ -> None

let resolve ~root ~(spec : Domain.spec) (claims : Domain.claim list) =
  if not (resolve_environment_once_enabled ()) then ([], None)
  else
    let prefixes =
      List.filter_map (fun claim -> effective_environment spec claim) claims
      |> List.sort_uniq String.compare
    in
    match prefixes with
    | [] -> ([], None)
    | _ ->
        let directory = Io.temp_dir "mathc-env" in
        let digest = Execution.flake_digest root in
        let resolved =
          List.filter_map
            (fun prefix ->
              match print_dev_env_command prefix with
              | None -> None
              | Some command -> (
                  let result = Process.run ~timeout:300.0 ~root command in
                  if result.code = 0 && not result.truncated && result.stdout <> "" then (
                    let path =
                      Filename.concat directory ("env-" ^ Subject.digest_string prefix ^ ".sh")
                    in
                    Io.write_atomic path result.stdout;
                    Some (prefix, { Execution.path; flake_digest = digest }))
                  else None))
            prefixes
        in
        if resolved = [] then (
          Io.remove_tree directory;
          ([], None))
        else (resolved, Some directory)

