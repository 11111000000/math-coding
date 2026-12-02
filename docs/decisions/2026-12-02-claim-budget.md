# ADR: the budget of the active map

## Status

Accepted. The owner raised the budget of the active map from 8 to 40 on
2026-12-02 and gave the line a meaning it did not have: the budget binds one
change, not a repository.

## Context

`bin/project.ml` carried `claim_budget = 8` since the constant was written.
The map prints the excess over it, and the next action asks to archive claims
when the map outgrows it. The project of the method itself carries 36 active
claims - the whole map of the tool, on purpose: the home of the method is
where every claim of the tool lives - and so the tool failed its own budget
every day since the rule was written. The map said "28 active claim(s)
exceed the budget of 8" on every run, and the next action was permanently
"archive 28 accepted claim(s) or split this change", an action the owner
never took because it was never the right one. A rule that the reference
project of the tool violates by design is not a rule; it is noise, and the
noise trained every reader to ignore the map.

The number 8 came from the hygiene of one change: a change whose review
carries more than a handful of claims is several changes. The constant
named neither that meaning nor its boundary, and the message of the next
action carried the literal "8" instead of the constant, so the two could
drift apart silently.

## Decision

1. The budget is 40, and its meaning is declared in the code: it binds the
   map of one change - the line where a change is asked to split - not the
   ceiling of a repository's map. A repository that legitimately carries a
   larger map carries it past the budget with its eyes open, and the map
   says so.
2. The message of the next action reads the constant. No number of the rule
   is written twice.
3. The home of the method keeps its whole map active. The excess of the
   reference project over the budget is zero, and the permanent next action
   about archiving is gone.

## Consequences

- A consumer project whose map outgrows 40 is asked to split or archive, as
  before. The threshold moved, not the rule.
- The fixture of the budget builds 41 claims instead of 9 - the shape of the
  fixture follows the rule it proves.
- A future reader who wants the budget per change to bind harder than the
  number does (per branch, per goal) has the meaning written down to argue
  with, instead of an unexplained constant.

## Objection

A larger budget weakens the pressure to keep maps small: a repository can
grow to 40 quiet claims before anything speaks. The answer is in the risk
lifecycle, not in the budget: `mathc archive` moves accepted claims out of
the active map, and high-risk open claims stay loud at any size. The budget
is the line of one change; the hygiene of the map stays with the owner.
