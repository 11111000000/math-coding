open Helpers
open Domain

let expect_error label json =
  match Spec.claim_of_json json with
  | Ok _ -> failwith label
  | Error _ -> ()

(* An external artifact is a subject when the claim declares its bytes and a
   copy-local road. The verifier and control both use that road, the control
   can break the artifact without touching the original, and the evidence
   binds to the repository scope together with the artifact digest. *)

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "the artifact answers its declared bytes" subject.txt owner|} 0;
      write root "subject.txt" "expected\n";
      let artifact = Filename.concat root "artifact.bin" in
      write root "artifact.bin" "artifact-expected\n";
      let digest =
        match Artifact.digest_of_path artifact with
        | Ok digest -> digest
        | Error error -> failwith error
      in
      let command =
        Printf.sprintf
          {|add artifact "the declared artifact is expected" subject.txt "the artifact is broken" fact --requirement 'verifier:grep -q artifact-expected "$MATHC_ARTIFACT"' --control 'printf artifact-broken > "$MATHC_ARTIFACT"' --risk high --artifact %s|}
          (Filename.quote artifact)
      in
      expect root command 0;
      let spec =
        match Spec.parse_string (Io.read_file (Filename.concat root "spec.json")) with
        | Ok spec -> spec
        | Error error -> failwith error
      in
      (match spec.claims with
       | [ claim ] -> (
           match claim.artifact with
           | Some artifact -> check "the declaration carries the artifact digest" (artifact.digest = digest)
           | None -> failwith "the claim lost its artifact")
       | _ -> failwith "the fixture lost its claim");
      expect root "run" 0;
      check "the original artifact is untouched"
        (Io.read_file artifact = "artifact-expected\n");
      let expected =
        Artifact.composite
          (Git.digest_of_scope root ~scope:[ "subject.txt" ])
          (Some digest)
      in
      (match Trail.read_latest root with
       | Ok journal -> (
           match journal.Trail.records with
           | [ evidence ] ->
               check "the evidence binds scope and artifact"
                 (evidence.materials_digest = Option.value ~default:"absent" expected
                 && evidence.control_reach = Some "subject")
           | records -> failwith (Printf.sprintf "the fixture has %d evidence record(s)" (List.length records)))
       | Error error -> failwith error);
      (* A change after the declaration is not accepted as the named subject. *)
      write root "artifact.bin" "artifact-broken\n";
      let refusal = run root "run" in
      check "a changed artifact is refused at the door" (refusal.code = 2);
      check "the refusal names the digest" (contains refusal.stderr "does not answer its digest"));
  print_endline "artifact-subject: PASS"

let () =
  let claim_with_artifact json =
    `Assoc
      [ "id", `String "x"; "text", `String "x"; "scope", `List [ `String "subject.txt" ];
        "risk", `String "high"; "archived", `Bool false;
        "requirements", `List [ `Assoc [ "kind", `String "verifier"; "spec", `String "true" ] ];
        "falsifier", `String "x"; "register", `String "fact";
        "control", `String "true"; "artifact", json ]
  in
  let digest = String.make 64 'a' in
  (match Spec.claim_of_json (claim_with_artifact (`Assoc [ "path", `String "/tmp/artifact"; "digest", `String digest ])) with
   | Ok claim -> (
       match claim.artifact with
       | Some artifact -> check "the codec carries the artifact" (artifact.path = "/tmp/artifact" && artifact.digest = digest)
       | None -> failwith "the codec lost the artifact")
   | Error error -> failwith error);
  (match Spec.claim_of_json (claim_with_artifact `Null) with
   | Ok claim -> check "the artifact is optional" (claim.artifact = None)
   | Error error -> failwith error);
  expect_error "a short artifact digest is rejected"
    (claim_with_artifact (`Assoc [ "path", `String "/tmp/artifact"; "digest", `String "abc" ]));
  print_endline "artifact-codec: PASS"
