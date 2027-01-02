let command_help = function
  | "init" -> "init: create an empty spec.json; refuses to overwrite an existing specification."
  | "goal" -> "goal AIM SCOPE OWNER [--reason WHY]; SCOPE is comma-separated. Replacing an existing goal requires --reason."
  | "environment" -> "environment ENV [--reason WHY]: set the environment prefix every verifier and control of the project runs under unless a claim names its own. ENV is a non-empty single line of at most 512 characters; replacing an environment requires --reason."
  | "copy-excludes" -> "copy-excludes add|remove|replace PATHS | clear --reason WHY: name the project paths that isolated copies never write. PATHS is comma-separated; entries are relative project paths without traversal. The checkout itself skips them, a claim whose scope names one refuses before it runs, and replacing with nothing clears the list."
  | "add" -> "add ID TEXT SCOPE FALSIFIER REGISTER --requirement verifier:CMD|review:WHO [--control CMD] [--source PATH] [--artifact FILE] [--environment ENV] [--risk low|medium|high] [--risks LABELS] [--catches CLASS] [--control-twin CMD]; REGISTER is fact, hypothesis, judgment or unknown; SCOPE is comma-separated. Judgment requires review:WHO and cannot use machine verifiers. ENVIRONMENT is the prefix the verifier runs under, e.g. nix develop -c; it is the rule of the format, so an empty line or a line break is refused. RISK selects the protocol: low and medium may omit --control and stay observed; high requires --control. RISKS is comma-separated semantic labels. ARTIFACT records the sha256 of a regular file; its verifier and control both read $MATHC_ARTIFACT. CATCHES names the violation class; CONTROL-TWIN breaks a neighbouring class and must stay invisible to the verifier."
  | "run" -> "run [--full] [--all] [--changed] [--limit SECONDS] [--json]: the daily gate is the partial run - execute only the claims whose evidence is no longer current, bind evidence, then show the current verdict, claim states, uncovered files and next action. --full runs every active claim; --all runs active and dormant claims; --changed stays as a compatible alias of the default; --full and --changed contradict each other. The claims it cannot see are executed anyway. --limit is the time the run may take (3600 s by default); a run that reaches it or is stopped by a signal says that it was stopped and hands over the map over what was observed. Exit 0 green, 1 refuted/protected, 3 unknown, 4 stopped, 5 the tool could not answer."
  | "map" -> "map [--json] [--all]: show the verdict, claim states, uncovered files, stale waivers and next action. --all includes dormant claims in the reported states. Exit 0 green, 1 red, 3 unknown/vacant, 5 the tool could not answer."
  | "next" -> "next: print exactly one next action. Exit 0 when an action can be printed, 5 when the tool could not answer."
  | "context" -> "context: print the bounded task context as JSON, with the definition delta of each claim against the last commit. Exit 0 on success, 5 when the tool could not answer."
  | "waive" -> "waive ID --by WHO --reason WHY --valid-for DAYS --recovery ACTION; DAYS is a positive number of days. A waiver is never a pass and cannot cover a refuted claim."
  | "record" -> "record ID AUTHORITY --by WHO --outcome OUTCOME [--valid-for DAYS]; OUTCOME is pass, fail, inconclusive, infrastructure-error or not-run. The claim must declare review:AUTHORITY."
  | "review-decision" -> "review-decision ID --by WHO --reason WHY [--outcome OUTCOME] [--valid-for DAYS]: revise the human decision about a claim. The decision is bound to the decision, not to the bytes of the document that carries it, so a growing document does not make it stale; the revision records the author, the reason and the time, and the previous decision stays in the journal. Only the owner of the claim or the author of the decision may revise it."
  | "install" -> "install: update only the math-coding block in this project's AGENTS.md; it does not install binaries."
  | "doctor" -> "doctor [--json]: check git, specification, format, protected policy, agent page and evidence, then list the exact repair commands without changing them."
  | "compact" -> "compact: turn the page of the evidence journal - the newest record of every binding stays, the history moves to an archive beside the journal, and a damaged line stays where it was. The map is read before and after; if it would differ, the original is restored. The journal is read as a stream, so the turn costs one record per binding of memory, not the whole history."
  | "adopt" -> "adopt: detect ADR and specification source directories read-only."
  | "import-adr" -> "import-adr PATH: read a MADR/adr-tools document and print a draft claim; the source and spec.json are not changed."
  | "import-junit" -> "import-junit PATH: parse a JUnit XML report and print exact test and failure counts."
  | "authorize" -> "authorize --by WHO --reason WHY: record authorization for current protected changes when policy.json exists; this is a journal, not authentication."
  | "approve" -> "approve --by WHO --reason WHY [--command CMD]: approve the commands the agent surface (MCP) may execute in this project. Without --command the approval covers the commands the specification declares now; with it, the named command. The agent surface refuses to declare or run a command nobody approved."
  | "re-evaluate" -> "re-evaluate: list claims whose source, definition or evidence requires review."
  | "review-source" -> "review-source ID --by OWNER --reason WHY: bind a changed source after human review; records the previous digest, clears waiver and still requires a fresh run."
  | "amend" -> "amend ID [--text TEXT] [--scope PATHS] [--requirement verifier:CMD|review:WHO] [--control CMD] [--artifact FILE] [--environment ENV] [--risk low|medium|high] [--risks LABELS] [--catches CLASS] [--control-twin CMD] --by WHO --reason WHY: edit the named fields of a claim with an owner and a reason, instead of editing spec.json by hand. ARTIFACT records the sha256 of a regular file; an empty value removes it. The definition digest moves, so the evidence of the claim is stale and a run has to answer again. An archived claim is not amended: a new claim carries the change."
  | "mcp" -> "mcp: serve the JSON-RPC tool surface over stdio."
  | "help" -> "help [COMMAND]: print the summary of the tool, or the page of one command. Exit 0 when the page exists, 2 when the command has none."
  | "archive" -> "archive ID --by WHO --reason WHY: move a claim out of the active map and run. The claim stays in spec.json as history."
  | "dormant" -> "dormant ID --by WHO --reason WHY: move a claim out of the ordinary map without declaring it history. The claim stays available to mathc run --all and mathc map --all."
  | "activate" -> "activate ID --by WHO --reason WHY: move a dormant claim back into the ordinary map. The definition digest moves, so the evidence of the claim is stale and a run has to answer again."
  | "bundle" -> "bundle FILE [--import | --merge]: export the specification and evidence trail to a portable JSON bundle, import them into a project, or merge only the evidence that answers the current specification."
  | "migrate" -> "migrate [--dry-run]: move a project of the previous version of the format to the version of this method. It reads the specification and the journals of the previous version and writes the ones of this version; the files of the previous version stay where they are. The tool of a record stays the tool that wrote it. The claims of a migrated project have to be checked again, because the definition of a claim now names its risk and lifecycle: mathc run. Exit 0 when the project is migrated, 2 when it cannot be migrated."
  | _ -> ""

