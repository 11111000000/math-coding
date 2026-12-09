open Helpers

let field name json =
  match json with `Assoc pairs -> List.assoc_opt name pairs | _ -> None

let action_ids json =
  match field "actions" json with
  | Some (`List actions) ->
      List.filter_map
        (fun action ->
          match field "id" action with Some (`String id) -> Some id | _ -> None)
        actions
  | _ -> failwith "doctor JSON has no actions"

let doctor_json root =
  let result = run root "doctor --json" in
  check
    (Printf.sprintf "doctor JSON succeeds: %s%s" result.stdout result.stderr)
    (result.code = 0 || result.code = 1);
  Yojson.Safe.from_string result.stdout

let () =
  (* A complete project tells the agent that no setup action is owed. *)
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      expect root "init" 0;
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      expect root
        {|add sample "the subject is expected" subject.txt "not expected" fact --requirement "verifier:grep -q expected subject.txt" --control "printf broken > subject.txt"|}
        0;
      expect root "run" 0;
      expect root "install" 0;
      let doctor = doctor_json root in
      check "a complete project is ready" (field "ready" doctor = Some (`Bool true));
      check "a complete project proposes no setup action" (action_ids doctor = []));

  (* A project picked up by a new global tool names the migration and keeps
     the decision with the human. *)
  with_repo (fun root ->
      write root "spec.json"
        ("{\"schema_version\":6,\"goal\":{\"text\":\"the goal\",\"scope\":[\"subject.txt\"],"
        ^ "\"by\":\"owner\",\"at\":1,\"reason\":null},\"claims\":[]}");
      let doctor = doctor_json root in
      check "a previous-format project is not ready" (field "ready" doctor = Some (`Bool false));
      let ids = action_ids doctor in
      check "the doctor names the migration inspection" (List.mem "inspect-migration" ids);
      check "the doctor names the migration itself" (List.mem "migrate" ids);
      let human = run root "doctor" in
      check "the human doctor names the exact migration command"
        (contains human.stdout "Run: mathc migrate --dry-run"));

  (* A vacant project is a beginning, not a failure of the tool. *)
  with_repo (fun root ->
      let doctor = doctor_json root in
      check "a vacant project is not ready" (field "ready" doctor = Some (`Bool false));
      check "the doctor names initialization" (List.mem "initialize" (action_ids doctor)));

  (* A broken specification must not be silently migrated or rewritten. *)
  with_repo (fun root ->
      write root "spec.json" "{this is not a specification}";
      let doctor = doctor_json root in
      check "a broken specification is not ready" (field "ready" doctor = Some (`Bool false));
      check "the doctor asks for inspection before a write"
        (action_ids doctor = [ "inspect-spec" ]));

  print_endline "alignment: PASS"
