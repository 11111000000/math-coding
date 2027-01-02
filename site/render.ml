open Domain

type labels = {
  lang : string;
  verifier : string;
  falsifier_word : string;
  control_word : string;
  register_word : string;
  claims_word : string;
  uncovered : string;
  verdict_word : string;
  scope_word : string;
  source_word : string;
  evidence_word : string;
  history : string;
  no_evidence : string;
  observations : string;
  candidate_tree_word : string;
  materials_word : string;
  definition_word : string;
  verifier_digest_word : string;
  environment_word : string;
  tool_word : string;
  producer_word : string;
  independence_word : string;
  outcome_word : string;
  issued_at_word : string;
  valid_until_word : string;
  control_reach_word : string;
  requirement_word : string;
  map_tool_before : string;
  map_tool_after : string;
  reasons_heading : string;
  reason_clauses : (string * string) list;
}

(* The clause of every reason the map can name. The vocabulary itself is not
   written here: it is the table of the tool, so a reason the tool prints and a
   reason the legend does not explain cannot drift apart. *)
let reason_clauses_en =
  [ "current", "fresh evidence and a passed check";
    "never-checked", "no evidence has been recorded for this claim yet";
    "source-changed", "the linked source changed after the evidence was recorded";
    "materials-changed", "the materials of the subject changed";
    "definition-changed", "the definition of the claim changed";
    "verifier-changed", "the verifier that produced the evidence changed";
    "environment-changed", "the environment of the run changed";
    "expired", "the validity window of the evidence has passed";
    "not-run", "the check did not start";
    "inconclusive", "the observation is indeterminate";
    "infrastructure-error", "the run failed for infrastructural reasons";
    "refuted", "the check rejected the claim";
    "waived", "an accepted risk is in force";
    "tool-changed", "the tool that wrote the evidence is not the tool that reads it";
    "copy-failed", "the check could not run in the copy of the control";
    "observed", "the check passed without a negative control, so the claim is observed and not held" ]

let reason_clauses_ru =
  [ "current", "свежее доказательство и пройденная проверка";
    "never-checked", "доказательств для этого обязательства ещё нет";
    "source-changed", "связанный источник изменился после записи доказательства";
    "materials-changed", "материалы предмета изменились";
    "definition-changed", "определение обязательства изменилось";
    "verifier-changed", "проверка, записавшая доказательство, изменилась";
    "environment-changed", "среда прогона изменилась";
    "expired", "срок действия доказательства истёк";
    "not-run", "проверка не началась";
    "inconclusive", "наблюдение неопределённо";
    "infrastructure-error", "прогон упал по инфраструктурным причинам";
    "refuted", "проверка отвергла обязательство";
    "waived", "действует принятый риск";
    "tool-changed", "инструмент, записавший доказательство, не тот, который читает";
    "copy-failed", "проверка не прошла в копии контроля";
    "observed", "проверка прошла без отрицательного контроля — утверждение наблюдается, а не держится" ]

let labels_en = {
  lang = "en";
  verifier = "verifier";
  falsifier_word = "falsifier";
  control_word = "control";
  register_word = "register";
  claims_word = "claims";
  uncovered = "uncovered files";
  verdict_word = "verdict";
  scope_word = "scope";
  source_word = "source";
  evidence_word = "evidence";
  history = "history";
  no_evidence = "no evidence has been recorded for this claim yet";
  observations = "observations";
  candidate_tree_word = "candidate tree";
  materials_word = "materials digest";
  definition_word = "definition digest";
  verifier_digest_word = "verifier digest";
  environment_word = "environment";
  tool_word = "tool";
  producer_word = "producer";
  independence_word = "independence";
  outcome_word = "outcome";
  issued_at_word = "issued at";
  valid_until_word = "valid until";
  control_reach_word = "control reach";
  requirement_word = "requirement";
  map_tool_before = "The map above was computed by the tool";
  map_tool_after = ".";
  reasons_heading = "What the reasons of the map mean";
  reason_clauses = reason_clauses_en;
}

let labels_ru = {
  lang = "ru";
  verifier = "проверка";
  falsifier_word = "опровержитель";
  control_word = "контроль";
  register_word = "регистр";
  claims_word = "обязательств";
  uncovered = "непокрытых файлов";
  verdict_word = "вердикт";
  scope_word = "область";
  source_word = "источник";
  evidence_word = "доказательство";
  history = "история";
  no_evidence = "доказательств для этого обязательства ещё нет";
  observations = "наблюдений";
  candidate_tree_word = "ревизия-кандидат";
  materials_word = "digest материалов";
  definition_word = "digest определения";
  verifier_digest_word = "digest проверки";
  environment_word = "среда";
  tool_word = "инструмент";
  producer_word = "производитель";
  independence_word = "независимость";
  outcome_word = "исход";
  issued_at_word = "выдано";
  valid_until_word = "действует до";
  control_reach_word = "контроль достиг";
  requirement_word = "условие подтверждения";
  map_tool_before = "Карту выше вычислил инструмент";
  map_tool_after = ".";
  reasons_heading = "Что значат причины карты";
  reason_clauses = reason_clauses_ru;
}

