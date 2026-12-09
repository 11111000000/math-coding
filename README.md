# math-coding (format v7)

A checking layer between requirements, decisions, code and evidence. It shows
what is confirmed, what is stale, what remains unknown and which part of the
declared scope is not covered.

Русская версия: [README_ru.md](README_ru.md)

## The chain the kernel checks

Every claim names its scope, falsifier, evidence requirements and control; a
source is linked when present. Evidence records the subject, definition,
verifier and environment digests — so the map below is computed, not declared.

![The chain of format version 7: source, claim, code, evidence, verdict, with a gap arc back](site/src/assets/claim-chain.svg)

Execution-cost observations are separate from Evidence about correctness.
They never mix and never raise confidence in a claim.

## Methodology

A self-contained normative description:
**[Math Coding: the methodology of linked, fresh and verifiable evidence](skills/math-coding/references/METHODOLOGY.md)**
(Russian). It requires no knowledge of the project history and defines the
concepts, the protocol, the verdicts, human decisions, the working loop and
the limits of applicability.

The map of the remaining documents (Russian):

- `GOAL.md` — purpose, utility hypothesis and measurement criteria.
- `PHILOSOPHY.md` — principles and their motivation.
- `AXIOMS.md` — the exact contract of the current implementation and the
  limits of the CLI.
- `docs/ENGINEERING-PRACTICES.md` — mandatory engineering rules.
- `docs/V5-ARCHITECTURE-AND-PLAN.md` — architecture, stages and the history
  of decisions.
- `docs/V5-DEFECT-CATALOG.md` — negative scenarios and the safety case.
- `docs/measurements/` — the universal measurement protocol, the ledger
  validator and synthetic fixtures; they are not norms of the method. Field
  data — the integration inventory, task journals, comparisons and reports —
  lives in an external laboratory repository, separate from this one.

## Installation

From the source directory:

```sh
./install.sh
```

Without sudo it installs the static `~/.local/bin/mathc` and
`~/.local/bin/mathc-stand`, `mathc.build-id` and a user-scope skill into
`~/.agents/skills/math-coding`. Together with the skill, a setup guide and
the complete methodology are installed. Nix is needed only for the build;
running requires the system Git, a POSIX shell and the verifier commands of
the project.

Reinstallation is idempotent. A foreign or modified file is not overwritten
without an explicit `./install.sh --force`; replaced files are kept as
`*.backup`. Other paths are set with `--bin-dir`, `--skill-dir` or the
variables `MATHC_INSTALL_DIR` and `MATHC_SKILL_DIR`. `MATHC_PACKAGE` selects
an already built portable package.

Verify the installation:

```sh
mathc --version             # expected: mathc 7
mathc --help
mathc help add
```

Full setup guide: `skills/math-coding/references/PROJECT-SETUP.md` (Russian).

## Connecting a project

Inside an existing Git repository:

```sh
mathc adopt
mathc init                    # only if spec.json is absent
mathc goal "GOAL" "src/,test/" "OWNER"
mathc add ID "REQUIREMENT" "src/file.ml,test/file.ml" "FALSIFIER" fact \
  --requirement "verifier:PROJECT_COMMAND" \
  --control "BREAKS_THE_SUBJECT" \
  --risk high
mathc run
mathc install
mathc doctor
```

Instead of changing the directory you can pass `--root /absolute/path`. The
goal and the owner are set by a human. The scope of a claim includes both the
subject and the files of the check.

`run` executes the verifier on the candidate and the negative control in an
isolated copy, then shows the current verdict, states, `uncovered` and one
next action; `run --json` returns the same map as JSON. A machine `holds`
requires a fresh `pass`, sufficient independence and a control that changed
the subject and made the verifier reject the change.

`Green` means all declared claims are `holds`. It does not mean full coverage
or a proof of program correctness; see `uncovered` and `next`.

The map separates the useful signal from advisory detail. The primary
`coverage` object shows active and archived claims, risk levels, open
high-risk claims, `Observed`, claim-budget excess and semantic risks. The
list of uncovered files stays nearby but does not eclipse the semantic risk.

### Progressive formality

- `--risk low` and `--risk medium` allow a verifier without a control: the
  state will be `observed`, not `holds`.
- `--risk high` requires a control; only such a claim can become `holds`.
- `mathc archive ID --by OWNER --reason WHY` removes an accepted claim from
  the active map and the run without deleting history.
- `mathc dormant ID --by OWNER --reason WHY` removes a still-important claim
  from the ordinary gate while keeping it available to `mathc run --all`;
  `mathc activate ID` returns it to the active map.
- `mathc bundle FILE` exports the spec and evidence; `mathc bundle FILE
  --import` carries them into another clone. The map still checks the
  environment fingerprint.

Everyday development starts with one to three change-scoped claims, not with
a map of the whole repository.

## Sources and human decisions

`adopt` and `import-adr` are read-only. An active claim is declared
explicitly via `add --source PATH`. A change of the source requires a real
review and a new run:

```sh
mathc re-evaluate
mathc review-source ID --by OWNER --reason "REVIEW_REASON"
mathc run
```

![ADR change loop: source changed, outdated, review-source, run, holds](site/src/assets/adr-change-loop.svg)

The review keeps the author, the reason, the time and the previous digest,
clears the waiver and does not rewrite the source.

- `record` records a human review that was actually performed, for a declared
  `review:AUTHORITY`.
- `waive` records a time-limited risk acceptance; it is not a `pass` and not
  a coverage of a `fail`.
- `authorize` records an authorization for a protected transition in
  `policy.json`.
- `approve` approves the commands an agent may execute in the project.
- These commands keep a journal of decisions; they do not authenticate
  identity.
- `install` updates only the marked block of `AGENTS.md`; `doctor` checks
  the setup without fixing anything.

### Agent command approval

The agent surface (`mathc mcp`) executes commands in the project tree, and a
command declared through this surface is arbitrary. Therefore a human
approves the commands first, and the surface executes only approved commands:

```sh
mathc approve --by OWNER --reason "REASON"
mathc approve --by OWNER --reason "REASON" --command "grep -q expected subject.txt"
```

Without `--command` the approval covers the commands the specification
declares now: the checks of all claims and the control of each of them. The
approval is a growing decision journal in `.math/v7/approval.json`, bound to
the commands themselves and not to the set of claims: a command nobody
approved does not pass under the approval of another.

A new claim proposed by an agent is approved by name: its check and its
control are two commands, and each requires its own `--command`. While only
one is approved, the surface refuses and names the second.

Without an approval, `add` and `run` over MCP refuse and name the commands
themselves and the human step. This is a protocol gate of the agent surface,
not a sandbox: a process that can write the tree bypasses it as easily as any
journal record.

`run` and `add` responses over MCP carry structured approval provenance: for
each command — who approved it, when, why and its digest. A refusal contains
`unapproved_commands` and `human_command`, not only text.

Utility is measured separately from working order. The measurement contract
is [docs/UTILITY-MEASUREMENT.md](docs/UTILITY-MEASUREMENT.md); the executable
pilot kit is `docs/measurements/pilot-kit.sh`. Until a preregistered external
comparison, the honest state is `not measured`.

Exit codes: `0` — green or a successful action, `1` — red or a protected
refusal, `2` — an invocation error, `3` — unknown/vacant, `4` — the run was
stopped, `5` — the tool could not answer. Code `3` says that the state is not
established; code `5` says that the tool broke, and that is not the same
answer. `mathc help COMMAND` shows the exact reference.

## Development

```sh
nix develop
dune build --root .
dune runtest --root . --force
./_build/default/bin/mathc.exe --root . map
./_build/default/bin/mathc.exe --root . next
```

Packages: `nix build .#default`, `nix build .#stand`, `nix build .#portable`.
Delivery checks:

```sh
sh test/package_smoke.sh
sh test/package_smoke.sh portable
sh test/agent_onboarding.sh
```

The dev shell comes from the binary cache: the full `nodejs` is forbidden as
a substitute and builds from source for twenty minutes, so the shell carries
`nodejs-slim_22` with `npm` and `corepack`. On entering the shell,
`scripts/keep-dev-shell.sh` leaves an environment root in
`~/.cache/nix/roots/math-coding-dev` — without administrator rights — and the
garbage collector no longer takes the toolchain. Check:
`sh test/dev_shell_smoke.sh`.

The packages of the two JavaScript projects are prepared once per job, in the
tree of the job. The console check runs in a copy of the tree, and the copy
carries no packages: before, every copy installed them anew and paid for the
network separately. The copy takes the ready packages from there
(`MATHC_CONSOLE_PLUGIN_DEPS`, `MATHC_CONSOLE_PAGE_DEPS` — the path to the
prepared package tree), and without a prepared tree the rule installs the
packages itself. The rule's check: `sh test/console_deps.sh`.

Packages are not put into the store: the store cache of the gate is read and
written on every run, and 460 MB of packages in it eat more time than the
copies save. The npm cache already carries the downloads.

The Nix builder cannot reach the registry: it has no resolver of its own,
and a build without chroot is rejected when the sandbox is strict (that is
how the runner of the gate is set up). Therefore the job installs the
packages, not the derivation.

`agent_onboarding.sh` uses `MATHC` and `MATHC_STAND`; the exact command is
shown by the self-run claim `external-onboarding` in `spec.json`.

The site is generated from the source pages, the specification and the live
map:

```sh
sh site/build.sh
sh site/check.sh
```

`site/dist` is an ignored build output.

## Current status

Unit, integration, package and onboarding checks verify the implementation,
but do not prove a growth of development efficiency. The external three-arm
comparison — regular work, the checklist and the full protocol — has not been
run yet. Its self-contained protocol is in
`docs/measurements/BENCHMARK-PROTOCOL.md`.

The full dependency graph of ADRs remains separate work. Evidence is local
and does not enter Git; in a fresh clone the checks run anew, unless carried
over explicitly via `mathc bundle`.
