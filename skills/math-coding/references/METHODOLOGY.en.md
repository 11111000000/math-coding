# Math Coding: the methodology of linked, fresh and verifiable evidence

This document defines the method on its own. It does not describe installation,
the implementation language or the history of the project.

This text and its Russian twin are one document in two languages: a change to
one is a change to the other, and a check holds them to one shape.

## 1. Definition

Math Coding is a methodology for managing claims about the result of
development and the evidence records that confirm, refute or leave those
claims undetermined.

The method links the human goal, the sources of decisions, the verifiable
subject, the acceptance conditions, the observations and the decisions about
risk. Its unit of work is not a file, a task or a test, but **a claim with
explicit boundaries and acceptance conditions**.

Math Coding is not a complete development process. It does not prescribe how to
explore a task, choose an architecture or write code. It defines how to keep
and revise the justification of a result after a requirement or a decision has
appeared.

## 2. Questions and result

The method answers six questions:

1. What must be true about the result?
2. To which scope does this claim belong?
3. Which observation is able to confirm or refute it?
4. Does the observation apply to the current subject, definition, check and
   environment?
5. Which part of the scope remains uncovered or unknown?
6. Which action is required next?

The result of applying the method is not the statement "the work is complete"
but a verifiable map:

- the overall verdict;
- the state of every claim;
- the uncovered paths;
- the risks accepted by a human;
- the next action.

## 3. Roles

**The owner** sets the goal, the boundaries of the scope and the
responsibility. The owner reviews sources and subjective judgments, accepts
risks bounded in time and authorizes protected transitions.

**The executor** changes the subject and declares verifiable claims. The
executor may be a human or an agent.

**The checker** produces an observation. It may be an executable check, an
external system or a human performing a review.

**The tool** executes the declared commands, keeps the observations, computes
the states and shows the gaps. It does not become the owner of the goal and
does not replace a human decision.

One person may hold several roles at once, but the provenance of the evidence
must reflect the actual separation, not the name of the role.

## 4. Goal, source and claim

### 4.1. Goal and scope

The goal contains:

- **AIM** — the human-provided meaning of the work;
- **SCOPE** — the boundaries within which coverage is computed;
- **OWNER** — the owner of the goal.

The scope limits the conclusions of the method. It is not a proof of the
importance of every file inside it, and it does not turn into a universal
wildcard for freshness.

### 4.2. Source

The source explains where a claim comes from: a specification, a task or an
architecture decision record (ADR). The source is optional.

The link to the source holds its kind, its path, an optional section and a
digest — a content fingerprint. An import or a detection of the source creates
a draft but does not activate an obligation automatically.

The source keeps motivation and history. The claim links them to the
verifiable subject without duplicating the source itself.

### 4.3. Claim

Every active claim contains:

- an identifier and a wording;
- a subject scope inside the scope of the goal;
- an optional link to a source;
- an owner;
- a risk and a lifecycle;
- review events;
- a falsifier;
- a register;
- acceptance conditions;
- a negative control for machine checks;
- an optional acceptance of risk.

The risk (`low`, `medium`, `high`) scales the requirements for the evidence,
and the lifecycle (`active`, `dormant`, `archived`) scales the participation
of the claim in the ordinary gate. The classification by itself confirms
nothing.

### 4.4. Register

The register describes the kind of the claim, not the degree of its truth:

- `fact` — an objectively verifiable statement;
- `hypothesis` — a preliminary statement that is subject to the same honest
  check but remains marked as a hypothesis;
- `judgment` — an assessment that an authorized human has to make themselves;
- `unknown` — the kind of the claim is not declared yet.

The register does not lower the requirements for the evidence. `judgment` is
established only by a declared human review with sufficient independence. A
machine check neither establishes nor refutes such a judgment.

### 4.5. Falsifier

The falsifier describes an observation that is incompatible with the claim. It
answers the question: "Which state of the world would show that the claim is
false?"

The falsifier is neither a check command nor a negative control. It is the
semantic boundary of the claim.

## 5. Acceptance conditions

The acceptance conditions form a tree:

