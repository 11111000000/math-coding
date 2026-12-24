open Domain

(* The environment of the specification. The format always carried the field
   and the run always honoured it, but no verb could name it: a project that
   wanted its checks under one prefix had to amend every claim by hand. The
   verb sets the field once for the whole project; a claim that names its own
   environment keeps it, because the claim is closer to its subject than the
   project is. *)

let fail code message = Printf.eprintf "mathc: %s\n" message; exit code

let run ~root ~value ~reason =
  let spec =
    match Project.load_spec root with
    | Ok spec -> spec
    | Error error ->
        Printf.eprintf "mathc: %s\n" error;
        if Sys.file_exists (Project.spec_path root) then exit Exit_code.internal_failure
        else exit Exit_code.vacant
  in
  match Spec.environment_value "spec.environment" (`String value) with
  | Error error -> fail Exit_code.usage error
  | Ok _ -> (
      if spec.environment <> None && reason = "" then
        fail Exit_code.usage "replacing the environment needs --reason"
      else (
        Project.save_spec root { spec with environment = Some value };
        print_endline "the environment is set";
        0))