let escape text =
  let buffer = Buffer.create (String.length text) in
  String.iter
    (fun ch ->
      match ch with
      | '&' -> Buffer.add_string buffer "&amp;"
      | '<' -> Buffer.add_string buffer "&lt;"
      | '>' -> Buffer.add_string buffer "&gt;"
      | '"' -> Buffer.add_string buffer "&quot;"
      | '\'' -> Buffer.add_string buffer "&#39;"
      | _ -> Buffer.add_char buffer ch)
    text;
  Buffer.contents buffer

let index_of_sub needle text =
  let limit = String.length text - String.length needle in
  let rec scan i =
    if i > limit then None
    else if String.sub text i (String.length needle) = needle then Some i
    else scan (i + 1)
  in
  scan 0

let contains needle text =
  match index_of_sub needle text with
  | Some _ -> true
  | None -> false

let replace_marker marker replacement text =
  match index_of_sub marker text with
  | None -> text
  | Some at ->
      String.sub text 0 at ^ replacement
      ^ String.sub text (at + String.length marker)
          (String.length text - at - String.length marker)

let rec replace_all marker replacement text =
  match index_of_sub marker text with
  | None -> text
  | Some at ->
      replace_all marker replacement
        (String.sub text 0 at ^ replacement
        ^ String.sub text (at + String.length marker)
            (String.length text - at - String.length marker))

(* What the site knows about its own build. None of it is written into a
   page by hand: the format is the version of the specification the tool
   reads, the tool is the line `mathc --version` prints, and the journal is
   the directory the tool itself writes the evidence into. A page that
   names a version reads it from here, so it cannot name a version the
   build does not have. *)
type versions = { format : string; tool : string; journal : string }

(* The journal of the project, relative to its root. The path is the one
   the tool names when it writes the evidence: the site never carries a
   directory of its own. *)
let journal_dir root =
  let root =
    if String.length root > 1 && String.ends_with ~suffix:"/" root then
      String.sub root 0 (String.length root - 1)
    else root
  in
  let directory = Filename.dirname (Trail.path root) in
  let relative =
    String.sub directory (String.length root)
      (String.length directory - String.length root)
  in
  let relative =
    if String.length relative > 0 && relative.[0] = '/' then
      String.sub relative 1 (String.length relative - 1)
    else relative
  in
  "." ^ relative

let versions_of root tool =
  { format = string_of_int Spec.version; tool; journal = journal_dir root }

(* Every marker of the build is replaced everywhere it stands. *)
let stamp (versions : versions) page =
  page
  |> replace_all "@FORMAT_VERSION@" versions.format
  |> replace_all "@TOOL_VERSION@" versions.tool
  |> replace_all "@JOURNAL_DIR@" versions.journal

(* The map is produced by the command line tool. The site renders that
   document and never computes a state of its own, so the published page
   cannot disagree with the tool. *)
type map = {
  verdict : string;
  states : (string * string) list;
  uncovered : int;
  (* The fingerprint of the tool: the class of the build and its fingerprint.
     The binary is not part of the environment fingerprint, so the tool is
     read from its own field and never from the environment. *)
  tool : (string * string) option;
}

let pill_class = function
  | "holds" -> "v-holds"
  | "refuted" -> "v-refuted"
  | "outdated" -> "v-outdated"
  | "waived" -> "v-waived"
  | "observed" -> "v-observed"
  | "inconclusive" -> "v-inconclusive"
  | "never-checked" -> "v-never-checked"
  | "vacant" -> "v-vacant"
  | "green" -> "v-green"
  | "red" -> "v-red"
  | _ -> "v-unknown"

