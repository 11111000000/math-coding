open Domain
type options = {
  mutable root : string;
  mutable json : bool;
  mutable reason : string;
  mutable by : string;
  mutable outcome : string;
  mutable valid_for : int option;
  mutable recovery : string;
  mutable control : string;
  mutable requirements : string list;
  mutable commands : string list;
  mutable write : bool;
  mutable version : bool;
  mutable help : bool;
  mutable source : string;
  mutable environment : string;
  mutable risk : string;
  mutable archive : bool;
  mutable all : bool;
  mutable changed : bool;
  mutable full : bool;
  mutable dry_run : bool;
  mutable import_bundle : bool;
  mutable merge_bundle : bool;
  mutable limit : float;
  mutable amend_text : string option;
  mutable amend_scope : string list option;
  mutable requirements_given : bool;
  mutable control_given : bool;
  mutable environment_given : bool;
  mutable risk_given : bool;
  mutable risks : string list;
  mutable risks_given : bool;
  mutable artifact : string; mutable artifact_given : bool;
  mutable catches : string; mutable catches_given : bool;
  mutable control_twin : string; mutable control_twin_given : bool;
}
let options () =
  { root = "."; json = false; reason = ""; by = ""; outcome = "pass";
    valid_for = None; recovery = ""; control = ""; requirements = []; commands = [];
    write = false; version = false; help = false; source = ""; environment = "";
    risk = "medium"; archive = false;
    all = false;
    changed = false;
    full = false;
    dry_run = false; import_bundle = false; merge_bundle = false; limit = Commands.default_limit;
    amend_text = None; amend_scope = None;
    requirements_given = false; control_given = false; environment_given = false; risk_given = false;
    risks = []; risks_given = false;
    artifact = ""; artifact_given = false; catches = ""; catches_given = false;
    control_twin = ""; control_twin_given = false }
let split_scope text =
  String.split_on_char ',' text |> List.map String.trim |> List.filter (fun part -> part <> "")
let parse_flags o arguments =
  let rec loop acc = function
    | [] -> List.rev acc
    | "--root" :: value :: rest -> o.root <- value; loop acc rest
    | "--json" :: rest -> o.json <- true; loop acc rest
    | "--reason" :: value :: rest -> o.reason <- value; loop acc rest
    | "--by" :: value :: rest -> o.by <- value; loop acc rest
    | "--outcome" :: value :: rest -> o.outcome <- value; loop acc rest
    | "--valid-for" :: value :: rest -> (
        match int_of_string_opt value with
        | Some days -> o.valid_for <- Some days; loop acc rest
        | None -> failwith "--valid-for expects a number of days")
    | "--recovery" :: value :: rest -> o.recovery <- value; loop acc rest
    | "--control" :: value :: rest -> o.control <- value; o.control_given <- true; loop acc rest
    | "--source" :: value :: rest -> o.source <- value; loop acc rest
    | "--environment" :: value :: rest -> o.environment <- value; o.environment_given <- true; loop acc rest
    | "--risk" :: value :: rest -> o.risk <- value; o.risk_given <- true; loop acc rest
    | "--catches" :: value :: rest ->
        o.catches <- value;
        o.catches_given <- true;
        loop acc rest
    | "--control-twin" :: value :: rest ->
        o.control_twin <- value;
        o.control_twin_given <- true;
        loop acc rest
    | "--risks" :: value :: rest ->
        o.risks <- o.risks @ split_scope value;
        o.risks_given <- true;
        loop acc rest
    | "--artifact" :: value :: rest ->
        o.artifact <- value;
        o.artifact_given <- true;
        loop acc rest
    | "--archive" :: rest -> o.archive <- true; loop acc rest
    | "--all" :: rest -> o.all <- true; loop acc rest
    | "--requirement" :: value :: rest -> o.requirements <- o.requirements @ [ value ]; o.requirements_given <- true; loop acc rest
    | "--text" :: value :: rest -> o.amend_text <- Some value; loop acc rest
    | "--scope" :: value :: rest -> o.amend_scope <- Some (split_scope value); loop acc rest
    | "--command" :: value :: rest -> o.commands <- o.commands @ [ value ]; loop acc rest
    | "--write" :: rest -> o.write <- true; loop acc rest
    | "--changed" :: rest -> o.changed <- true; loop acc rest
    | "--full" :: rest -> o.full <- true; loop acc rest
    | "--dry-run" :: rest -> o.dry_run <- true; loop acc rest
    | "--import" :: rest -> o.import_bundle <- true; loop acc rest
    | "--merge" :: rest ->
        o.merge_bundle <- true;
        if o.import_bundle then failwith "choose one bundle mode: --import or --merge" else loop acc rest
    | "--limit" :: value :: rest -> (
        match float_of_string_opt value with
        | Some seconds when seconds >= 0.0 -> o.limit <- seconds; loop acc rest
        | Some _ -> failwith "--limit expects a number of seconds that is not negative"
        | None -> failwith "--limit expects a number of seconds")
    | "--version" :: rest -> o.version <- true; loop acc rest
    | ("--help" | "-h") :: rest -> o.help <- true; loop acc rest
    | option :: _ when String.length option > 0 && option.[0] = '-' -> failwith ("unknown option: " ^ option)
    | argument :: rest -> loop (argument :: acc) rest
  in
  loop [] arguments