- `verifier:COMMAND` — an executable check;
- `review:AUTHORITY` — a review by the appointed authorized person;
- `all(...)` — every branch is required;
- `any(...)` — one confirmed alternative is enough.

A list of top-level acceptance conditions is read as `all`.

`All` is confirmed only when every branch is confirmed. Any refuted branch
refutes `All`. The indeterminacy of one branch does not hide a refutation in
another: after `inconclusive`, `infrastructure-error` or `not-run` the
remaining required branches are executed. After a `fail` the later branches may
be left unexecuted, since the outcome of `All` is already determined.

`Any` is confirmed after the first confirmed alternative, and the later
alternatives may be left unexecuted. `Any` is refuted only when every
alternative is refuted. In every other case the result is undetermined.

## 6. Observation and evidence record

### 6.1. Outcome of an observation

An executable check gives one of five outcomes:

- `pass` — the check ran and accepted the subject;
- `fail` — the check ran and rejected the subject;
- `inconclusive` — the check gave no definite result;
- `infrastructure-error` — a timeout, a signal, an environment failure,
  truncated output or another infrastructural failure got in the way;
- `not-run` — the check was not started, for example because the program is
  missing.

These outcomes describe an observation, not the state of a claim. `pass` is
not yet `Holds`; `not-run` is not `Refuted`.

### 6.2. Evidence record

The evidence record links the observation to:

- the identifier of the claim and the acceptance condition;
- the candidate revision;
- the digest of the subject;
- the digest of the definition of the claim;
- the digest of the check and of the control;
- the execution environment;
- the fingerprint of the tool, separately from the environment;
- the producer and the run;
- the level of independence;
- the outcome;
- the time of issue and an optional validity period;
- a reference to the source materials, when there is one;
- the result of the control reaching the subject.

Here "evidence" means a verifiable record of an observation and of its
provenance, not a mathematical proof of the correctness of a program.

The accounting of time, steps, tokens and cost belongs to execution. Such
records are not evidence of correctness and do not raise trust in a claim.

## 7. Negative control

The negative control shows that a check is able to reject a particular
violation, and does not accept any subject.

The protocol:

1. Run the check on the original subject and obtain `pass`.
2. Create an isolated copy of the actual working state: tracked and untracked
   files, except the ignored ones (dependencies and build artifacts are not
   part of the subject of the evidence).
3. Run the same check on the untouched copy. A copy that cannot run the check
   on its own proves nothing by its refusal: if the check does not pass in the
   copy, the observation is `inconclusive` with the reason "copy-failed", and
   a machine `Holds` is unreachable.
4. Apply the control change to the copy.
5. Compare the digest of the subject before and after: the control must change
   exactly the subject of the claim.
6. Run the same check again in the copy.
7. Obtain an ordinary rejection of the check — `fail`.

Only the combination "the subject changed, the check rejected the change"
proves that the control reached the subject. A change of unrelated files, no
change at all, a continuing `pass` and an infrastructural failure give no
machine confirmation.

The control must be a plausible violation: it breaks the subject the way the
subject can violate the requirement. The tool cannot tell a plausible
violation from an artificial one — that is what a reviewer reads, next to the
requirement.

Heavy paths may be excluded by the project through `mathc copy-excludes`; the
isolated copy does not write them even at the checkout phase.

An external artifact joins the subject when the claim declares its path and
sha256 (`artifact`). The run verifies the bytes against the digest before the
first observation, puts the declared artifact into a private copy and gives
the check and the control the name `MATHC_ARTIFACT`. The control breaks the
copy, not the original. The digest of the materials adds together the scope of
the repository and the digest of the artifact: a change of either part makes
the record stale.

A check that needs the dependencies of the project declares the environment it
runs in: the environment prefix prepares the environment before the check.
Without it the copy cannot run the check — and the observation honestly names
the reason instead of declaring proven a control that proves nothing.

A check whose result depends on its own traces (it checks for absence and
leaves presence behind) makes the copy dirty: the pre-check leaves traces, and
the control may turn out proven for a reason of its own. Such a check declares
the environment it runs in and prepares it anew.