let read_map path =
  match Yojson.Safe.from_file path with
  | exception Yojson.Json_error message ->
      failwith ("the map is not readable JSON: " ^ message)
  | json -> (
      match json with
      | `Assoc fields -> (
          (* The site renders the map of this version of the method. A map of
             another version is not a map with fewer fields: it is a document
             the site cannot read, and it says so instead of rendering an
             empty page. *)
          let schema =
            match List.assoc_opt "schema_version" fields with
            | Some (`Int version) -> version
            | _ -> failwith "the map does not declare the version of its schema"
          in
          if schema <> Spec.version then
            failwith
              (Printf.sprintf "the map declares the schema version %d, the site reads the version %d"
                 schema Spec.version);
          let verdict =
            match List.assoc_opt "verdict" fields with
            | Some (`String value) -> value
            | _ -> failwith "the map does not declare a verdict"
          in
          let states =
            match List.assoc_opt "states" fields with
            | Some (`List items) ->
                List.map
                  (fun item ->
                    match item with
                    | `Assoc pairs -> (
                        match
                          List.assoc_opt "id" pairs,
                          List.assoc_opt "state" pairs
                        with
                        | Some (`String id), Some (`String state) ->
                            (id, state)
                        | _ ->
                            failwith
                              "the map has a state entry without an id and a state")
                    | _ ->
                        failwith
                          "the map has a state entry that is not an object")
                  items
            | _ -> failwith "the map does not declare the states of its claims"
          in
          let uncovered =
            match List.assoc_opt "uncovered" fields with
            | Some (`List items) -> List.length items
            | _ -> failwith "the map does not declare the uncovered files"
          in
          let tool =
            match List.assoc_opt "tool" fields with
            | Some (`Assoc pairs) ->
                let field_text name =
                  match List.assoc_opt name pairs with
                  | Some (`String value) -> value
                  | _ -> ""
                in
                Some (field_text "class", field_text "fingerprint")
            | _ -> None
          in
          { verdict; states; uncovered; tool })
      | _ -> failwith "the map is not a JSON object")

let state_of states id =
  match List.assoc_opt id states with
  | Some state -> state
  | None -> "unknown"

let rec verifier_command = function
  | [] -> ""
  | Verifier command :: _ -> command
  | All requirements :: rest ->
      let found = verifier_command requirements in
      if found = "" then verifier_command rest else found
  | Any requirements :: rest ->
      let found = verifier_command requirements in
      if found = "" then verifier_command rest else found
  | _ :: rest -> verifier_command rest

let claim_path labels id =
  if labels.lang = "ru" then Printf.sprintf "claims/%s.ru.html" id
  else Printf.sprintf "claims/%s.html" id

let claim_fragment labels states claim =
  let state = state_of states claim.id in
  let details =
    [Printf.sprintf "<dt>%s</dt><dd><code>%s</code></dd>"
       (escape labels.verifier) (escape (verifier_command claim.requirements))]
    @ [Printf.sprintf "<dt>%s</dt><dd>%s</dd>" (escape labels.falsifier_word)
         (escape claim.falsifier)]
    @ (match claim.control with
      | Some control ->
          [Printf.sprintf "<dt>%s</dt><dd><code>%s</code></dd>"
             (escape labels.control_word) (escape control)]
      | None -> [])
    @ [Printf.sprintf "<dt>%s</dt><dd>%s</dd>" (escape labels.register_word)
         (escape (register_to_string claim.register))]
  in
  Printf.sprintf
    "<article class=\"claim\" id=\"%s\">\n\
     <header><a class=\"claim-link\" href=\"%s\"><code class=\"claim-id\">%s</code></a>\n\
     <span class=\"v-pill %s\">%s</span></header>\n\
     <p class=\"claim-text\">%s</p>\n\
     <dl>%s</dl>\n\
     </article>"
    (escape claim.id) (escape (claim_path labels claim.id)) (escape claim.id)
    (pill_class state) (escape state) (escape claim.text)
    (String.concat "" details)

let count_state states wanted =
  List.length (List.filter (fun (_, state) -> state = wanted) states)

let clause_of labels token =
  match List.assoc_opt token labels.reason_clauses with
  | Some clause -> clause
  | None ->
      failwith
        (Printf.sprintf "the site has no clause for the reason %s" token)

(* The legend of the reasons. The map prints the reason in words beside the
   state it explains, so the legend names the same words and the token that
   the machine map carries. *)
let reasons_legend labels =
  let items =
    List.map
      (fun (token, reason) ->
        Printf.sprintf "<dt><code>%s</code></dt><dd>%s &mdash; %s</dd>"
          (escape token) (escape (Verdict.reason_to_words reason))
          (escape (clause_of labels token)))
      Verdict.reason_tokens
  in
  Printf.sprintf
    "<aside class=\"law\">\n<h3>%s</h3>\n<dl class=\"evidence\">%s</dl>\n</aside>"
    (escape labels.reasons_heading) (String.concat "" items)