let help topic =
  print_endline
    ("mathc " ^ Version.version ^ {| - source-linked, fresh and independent evidence

Progressive formality:
  low and medium risk: verifier only, state observed
  high risk: verifier + negative control, state holds
  dormant claims: leave the ordinary map, but stay in the full run
  archived claims: leave the active map and the run

Usage: mathc [--root DIR] COMMAND [ARGS]

Essential path:
  mathc adopt
  mathc init
  mathc goal "AIM" "SCOPE[,SCOPE]" "OWNER"
  mathc add ID "TEXT" "SCOPE" "FALSIFIER" fact \
    --requirement "verifier:CMD" --control "BREAK_SUBJECT" [--source ADR] \
    [--artifact FILE]
  mathc run
  mathc map | mathc next | mathc context

The budget of the workers:
  MATHC_WORKERS names what the machine carries (a number from 1 to 8;
  two by default). The run names what it took.

The budget of reading the subject:
  MATHC_GIT_LIMIT names how much of git ls-files the tool reads (a
  number of MiB from 1 to 1024; 64 by default). MATHC_GIT_TIMEOUT names
  how long git ls-files may run (a number of seconds from 1 to 3600; 60
  by default). A name that names neither is refused, not silently
  ignored.

The roads isolated copies never write:
  mathc copy-excludes add|remove|replace PATHS | clear --reason WHY
  names heavy roads before the checkout. A claim whose scope names an
  excluded road is refused instead of observing absence.

The road of an external artifact:
  --artifact FILE records the sha256 of a regular file. Its verifier and
  control both read $MATHC_ARTIFACT inside the isolated copy; the original
  file is never the control's victim.

The environment of the project:
  mathc environment ENV [--reason WHY]
  names the prefix every verifier and control runs under unless a claim
  names its own; replacing it requires a reason.

Lifecycle:
  mathc dormant ID --by WHO --reason WHY
  mathc activate ID --by WHO --reason WHY
  mathc archive ID --by WHO --reason WHY
  mathc amend ID [fields] --by WHO --reason WHY
  mathc bundle FILE [--import | --merge]

Sources and evidence:
  mathc import-adr PATH | mathc import-junit PATH
  mathc re-evaluate
  mathc review-source ID --by OWNER --reason "WHY"
  mathc compact             turn the page of the evidence journal

Human decisions (record only what a person actually decided):
  mathc record ID AUTHORITY --by WHO --outcome OUTCOME
  mathc review-decision ID --by WHO --reason WHY
  mathc waive ID --by WHO --reason WHY --valid-for DAYS --recovery ACTION
  mathc authorize --by WHO --reason WHY
  mathc approve --by WHO --reason WHY [--command CMD]

Other commands:
  mathc install              update only the math-coding block in AGENTS.md
  mathc doctor [--json]      check setup and name the repairs without changing it
  mathc migrate              move a project of the previous format version to this one
  mathc mcp                  JSON-RPC over stdio
  mathc help [COMMAND] | mathc --help
  mathc --version

Local binary and agent-skill installation: ./install.sh

Exit codes:
|} ^ String.concat "\n" (Exit_code.lines ()) ^ "\n");
  match topic with
  | None -> 0
  | Some command ->
      let details = command_help command in
      if details = "" then (
        Printf.eprintf "mathc: no help for command: %s\n" command;
        2)
      else (
        Printf.printf "\n%s\n" details;
        0)
