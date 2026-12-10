# ADR: the map names waivers that no longer apply

## Status

Accepted.

Accepted on 2026-12-10, on the `next` line. The decision was prepared through
the role dissection below; the owner accepted it as part of the visibility
improvements inspired by an external architecture-gate review.

## Context

A waiver is in force only while the claim needs it and time has not run out
(`lib/verdict.ml`). When the gap closes by other means - the claim starts to
hold on its own, or the window expires - the waiver stops applying and the
claim honestly returns to its computed state. The record itself, however,
stays in the specification, and nothing names it: the map can say
"nothing to do" over a dead record, and the verdict never changes either way.
The dead record is invisible debt, removable but silent.

An external review of a comparable tool (easement) showed the working
alternative: an acceptance that matches nothing fails as `unmatched`
(ADR-0010 there), so dead exceptions cannot accumulate silently. The same
liveness, translated to this method, does not need to fail a load - a waiver
is a decision, not a pattern - but it does need to be named.

## Decision

1. The map prints a `stale waivers` block: the number of claims that keep a
   waiver which no longer applies (expired, or the claim holds on its own),
   and the id of each claim.
2. The JSON map counts them in `coverage.stale_waivers`.
3. The next action names them when nothing more urgent is open: a stale
   waiver never outranks a refuted claim, a changed source, an uncovered
   file, or a claim that needs a fresh check.
4. The verdict does not change. A stale waiver waives nothing; naming it is
   debt removal, not a new obligation.

## Role dissection

- **Blind executor.** Given only this text, an agent implements:
  `stale_waivers = { claim in profile | claim.waiver <> None && state(claim) <> Waived }`;
  prints the block after `stale dormant`; counts in coverage; adds the
  lowest-priority next arm. No knowledge of the originating review is needed.
- **Discriminator.** Old and new rules diverge on a map where every claim
  holds and one claim keeps an unused waiver: the old map ends with
  `next: nothing to do`, the new one names the claim and the dead record.
  They also diverge on the in-force case (state `Waived`): both stay silent,
  because the waiver still applies.
- **Synthesis.** Objection: a stale waiver is harmless, and the map grows a
  line for nothing. Amendment: the line appears only when the debt exists,
  and the next action says "nothing to do" only when it is true. Objection:
  expired waivers are the owner's business. Amendment: the map names, the
  owner decides - the same boundary as `uncovered` and `stale dormant`.
- **Refutation.** If this decision is wrong, the control
  `sed -i '/stale waivers/d' bin/project.ml` removes the block and the
  verifier of the `waiver-liveness` claim must fail: a claim that holds with
  an unused waiver is no longer named.

## Consequences

- The text and JSON map gain one field; consumers that ignore unknown JSON
  fields are unaffected.
- A waiver that outlives its gap becomes visible the moment it stops
  applying, whether by expiry or by the claim closing on its own.
- Removing or renewing the record remains a human action; the map points at
  the claim, it does not edit the specification.
