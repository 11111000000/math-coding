let protocol_version = "2026-07-28"

let project_root root =
  if Filename.is_relative root then Filename.concat (Sys.getcwd ()) root else root

let run_verb ~root args =
  let project_root = project_root root in
  let command =
    String.concat " "
      (Filename.quote Sys.executable_name :: "--root" :: Filename.quote project_root
       :: List.map Filename.quote args)
  in
  Process.run ~timeout:120.0 ~root command

(* The agent surface asks the human first. The checks of a project and the
   control of every claim are executed in the tree of the project, and a
   command declared through this surface is arbitrary. So the program runs a
   command only when the human approved this exact command. The refusal names
   the commands and the step of the human: a door without a handle is a wall. *)
let approved_or_error ~root ~commands =
  match Approval.load (project_root root) with
  | Error error -> Error error
  | Ok records ->
      let missing = Approval.unapproved records commands in
      if missing = [] then Ok ()
      else
        Error
          ("the human has not approved these commands: " ^ String.concat "; " missing
           ^ "; the human runs: mathc approve --by WHO --reason WHY")

let next_step ~root =
  let result = run_verb ~root [ "next" ] in
  if result.truncated then `String "next: output truncated"
  else if result.code <> 0 then `String (result.stdout ^ result.stderr)
  else `String (String.trim result.stdout)

let refused_result message =
  `Assoc [ "ok", `Bool false; "text", `String message ]

let approval_json records commands =
  let command_approval command =
    match List.find_opt (fun record -> Approval.covered [record] command) records with
    | Some record ->
        `Assoc
          [ "command", `String command;
            "approved_by", `String record.Approval.by;
            "approved_reason", `String record.Approval.reason;
            "approved_at", `Int record.Approval.at;
            "command_digest", `String (Approval.digest_of_command command) ]
    | None ->
        `Assoc
          [ "command", `String command;
            "approved_by", `Null;
            "approved_reason", `Null;
            "approved_at", `Null;
            "command_digest", `String (Approval.digest_of_command command) ]
  in
  `Assoc
    [ "commands", `List (List.map command_approval commands);
      "approved",
        `Bool (List.for_all (fun command -> Approval.covered records command) commands) ]

let with_approval ~root ~commands result =
  match Approval.load (project_root root) with
  | Error error -> result
  | Ok records ->
      let fields = [ "approval", approval_json records commands ] in
      (match result with
       | `Assoc fields0 -> `Assoc (fields0 @ fields)
       | other -> other)

let approval_refusal ~root ~commands message =
  match Approval.load (project_root root) with
  | Error error -> refused_result error
  | Ok records ->
      let missing = Approval.unapproved records commands in
      `Assoc
        [ "ok", `Bool false;
          "text", `String message;
          "approval", approval_json records commands;
          "unapproved_commands", `List (List.map (fun command -> `String command) missing);
          "human_command", `String "mathc approve --by WHO --reason WHY [--command CMD]";
          "next", next_step ~root ]

(* The commands that answer with the map carry the verdict in their exit code:
   a project that is not finished yet answers with an unknown verdict and a
   non-zero code, and a refuted claim answers with a red one. The tool did its
   job in both cases, so the call is not an error - the verdict is the data.
   Only a command that could not answer at all is a tool error. *)
let parsed ?(verdict = false) ~root args =
  let result = run_verb ~root args in
  if result.truncated then
    `Assoc [ "ok", `Bool false; "text", `String "verifier output was truncated"; "next", next_step ~root ]
  else
  match Yojson.Safe.from_string result.stdout with
  | json ->
      let next =
        match json with
        | `Assoc pairs -> (match List.assoc_opt "next" pairs with Some (`String value) -> `String value | _ -> next_step ~root)
        | _ -> next_step ~root
      in
      `Assoc [ "ok", `Bool (verdict || result.code = 0); "data", json; "next", next ]
  | exception Yojson.Json_error _ ->
      `Assoc [ "ok", `Bool (result.code = 0); "text", `String (result.stdout ^ result.stderr);
               "next", next_step ~root ]

let schema ?(required = []) properties =
  `Assoc
    [ "type", `String "object";
      "properties", `Assoc properties;
      "required", `List (List.map (fun name -> `String name) required);
      "additionalProperties", `Bool false ]

let output_schema =
  `Assoc
    [ "type", `String "object";
      "properties",
        `Assoc
          [ "ok", `Assoc [ "type", `String "boolean" ];
            "data", `Assoc [];
            "text", `Assoc [ "type", `String "string" ];
            "next", `Assoc [ "type", `String "string" ] ];
      "required", `List [ `String "ok"; `String "next" ] ]

let tool name description input_schema =
  `Assoc
    [ "name", `String name;
      "description", `String description;
      "inputSchema", input_schema;
      "outputSchema", output_schema ]

