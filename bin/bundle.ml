open Domain

let fail code message = Printf.eprintf "mathc: %s\n" message; exit code

type parsed = {
  spec : spec;
  evidence : evidence list;
}

type merge_plan = {
  records : evidence list;
  imported : int;
  unknown_claims : int;
  unknown_requirements : int;
  duplicates : int;
  superseded : int;
}

let read_evidence items =
  let rec loop acc = function
    | [] -> Ok (List.rev acc)
    | item :: rest -> (
        match Evidence.of_json item with
        | Ok record -> loop (record :: acc) rest
        | Error error -> Error error)
  in
  loop [] items

let parse path =
  let text = Io.read_file path in
  match Yojson.Safe.from_string text with
  | exception Yojson.Json_error error -> Error ("the bundle is not readable: " ^ error)
  | `Assoc fields -> (
      let version = match List.assoc_opt "schema_version" fields with Some (`Int value) -> value | _ -> 0 in
      if version <> Spec.version then Error "the bundle is not of the version of this method"
      else
        let spec_json = match List.assoc_opt "spec" fields with Some value -> value | None -> `Null in
        let evidence_json = match List.assoc_opt "evidence" fields with Some (`List items) -> items | _ -> [] in
        match Spec.parse_json spec_json with
        | Error error -> Error ("the bundle specification is not readable: " ^ error)
        | Ok spec -> (
            match read_evidence evidence_json with
            | Error error -> Error ("the bundle evidence is not readable: " ^ error)
            | Ok evidence -> Ok { spec; evidence }))
  | _ -> Error "the bundle is not an object"

let export root path =
  match Project.load_spec root with
  | Ok spec -> (
      match Trail.read root with
      | Error error -> fail Exit_code.internal_failure error
      | Ok journal ->
          let json =
            `Assoc
              [ "schema_version", `Int Spec.version;
                "spec", Spec.to_json spec;
                "evidence", `List (List.map (fun record -> Evidence.to_json record) journal.records);
                "generated_at", `Int (Execution.now ()) ]
          in
          Io.write_atomic path (Yojson.Safe.pretty_to_string json ^ "\n");
          Printf.printf "bundle written: %s\n" path;
          0)
  | Error error -> fail (if Sys.file_exists (Project.spec_path root) then Exit_code.internal_failure else Exit_code.vacant) error

let import_bundle root parsed =
  Project.save_spec root parsed.spec;
  Trail.write root parsed.evidence;
  Printf.printf "bundle imported: %d record(s)\n" (List.length parsed.evidence);
  0

let same_binding left right =
  left.claim_id = right.claim_id && left.requirement = right.requirement

let plan_merge spec existing records =
  let rec walk acc imported unknown_claims unknown_requirements duplicates superseded = function
    | [] ->
        Ok
          { records = List.rev acc; imported; unknown_claims; unknown_requirements; duplicates;
            superseded }
    | record :: rest -> (
        match List.find_opt (fun (claim : claim) -> claim.id = record.claim_id) spec.claims with
        | None ->
            walk acc imported (unknown_claims + 1) unknown_requirements duplicates superseded rest
        | Some claim when not (List.mem record.requirement claim.requirements) ->
            walk acc imported unknown_claims (unknown_requirements + 1) duplicates superseded rest
        | Some _ when List.exists (fun current -> current = record) (existing @ acc) ->
            walk acc imported unknown_claims unknown_requirements (duplicates + 1) superseded rest
        | Some _ when List.exists (fun current -> same_binding current record && current.issued_at > record.issued_at) (existing @ acc) ->
            walk acc imported unknown_claims unknown_requirements duplicates (superseded + 1) rest
        | Some _ when List.exists (fun current -> same_binding current record && current.issued_at = record.issued_at) (existing @ acc) ->
            Error "the bundle conflicts with a record of the same binding and time"
        | Some _ ->
            walk (record :: acc) (imported + 1) unknown_claims unknown_requirements duplicates superseded rest)
  in
  walk [] 0 0 0 0 0 records

let merge_bundle root parsed =
  match Project.load_spec root, Trail.read root with
  | Error error, _ -> fail (if Sys.file_exists (Project.spec_path root) then Exit_code.internal_failure else Exit_code.vacant) error
  | _, Error error -> fail Exit_code.internal_failure error
  | Ok spec, Ok journal when journal.damaged <> [] ->
      fail Exit_code.usage "the evidence trail is not whole: merge into a whole trail"
  | Ok spec, Ok journal ->
      match plan_merge spec journal.records parsed.evidence with
      | Error error -> fail Exit_code.usage error
      | Ok plan ->
          List.iter (Trail.append root) plan.records;
          Printf.printf "bundle merged: %d record(s)\n" plan.imported;
          Printf.printf
            "skipped: %d unknown claim(s), %d unknown requirement(s), %d duplicate(s), %d superseded record(s)\n"
            plan.unknown_claims plan.unknown_requirements plan.duplicates plan.superseded;
          0

let run root path ~import ~merge =
  if import && merge then fail Exit_code.usage "choose one bundle mode: --import or --merge"
  else if not import && not merge then export root path
  else
    match parse path with
    | Error error -> fail Exit_code.usage error
    | Ok parsed ->
        if import then import_bundle root parsed
        else merge_bundle root parsed
