open Helpers

let text_field' name item =
  match field name item with Some (`String value) -> value | _ -> ""

let () =
  with_repo (fun root ->
      expect root "init" 0;
      write root "subject.txt" "expected\n";
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      expect root
        "add sample \"the subject is expected\" subject.txt \"not expected\" fact \
         --requirement \"verifier:grep -q expected subject.txt\" \
         --control \"printf broken > subject.txt\"" 0;
      ignore
        (Process.run ~root
           "git add spec.json subject.txt && git -c user.name=Test -c user.email=test@example.invalid commit -qm baseline");
      (* A tree that matches the last commit has no definition delta. *)
      let before = run root "context" in
      check "the context of a matching tree reports no definition changes"
        (before.code = 0
         &&
         match field "definition_changes" (Yojson.Safe.from_string before.stdout) with
         | Some (`List []) -> true
         | _ -> false);
      (* An amendment moves the definition digest; the delta names the field
         that actually changed, so the owner re-decides the real change. *)
      expect root "amend sample --risk high --by owner --reason tighten the gate" 0;
      let after = run root "context" in
      let changes =
        match field "definition_changes" (Yojson.Safe.from_string after.stdout) with
        | Some (`List items) -> items
        | _ -> []
      in
      check "the context names the amended claim"
        (match changes with item :: _ -> text_field' "id" item = "sample" | [] -> false);
      check "the delta names the field with its was and now"
        (match changes with
         | item :: _ -> (
           match field "fields" item with
           | Some (`List (entry :: _)) ->
               text_field' "field" entry = "risk"
               && text_field' "was" entry = "medium"
               && text_field' "now" entry = "high"
           | _ -> false)
         | [] -> false);
      print_endline "context-delta: PASS")
