(* The doctor looks at the state of the project and at the state of its
   evidence. The repository can be in order and the evidence stale; the tool
   can be in place while the page for agents says nothing about it. The doctor
   tells those states apart, names the exact command for each repair, and can
   hand the same answer to an agent as JSON. *)

open Domain

type action = {
  id : string;
  summary : string;
  command : string option;
  needs_human : bool;
}

type spec_state =
  | Current of spec
  | Missing
  | Invalid of string
  | Previous
  | Newer of int

let action_to_json (action : action) =
  `Assoc [
    ("id", `String action.id);
    ("summary", `String action.summary);
    ("command", match action.command with Some command -> `String command | None -> `Null);
    ("needs_human", `Bool action.needs_human);
  ]

let action_line (action : action) =
  let command =
    match action.command with
    | Some command -> " Run: " ^ command
    | None -> ""
  in
  let human = if action.needs_human then " (review before running)" else "" in
  Printf.sprintf "  action %s: %s%s%s" action.id action.summary command human

let read_spec root =
  let path = Project.spec_path root in
  if not (Sys.file_exists path) then Missing
  else (
    let text = Io.read_file path in
    match Spec.version_of_string text with
    | Error error -> Invalid error
    | Ok version when version = Migration.previous_version -> Previous
    | Ok version when version > Spec.version -> Newer version
    | Ok _ -> (
        match Project.load_spec root with
        | Ok spec -> Current spec
        | Error error -> Invalid error))

(* Evidence is the second half of alignment: a project can be wired to the
   global tool and still owe fresh observations. The callback names keep this
   reader independent of the human/JSON switch around it. *)
let report_latest root report note =
  match Trail.read_latest root with
  | Error error -> report false ("the evidence trail can be read: " ^ error)
  | Ok journal ->
      let latest = journal.Trail.records in
      let nothing =
        List.length
          (List.filter
             (fun (record : evidence) -> record.control_reach = Some "nothing")
             latest)
      in
      if nothing = 0 then note "every negative control of the last run reaches the subject"
      else
        report false
          (Printf.sprintf "%d negative control(s) of the last run reach nothing" nothing);
      (match Run_log.read root with
       | Error error -> note ("the price of the last run can be read: " ^ error)
       | Ok runs -> (
           match List.rev runs with
           | [] -> note "no run of this project has been priced yet"
           | (last : Run_log.run_record) :: _ ->
               note
                 (Printf.sprintf
                    "the last run spent %.1f s of machine time in %d claim(s)"
                    last.machine_seconds
                    last.executed)))

let report_evaluated root spec (evaluation : Evaluation.evaluation) report note add =
  report true "the evidence trail can be read";
  (match evaluation.damaged with
   | [] -> note "the evidence trail is whole"
   | damages ->
       report false
         (Printf.sprintf
            "the evidence trail is not whole: %d record(s) cannot be read (%s)"
            (List.length damages)
            (Next_action.damage_words damages));
       add "repair-trail" "rewrite the journal from its readable records" (Some "mathc run") true);
  let active_states =
    List.filter
      (fun (item : Evaluation.evaluated_state) -> item.lifecycle = Active)
      evaluation.states
  in
  let states = List.map (fun (item : Evaluation.evaluated_state) -> item.state) active_states in
  let count state = List.length (List.filter (fun value -> value = state) states) in
  note
    (Printf.sprintf
       "the evidence is fresh for %d of %d claim(s) (%d outdated, %d never checked, %d inconclusive)"
       (count Holds)
       (List.length states)
       (count Outdated)
       (count NeverChecked)
       (count Inconclusive));
  if List.exists (fun (item : Evaluation.evaluated_state) -> item.changed) active_states then
    add
      "review-changed-sources"
      "review the source changes before fresh evidence is bound"
      (Some "mathc next")
      true;
  if
    List.exists
      (fun (item : Evaluation.evaluated_state) ->
        (match item.state with
         | Outdated | NeverChecked | Inconclusive -> true
         | Holds | Refuted | Waived | Observed -> false))
      active_states
  then
    add
      "refresh-evidence"
      "run exactly the claims whose evidence stopped holding"
      (Some "mathc run --changed")
      true;
  (match Evaluation.uncovered root spec with
   | Error error -> report false ("the coverage of the aim can be read: " ^ error)
   | Ok files ->
       if files = [] then note "every file inside the aim is covered by a claim"
       else (
         note
           (Printf.sprintf "%d file(s) inside the aim are covered by no claim" (List.length files));
         add
           "inspect-coverage"
           "start with the first file that no claim covers"
           (Some "mathc next")
           true));
  report_latest root report note

