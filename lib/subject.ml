open Domain

(* The digests of the subject: what the claim says and what its checks are.
   The declared environment is a prefix of the check and of the control, so
   it belongs to the digest of the check. *)

let digest_string text = Digestif.SHA256.(to_hex (digest_string text))

let rec requirement_repr = function
  | Verifier command -> "verifier:" ^ command
  | Review { authority; minimum_independence } ->
      "review:" ^ authority ^ ":" ^ independence_to_string minimum_independence
  | All requirements -> "all(" ^ String.concat ";" (List.map requirement_repr requirements) ^ ")"
  | Any requirements -> "any(" ^ String.concat ";" (List.map requirement_repr requirements) ^ ")"

let rec verifier_commands = function
  | Verifier command -> [ command ]
  | Review _ -> []
  | All requirements | Any requirements -> List.concat_map verifier_commands requirements

let definition_digest c =
  let source =
    match c.source with
    | None -> []
    | Some s ->
        let review =
          match s.review with
          | None -> [ ""; ""; "0"; "" ]
          | Some r -> [ r.by; r.reason; string_of_int r.at; r.previous_digest ]
        in
        [ source_kind_to_string s.kind; s.path; Option.value ~default:"" s.section; s.digest ] @ review
  in
  let artifact = match c.artifact with
    | None -> [] | Some a -> [ "artifact"; a.path; a.digest ] in
  let requirements = List.map requirement_repr c.requirements |> List.sort_uniq String.compare in
  [ c.id; c.text; String.concat "," c.scope; Option.value ~default:"" c.owner;
    String.concat ";" requirements; c.falsifier; register_to_string c.register;
    risk_to_string c.risk; lifecycle_to_string c.status;
    String.concat "," (claim_risks c); Option.value ~default:"" c.catches ]
  @ source
  @ artifact
  |> String.concat "\n"
  |> digest_string

let verifier_digest c =
  let commands = List.concat_map verifier_commands c.requirements in
  let environment = match c.environment with None -> [] | Some value -> [ "environment=" ^ value ] in
  String.concat "\n" (environment @ commands @ Option.to_list c.control @ Option.to_list c.control_twin)
  |> digest_string