let fragment labels map claims =
  (* The tool that produced the map is named under it: the reader has to know
     which build computed the states, and the map carries that name itself. *)
  let tool_line =
    match map.tool with
    | None -> []
    | Some (class_, fingerprint) ->
        [ Printf.sprintf
            "<p class=\"muted\"><span>%s: %s &middot; <code>%s</code></span></p>"
            (escape labels.map_tool_before) (escape class_)
            (escape fingerprint) ]
  in
  let summary =
    [Printf.sprintf "<span>%s: <span class=\"v-pill %s\">%s</span></span>"
       (escape labels.verdict_word) (pill_class map.verdict) (escape map.verdict)]
    @ List.concat_map
        (fun state ->
          let count = count_state map.states state in
          if count = 0 then []
          else
            [Printf.sprintf
               "<span><span class=\"v-pill %s\">%s</span> &times;%d</span>"
               (pill_class state) (escape state) count])
        [ "holds"; "refuted"; "inconclusive"; "outdated"; "never-checked";
          "observed"; "waived" ]
    @ [Printf.sprintf "<span>%d %s &middot; %d %s</span>" (List.length claims)
         (escape labels.claims_word) map.uncovered (escape labels.uncovered)]
  in
  String.concat "\n"
    ("<div class=\"map-summary\">" :: summary
    @ ["</div>"]
    @ tool_line
    @ ["<div class=\"claims-grid\">"]
    @ List.map (claim_fragment labels map.states) claims
    @ ["</div>"; reasons_legend labels])

let timestamp seconds =
  let tm = Unix.gmtime (float_of_int seconds) in
  Printf.sprintf "%04d-%02d-%02d %02d:%02d UTC" (tm.tm_year + 1900)
    (tm.tm_mon + 1) tm.tm_mday tm.tm_hour tm.tm_min

let outcome_color = function
  | Pass -> "#2f7a3a"
  | Fail -> "#9a2929"
  | Inconclusive -> "#b07a1a"
  | Infrastructure_error -> "#6f4a9e"
  | Not_run -> "#8a8a8a"

let read_trail root =
  match Trail.read root with
  | Ok journal -> journal.Trail.records
  | Error message -> failwith message

let evidence_of id trail =
  trail
  |> List.filter (fun (record : evidence) -> record.claim_id = id)
  |> List.sort (fun (a : evidence) (b : evidence) -> compare a.issued_at b.issued_at)

let history_svg records =
  let shown = if List.length records > 40 then
      List.filteri (fun index _ -> index >= List.length records - 40) records
    else records in
  let count = List.length shown in
  if count = 0 then ""
  else
    let width = 20 + count * 16 in
    let segments =
      shown
      |> List.mapi (fun index (record : evidence) ->
             let x = 10 + index * 16 in
             Printf.sprintf
               "<rect x=\"%d\" y=\"18\" width=\"12\" height=\"24\" fill=\"%s\"/>"
               x (outcome_color record.outcome))
      |> String.concat ""
    in
    let first = List.hd shown in
    let last = List.hd (List.rev shown) in
    Printf.sprintf
      "<svg viewBox=\"0 0 %d 74\" role=\"img\" aria-label=\"history of observations\">\
       %s<line x1=\"10\" y1=\"50\" x2=\"%d\" y2=\"50\" stroke=\"#d4d0c8\"/>\
       <text x=\"10\" y=\"66\" font-family=\"JetBrains Mono, ui-monospace, monospace\" font-size=\"9\" fill=\"#8a8a8a\">%s</text>\
       <text x=\"%d\" y=\"66\" text-anchor=\"end\" font-family=\"JetBrains Mono, ui-monospace, monospace\" font-size=\"9\" fill=\"#8a8a8a\">%s</text>\
       </svg>"
      width segments (width - 10) (escape (timestamp first.issued_at))
      (width - 10) (escape (timestamp last.issued_at))

let history_block labels records =
  let count = List.length records in
  if count = 0 then
    Printf.sprintf "<p class=\"muted\">%s</p>" (escape labels.no_evidence)
  else
    let strip = history_svg records in
    let recent =
      records
      |> List.rev
      |> List.filteri (fun index _ -> index < 12)
      |> List.map (fun (record : evidence) ->
             Printf.sprintf
               "<tr><td>%s</td><td>%s</td><td>%s</td><td><code>%s</code></td></tr>"
               (escape (timestamp record.issued_at))
               (escape (outcome_to_string record.outcome))
               (escape (independence_to_string record.independence))
               (escape (match record.control_reach with
                   | Some reach -> reach
                   | None -> "-")))
      |> String.concat ""
    in
    Printf.sprintf
      "<figure class=\"figure\">%s<figcaption>%d %s</figcaption></figure>\
       <table><thead><tr><th>%s</th><th>%s</th><th>%s</th><th>%s</th></tr></thead>\
       <tbody>%s</tbody></table>"
      strip count (escape labels.observations)
      (escape labels.issued_at_word) (escape labels.outcome_word)
      (escape labels.independence_word) (escape labels.control_reach_word) recent