If a claim uses several machine checks, the sensitivity of every required
check must be proven. The control command must not change the live tree.

The absence of a control does not refute a claim: it makes machine
confirmation unavailable.

One successful control proves sensitivity only to the chosen violation. It
does not prove the completeness of the test set or the correctness of the
criterion of the check.

## 8. Freshness

An evidence record applies to the current state only when the following match:

- the subject and its significant properties, including the modes of files;
- the definition of the claim;
- the check and the control;
- the execution environment;
- the condition the record is matched to.

The validity period must not have expired, and the time of issue must not lie
in the future.

The binding to the subject applies to a machine check. A human decision is
bound to the decision, not to the bytes of the document that carries it: a
document that keeps growing (a plan, a wave journal) does not make the
decision stale. The decision stays applicable while the definition of the
claim, the review condition, the term and the required independence are
unchanged. A decision that changed in substance is revised explicitly — §12.

A Git revision is kept as the provenance of the candidate but does not
replace the digest of the actual working subject. A change of an uncommitted
or untracked file is also able to invalidate evidence.

The fingerprint of the environment limits the meaning of freshness: only the
environment that actually enters it counts. A change of the operating system
or of the pinned toolchain requires a new check when these components are part
of the fingerprint. The fingerprint of the tool lives separately from the
fingerprint of the environment: the executable is not part of the fingerprint
of the environment, so a change of the build does not make an observation
stale, and the map names the reason `tool-changed`.

For every condition the latest applicable record is used: first by the time of
issue, and when those are equal, by the later position in the journal.

## 9. Independence

The provenance of the evidence is marked with one of the levels:

- `self` — a self-declaration of the executor;
- `fresh-context` — a separate execution of the declared check with a recorded
  producer and environment;
- `external` — an external system or a separately recorded human review.

A machine `Holds` requires at least `fresh-context` and a successful control
of the subject. A review requires the level declared in its condition. Weaker
evidence does not replace what is required through a fallback.

`fresh-context` does not mean an independent author of the requirement, an
independent author of the test or another person. It denotes a procedural
separation of execution and a record of provenance. `external` is not a
cryptographic authentication of identity.

The independence of a check does not prove the independence of the requirement
itself or the correctness of the chosen criterion.

## 10. Claim states

- `NeverChecked` — no applicable observation has happened yet.
- `Outdated` — the observation is stale, has expired, belongs to another state
  or the source has changed.
- `Refuted` — an applicable observation rejected the claim.
- `Inconclusive` — the available observations neither confirm nor refute the
  claim.
- `Observed` — the check passed, but its sensitivity is not proven by a
  negative control.
- `Waived` — a valid decision of the owner marks an undetermined gap as an
  accepted risk.
- `Holds` — every required acceptance condition is met.

A machine `Holds` requires at the same time:

- the outcome `pass`;
- a fresh record for the current subject, definition, check and environment;
- sufficient independence;
- a proven reach of the subject by the control;
- the satisfaction of the composition of the required conditions.

For a human review no negative control is required: the review itself is the
declared source of the assessment, but its record must also be fresh and
sufficiently independent.

`Observed` is an honest but weaker level: the check ran and passed, yet the
method does not assert that it would reject a real violation. Such a result is
useful for quick feedback but gives no `Green`.

The absence of a record is neither a confirmation nor a refutation.

## 11. Verdict, coverage and completion

Over a non-empty set of claims the verdict is computed:

- `Red` — at least one claim is `Refuted`;
- `Unknown` — there is no refutation, but not every claim is `Holds`;
  `Observed` belongs to `Unknown`, not to `Green`;
- `Green` — every declared claim is `Holds`.

An empty set of claims gives `Vacant`. `Refuted` dominates over the other
states. `Waived`, `Outdated`, `NeverChecked` and `Inconclusive` give no
`Green`.

Coverage is computed separately. A file of the goal scope falls into
`uncovered` when the subject scope of no active claim includes it. The service
files of the method and the reports of measurements are not part of the
subject by default.

