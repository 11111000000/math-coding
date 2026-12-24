open Domain
open Helpers

let expect_error label = function Ok _ -> failwith label | Error _ -> ()

let update name change json =
  match json with
  | `Assoc fields ->
      `Assoc (List.map (fun (key, value) -> if key = name then key, change value else key, value) fields)
  | _ -> json

let () =
  let spec = { goal = Some { text = "aim"; scope = [ "subject.txt" ]; by = "owner"; at = 1; reason = None }; claims = [ claim ]; environment = None; claim_budget = None; copy_excludes = None } in
  let text = Yojson.Safe.pretty_to_string (Spec.to_json spec) in
  (match Spec.parse_string text with
   | Ok parsed -> check "roundtrip preserves claim" (List.length parsed.claims = 1 && (List.hd parsed.claims).id = claim.id)
  | Error error -> failwith error);
  let budgeted = { spec with claim_budget = Some 80 } in
  let budget_text = Yojson.Safe.pretty_to_string (Spec.to_json budgeted) in
  (match Spec.parse_string budget_text with
   | Ok parsed -> check "roundtrip preserves the claim budget" (parsed.claim_budget = Some 80)
   | Error error -> failwith error);
  expect_error "unknown top-level field is rejected" (Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[],\"extra\":true}");
  expect_error "duplicate field is rejected" (Spec.parse_string "{\"schema_version\":8,\"schema_version\":8,\"goal\":null,\"claims\":[]}");
  expect_error "bad nested requirement is rejected" (Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[{\"id\":\"x\",\"text\":\"x\",\"scope\":[],\"risk\":\"medium\",\"archived\":false,\"requirements\":[{\"kind\":\"verifier\",\"spec\":1}],\"falsifier\":\"x\",\"register\":\"fact\"}]}");
  expect_error "bad goal is rejected" (Spec.parse_string "{\"schema_version\":8,\"goal\":1,\"claims\":[]}");
  expect_error "goal timestamp must be an integer"
    (Spec.parse_string "{\"schema_version\":8,\"goal\":{\"text\":\"aim\",\"scope\":[],\"by\":\"owner\",\"at\":\"1\",\"reason\":null},\"claims\":[]}");
  expect_error "an empty scope path is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [ `String "" ];
                                   "risk", `String "medium"; "archived", `Bool false;
                                   "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  check "directory scopes retain their trailing slash" (Spec.valid_path "lib/");
  check "internal empty path segments are rejected" (not (Spec.valid_path "lib//broken"));
  expect_error "traversal scope is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [ `String "../outside" ];
                                   "risk", `String "medium"; "archived", `Bool false;
                                   "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  expect_error "traversal source is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                   "source", `Assoc [ "kind", `String "madr"; "path", `String "../outside";
                                                     "section", `Null; "digest", `String "abc"; "review", `Null ];
                                   "risk", `String "medium"; "archived", `Bool false;
                                   "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  let any = `Assoc [ "any", `List [ `Assoc [ "kind", `String "verifier"; "spec", `String "true" ] ] ] in
  (match Spec.requirement_of_json any with
   | Ok (Any [ Verifier "true" ]) -> ()
   | _ -> failwith "acceptance.any was not preserved");
  let draft = `Assoc [ "id", `String "adr"; "text", `String "draft"; "scope", `List [];
                       "risk", `String "medium"; "archived", `Bool false;
                       "requirements", `List []; "falsifier", `String ""; "register", `String "unknown" ] in
  (match Spec.claim_of_json draft with
   | Ok claim -> check "ADR draft roundtrip accepts undecided fields" (claim.falsifier = "" && claim.requirements = [])
   | Error error -> failwith error);
  let invalid_owner = match draft with `Assoc fields -> `Assoc (fields @ [ "owner", `Int 1 ]) | value -> value in
  expect_error "an optional field has a strict type" (Spec.claim_of_json invalid_owner);
  expect_error "schema version is not a string" (Spec.parse_string "{\"schema_version\":\"6\",\"goal\":null,\"claims\":[]}");
  expect_error "review independence is not silently downgraded"
    (Spec.requirement_of_json (`Assoc [ "kind", `String "review"; "spec", `String "owner";
                                        "minimum_independence", `String "invented" ]));
  expect_error "verifier and acceptance.any cannot be combined"
    (Spec.requirement_of_json (`Assoc [ "kind", `String "verifier"; "spec", `String "true";
                                        "any", `List [] ]));
  let sourced_claim = { claim with source = Some {
    kind = Madr; path = "docs/adr/0001.md"; section = None; digest = "new";
    review = Some { by = "owner"; reason = "reviewed change"; at = 2; previous_digest = "old" } } } in
  let encoded_claim = Spec.claim_to_json sourced_claim in
  (match Spec.claim_of_json encoded_claim with
   | Ok parsed ->
       (match parsed.source with
        | Some { review = Some review; _ } ->
            check "source review survives the codec"
              (review.by = "owner" && review.reason = "reviewed change" && review.previous_digest = "old")
        | _ -> failwith "source review was lost")
   | Error error -> failwith error);
  expect_error "source review has a strict nested shape"
    (Spec.claim_of_json (update "source" (update "review" (fun _ -> `String "approved")) encoded_claim));
  let encoded = Evidence.to_json (evidence claim) in
  (match Evidence.of_json encoded with
   | Ok parsed -> check "valid evidence roundtrip is preserved" (parsed.claim_id = claim.id)
   | Error error -> failwith error);
  expect_error "a malformed evidence expiry is rejected" (Evidence.of_json (update "valid_until" (fun _ -> `String "never") encoded));
  expect_error "legacy evidence cannot become current by relabelling"
    (Evidence.of_json (update "schema_version" (fun _ -> `Int 4) encoded));
  expect_error "unknown nested evidence fields are rejected"
    (Evidence.of_json (update "environment" (function `Assoc fields -> `Assoc (fields @ [ "extra", `Bool true ]) | value -> value) encoded));
  expect_error "producer.run has a strict optional type"
    (Evidence.of_json (update "producer" (update "run" (fun _ -> `Int 1)) encoded));
  (* The declared environment is optional and additive. *)
  (match Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[]}" with
   | Ok parsed -> check "the environment is optional" (parsed.environment = None)
   | Error error -> failwith error);
  (match Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[]}" with
   | Ok parsed -> check "the claim budget is optional" (parsed.claim_budget = None)
   | Error error -> failwith error);
  (match Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[],\"claim_budget\":80}" with
   | Ok parsed -> check "the project names its own claim budget" (parsed.claim_budget = Some 80)
   | Error error -> failwith error);
  expect_error "a claim budget out of range is rejected"
    (Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[],\"claim_budget\":0}");
  expect_error "a claim budget of a wrong type is rejected"
    (Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[],\"claim_budget\":\"80\"}");
  (match Spec.parse_string "{\"schema_version\":8,\"goal\":null,\"claims\":[],\"environment\":\"nix develop -c\"}" with
   | Ok parsed -> check "a declared environment is accepted" (parsed.environment = Some "nix develop -c")
   | Error error -> failwith error);
  (match Spec.parse_string
     (Printf.sprintf "{\"schema_version\":8,\"goal\":null,\"claims\":[],\"environment\":\"%s\"}"
        (String.make 512 'x'))
   with
   | Ok parsed -> check "an environment of the allowed length is accepted" (parsed.environment <> None)
   | Error error -> failwith error);
  let with_environment value =
    Spec.parse_string (Printf.sprintf "{\"schema_version\":8,\"goal\":null,\"claims\":[],\"environment\":%s}" value)
  in
  expect_error "an empty environment is rejected" (with_environment "\"\"");
  expect_error "a line break in the environment is rejected" (with_environment "\"nix develop\\nc\"");
  expect_error "a carriage return in the environment is rejected" (with_environment "\"nix develop\\rc\"");
  expect_error "an environment that is not a string is rejected" (with_environment "5");
  expect_error "an environment that is a list is rejected" (with_environment "[]");
  expect_error "an overlong environment is rejected"
    (with_environment (Printf.sprintf "\"%s\"" (String.make 513 'x')));
  (match Spec.parse_string (Yojson.Safe.pretty_to_string (Spec.to_json { spec with environment = Some "nix develop -c" })) with
   | Ok parsed -> check "the environment survives the codec" (parsed.environment = Some "nix develop -c")
   | Error error -> failwith error);
  (match Spec.parse_string (Yojson.Safe.pretty_to_string (Spec.to_json spec)) with
   | Ok parsed -> check "a specification without an environment keeps it absent" (parsed.environment = None)
   | Error error -> failwith error);
  (* A claim may declare its own environment. The rule is the rule of the
     specification: a non-empty single line of at most 512 characters. *)
  let claim_with_environment value =
    `Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
             "risk", `String "medium"; "archived", `Bool false;
             "requirements", `List [ `Assoc [ "kind", `String "verifier"; "spec", `String "true" ] ];
             "falsifier", `String "x"; "register", `String "fact"; "environment", value ]
  in
  (match Spec.claim_of_json (claim_with_environment (`String "nix develop -c")) with
   | Ok parsed -> check "a claim may declare its own environment" (parsed.environment = Some "nix develop -c")
   | Error error -> failwith error);
  (match Spec.claim_of_json (claim_with_environment (`Null)) with
   | Ok parsed -> check "a claim without a declared environment keeps it absent" (parsed.environment = None)
   | Error error -> failwith error);
  (match Spec.claim_of_json
     (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
               "risk", `String "medium"; "archived", `Bool false;
               "requirements", `List [ `Assoc [ "kind", `String "verifier"; "spec", `String "true" ] ];
               "falsifier", `String "x"; "register", `String "fact" ]) with
   | Ok parsed -> check "a claim without the field is still accepted" (parsed.environment = None)
   | Error error -> failwith error);
  expect_error "an empty claim environment is rejected" (Spec.claim_of_json (claim_with_environment (`String "")));
  expect_error "a line break in the claim environment is rejected"
    (Spec.claim_of_json (claim_with_environment (`String "nix develop\nc")));
  expect_error "a carriage return in the claim environment is rejected"
    (Spec.claim_of_json (claim_with_environment (`String "nix develop\rc")));
  expect_error "a claim environment that is not a string is rejected"
    (Spec.claim_of_json (claim_with_environment (`Int 5)));
  expect_error "a claim environment that is a list is rejected"
    (Spec.claim_of_json (claim_with_environment (`List [])));
  expect_error "an overlong claim environment is rejected"
    (Spec.claim_of_json (claim_with_environment (`String (String.make 513 'x'))));
  (match Spec.claim_of_json (claim_with_environment (`String (String.make 512 'x'))) with
   | Ok parsed -> check "a claim environment of the allowed length is accepted" (parsed.environment <> None)
   | Error error -> failwith error);
  (match Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                      "risk", `String "high"; "archived", `Bool true;
                                      "risks", `List [ `String "security"; `String "migration" ];
                                      "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]) with
   | Ok parsed ->
       check "risk, status, and risks survive the codec"
         (parsed.risk = High && parsed.status = Archived
         && parsed.risks = [ "security"; "migration" ])
   | Error error -> failwith error);
  (match Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                      "risk", `String "high"; "status", `String "dormant"; "archived", `Bool false;
                                      "risks", `List [ `String "security" ];
                                      "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]) with
   | Ok parsed ->
       check "a dormant claim survives the codec" (parsed.status = Dormant)
   | Error error -> failwith error);
  expect_error "status and archived cannot disagree"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "high"; "status", `String "archived"; "archived", `Bool false;
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  expect_error "archived and status cannot disagree"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "high"; "status", `String "active"; "archived", `Bool true;
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  expect_error "an unsupported status is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "high"; "status", `String "invented"; "archived", `Bool false;
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  (match Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                      "risk", `String "medium"; "archived", `Bool false;
                                      "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]) with
   | Ok parsed -> check "missing risks default to unclassified" (parsed.risks = [])
   | Error error -> failwith error);
  expect_error "an empty risk entry is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "low"; "archived", `Bool false;
                                  "risks", `List [ `String "" ];
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  expect_error "a control character in a risk entry is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "low"; "archived", `Bool false;
                                  "risks", `List [ `String "security\n" ];
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  expect_error "an overlong risk entry is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "low"; "archived", `Bool false;
                                  "risks", `List [ `String (String.make 129 'x') ];
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  expect_error "an unknown risk is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "invented"; "archived", `Bool false;
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  expect_error "an archived field that is not a boolean is rejected"
    (Spec.claim_of_json (`Assoc [ "id", `String "x"; "text", `String "x"; "scope", `List [];
                                  "risk", `String "low"; "archived", `Int 1;
                                  "requirements", `List []; "falsifier", `String "x"; "register", `String "fact" ]));
  (* A claim without the field stays absent in the written specification, so an
     existing specification is not broken by the new field. *)
  check "a claim without an environment does not add the field"
    (match Spec.claim_to_json claim with
     | `Assoc fields -> not (List.mem_assoc "environment" fields)
     | _ -> false);
  let own = { claim with environment = Some "nix develop -c" } in
  (match Spec.parse_string (Yojson.Safe.pretty_to_string (Spec.to_json { spec with claims = [ own ] })) with
   | Ok parsed ->
       check "the environment of a claim survives the codec"
         (List.length parsed.claims = 1 && (List.hd parsed.claims).environment = Some "nix develop -c")
   | Error error -> failwith error);
  (match Spec.parse_string (Yojson.Safe.pretty_to_string (Spec.to_json { spec with claims = [ claim ] })) with
   | Ok parsed ->
       check "a claim without an environment keeps it absent after the codec"
         (List.length parsed.claims = 1 && (List.hd parsed.claims).environment = None)
   | Error error -> failwith error);
  (* The dead fields of the previous version are gone from the claim. The codec
     of this version does not accept them: a field the method does not read is
     a field that would hide a change of the method. *)
  let dead_field name =
    `Assoc
      [ "id", `String "x"; "text", `String "x"; "scope", `List [];
        "risk", `String "medium"; "archived", `Bool false;
        "requirements", `List [ `Assoc [ "kind", `String "verifier"; "spec", `String "true" ] ];
        "falsifier", `String "x"; "register", `String "fact"; name, `String "value" ]
  in
  List.iter
    (fun name ->
      expect_error ("a claim with the field " ^ name ^ " is rejected as an unknown field")
        (Spec.claim_of_json (dead_field name)))
    [ "kind"; "phase"; "review_on" ];
  expect_error "a waiver with the field review_on is rejected as an unknown field"
    (Spec.waiver_of_json
       (`Assoc
          [ "gap", `String "x"; "scope", `List []; "issuer", `String "owner";
            "issued_at", `Int 1; "expires_at", `Int 2; "reason", `String "temporary";
            "compensating_controls", `List []; "recovery", `String "rerun";
            "review_on", `List [] ]));
  check "the claim of this version carries none of the dead fields"
    (match Spec.claim_to_json claim with
     | `Assoc fields ->
         not (List.mem_assoc "kind" fields)
         && not (List.mem_assoc "phase" fields)
         && not (List.mem_assoc "review_on" fields)
     | _ -> false);
  (* A specification of the previous version is not read by the codec of this
     one, and the reader of the previous version is the only one that reads
     it. *)
  expect_error "an unsupported older specification is rejected"
    (Spec.parse_string "{\"schema_version\":6,\"goal\":null,\"claims\":[]}");
  check "the version of an unsupported older specification is read"
    (Spec.version_of_string "{\"schema_version\":6,\"goal\":null,\"claims\":[]}" = Ok 6);
  let previous =
    "{\"schema_version\":7,\"goal\":null,\"claims\":[{\"id\":\"x\",\"text\":\"x\",\"scope\":[],\
     \"owner\":null,\"risk\":\"medium\",\"archived\":false,\
     \"requirements\":[{\"kind\":\"verifier\",\"spec\":\"true\"}],\"falsifier\":\"x\",\
     \"register\":\"fact\"}]}"
  in
  expect_error "the codec of this version does not read a claim of the previous version"
    (Spec.parse_string previous);
  (match Migration.read_spec previous with
   | Ok parsed ->
       check "the reader of the previous version reads the claim"
         (List.length parsed.claims = 1 && (List.hd parsed.claims).id = "x")
   | Error error -> failwith error);
  check "the reader of the previous version rewrites the version"
    (Spec.version_of_string (Yojson.Safe.pretty_to_string (Spec.to_json spec)) = Ok 8);
  (* Attribution is declared as a pair and survives the codec. *)
  let attributed =
    { claim with catches = Some "expected becomes broken";
                 control_twin = Some "printf expected > subject.txt" }
  in
  let encoded_claim = Spec.claim_to_json attributed in
  (match Spec.claim_of_json encoded_claim with
   | Ok parsed ->
       check "catches and control_twin survive the codec"
         (parsed.catches = Some "expected becomes broken"
         && parsed.control_twin = Some "printf expected > subject.txt")
   | Error error -> failwith error);
  expect_error "catches without a twin is rejected"
    (Spec.claim_of_json (update "catches" (fun _ -> `String "broken") (Spec.claim_to_json claim)));
  expect_error "a twin without catches is rejected"
    (Spec.claim_of_json (update "control_twin" (fun _ -> `String "true") (Spec.claim_to_json claim)));
  expect_error "an empty catches class is rejected"
    (Spec.claim_of_json (update "catches" (fun _ -> `String "") encoded_claim));
  expect_error "a line break in catches is rejected"
    (Spec.claim_of_json (update "catches" (fun _ -> `String "broken\n") encoded_claim));

  let encoded_evidence = Evidence.to_json (Helpers.evidence claim) in
  (match Evidence.of_json encoded_evidence with
   | Ok parsed -> check "evidence keeps twin reach absent by default" (parsed.twin_reach = None)
   | Error error -> failwith error);
  let with_twin = update "twin_reach" (fun _ -> `String "neighbour") encoded_evidence in
  (match Evidence.of_json with_twin with
   | Ok parsed -> check "twin reach survives the codec" (parsed.twin_reach = Some "neighbour")
   | Error error -> failwith error);

  print_endline "spec-format: PASS"