let evidence_block labels records =
  match List.rev records with
  | [] -> Printf.sprintf "<p class=\"muted\">%s</p>" (escape labels.no_evidence)
  | latest :: _ ->
      let field name value =
        Printf.sprintf "<dt>%s</dt><dd>%s</dd>" (escape name) value
      in
      let requirement =
        match latest.requirement with
        | Verifier command -> Printf.sprintf "<code>%s</code>" (escape command)
        | Review { authority; _ } -> escape authority
        | All _ | Any _ -> "all / any"
      in
      let producer_run =
        match latest.producer.run with
        | Some run -> Printf.sprintf "%s &middot; <code>%s</code>" (escape latest.producer.class_) (escape run)
        | None -> escape latest.producer.class_
      in
      let valid_until =
        match latest.valid_until with
        | Some moment -> escape (timestamp moment)
        | None -> "&mdash;"
      in
      let control_reach =
        match latest.control_reach with
        | Some reach -> escape reach
        | None -> "&mdash;"
      in
      Printf.sprintf "<dl class=\"evidence\">%s</dl>"
        (String.concat ""
           [ field labels.requirement_word requirement;
             field labels.candidate_tree_word
               (Printf.sprintf "<code>%s</code>" (escape latest.candidate_tree));
             field labels.materials_word
               (Printf.sprintf "<code>%s</code>" (escape latest.materials_digest));
             field labels.definition_word
               (Printf.sprintf "<code>%s</code>" (escape latest.definition_digest));
             field labels.verifier_digest_word
               (Printf.sprintf "<code>%s</code>" (escape latest.verifier_digest));
             field labels.environment_word
               (Printf.sprintf "%s &middot; <code>%s</code>"
                  (escape latest.environment.class_)
                  (escape latest.environment.fingerprint));
             field labels.tool_word
               (Printf.sprintf "%s &middot; <code>%s</code>"
                  (escape latest.tool.class_)
                  (escape latest.tool.fingerprint));
             field labels.producer_word producer_run;
             field labels.independence_word
               (escape (independence_to_string latest.independence));
             field labels.outcome_word (escape (outcome_to_string latest.outcome));
             field labels.issued_at_word (escape (timestamp latest.issued_at));
             field labels.valid_until_word valid_until;
             field labels.control_reach_word control_reach ])

let claim_fields labels (claim : claim) =
  let field name value =
    Printf.sprintf "<dt>%s</dt><dd>%s</dd>" (escape name) value
  in
  let scope =
    escape (String.concat ", " claim.scope)
  in
  let source =
    match claim.source with
    | None -> "&mdash;"
    | Some source ->
      Printf.sprintf "%s &middot; <code>%s</code>"
        (escape (source_kind_to_string source.kind))
        (escape source.path)
  in
  String.concat ""
    [ field labels.verifier
        (Printf.sprintf "<code>%s</code>"
           (escape (verifier_command claim.requirements)));
      field labels.falsifier_word (escape claim.falsifier);
      (match claim.control with
      | Some control ->
          field labels.control_word (Printf.sprintf "<code>%s</code>" (escape control))
      | None -> "");
      field labels.register_word (escape (register_to_string claim.register));
      field labels.scope_word scope;
      field labels.source_word source ]

let claim_page labels template (claim : claim) state records meta versions =
  template
  |> replace_all "CLAIM_ID" (escape claim.id)
  |> replace_marker "CLAIM_STATE"
      (Printf.sprintf "<span class=\"v-pill %s\">%s</span>" (pill_class state)
         (escape state))
  |> replace_marker "CLAIM_TEXT" (escape claim.text)
  |> replace_marker "CLAIM_FIELDS" (claim_fields labels claim)
  |> replace_marker "CLAIM_EVIDENCE" (evidence_block labels records)
  |> replace_marker "CLAIM_HISTORY" (history_block labels records)
  |> replace_marker "<!-- @META@ -->" (escape meta)
  |> stamp versions

let load_spec root =
  match Project.load_spec root with
  | Error message -> failwith message
  | Ok spec -> spec

let html_files dist =
  Sys.readdir dist |> Array.to_list
  |> List.filter (fun name -> Filename.check_suffix name ".html")
  |> List.map (Filename.concat dist)

