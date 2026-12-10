# ADR: the context names what changed in a definition

## Status

Accepted.

Accepted on 2026-12-10, on the `next` line, as the second of the visibility
improvements inspired by an external architecture-gate review: that tool
reviews a policy change by what it newly permits, and this method reviews a
definition change by which field actually moved.

## Context

`mathc amend` and hand edits of `spec.json` both move the definition digest,
and the evidence of the claim goes stale. The map then says `outdated` and
the next action asks the owner to re-decide - but re-decide what? The owner
sees the claim became stale, not which part of its definition moved: the
risk, the requirements, the scope, the lifecycle. The re-decision answers a
question the tool never stated.

The decision record of an amendment carries the author and the reason, but
not the field-level delta, and a hand edit carries nothing at all. The last
committed specification is the only witness of what the definition was.

## Decision

1. `mathc context` gains a `definition_changes` list in its JSON output.
2. For each claim the last commit knows, the list names the fields whose
   JSON value differs between the committed claim and the current one, with
   `was` and `now`.
3. A claim the commit does not know is not a change of definition: it is a
   new claim, and the map already reports it.
4. The map and the verdict do not change. The delta is an answer to the
   owner's question, not a new obligation: evidence still goes stale by the
   digest, whatever the delta says.

## Role dissection

- **Blind executor.** Given only this text: read `spec.json` at `HEAD` with
  `git show HEAD:./spec.json`, parse it, compare each claim the commit knows
  field by field through the claim's JSON, and print the differing fields
  with `was` and `now` in the `context` output. No knowledge of the review
  that produced the decision is needed.
- **Discriminator.** Old and new rules diverge on an amended claim: the old
  `context` prints the map with no delta, the new one names the field that
  moved. They agree on a clean tree (`definition_changes` is empty) and on a
  claim born after the commit (absent from the list either way).
- **Synthesis.** Objection: the delta can grow large on a rename or a
  reformatting of the specification. Amendment: the fields are compared as
  JSON values, not text, so formatting does not appear, and a large delta is
  exactly what the owner should see before re-deciding. Objection: the last
  commit is an arbitrary baseline. Amendment: it is the baseline the owner
  controls, the same one `git diff` reads, and the map still refuses to
  judge evidence by it.
- **Refutation.** If this decision is wrong, the control
  `sed -i '/definition_changes/d' bin/commands.ml` removes the list and the
  verifier of the `definition-delta` claim must fail: an amended claim whose
  definition moved is no longer named.

## Consequences

- The `context` output gains one key; consumers that ignore unknown JSON
  keys are unaffected.
- A hand edit of `spec.json` now explains itself through the same delta as a
  recorded amendment: the owner sees the field, not only the stale claim.
- The delta never substitutes for the re-decision: it states what changed,
  and the review-source and re-evaluation verbs still record the decision.