The map prints the scope of the goal next to `uncovered`. "0 uncovered files"
means "nothing is uncovered inside this scope", not "the project is covered":
a file outside the goal scope is not part of coverage and is not counted.
Without a declared goal the scope is empty, and the map says so directly
instead of showing a coverage that does not exist.

`Green` may coexist with `uncovered`: the verdict is about the claims, not
about the whole scope. File coverage does not prove the semantic completeness
of the requirements either.

Three outcomes are distinct:

1. **The obligations are confirmed** — every claim is `Holds`.
2. **The declared scope has been worked through** — in addition, there are no
   unexamined `uncovered`.
3. **The result is accepted by a human** — the owner accepts the result
   separately, on the basis of the map.

The next action is chosen in this order: the review of a changed source, the
handling of a refutation, the restoration of an unknown state, the exploration
of an uncovered path. Only after that is the scope considered worked through.

The next action must be something that actually closes the claim. An action
that by definition cannot close it is not a hint but a dead end: a check does
not close a claim that waits for a human decision, and a human decision does
not close a claim that waits for a check. Therefore a claim that waits only
for a review calls for the review record, and a claim with an open check left
calls for a re-check.

## 12. Changes and revision

A change of the subject, the definition, the check, the control or the
environment requires a new check. The old observation stays in the journal but
does not confirm the new state.

When the source changes:

1. the claim becomes `Outdated`;
2. the owner actually revisits the decision;
3. the revision record keeps the author, the reason, the time and the previous
   digest;
4. the earlier acceptance of risk is revoked;
5. new checks are run.

A source review confirms no code. The source itself and its history are not
rewritten by the tool.

A revision applies to the live carriers of a decision as well. The carrier of
a decision is the document that carries the decision: an ADR, a plan, a wave
journal. The source is an ADR linked to the claim; the carrier of a decision
is what the decision is written in. When the carrier changes, the owner
revisits the decision: they look at the changed carrier and confirm that the
decision still stands. The earlier record stays in the journal and is read as
the previous one, and the new record is the same decision, confirmed after the
change of the carrier. A revision of the carrier confirms no code: code is
confirmed by a check.

If a decision has no carrier, start the simplest one: one journal file, one
entry per unit of work. This is a default, not a requirement: the method
requires that a recorded decision have a carrier and does not prescribe its
form — an ADR, a plan or a wave journal all fit.

A live carrier of a decision — a document that keeps growing — is not a source
in the sense of this list: a human decision is bound to the decision itself
(§8). When the decision has changed, the human revisits it explicitly: a new
review record fixes the author, the reason and the time, and the earlier
decision stays in the journal and is read as the previous one. The revision is
made by the owner of the claim or the author of the earlier decision; without
an earlier decision there is nothing to revisit. The reason is kept in the
reference field of the record (`evidence_ref`): format v5 has no separate
field for the reason.

The journal of evidence is appended to, not edited towards a desired outcome.
Local evidence is not carried into a new clone automatically: there the checks
are run anew.

A portable record may be imported explicitly. A full transfer (`bundle
--import`) restores the project; a merge of evidence (`bundle --merge`) adds
records to the current specification but does not replace it and does not
settle the question of freshness. The map applies the same bindings to a
transferred record as to a local one; a partial run after a merge executes
only the claims whose binding does not hold.

A change of the format version leaves the project with a readable gate. The
tool the project uses — the one its CI calls and the one it installs — must be
the one that reads the new format BEFORE the migration lands in the tree: the
previous version does not read the new specification. The migration rewrites
the page for agents so that it names the verbs of the new version, and says
which tool the project now needs. A gate that reads the old format fails after
the migration — and that is not a breakage of the migration but a step of the
ritual left undone.

## 13. Human decisions

A review is recorded only in the name of the human who actually performed it,
and only for the declared review condition. The record contains the outcome
and, when needed, a validity period.

A decision is recorded once and stays applicable while the definition of the
claim, the review condition, the term and the required independence are
unchanged. A change of the document that carries the decision does not by
itself revoke the decision: a revision of a decision is a separate action of a
human (§12), not a consequence of an edit to the document.

The acceptance of risk — a waiver — contains:

- the concrete gap and scope;
- the owner of the decision;
- the reason;
- the interval `[issued_at, expires_at)`;
- compensating controls;
- a recovery plan;
- review events.

A waiver is in force only inside its interval. It does not turn a failure or
an unknown into a `pass`, does not cover `Refuted` and gives no `Green`.

Protected changes require a policy declared in advance and the authorization
of the person it appoints. A policy does not authorize itself.

Records of review, risk, revision and authorization are a journal of
decisions, not a proof of identity or a protection from the owner of the
files.

### 13.1. Progressive formality

The method distinguishes four levels of work:

1. **L0 — CI.** Ordinary build, lint and tests. No claims are created.
2. **L1 — observed.** An acceptance claim is closed by an existing check or
   by CI. No negative control is required; the state is `Observed`.
3. **L2 — sensitive.** A risky claim gets a verifier and a negative control.
   Only this level can give a machine `Holds`.
4. **L3 — audit.** L2 is joined by a portable evidence bundle and an explicit
   fingerprint of the environment.

The risk of a claim is chosen by hand or from a template: `low`, `medium`,
`high`. `low` and `medium` allow work without a control and stay `Observed`.
`high` requires a control; without it a claim cannot be `Holds`.

Active claims live together with the task, the pull request or the change.
After acceptance they are archived and leave the active map and the run;
long-lived invariants stay tests and CI, and do not accumulate in the map.

A claim that is still important but must not press on the ordinary gate is
moved to `dormant`: it leaves the active map and the budget but stays in the
catalog and in the full run (`mathc run --all`). Such a claim gives the
ordinary verdict no `Green` and covers no scope by default. If it is needed in
the main gate again, it is returned with the command `activate`, and the
earlier evidence is not considered fresh after the change of lifecycle.

## 14. Working cycle

1. The owner formulates the goal, the scope and the responsibility.
2. The executor, read-only, studies the existing sources, requirements and
   checks.
3. One to three important claims are chosen, and the whole repository is not
   described at once.
4. For each one the subject, the falsifier, the register, the risk, the
   acceptance conditions and, for the `sensitive` level, the negative control
   are defined.
5. The checks and the controls are run; the observations are kept.
6. The states, the verdict, the coverage and the next action are computed.
7. Refutations are handled without weakening the check for the sake of a green
   result.
8. Unknowns are restored by a new check or stay in the map honestly.
9. Changes of sources and of the subject call for a revision and a repeated
   run.
10. When work is handed over, the goal, the states, the coverage, the risks and
    the next action are passed on — not only the declaration "everything is
    done".
11. After acceptance a change-scoped claim is archived; long-lived invariants
    stay in CI and in tests.

Reading the map changes no project. Running checks and recording decisions are
explicit actions. Controls are executed in isolation. Unfamiliar commands from
a foreign repository are first checked as potentially untrusted input.

A partial run is the default of `mathc run`: it executes only the claims whose
binding stopped holding and leaves the rest as they are: their observations
still speak for them. A full run is explicit: `mathc run --full` executes every
declared active check, and `mathc run --all` the active and the `dormant`
ones. The rule of selection is the same rule of freshness the map uses, so a
partial run cannot skip a stale observation. A claim whose subject cannot be
read is executed anyway: the method does not skip a claim it does not see. A
partial run does not weaken the binding — for the executed claims it performs
the same checks and controls as a full one.

A run measures the price of its work. The time around all the works of a claim
(the check, the negative control and the repeated check after the control) is
an observation of cost: by it one sees which check to look at first. The
report of the run names the total machine time, the number of claims and the
most expensive claims first; the journal of the runs keeps the same price so
that it is not lost together with the terminal. The price is not evidence: it
changes neither the outcome of the observation, nor the state of the claim, nor
the verdict of the map.

A run has a limit of its own (`mathc run --limit SECONDS`, 3600 seconds by
default): a consumer must not impose a limit from outside. The limit is
checked between claims, so a check that is already running is not cut off
mid-word. A signal from outside is a request to stop, not a reason to
disappear: the run stops the running check, says how many claims it managed
and why it stopped, and hands over the map over what was observed. A stopped
run exits with code 4. A check stopped halfway gives no observation: the claim
keeps the observation it had — the map stays honest after an interrupted run
as well.

