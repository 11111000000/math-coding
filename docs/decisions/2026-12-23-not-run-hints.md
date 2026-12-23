# ADR: a not-run check names the declaration that closes it

## Status

Accepted. The owner ordered this as the next item of the plan on 2026-12-23:
«Продолжай план: M5 (диагностика not-run)».

## Context

When a check calls a tool the check environment does not carry, the process
answers exit 127, and the method correctly classifies the observation as
`not-run` - never a refutation (AXIOMS, observation 1). What the map said
about it was «the check could not start», and what the run printed was a
bare outcome line. The yeah agent of 2026-12-23 hit exactly this and had to
dig the cause out by hand: the tool - bare `emacs` - was missing from the
PATH of the shell the run came from, and nothing in the tool's own output
connected the failure to the declaration that fixes it.

The objection was recorded and rejected: the evidence record could carry the
missing tool's name, but that is a change of the evidence format - a new
field for diagnostics - and the rule of this repository is that commands and
fields enter only with their own accepting and rejecting fixtures and a
ritual. The wording of derived hints is not the evidence: the verifier
command the next action already names shows which tool was called, and the
declaration itself is one verb away.

## Decision

1. The next action of a `not-run` claim names the declaration: «declare the
   environment the check needs (mathc environment ENV)».
2. The run's output says the same beside the bare outcome line.
3. The infrastructure hint carries the full closure and names where to read:
   `mathc help environment`.
4. The classification is untouched: 126/127 stays `not-run`, exit 1 stays
   `fail` - the contract of exit codes does not move (AXIOMS, observation 1).

## Consequences

- The hint fixture proves the cause, the closure and the named reading.
- The CLI fixture proves a real run of a missing-tool claim answers
  `not-run` and the next action carries the declaration.
- The negative control deletes the declaration from the next action: the
  fixtures of the wording fall.
