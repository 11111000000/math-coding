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
  (* The words of the live map read at a glance, and of the table of
     contents every long page derives from its own headings. *)
  next_word : string;
  risk_word : string;
  claim_word : string;
  state_word : string;
  says_word : string;
  uncovered_word : string;
  toc_title : string;
  history_label : string;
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
  next_word = "next";
  risk_word = "risk";
  claim_word = "claim";
  state_word = "state";
  says_word = "what it says";
  uncovered_word = "inside the goal and outside every claim";
  toc_title = "On this page";
  history_label = "history of observations";
}

let labels_ru = {
  lang = "ru";
  verifier = "проверка";
  falsifier_word = "опровергатель";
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
  next_word = "следующее действие";
  risk_word = "риск";
  claim_word = "утверждение";
  state_word = "состояние";
  says_word = "о чём оно";
  uncovered_word = "внутри цели и вне всякого утверждения";
  toc_title = "На этой странице";
  history_label = "история наблюдений";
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
  uncovered : string list;
  (* The one next action the map names: the site prints it and never
     chooses one of its own. *)
  next : string;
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
            | Some (`List items) ->
                List.map
                  (function
                    | `String path -> path
                    | _ -> failwith "the map names an uncovered file that is not a path")
                  items
            | _ -> failwith "the map does not declare the uncovered files"
          in
          let next =
            match List.assoc_opt "next" fields with
            | Some (`String value) -> value
            | _ -> failwith "the map does not declare the next action"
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
          { verdict; states; uncovered; next; tool })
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

(* One line of the live map: the claim, its state from the map, its risk and
   what it says. The commands and the digests stay on the page of the claim:
   the home page answers "what is the state of this project" without asking
   the reader to walk a wall of cards. *)
let claim_row labels states (claim : claim) =
  let state = state_of states claim.id in
  Printf.sprintf
    "<tr id=\"%s\"><td><a class=\"claim-link\" href=\"%s\"><code class=\"claim-id\">%s</code></a></td>\
     <td><span class=\"v-pill %s\">%s</span></td>\
     <td class=\"risk\">%s</td>\
     <td class=\"claim-text\">%s</td></tr>"
    (escape claim.id) (escape (claim_path labels claim.id)) (escape claim.id)
    (pill_class state) (escape state)
    (escape (risk_to_string claim.risk))
    (escape claim.text)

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
         (escape labels.claims_word) (List.length map.uncovered) (escape labels.uncovered)]
  in
  (* The map at a glance: the one next action it names, and the paths of the
     goal that no claim covers. Both are fields of the map. *)
  let uncovered =
    if map.uncovered = [] then []
    else
      [ Printf.sprintf
          "<p class=\"glance-uncovered\"><span class=\"glance-label\">%s:</span> %s</p>"
          (escape labels.uncovered_word)
          (escape (String.concat ", "
                     (List.filteri (fun index _ -> index < 8) map.uncovered))) ]
  in
  let rows = List.map (claim_row labels map.states) claims in
  let head =
    Printf.sprintf
      "<thead><tr><th scope=\"col\">%s</th><th scope=\"col\">%s</th>\
       <th scope=\"col\">%s</th><th scope=\"col\">%s</th></tr></thead>"
      (escape labels.claim_word) (escape labels.state_word)
      (escape labels.risk_word) (escape labels.says_word)
  in
  String.concat "\n"
    ("<div class=\"map-summary\">" :: summary
    @ ["</div>"]
    @ tool_line
    @ [ Printf.sprintf "<p class=\"glance-next\"><span class=\"glance-label\">%s:</span> %s</p>"
          (escape labels.next_word)
          (* The map prefixes its line with its own word; the label already
             says it, and the line is printed once. *)
          (escape
             (match index_of_sub "next: " map.next with
              | Some 0 -> String.sub map.next 6 (String.length map.next - 6)
              | _ -> map.next)) ]
    @ uncovered
    @ [ "<table class=\"claims-table\">" ^ head ^ "<tbody>" ]
    @ rows
    @ [ "</tbody></table>" ]
    @ [ reasons_legend labels ])

let timestamp seconds =
  let tm = Unix.gmtime (float_of_int seconds) in
  Printf.sprintf "%04d-%02d-%02d %02d:%02d UTC" (tm.tm_year + 1900)
    (tm.tm_mon + 1) tm.tm_mday tm.tm_hour tm.tm_min

let read_trail root =
  match Trail.read root with
  | Ok journal -> journal.Trail.records
  | Error message -> failwith message

let evidence_of id trail =
  trail
  |> List.filter (fun (record : evidence) -> record.claim_id = id)
  |> List.sort (fun (a : evidence) (b : evidence) -> compare a.issued_at b.issued_at)

let outcome_class = function
  | Pass -> "pass"
  | Fail -> "fail"
  | Inconclusive -> "inconclusive"
  | Infrastructure_error -> "error"
  | Not_run -> "not-run"

(* The history of a claim: one block per observation, the newest on the
   right, in the colour of its outcome. The strip is drawn by the stylesheet
   and has a height of its own: a picture scaled by its number of records
   turned two records into a page of empty box. *)
let history_block labels records =
  let count = List.length records in
  if count = 0 then
    Printf.sprintf "<p class=\"muted\">%s</p>" (escape labels.no_evidence)
  else
    let shown =
      if count > 60 then
        List.filteri (fun index _ -> index >= count - 60) records
      else records
    in
    let strip =
      String.concat ""
        (List.map
           (fun (record : evidence) ->
             Printf.sprintf "<span class=\"h-%s\"></span>" (outcome_class record.outcome))
           shown)
    in
    let first = List.hd shown in
    let last = List.hd (List.rev shown) in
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
      "<figure class=\"history\">\
       <div class=\"history-strip\" role=\"img\" aria-label=\"%s\">%s</div>\
       <figcaption><span>%s</span><span>%d %s</span><span>%s</span></figcaption></figure>\
       <table><thead><tr><th scope=\"col\">%s</th><th scope=\"col\">%s</th>\
       <th scope=\"col\">%s</th><th scope=\"col\">%s</th></tr></thead>\
       <tbody>%s</tbody></table>"
      (escape labels.history_label) strip
      (escape (timestamp first.issued_at)) count (escape labels.observations)
      (escape (timestamp last.issued_at))
      (escape labels.issued_at_word) (escape labels.outcome_word)
      (escape labels.independence_word) (escape labels.control_reach_word) recent

(* A digest is shown by its first signs and carried whole in the title of
   the element: sixty-four signs in a row are a wall, and the first twelve
   tell two digests apart. *)
let short value =
  if String.length value <= 16 then Printf.sprintf "<code>%s</code>" (escape value)
  else Printf.sprintf "<code title=\"%s\">%s&hellip;</code>" (escape value)
         (escape (String.sub value 0 12))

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
               (short latest.candidate_tree);
             field labels.materials_word
               (short latest.materials_digest);
             field labels.definition_word
               (short latest.definition_digest);
             field labels.verifier_digest_word
               (short latest.verifier_digest);
             field labels.environment_word
               (Printf.sprintf "%s &middot; %s"
                  (escape latest.environment.class_) (short latest.environment.fingerprint));
             field labels.tool_word
               (Printf.sprintf "%s &middot; %s"
                  (escape latest.tool.class_) (short latest.tool.fingerprint));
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

(* A string the way JSON writes it. *)
let json_string text =
  let buffer = Buffer.create (String.length text + 8) in
  Buffer.add_char buffer '"';
  String.iter
    (fun ch ->
      match ch with
      | '"' -> Buffer.add_string buffer "\\\""
      | '\\' -> Buffer.add_string buffer "\\\\"
      | '\n' -> Buffer.add_char buffer ' '
      | '\r' -> Buffer.add_char buffer ' '
      | '\t' -> Buffer.add_char buffer ' '
      | c when Char.code c < 0x20 ->
          Buffer.add_string buffer (Printf.sprintf "\\u%04x" (Char.code c))
      | c -> Buffer.add_char buffer c)
    text;
  Buffer.add_char buffer '"';
  Buffer.contents buffer

(* The first value of an attribute of the page, when the page declares it. *)
let attribute_of page marker =
  match Links.attributes page marker with
  | first :: _ -> Some first
  | [] -> None

(* The text between two markers, when both are there. *)
let text_between opening closing page =
  match index_of_sub opening page with
  | None -> None
  | Some at ->
      let start = at + String.length opening in
      (match Links.index_of_sub_from closing page start with
       | None -> None
       | Some stop -> Some (String.sub page start (stop - start)))

(* The structured description of a page, for a machine that reads the page
   without drawing it. It is derived from the title, the description and the
   canonical address the page already declares, so it cannot say another
   thing than the page says. The home pages also describe the software. *)
let jsonld basename page =
  let title = Option.value (text_between "<title>" "</title>" page) ~default:"" in
  let description =
    Option.value (attribute_of page "name=\"description\" content=\"") ~default:""
  in
  let url = Option.value (attribute_of page "rel=\"canonical\" href=\"") ~default:origin in
  let lang = Option.value (text_between "<html lang=\"" "\">" page) ~default:"en" in
  let web_page =
    Printf.sprintf
      "{\"@type\":\"WebPage\",\"name\":%s,\"description\":%s,\"url\":%s,\
       \"inLanguage\":%s,\"isPartOf\":{\"@type\":\"WebSite\",\"name\":\"math-coding\",\
       \"url\":%s}}"
      (json_string title) (json_string description) (json_string url)
      (json_string lang) (json_string origin)
  in
  let software =
    if basename = "index.html" || basename = "index.ru.html" then
      [ "{\"@type\":\"SoftwareSourceCode\",\"name\":\"math-coding\",\
         \"description\":\"A checking layer between requirements, decisions, code and evidence\",\
         \"codeRepository\":\"https://github.com/11111000000/math-coding\",\
         \"programmingLanguage\":\"OCaml\",\"runtimePlatform\":\"Linux\",\
         \"license\":\"https://github.com/11111000000/math-coding/blob/main/LICENSE\"}" ]
    else []
  in
  Printf.sprintf
    "<script type=\"application/ld+json\">{\"@context\":\"https://schema.org\",\
     \"@graph\":[%s]}</script>"
    (String.concat "," (web_page :: software))

(* The link preview is a picture the build draws on every run from its
   template and its manifest; it is never carried in the repository. Every
   page declares the picture of its preview, and the picture must be there,
   of the size a preview has, and not older than its template: a picture
   that is missing, of another size or older was not drawn by this build. *)
let check_preview root dist fail =
  let newest =
    List.fold_left
      (fun newest part ->
        let path = Filename.concat root part in
        if Sys.file_exists path then max newest (Unix.stat path).st_mtime else newest)
      0.0 [ "site/preview/og.html"; "site/preview/og.json" ]
  in
  let pictures =
    List.sort_uniq compare
      (List.concat_map
         (fun name ->
           Links.attributes (Io.read_file (Filename.concat dist name))
             "property=\"og:image\" content=\""
           |> List.filter_map (fun url ->
                  let size = String.length origin in
                  if String.length url > size && String.sub url 0 size = origin then
                    Some (String.sub url size (String.length url - size))
                  else if url = "" then None
                  else (
                    fail (Printf.sprintf "the page %s declares a preview outside the site: %s" name url);
                    None)))
         (published_pages "" dist))
  in
  if pictures = [] then fail "no page declares the picture of its preview";
  List.iter
    (fun picture ->
      let path = Filename.concat dist picture in
      if not (Sys.file_exists path) then
        fail (Printf.sprintf "the preview %s is missing: a page declares it and the build did not draw it" picture)
      else (
        (match png_size path with
         | Some (1200, 630) -> ()
         | Some (width, height) ->
             fail (Printf.sprintf "the preview %s is %dx%d, not 1200x630" picture width height)
         | None -> fail (Printf.sprintf "the preview %s is not a PNG" picture));
        if (Unix.stat path).st_mtime < newest then
          fail (Printf.sprintf "the preview %s is older than its template" picture)))
    pictures

(* Every published page carries one structured description, and it is the
   page: its name is the title of the page. *)
let check_jsonld dist fail =
  let opening = "<script type=\"application/ld+json\">" in
  List.iter
    (fun name ->
      let page = Io.read_file (Filename.concat dist name) in
      if count_of opening page <> 1 then
        fail (Printf.sprintf "the page %s carries %d structured descriptions, one is enough"
                name (count_of opening page))
      else
        match text_between opening "</script>" page with
        | None -> fail (Printf.sprintf "the page %s carries no structured description" name)
        | Some json -> (
            match Yojson.Safe.from_string json with
            | exception Yojson.Json_error message ->
                fail (Printf.sprintf "the structured description of %s is not JSON: %s" name message)
            | `Assoc fields -> (
                let graph =
                  match List.assoc_opt "@graph" fields with
                  | Some (`List nodes) -> nodes
                  | _ -> []
                in
                let names =
                  List.filter_map
                    (fun node ->
                      match node with
                      | `Assoc pairs when List.assoc_opt "@type" pairs = Some (`String "WebPage") ->
                          List.assoc_opt "name" pairs
                      | _ -> None)
                    graph
                in
                let title =
                  Option.value (text_between "<title>" "</title>" page) ~default:""
                in
                (match names with
                 | [ `String named ] when named = title -> ()
                 | _ ->
                     fail
                       (Printf.sprintf
                          "the structured description of %s does not name the page as its title does"
                          name)))
            | _ -> fail (Printf.sprintf "the structured description of %s is not an object" name)))
    (published_pages "" dist)