## 15. Example

Suppose a script must print `hello math-coding`, and a shell check compares
its actual output with this string.

The goal:

```sh
mathc init
mathc goal "the command prints the expected text" "scripts/,test/" "owner"
```

The claim:

```sh
mathc add hello "the command prints the expected text" \
  "scripts/hello.sh,test/check_hello.sh" \
  "the check accepts another text" fact \
  --requirement "verifier:sh test/check_hello.sh" \
  --control "sed -i 's/hello math-coding/hello broken/' scripts/hello.sh"
mathc run
```

Both the subject and the check are inside the scope. Therefore a change of
either invalidates the earlier record.

If the original check passed, the control changed `scripts/hello.sh` in an
isolated copy, and the repeated check rejected the result, the machine
condition may receive `Holds`. If there are no other claims and no uncovered
paths, the map shows `Green` and the absence of a next action.

This result means only that the expected text is confirmed by the current
check with a proven sensitivity to the chosen change. It does not prove the
other properties of the script.

## 16. Evaluation of usefulness

The method is evaluated by the accepted result, not by the number of claims,
checks or calls of the tool.

On equal tasks, ordinary work, a short checklist and the full protocol are
compared. The main scenario is the handover of work to the next executor.

Before a measurement the tasks, the acceptance criterion and the order of
independent evaluation are declared. All outcomes count, including the
unsuccessful ones.

What is measured:

- the time to an accepted result;
- handover time and repeated research;
- defects discovered after acceptance;
- returns for rework;
- false "everything is checked" statements;
- manual actions;
- the actual time, tokens and full cost.

The guide for adoption is a substantial reduction of the handover of work and
a reduction of at least 30% in the number of defects discovered after
acceptance or of returns, with the full cost growing by no more than 10–15%.
Before an independent comparison this is a criterion of evaluation, not a
confirmed effect.

Usefulness is evaluated by three separate observations:

1. **Working order** — the map, controls, bundle, archive and agent boundary
   behave as declared.
2. **Overhead** — the price of the protocol against the direct execution of
   verifiers.
3. **Usefulness** — accepted results, returns, handoff, repeated research and
   the full cost in a preregistered comparison.

The first two do not replace the third. One early controlled run did not
confirm the superiority of the full protocol; it is a direction, not a stable
conclusion. The absence of a closed observation window, of repeats and of a
second model stays visible as `not measured` or as a human decision not
taken.

A known false `Green` stops the release. Damage to the live tree stops the
controls. Two independent losses to a simple checklist require the
simplification or removal of a mechanism, not the addition of new complexity.

## 17. The limits of the method

- The specification sets the requirements; the method links them to the
  evidence.
- An ADR keeps the motivation and the history of decisions.
- Tests and external systems produce observations.
- The method computes the status only of the declared claims and the coverage
  only of the declared scope.
- A negative control checks the sensitivity to a particular violation.
- Independence describes the provenance of the check, not the truth of the
  requirement.
- The journal of human decisions does not replace authentication.
- A human decision is bound to the decision itself, not to the bytes of its
  carrier: an edit to a growing document requires no revision of the decision.
  But the method does not tell "the decision changed in substance" from "the
  carrier changed": that distinction is made by a human, revisiting the
  decision explicitly (`mathc review-decision`).
- `Green` is not a proof of the full correctness of the program.

## A short glossary

| Term | Meaning |
|---|---|
| claim | a verifiable statement |
| scope | the boundaries of the goal or of the subject of a claim |
| falsifier | an observation incompatible with the claim |
| verifier | an executable check |
| negative control | a change that must break the check on an isolated copy |
| evidence | an observation with its binding and provenance |
| freshness | the applicability of a record to the current state |
| independence | the actual separation of the producer of the evidence |
| Holds | the state of a confirmed claim |
| Green | the verdict where every declared claim is `Holds` |
| uncovered | the paths of the goal scope outside the subjects of the active claims |
| waiver | a human acceptance of risk bounded in time |