(* The canonical origin of the published site. The pages carry it in their
   og:url, and the sitemap and the robots file are written from it. *)
let origin = "https://11111000000.github.io/math-coding/"

(* Every page the site publishes, as a path relative to the built site. The
   error page is not a page of the site: it answers an address that is not
   there. *)
let rec published_pages prefix dir =
  Sys.readdir dir |> Array.to_list |> List.sort compare
  |> List.concat_map (fun name ->
         let path = Filename.concat dir name in
         let relative = if prefix = "" then name else prefix ^ "/" ^ name in
         if Sys.is_directory path then published_pages relative path
         else if Filename.check_suffix name ".html" && name <> "404.html" then
           [ relative ]
         else [])

let count_of needle text =
  let rec scan from count =
    match Links.index_of_sub_from needle text from with
    | None -> count
    | Some at -> scan (at + String.length needle) (count + 1)
  in
  scan 0 0

(* The size a PNG declares in its header: the width and the height the
   picture was drawn at. *)
let png_size path =
  let channel = open_in_bin path in
  let header = really_input_string channel 24 in
  close_in channel;
  if String.length header < 24 || String.sub header 1 3 <> "PNG" then None
  else
    let big_endian at =
      (Char.code header.[at] lsl 24) lor (Char.code header.[at + 1] lsl 16)
      lor (Char.code header.[at + 2] lsl 8) lor Char.code header.[at + 3]
    in
    Some (big_endian 16, big_endian 20)

(* The link preview is a picture the build draws from its source on every
   run; it is never carried in the repository. A preview that is missing,
   of another size or older than its source was not drawn by this build:
   it would show the versions of the day it was drawn. *)
let check_preview root dist fail =
  let preview = Filename.concat dist "assets/og-image.png" in
  let source = Filename.concat root "site/preview/og.html" in
  if not (Sys.file_exists preview) then
    fail "the link preview assets/og-image.png was not drawn by the build"
  else
    (match png_size preview with
    | Some (1200, 630) -> ()
    | Some (width, height) ->
        fail (Printf.sprintf "the link preview is %dx%d, not 1200x630" width height)
    | None -> fail "the link preview is not a PNG");
  if Sys.file_exists source
     && (Unix.stat preview).st_mtime < (Unix.stat source).st_mtime then
    fail "the link preview is older than its source"

let build root dist meta map_path tool_version =
  (* The site shows the active map: the claims that were archived left it,
     and the map states no state for them. *)
  let claims = Lifecycle.active_claims (load_spec root) in
  let map = read_map map_path in
  let versions = versions_of root tool_version in
  let fragment_en = fragment labels_en map claims in
  let fragment_ru = fragment labels_ru map claims in
  List.iter
    (fun path ->
      let page =
        Io.read_file path
        |> replace_marker "<!-- @CLAIMS:en@ -->" fragment_en
        |> replace_marker "<!-- @CLAIMS:ru@ -->" fragment_ru
        |> replace_marker "<!-- @META@ -->" (escape meta)
        |> stamp versions
      in
      Io.write_atomic path page)
    (html_files dist);
  let templates = Filename.concat root "site/templates" in
  let template_en = Io.read_file (Filename.concat templates "claim.html") in
  let template_ru = Io.read_file (Filename.concat templates "claim.ru.html") in
  let trail = read_trail root in
  let claims_dir = Filename.concat dist "claims" in
  Io.mkdir_p claims_dir;
  List.iter
    (fun (claim : claim) ->
      let state = state_of map.states claim.id in
      let records = evidence_of claim.id trail in
      let page_en =
        claim_page labels_en template_en claim state records meta versions in
      let page_ru =
        claim_page labels_ru template_ru claim state records meta versions in
      Io.write_atomic
        (Filename.concat claims_dir (Printf.sprintf "%s.html" claim.id))
        page_en;
      Io.write_atomic
        (Filename.concat claims_dir (Printf.sprintf "%s.ru.html" claim.id))
        page_ru)
    claims