let parse_all requirements =
  let rec loop acc = function
    | [] -> Ok (List.rev acc)
    | text :: rest -> (
        match Requirements.parse text with
        | Ok requirement -> loop (requirement :: acc) rest
        | Error error -> Error error)
  in
  loop [] requirements
let fail code message = Printf.eprintf "mathc: %s\n" message; code
let main () =
  let arguments = Array.to_list Sys.argv |> List.tl in
  let o = options () in
  let positional =
    match parse_flags o arguments with
    | positional -> positional
    | exception Failure message -> exit (fail Exit_code.usage message)
  in
  let code =
    let topic = match positional with verb :: _ -> Some verb | [] -> None in
    if o.help then Command_help.help topic
    else if o.version then Commands.version ()
    else (
      (* The budget of reading the subject is named by the machine before
         any verb runs: a name that names neither a limit nor a timeout is
         refused at the door instead of turning the subject into "absent"
         somewhere inside a digest. *)
      match Git.read_limits () with
      | Error message -> fail Exit_code.internal_failure message
      | Ok _ ->
        match positional with
        | [] -> Commands.map o.root false
        | "help" :: topic :: _ -> Command_help.help (Some topic)
        | [ "help" ] -> Command_help.help None
        | [ "init" ] -> Commands.init o.root
        | "goal" :: text :: scope :: by :: _ -> Commands.goal o.root text (split_scope scope) by o.reason
        | [ "environment" ] -> fail Exit_code.usage "environment needs ENV"
        | "environment" :: value :: _ -> Environment.run ~root:o.root ~value ~reason:o.reason
        | "copy-excludes" :: action :: rest -> (
            match action, rest with
            | "clear", _ -> Commands.copy_excludes o.root "clear" [] o.reason
            | ("add" | "remove" | "replace"), [ paths ] ->
                Commands.copy_excludes o.root action (split_scope paths) o.reason
            | _, _ -> fail Exit_code.usage "copy-excludes needs add|remove|replace PATHS or clear")
        | "copy-excludes" :: _ ->
            fail Exit_code.usage "copy-excludes needs add|remove|replace|clear PATHS"
        | "add" :: id :: text :: scope :: falsifier :: register :: _ -> (
            match parse_all o.requirements with
            | Error error -> fail Exit_code.usage error
            | Ok requirements ->
                Commands.add o.root id text (split_scope scope) falsifier register requirements o.control
                  o.source o.environment o.risk o.risks o.artifact o.catches o.control_twin)
        | "archive" :: id :: _ -> Commands.archive o.root id o.by o.reason
      | "dormant" :: id :: _ -> Commands.dormant o.root id o.by o.reason
      | "activate" :: id :: _ -> Commands.activate o.root id o.by o.reason
      | [ "run" ] -> Commands.run o.root o.json ~changed:o.changed ~full:o.full ~all:o.all ~limit:o.limit
      | [ "map" ] -> Commands.map o.root o.json ~all:o.all
      | [ "next" ] -> Commands.next o.root
      | [ "context" ] -> Commands.context o.root
      | "waive" :: id :: _ -> Commands.waive o.root id o.by o.reason (Option.value ~default:0 o.valid_for) o.recovery
      | "record" :: id :: authority :: _ -> Commands.record o.root id authority o.by o.outcome o.valid_for None
      | "review-decision" :: id :: _ -> Commands.review_decision o.root id o.by o.reason o.outcome o.valid_for
      | [ "install" ] -> Commands.install o.root
      | [ "doctor" ] -> Doctor.report ~json:o.json o.root
      | [ "compact" ] -> Compact.run o.root
      | [ "adopt" ] -> Adopt.run o.root
      | [ "authorize" ] -> Commands.authorize o.root o.by o.reason
      | [ "approve" ] -> Commands.approve o.root o.by o.reason o.commands
      | [ "re-evaluate" ] -> Commands.re_evaluate o.root
      | "review-source" :: id :: _ -> Commands.review_source o.root id o.by o.reason
      | "amend" :: id :: _ ->
          Amend.run ~root:o.root ~id ~text:o.amend_text ~scope:o.amend_scope
            ~requirements:(if o.requirements_given then Some o.requirements else None)
            ~control:(if o.control_given then Some o.control else None)
            ~artifact:(if o.artifact_given then Some o.artifact else None)
            ~environment:(if o.environment_given then Some o.environment else None)
            ~risk:(if o.risk_given then Some o.risk else None)
            ~risks:(if o.risks_given then Some o.risks else None)
            ~catches:(if o.catches_given then Some o.catches else None)
            ~control_twin:(if o.control_twin_given then Some o.control_twin else None)
            ~by:o.by ~reason:o.reason
      | "import-adr" :: path :: _ -> Adr.import_file o.root path
      | "import-junit" :: path :: _ -> Junit.import_file path
      | [ "mcp" ] -> Mcp.loop ~root:o.root
      | [ "migrate" ] -> Commands.migrate o.root o.dry_run
      | "bundle" :: path :: _ -> Commands.bundle o.root path o.import_bundle o.merge_bundle
      | verb :: _ -> fail Exit_code.usage ("unknown verb: " ^ verb))
  in
  exit code
