type outcome =
  | Pass
  | Fail
  | Inconclusive
  | Infrastructure_error
  | Not_run

type verdict = Green | Red | Unknown | Vacant
type independence = Self_attested | Fresh_context | External
type risk = Low | Medium | High

type source_kind =
  | Madr
  | Adr_tools
  | Arc42
  | Task
  | Specification

type source_review = {
  by : string;
  reason : string;
  at : int;
  previous_digest : string;
}

type source_ref = {
  kind : source_kind;
  path : string;
  section : string option;
  digest : string;
  review : source_review option;
}

type register = Fact | Hypothesis | Judgment | Undeclared

type artifact = { path : string; digest : string }

type lifecycle = Active | Dormant | Archived

type requirement =
  | Verifier of string
  | Review of { authority : string; minimum_independence : independence }
  | All of requirement list
  | Any of requirement list

type waiver = {
  gap : string;
  scope : string list;
  issuer : string;
  issued_at : int;
  expires_at : int;
  reason : string;
  compensating_controls : string list;
  recovery : string;
}

type claim = {
  id : string;
  text : string;
  scope : string list;
  source : source_ref option;
  owner : string option;
  risk : risk;
  status : lifecycle;
  (* Empty means "unclassified"; claim_risks always returns a semantic label. *)
  risks : string list;
  requirements : requirement list;
  falsifier : string;
  register : register;
  control : string option;
  waiver : waiver option;
  (* An external byte sequence is a subject only when the claim names both its
     road and digest. The run mounts one copy-local road to the verifier and to
     the control, so the control can break the artifact without touching the
     source outside the copy. *)
  artifact : artifact option;
  (* Its own environment when it declares one, else the one of the spec. *)
  environment : string option;
}
type environment = { class_ : string; fingerprint : string }
type producer = { class_ : string; identity : string; run : string option }

(* The tool that produced a record: the binary that wrote it. It is not a
   freshness binding - the evidence stays applicable when the tool changes -
   but the map names the difference, so the reader knows that the observer of
   the evidence is not the observer of the map. *)
type tool = { class_ : string; fingerprint : string }

type evidence = {
  claim_id : string;
  requirement : requirement;
  candidate_tree : string;
  materials_digest : string;
  definition_digest : string;
  verifier_digest : string;
  environment : environment;
  tool : tool;
  producer : producer;
  independence : independence;
  outcome : outcome;
  issued_at : int;
  valid_until : int option;
  evidence_ref : string option;
  control_reach : string option;
}

type execution_scale = Wall_clock_seconds | Tokens | Steps
type execution_log = {
  scale : execution_scale;
  value : float;
  observed_at : int;
  observed_by : string;
}

type state = Holds | Refuted | Inconclusive | Outdated | NeverChecked | Waived | Observed
type goal = { text : string; scope : string list; by : string; at : int; reason : string option }
(* The budget of the active map is the project's own line: the spec names
   it when the project wants another line than the tool's default. *)
type spec = { goal : goal option; claims : claim list; environment : string option; claim_budget : int option }

(* The effective environment of a claim: its own, else the one of the spec. *)
let effective_environment (spec : spec) (claim : claim) =
  match claim.environment with Some value -> Some value | None -> spec.environment

let lifecycle_to_string = function
  | Active -> "active"
  | Dormant -> "dormant"
  | Archived -> "archived"

let lifecycle_of_string = function
  | "active" -> Some Active
  | "dormant" -> Some Dormant
  | "archived" -> Some Archived
  | _ -> None

let valid_risk_label value =
  value <> ""
  && String.length value <= 128
  && not (String.exists (fun ch -> ch < ' ' || ch = '\127') value)

let claim_risks (claim : claim) =
  if claim.risks = [] then [ "unclassified" ] else claim.risks
let outcome_to_string = function
  | Pass -> "pass"
  | Fail -> "fail"
  | Inconclusive -> "inconclusive"
  | Infrastructure_error -> "infrastructure-error"
  | Not_run -> "not-run"

let outcome_of_string = function
  | "pass" -> Some Pass
  | "fail" -> Some Fail
  | "inconclusive" -> Some Inconclusive
  | "infrastructure-error" -> Some Infrastructure_error
  | "not-run" -> Some Not_run
  | _ -> None

let independence_to_string = function
  | Self_attested -> "self"
  | Fresh_context -> "fresh-context"
  | External -> "external"

let independence_of_string = function
  | "self" -> Some Self_attested
  | "fresh-context" -> Some Fresh_context
  | "external" -> Some External
  | _ -> None

let independence_rank = function Self_attested -> 0 | Fresh_context -> 1 | External -> 2

let source_kind_to_string = function
  | Madr -> "madr"
  | Adr_tools -> "adr-tools"
  | Arc42 -> "arc42"
  | Task -> "task"
  | Specification -> "specification"

let source_kind_of_string = function
  | "madr" -> Some Madr
  | "adr-tools" -> Some Adr_tools
  | "arc42" -> Some Arc42
  | "task" -> Some Task
  | "specification" -> Some Specification
  | _ -> None

let register_to_string = function
  | Fact -> "fact"
  | Hypothesis -> "hypothesis"
  | Judgment -> "judgment"
  | Undeclared -> "unknown"

let register_of_string = function
  | "fact" -> Some Fact
  | "hypothesis" -> Some Hypothesis
  | "judgment" -> Some Judgment
  | "unknown" -> Some Undeclared
  | _ -> None

let state_to_string = function
  | Holds -> "holds"
  | Refuted -> "refuted"
  | Inconclusive -> "inconclusive"
  | Outdated -> "outdated"
  | NeverChecked -> "never-checked"
  | Waived -> "waived"
  | Observed -> "observed"

let risk_to_string = function
  | Low -> "low"
  | Medium -> "medium"
  | High -> "high"

let risk_of_string = function
  | "low" -> Some Low
  | "medium" -> Some Medium
  | "high" -> Some High
  | _ -> None

let verdict_to_string = function
  | Green -> "green"
  | Red -> "red"
  | Unknown -> "unknown"
  | Vacant -> "vacant"

let verdict_to_exit = function Green -> 0 | Red -> 1 | Unknown | Vacant -> 3
