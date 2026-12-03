# ADR: the declared strength of a verifier and the control twin

## Status

Proposed. The owner has not decided. The format of the specification does not
change until the decision is made; this document prepares the change that
§7.12 of the architecture plan calls a release (schema 8, `mathc migrate`, the
release ritual), so that the decision can be argued with numbers and not with
words.

## Context

The first controlled comparison (2026-11-22, `protocol-vs-checklist`) found
two failures of the same kind: the machine confirmed a claim whose check did
not check what the claim declared. In T2 the negative control "passed" for a
foreign reason - the copy had no `node_modules`, all 258 test files fell for
that reason alone. In T3 the verifier's negative branch searched `aws-*`
while the subject uses `awsc-*`: the claim held, and the check caught
nothing. The report of 2026-12-01 (METHOD-QUALITY-REPORT, §5.3) names the
gap: control proves sensitivity, but not attribution, and the map cannot
distinguish "holds because the check is strong" from "holds because the
check is formal".

v7 closed the copy-side of this: a check that fails on the unchanged copy
asks the original subject, and a copy that cannot run the check at all is
`copy-failed` - an inconclusive, never a refutation and never a proof. What
remains open is attribution: the tool cannot tell "the verifier fell because
the control broke the subject" from "the verifier fell because the control
broke something else".

## The change being prepared

Two fields on a claim, both optional, both feeding the same rule:

- `catches`: the class of violations the verifier is declared to catch - one
  phrase naming the violation in the shape the falsifier names it;
- `control_twin`: a second control command that breaks the subject in a
  DIFFERENT way - the shape a neighbouring violation would take.

The rule of a high-risk claim with a twin: `holds` requires the control to
make the verifier fail (as today) AND the twin to leave it passing. A
verifier that catches everything - including its twin - proves sensitivity to
nothing in particular, and the map says so. A claim without a twin keeps the
rule of today: control reach `subject` and one honest failure.

## What it costs

- The format grows two fields on the claim: schema 8, `mathc migrate` for
  every consumer, the release ritual of §7.12 - CHANGELOG, version, page,
  fixtures on both sides, and a re-run of every project.
- Every high-risk claim of a consumer is asked for a twin: writing one is a
  human moment per claim - the price the owner pays per claim, forever.
- The tool cannot invent twins; it can only refuse to pretend.

## The stop rule

The rule of §16 of the methodology and of the report of 2026-12-01: if the
distinction between strong and formal holding does not change a single
decision of a single consumer in the pilot, the fields are not introduced.
The second controlled run (the one the utility measurement waits for) is the
place where this is decided: the runs of the protocol arm record whether a
twin would have changed any acceptance.

## What argues for it

- T3's `awsc-*` claim would not have held: the twin (a violation the check
  does catch) is exactly what a careful author writes when they think about
  what the check sees.
- The GRADE practice (the report of 2026-12-01, §6) lands on the same
  invariant set: declared strength without turning evidence into truth.
- The map learns to say why a claim holds - the answer a handoff needs.

## What argues against it

- The first comparison's defects were found by a human reviewer, not by a
  twin; nothing yet shows the twin pays its price per claim.
- The honest classification of v7 (copy-failed, the original subject as the
  judge of a cause) already removes the false confirmations the comparison
  actually caught. The twin addresses the narrower case: a control that
  breaks the subject in the wrong shape.

## The decision the owner makes

Whether the price per high-risk claim (one twin, written by a person, kept
in sync with the falsifier) buys an answer the reviewer would otherwise give.
The ADR stays `Proposed` until the second controlled run produces the
evidence the stop rule asks for.