let tools =
  [ tool "map" "The current obligations, evidence, uncovered files and next action." (schema []);
    tool "next" "One read-only next action." (schema []);
    tool "context" "The bounded context for continuing the current task." (schema []);
    tool "run" "Execute the project checks the scope selects, bind evidence and return the current map. scope: changed (default, the partial run), full (every active claim), all (active and dormant). May have side effects."
      (schema
         [ "scope", `Assoc [ "type", `String "string"; "enum", `List [ `String "changed"; `String "full"; `String "all" ] ] ]);
    tool "adopt" "Detect ADR and specification sources without changing them." (schema []);
    tool "import-adr" "Read an ADR into a source-linked draft, never active."
      (schema ~required:[ "path" ] [ "path", `Assoc [ "type", `String "string" ] ]);
    tool "add" "Declare an obligation with an explicit verifier and control."
      (schema ~required:[ "id"; "text"; "scope"; "falsifier"; "requirement" ]
         [ "id", `Assoc [ "type", `String "string" ];
           "text", `Assoc [ "type", `String "string" ];
           "scope", `Assoc [ "type", `String "string" ];
           "falsifier", `Assoc [ "type", `String "string" ];
           "register", `Assoc [ "type", `String "string" ];
           "requirement", `Assoc [ "type", `String "string" ];
           "control", `Assoc [ "type", `String "string" ];
           "source", `Assoc [ "type", `String "string" ];
           "environment", `Assoc [ "type", `String "string" ];
           "risk", `Assoc [ "type", `String "string" ] ]);
    tool "doctor" "Check repository setup without changing it." (schema []) ]

let field name json =
  match json with `Assoc pairs -> List.assoc_opt name pairs | _ -> None

let string_arg name args =
  match field name args with Some (`String value) -> value | _ -> ""

let argument_rules = function
  | "add" ->
      [ "id", true; "text", true; "scope", true; "falsifier", true;
        "register", false; "requirement", true; "control", false; "source", false;
        "environment", false; "risk", false ]
  | "import-adr" -> [ "path", true ]
  | "run" -> [ "scope", false ]
  | "map" | "next" | "context" | "adopt" | "doctor" -> []
  | _ -> []

let validate_arguments name args =
  match args with
  | `Assoc fields ->
      let allowed = List.map fst (argument_rules name) in
      let unknown = List.filter (fun (key, _) -> not (List.mem key allowed)) fields in
      if unknown <> [] then Error ("unknown argument: " ^ fst (List.hd unknown))
      else
        let missing =
          List.find_opt (fun (key, required) ->
            required && (match List.assoc_opt key fields with Some (`String value) -> String.trim value = "" | _ -> true))
            (argument_rules name)
        in
        if missing <> None then Error ("required string argument is missing: " ^ fst (Option.get missing))
        else
          let wrong_type =
            List.find_opt (fun (key, value) ->
              match value with `String _ -> false | _ -> true) fields
          in
          if wrong_type <> None then Error ("argument must be a string: " ^ fst (Option.get wrong_type))
          else Ok ()
  | _ -> Error "tool arguments must be an object"

let call ~root name args =
  let refused message =
    let result = refused_result message in
    match result with
    | `Assoc fields -> `Assoc (fields @ [ "next", next_step ~root ])
    | other -> other
  in
  match name with
  | "map" | "context" -> parsed ~verdict:true ~root [ "map"; "--json" ]
  | "next" -> (
      let result = run_verb ~root [ "next" ] in
      `Assoc [ "ok", `Bool (result.code = 0); "text", `String result.stdout;
               "next", next_step ~root ])
  | "run" -> (
      let root = project_root root in
      match Project.load_spec root with
      | Error error -> refused error
      | Ok spec -> (
          let scope = match string_arg "scope" args with "" -> "changed" | value -> value in
          if scope <> "changed" && scope <> "full" && scope <> "all" then
            refused "scope must be changed, full or all"
          else
            let chosen =
              if scope = "full" then Ok (Lifecycle.active_claims spec)
              else if scope = "all" then Ok (Lifecycle.runnable_claims spec)
              else
                match Evaluation.selection ~all:false root spec with
                | Error error -> Error error
                | Ok selection -> Ok selection.to_execute
            in
            match chosen with
            | Error error -> refused error
            | Ok claims -> (
                (* The human approves the commands the run is about to
                   execute, not every command the specification declares
                   (ADR 2026-12-29-default-changed-run). *)
                let commands = Approval.commands_of_claims spec claims in
                match approved_or_error ~root ~commands with
                | Error message -> approval_refusal ~root ~commands message
                | Ok () ->
                    let flags =
                      match scope with "full" -> [ "--full" ] | "all" -> [ "--all" ] | _ -> []
                    in
                    with_approval ~root ~commands
                      (parsed ~verdict:true ~root ([ "run" ] @ flags @ [ "--json" ])))))
  | "adopt" -> parsed ~root [ "adopt" ]
  | "import-adr" -> parsed ~root [ "import-adr"; string_arg "path" args ]
  | "doctor" -> (
      let result = run_verb ~root [ "doctor" ] in
      `Assoc [ "ok", `Bool (result.code = 0); "text", `String (result.stdout ^ result.stderr);
               "next", next_step ~root ])
  | "add" ->
      begin
      (* The command of the requirement and the control are what the tree will
         execute, so they are the commands the human has to approve. *)
      let requirement = string_arg "requirement" args in
      let control = string_arg "control" args in
      let environment = string_arg "environment" args in
      let risk = match string_arg "risk" args with "" -> "medium" | value -> value in
      let invalid =
        if environment = "" then Ok ()
        else Result.map (fun _ -> ()) (Spec.environment_value "environment" (`String environment))
      in
      match invalid with
      | Error error -> refused error
      | Ok () ->
      if risk <> "low" && risk <> "medium" && risk <> "high" then refused "risk must be low, medium or high"
      else if risk = "high" && control = "" then refused "a high-risk claim needs a negative control"
      else begin
      let wrap command = Execution.command_in_environment (if environment = "" then None else Some environment) command in
      let commands =
        (match Requirements.parse requirement with
         | Ok parsed -> Subject.verifier_commands parsed
         | Error _ -> [])
        @ (if control = "" then [] else [ control ])
        |> List.map wrap
      in
      (match approved_or_error ~root ~commands with
       | Error message -> approval_refusal ~root ~commands message
       | Ok () ->
           let arguments =
             [ "add"; string_arg "id" args; string_arg "text" args;
               string_arg "scope" args; string_arg "falsifier" args;
               (match string_arg "register" args with "" -> "unknown" | value -> value);
               "--requirement"; requirement;
               "--control"; control;
               "--source"; string_arg "source" args;
               "--environment"; environment;
               "--risk"; risk ]
           in
           with_approval ~root ~commands (parsed ~root arguments))
      end
      end
  | other -> refused ("unknown tool: " ^ other)