(* The text of a heading without its markup, in one line. *)
let strip_tags text =
  let buffer = Buffer.create (String.length text) in
  let rec scan index inside =
    if index >= String.length text then ()
    else
      match text.[index] with
      | '<' -> scan (index + 1) true
      | '>' -> scan (index + 1) false
      | _ ->
          if not inside then Buffer.add_char buffer text.[index];
          scan (index + 1) inside
  in
  scan 0 false;
  String.concat " "
    (List.filter (fun word -> word <> "")
       (String.split_on_char ' ' (String.trim (Buffer.contents buffer))))

(* The table of contents of a page is derived from the headings of the page
   itself: every heading of the second and the third level gets an anchor of
   its own, and the list beside the text names them in order. A page carries
   the marker where the list stands; a page without the marker is left as it
   is, anchors included. *)
let with_toc labels page =
  let marker = "<!-- @TOC@ -->" in
  match index_of_sub marker page with
  | None -> page
  | Some _ ->
      let buffer = Buffer.create (String.length page) in
      let entries = ref [] in
      let count = ref 0 in
      let headings = [ ("<h2>", "</h2>", 2); ("<h3>", "</h3>", 3) ] in
      let rec scan from =
        let next =
          List.filter_map
            (fun (tag, close, level) ->
              match Links.index_of_sub_from tag page from with
              | Some at -> Some (at, tag, close, level)
              | None -> None)
            headings
          |> List.sort compare
        in
        match next with
        | [] -> Buffer.add_substring buffer page from (String.length page - from)
        | (at, tag, close, level) :: _ ->
            Buffer.add_substring buffer page from (at - from);
            let start = at + String.length tag in
            (match Links.index_of_sub_from close page start with
             | None -> Buffer.add_substring buffer page at (String.length page - at)
             | Some stop ->
                 incr count;
                 let id = Printf.sprintf "s%d" !count in
                 let inner = String.sub page start (stop - start) in
                 entries := (level, id, strip_tags inner) :: !entries;
                 Buffer.add_string buffer (Printf.sprintf "<h%d id=\"%s\">" level id);
                 Buffer.add_string buffer inner;
                 Buffer.add_string buffer close;
                 scan (stop + String.length close))
      in
      scan 0;
      let items =
        List.rev !entries
        |> List.map
             (fun (level, id, text) ->
               Printf.sprintf "<li class=\"toc-%d\"><a href=\"#%s\">%s</a></li>" level id
                 (escape text))
      in
      let toc =
        Printf.sprintf
          "<nav class=\"toc\" aria-label=\"%s\"><p class=\"toc-title\">%s</p><ol>%s</ol></nav>"
          (escape labels.toc_title) (escape labels.toc_title) (String.concat "" items)
      in
      replace_marker marker toc (Buffer.contents buffer)