let check root dist map_path =
  (* The check reads the active map as well: a claim that was archived has no
     state in the map and no page in the site. *)
  let claims = Lifecycle.active_claims (load_spec root) in
  let map = read_map map_path in
  let failures = ref 0 in
  let fail message =
    Printf.eprintf "check: %s\n" message;
    incr failures
  in
  List.iter
    (fun name ->
      let page = Io.read_file (Filename.concat dist name) in
      List.iter
        (fun claim ->
          let state = state_of map.states claim.id in
          let needle = Printf.sprintf "<code class=\"claim-id\">%s</code>" claim.id in
          if not (contains needle page) then (
            Printf.eprintf "check: %s missing from %s\n" claim.id name;
            incr failures)
          else
            let pill =
              Printf.sprintf "<span class=\"v-pill %s\">%s</span>"
                (pill_class state) state
            in
            if not (contains pill page) then (
              Printf.eprintf "check: %s state %s not rendered in %s\n" claim.id state
                name;
              incr failures))
        claims)
    ["index.html"; "index.ru.html"];
  List.iter
    (fun labels ->
      let name =
        if labels.lang = "ru" then "index.ru.html" else "index.html" in
      let page = Io.read_file (Filename.concat dist name) in
      let verdict_pill =
        Printf.sprintf "<span>%s: <span class=\"v-pill %s\">%s</span></span>"
          (escape labels.verdict_word) (pill_class map.verdict)
          (escape map.verdict)
      in
      if not (contains verdict_pill page) then
        fail
          (Printf.sprintf
             "the page %s does not show the verdict of the map (%s)" name
             map.verdict);
      let coverage =
        Printf.sprintf "<span>%d %s &middot; %d %s</span>"
          (List.length claims) (escape labels.claims_word) map.uncovered
          (escape labels.uncovered)
      in
      if not (contains coverage page) then
        fail
          (Printf.sprintf
             "the page %s does not show the coverage of the map (%d uncovered)"
             name map.uncovered);
      (* The tool that produced the map is named under it: the reader has to
         know which build computed the states. *)
      (match map.tool with
       | None -> fail (Printf.sprintf "the map behind %s names no tool" name)
       | Some (class_, fingerprint) ->
           (* The line of the tool is drawn like the rest of the summary: the
              name of the build, the class of the tool and its fingerprint. *)
           let tool =
             Printf.sprintf "%s: %s &middot; <code>%s</code>"
               (escape labels.map_tool_before) (escape class_)
               (escape fingerprint)
           in
           if not (contains tool page) then
             fail
               (Printf.sprintf
                  "the page %s does not name the tool that produced the map (%s)"
                  name class_));
      (* The legend names every reason the map can print: a vocabulary with a
         hole would leave the reader without a name for a state. *)
      List.iter
        (fun (token, _) ->
          let needle = Printf.sprintf "<dt><code>%s</code></dt>" token in
          if not (contains needle page) then
            fail (Printf.sprintf "the page %s does not name the reason %s" name
                   token))
        Verdict.reason_tokens)
    [labels_en; labels_ru];
  List.iter
    (fun (id, state) ->
      if not (List.exists (fun (claim : claim) -> claim.id = id) claims) then
        fail (Printf.sprintf "the map reports an unknown claim %s" id))
    map.states;
  List.iter
    (fun (claim : claim) ->
      if not (List.mem_assoc claim.id map.states) then
        fail (Printf.sprintf "the map has no state for %s" claim.id))
    claims;
  let canonical = Filename.concat dist "METHODOLOGY.md" in
  if not (Sys.file_exists canonical) then
    fail "the canonical methodology was not copied into the site"
  else if not (contains "# Math Coding:" (Io.read_file canonical)) then
    fail "the copied canonical methodology is not the methodology document";
  List.iter
    (fun name ->
      let page = Io.read_file (Filename.concat dist name) in
      if not (contains "href=\"METHODOLOGY.md\"" page) then
        fail (Printf.sprintf "the canonical methodology is not linked from %s" name))
    ["methodology.html"; "methodology.ru.html"];
  List.iter
    (fun (claim : claim) ->
      List.iter
        (fun name ->
          let path = Filename.concat (Filename.concat dist "claims") name in
          if not (Sys.file_exists path) then
            fail (Printf.sprintf "the claim page %s is missing" name)
          else
            let state = state_of map.states claim.id in
            let pill =
              Printf.sprintf "<span class=\"v-pill %s\">%s</span>"
                (pill_class state) (escape state)
            in
            let page = Io.read_file path in
            if not (contains pill page) then
              fail
                (Printf.sprintf "the claim page %s does not show state %s" name
                   state))
        [ Printf.sprintf "%s.html" claim.id; Printf.sprintf "%s.ru.html" claim.id ])
    claims;
  List.iter
    (fun name ->
      if Filename.check_suffix name ".html" then (
        let page = Io.read_file (Filename.concat dist name) in
        List.iter
          (fun href ->
            match Links.local_target href with
            | None -> ()
            | Some target ->
              if not (Sys.file_exists (Filename.concat dist target)) then
                fail (Printf.sprintf "broken local link in %s: %s" name href))
          (Links.hrefs page)))
    (Sys.readdir dist |> Array.to_list);
  (* A picture that the page names must exist in the published site: a
     broken image is a broken claim about the interface. *)
  List.iter
    (fun name ->
      if Filename.check_suffix name ".html" then (
        let page = Io.read_file (Filename.concat dist name) in
        List.iter
          (fun src ->
            match Links.local_target src with
            | None -> ()
            | Some target ->
              if not (Sys.file_exists (Filename.concat dist target)) then
                fail (Printf.sprintf "missing local file in %s: %s" name src))
          (Links.sources page)))
    (Sys.readdir dist |> Array.to_list);
  List.iter
    (fun name ->
      let path = Filename.concat dist name in
      if not (Sys.file_exists path) then
        fail (Printf.sprintf "the page %s is missing" name)
      else
        let page = Io.read_file path in
        if contains "@CLAIMS" page || contains "@META@" page then
          fail (Printf.sprintf "the page %s still carries a placeholder" name))
    [ "index.html"; "index.ru.html"; "methodology.html"; "methodology.ru.html";
      "workflow.html"; "workflow.ru.html"; "interfaces.html";
      "interfaces.ru.html"; "measurements.html"; "measurements.ru.html";
      "404.html" ];
  (* The markers of the build are replaced on every page, the pages of the
     claims included: a marker that survived would print the name of a
     value instead of the value. *)
  List.iter
    (fun name ->
      let page = Io.read_file (Filename.concat dist name) in
      List.iter
        (fun marker ->
          if contains marker page then
            fail
              (Printf.sprintf "the page %s still carries the marker %s" name marker))
        [ "@FORMAT_VERSION@"; "@TOOL_VERSION@"; "@JOURNAL_DIR@" ])
    (published_pages "" dist);
  check_preview root dist fail;
  List.iter
    (fun (claim : claim) ->
      List.iter
        (fun (name, suffix) ->
          let page = Io.read_file (Filename.concat dist name) in
          let href = Printf.sprintf "claims/%s%s" claim.id suffix in
          if not (contains (Printf.sprintf "href=\"%s\"" href) page) then
            fail (Printf.sprintf "%s does not link to %s" name href);
          if not (contains (Printf.sprintf "id=\"%s\"" claim.id) page) then
            fail (Printf.sprintf "%s has no anchor for %s" name claim.id))
        [ ("index.html", ".html"); ("index.ru.html", ".ru.html") ])
    claims;
  (* The sitemap is written from the files of the built site, so it names every
     published page once and nothing else: it cannot drift from the pages it
     names. The robots file allows the site and points at that sitemap. *)
  let sitemap_path = Filename.concat dist "sitemap.xml" in
  let robots_path = Filename.concat dist "robots.txt" in
  if not (Sys.file_exists sitemap_path) then
    fail "the sitemap is missing from the built site"
  else if not (Sys.file_exists robots_path) then
    fail "the robots file is missing from the built site"
  else (
    let sitemap = Io.read_file sitemap_path in
    let robots = Io.read_file robots_path in
    let pages = published_pages "" dist in
    List.iter
      (fun page ->
        let loc =
          Printf.sprintf "<loc>%s</loc>"
            (if page = "index.html" then origin else origin ^ page)
        in
        let named = count_of loc sitemap in
        if named <> 1 then
          fail
            (Printf.sprintf "the sitemap names the page %s %d times, once is enough"
               page named))
      pages;
    if count_of "<loc>" sitemap <> List.length pages then
      fail "the sitemap names a page that the site does not publish";
    if not (contains "Allow: /" robots) then
      fail "the robots file does not allow the site";
    if not (contains (Printf.sprintf "Sitemap: %ssitemap.xml" origin) robots) then
      fail "the robots file does not point at the sitemap");
  if !failures > 0 then exit 1;
  Printf.printf "check: the site renders the map of the tool for %d claims\n"
    (List.length claims);
  Printf.printf "check: canonical methodology and local links are in place\n";
  Printf.printf "check: the link preview was drawn by this build\n";
  Printf.printf "check: the sitemap names the published pages and the robots file points at it\n"

let () =
  match Array.to_list Sys.argv with
  | [_; "build"; root; dist; meta; map_path; tool_version] ->
      build root dist meta map_path tool_version
  | [_; "check"; root; dist; map_path] -> check root dist map_path
  | _ ->
      prerr_endline
        "usage: render.exe build ROOT DIST META MAP TOOL_VERSION\n\
                render.exe check ROOT DIST MAP";
      exit 2