let handle ~root request =
  let id = field "id" request in
  let method_ = match field "method" request with Some (`String method_) -> method_ | _ -> "" in
  let params = Option.value ~default:(`Assoc []) (field "params" request) in
  let respond result =
    match id with
    | Some id -> Some (`Assoc [ "jsonrpc", `String "2.0"; "id", id; "result", result ])
    | None -> None
  in
  let error code message =
    match id with
    | Some id ->
        Some (`Assoc [ "jsonrpc", `String "2.0"; "id", id;
                       "error", `Assoc [ "code", `Int code; "message", `String message ] ])
    | None -> None
  in
  match field "jsonrpc" request with
  | Some (`String "2.0") -> (
      match method_ with
      | "initialize" -> (
          match field "protocolVersion" params with
          | Some (`String version) when version = protocol_version ->
              respond
                (`Assoc
                  [ "protocolVersion", `String protocol_version;
                    "capabilities", `Assoc [ "tools", `Assoc [] ];
                    "serverInfo", `Assoc [ "name", `String "mathc"; "version", `String Version.version ] ])
          | Some (`String version) -> error (-32602) ("unsupported protocolVersion: " ^ version)
          | _ -> error (-32602) "protocolVersion is required")
  | "notifications/initialized" -> None
  | "ping" -> respond (`Assoc [])
  | "tools/list" -> respond (`Assoc [ "tools", `List tools ])
  | "tools/call" -> (
      match params with
      | `Assoc _ ->
          let name = match field "name" params with Some (`String name) -> name | _ -> "" in
          let arguments = Option.value ~default:(`Assoc []) (field "arguments" params) in
          (match validate_arguments name arguments with
           | Error message ->
               respond (`Assoc [ "ok", `Bool false; "text", `String message; "next", next_step ~root ])
           | Ok () ->
               let result = call ~root name arguments in
               let is_error = match field "ok" result with Some (`Bool ok) -> not ok | _ -> true in
               respond
                 (`Assoc
                   [ "content", `List [ `Assoc [ "type", `String "text"; "text", `String (Yojson.Safe.to_string result) ] ];
                     "structuredContent", result;
                     "isError", `Bool is_error ]))
      | _ -> error (-32602) "params must be an object")
  | _ -> error (-32601) ("there is no method named " ^ method_))
  | _ -> error (-32600) "jsonrpc must be 2.0"

let loop ~root =
  let rec next () =
    match input_line stdin with
    | line -> (
        let response =
          match Yojson.Safe.from_string (String.trim line) with
          | json -> handle ~root json
          | exception Yojson.Json_error error ->
              Some (`Assoc [ "jsonrpc", `String "2.0"; "id", `Null;
                             "error", `Assoc [ "code", `Int (-32700); "message", `String error ] ])
        in
        (match response with
         | Some json -> print_endline (Yojson.Safe.to_string json); flush stdout
         | None -> ());
        next ())
    | exception End_of_file -> ()
  in
  next ();
  0