(* The canonical text of the methodology as HTML. The Markdown is rendered by
   a library and never by a parser of our own; the page carries the title of
   its own, so the title of the text is left out. *)
let canon_html path =
  let markdown = Io.read_file path in
  let body =
    if String.length markdown > 0 && markdown.[0] = '#' then
      match String.index_opt markdown '\n' with
      | Some at -> String.sub markdown (at + 1) (String.length markdown - at - 1)
      | None -> ""
    else markdown
  in
  Omd.to_html (Omd.of_string body)

(* The words of the tool, as the tool prints them: the summary of its help
   and the page of every verb. The build collects them from the binary; the
   site renders them and writes none of its own. *)
type help = {
  summary : string;
  verbs : (string * string * string) list;
  exits : (string * string) list;
}

let read_help path =
  match Yojson.Safe.from_file path with
  | exception Yojson.Json_error message ->
      failwith ("the help of the tool is not readable JSON: " ^ message)
  | `Assoc fields ->
      let summary =
        match List.assoc_opt "summary" fields with
        | Some (`String value) -> value
        | _ -> failwith "the help of the tool names no summary"
      in
      let rows name keys =
        match List.assoc_opt name fields with
        | Some (`List items) ->
            List.map
              (fun item ->
                match item with
                | `Assoc pairs ->
                    let field key =
                      match List.assoc_opt key pairs with
                      | Some (`String value) -> value
                      | _ ->
                          failwith
                            (Printf.sprintf "an entry of %s of the help names no %s" name key)
                    in
                    List.map field keys
                | _ ->
                    failwith (Printf.sprintf "an entry of %s of the help is not an object" name))
              items
        | _ -> failwith (Printf.sprintf "the help of the tool names no %s" name)
      in
      let verb = function
        | [ name; usage; text ] -> (name, usage, text)
        | _ -> failwith "a verb of the help has not three fields"
      in
      let exit_code = function
        | [ meaning; code ] -> (meaning, code)
        | _ -> failwith "an exit code of the help has not two fields"
      in
      {
        summary;
        verbs = List.map verb (rows "verbs" [ "name"; "usage"; "text" ]);
        exits = List.map exit_code (rows "exits" [ "meaning"; "code" ]);
      }
  | _ -> failwith "the help of the tool is not a JSON object"

let verbs_html help =
  String.concat ""
    (List.map
       (fun (name, usage, text) ->
         Printf.sprintf "<tr><td><code>%s</code></td><td><code>%s</code></td><td>%s</td></tr>"
           (escape name) (escape usage) (escape text))
       help.verbs)

let exits_html help =
  String.concat ""
    (List.map
       (fun (meaning, code) ->
         Printf.sprintf "<tr><td><code>%s</code></td><td>%s</td></tr>" (escape code)
           (escape meaning))
       help.exits)


let build root dist meta map_path tool_version =
  (* The site shows the active map: the claims that were archived left it,
     and the map states no state for them. *)
  let claims = Lifecycle.active_claims (load_spec root) in
  let map = read_map map_path in
  let versions = versions_of root tool_version in
  let fragment_en = fragment labels_en map claims in
  let fragment_ru = fragment labels_ru map claims in
  let help =
    let path = Filename.concat dist "help.json" in
    if Sys.file_exists path then Some (read_help path) else None
  in
  (* The canonical text exists in two languages; a page of a language carries
     the text of that language. *)
  let canon name =
    let path =
      Filename.concat (Filename.concat root "skills/math-coding/references") name
    in
    if Sys.file_exists path then canon_html path else ""
  in
  let canon_en = canon "METHODOLOGY.en.md" in
  let canon_ru = canon "METHODOLOGY.md" in
  let finish labels page =
    let page =
      match help with
      | Some help ->
          page
          |> replace_marker "<!-- @VERBS@ -->" (verbs_html help)
          |> replace_marker "<!-- @EXITS@ -->" (exits_html help)
          |> replace_marker "<!-- @HELP@ -->"
              (Printf.sprintf "<pre class=\"help\"><code>%s</code></pre>"
                 (escape (String.trim help.summary)))
      | None -> page
    in
    with_toc labels page
  in
  List.iter
    (fun path ->
      let russian = Filename.check_suffix (Filename.basename path) ".ru.html" in
      let labels, canon = if russian then (labels_ru, canon_ru) else (labels_en, canon_en) in
      let page =
        Io.read_file path
        |> replace_marker "<!-- @CLAIMS:en@ -->" fragment_en
        |> replace_marker "<!-- @CLAIMS:ru@ -->" fragment_ru
        |> replace_marker "<!-- @META@ -->" (escape meta)
        |> replace_marker "<!-- @CANON@ -->" canon
        |> finish labels
        |> stamp versions
      in
      (* The structured description is written last: it names the title and
         the description of the page as they are published. *)
      let page = replace_marker "<!-- @JSONLD@ -->" (jsonld (Filename.basename path) page) page in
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
      (* The structured description names the title of the page as it is
         published: the id of the claim is in it by now. *)
      let page_en =
        replace_marker "<!-- @JSONLD@ -->" (jsonld "claim" page_en) page_en in
      let page_ru =
        replace_marker "<!-- @JSONLD@ -->" (jsonld "claim" page_ru) page_ru in
      Io.write_atomic
        (Filename.concat claims_dir (Printf.sprintf "%s.html" claim.id))
        page_en;
      Io.write_atomic
        (Filename.concat claims_dir (Printf.sprintf "%s.ru.html" claim.id))
        page_ru)
    claims

let help_of dist =
  let path = Filename.concat dist "help.json" in
  if Sys.file_exists path then Some (read_help path) else None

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
          (List.length claims) (escape labels.claims_word) (List.length map.uncovered)
          (escape labels.uncovered)
      in
      if not (contains coverage page) then
        fail
          (Printf.sprintf
             "the page %s does not show the coverage of the map (%d uncovered)"
             name (List.length map.uncovered));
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
        [ "@FORMAT_VERSION@"; "@TOOL_VERSION@"; "@JOURNAL_DIR@"; "@TOC@"; "@CANON@";
          "@VERBS@"; "@EXITS@"; "@HELP@"; "@JSONLD@" ])
    (published_pages "" dist);
  (* The reference pages carry every verb of the tool, in the words of the
     tool: they are rendered from the help the build collected. *)
  (match help_of dist with
  | None -> fail "the site has no help of the tool to show"
  | Some help ->
      List.iter
        (fun name ->
          List.iter
            (fun (verb, _, _) ->
              let cell = Printf.sprintf "<td><code>%s</code></td>" verb in
              if not (contains cell (Io.read_file (Filename.concat dist name))) then
                fail (Printf.sprintf "the page %s does not name the verb %s" name verb))
            help.verbs)
        [ "reference.html"; "reference.ru.html" ]);
  (* The canonical text is delivered in both languages, and each page of the
     methodology links the text of its language. *)
  List.iter
    (fun (name, file, page) ->
      let path = Filename.concat dist file in
      if not (Sys.file_exists path) then
        fail (Printf.sprintf "the canonical methodology %s was not copied into the site" file)
      else if not (contains "# Math Coding:" (Io.read_file path)) then
        fail (Printf.sprintf "the copied %s is not the methodology document" file)
      else if not (contains (Printf.sprintf "href=\"%s\"" file) (Io.read_file (Filename.concat dist page))) then
        fail (Printf.sprintf "the canonical methodology %s is not linked from %s" file page))
    [ ("russian", "METHODOLOGY.md", "methodology.ru.html");
      ("english", "METHODOLOGY.en.md", "methodology.html") ];
  check_preview root dist fail;
  check_jsonld dist fail;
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
  Printf.printf "check: the link previews of every page were drawn by this build\n";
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