let report_evidence root spec report note add =
  match spec with
  | Some spec ->
      (match Evaluation.evaluate root spec with
       | Error error -> report false ("the evidence can be read: " ^ error)
       | Ok evaluation -> report_evaluated root spec evaluation report note add)
  | None -> ()

let report ~json root =
  let broken = ref 0 in
  let actions = ref [] in
  let add id summary command needs_human =
    actions := { id; summary; command; needs_human } :: !actions
  in
  let say message = if not json then print_endline message in
  let report ok message =
    if not ok then incr broken;
    say (Printf.sprintf "  %s %s" (if ok then "ok" else "wrong") message)
  in
  let note message = say (Printf.sprintf "  note %s" message) in

  let build = match Git.digest_of_file Sys.executable_name with Some digest -> digest | None -> "unknown" in
  let executable = Sys.executable_name in
  note (Printf.sprintf "tool: mathc %s (%s)" Version.version build);
  note (Printf.sprintf "tool path: %s" executable);

  report (Git.is_repository root) "this is a git repository";
  let spec_state = read_spec root in
  report (spec_state <> Missing) "the standing specification is there";

  let spec =
    match spec_state with
    | Current spec ->
        report true "the standing specification is readable";
        Some spec
    | Missing ->
        report false "there is no standing specification";
        add "initialize" "create an empty standing specification" (Some "mathc init") true;
        None
    | Invalid error ->
        report false ("the standing specification is readable: " ^ error);
        add "inspect-spec" "inspect spec.json and repair its JSON or schema" None true;
        None
    | Previous ->
        report false
          "the standing specification is of the previous format; migration writes the current files and keeps the old ones";
        add "inspect-migration" "show what migration would move" (Some "mathc migrate --dry-run") true;
        add "migrate" "move the specification and journals to this format after review" (Some "mathc migrate") true;
        None
    | Newer version ->
        report false
          (Printf.sprintf
             "the standing specification is format v%d, while this mathc reads v%d"
             version Spec.version);
        add "upgrade-tool" (Printf.sprintf "install a mathc release that reads v%d" version) None true;
        None
  in

  (match spec with
   | Some spec -> report (spec.goal <> None) "the aim is stated"
   | None -> ());
  (match Policy.check root with
   | Ok () -> report true "protected transitions are authorized"
   | Error _ -> report false "protected transitions are authorized");

  (match spec with
   | Some spec -> (
       let page = Filename.concat root "AGENTS.md" in
       if not (Sys.file_exists page) then (
         report false "there is no page for agents";
         add "install-agents-page" "write the current math-coding block into AGENTS.md" (Some "mathc install") true)
       else (
         let text = Io.read_file page in
         let has_block =
           Agent_page.contains text Agent_page.block_begin && Agent_page.contains text Agent_page.block_end
         in
         report has_block "the page has a math-coding block";
         let expected =
           Agent_page.with_block text
             (Agent_page.block_begin ^ "\n" ^ Agent_page.entry_page spec ^ Agent_page.block_end ^ "\n")
         in
         report (expected = text) "the page is current";
         if expected <> text then
           add "refresh-agents-page" "replace the math-coding block with the current one" (Some "mathc install") true;
         List.iter
           (fun verb -> report (Agent_page.contains text verb) ("the page names " ^ verb))
           Agent_page.usage_verbs))
   | None -> ());

  (* Evidence is the second half of alignment: a project can be wired to the
     global tool and still owe fresh observations. *)
  report_evidence root spec report note add;

  let actions = List.rev !actions in
  if json then
    print_endline
      (Yojson.Safe.pretty_to_string
         (`Assoc [
           ("schema_version", `Int 1);
           ("tool", `Assoc [ ("version", `String Version.version); ("build", `String build); ("path", `String executable) ]);
           ("root", `String root);
           ("ready", `Bool (!broken = 0));
           ("actions", `List (List.map action_to_json actions));
         ]))
  else if actions <> [] then (
    say "  proposed actions:";
    List.iter (fun action -> say (action_line action)) actions);

  if !broken = 0 then 0 else 1
