# ADR: the claim budget becomes a project setting

## Status

Accepted. The owner moved the budget of the active map from the tool to
the project on 2026-12-21 (az, in session: «это должно настраиваться в
проектах, а не в math-coding'е самом — не нужно пересобирать»). The
meaning the previous decisions gave the line is unchanged: the budget
binds one change - the line where a change is asked to split - not the
ceiling of a repository's map.

## Context

The budget lived as a constant in `bin/project.ml` since the decision of
2026-12-02, and every raise (8 to 40, 40 to 50, 50 to 60) was a change of
the tool: a new ADR, a version bump, a rebuild and an install of mathc,
and a digest change that touched the evidence of every consumer at once.
The number is the hygiene of a project's map, not a contract of the
method: a project whose map legitimately outgrows the line had to move
the tool to say so, and the yeah repository hit exactly that on
2026-12-21 (66 active claims against the budget of 60) - the raise of
the tool would have been the fourth rebuild for the same kind of
decision.

## Decision

1. The spec of a project may name its own line through `claim_budget`
   (an integer from 1 to 1024, optional). The tool reads it; the map,
   the next action and the JSON coverage answer it.
2. Without the field the tool carries the default of 60 - the line the
   decision of 2026-12-19 left behind.
3. A change of a project's budget is a change of the project's spec, not
   a change of the tool: no rebuild, no version bump, no digest move.

## Consequences

- The fixture of the budget tests both lines: the default of the tool
  and the named line of the project.
- A repository that wants a higher ceiling records the number beside its
  claims, where its owner already reviews it; the tool stops being the
  bottleneck of a hygiene decision.
- The v8 line of the tool (`next`) still carries the constant of 50 on
  2026-12-21: this decision must travel to it with its next sync, or the
  v8 consumers regress to the tool-owned line.

## Objection

A project can name a budget of 1024 and silence the split hint forever.
The answer is the same one the decision of 2026-12-02 gave: the budget
is a line of hygiene, not a ceiling of truth - high-risk open claims
stay loud at any size, `mathc archive` moves accepted claims out of the
active map, and the number itself is now visible in the project's spec,
where its owner reviews it, instead of hiding in the tool's binary.
