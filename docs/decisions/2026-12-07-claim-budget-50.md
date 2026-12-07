# ADR: the budget of the active map rises to 50

## Status

Accepted. The owner raised the budget of the active map from 40 to 50 on
2026-12-07. The meaning the previous decision gave the line is unchanged:
the budget binds one change - the line where a change is asked to split -
not the ceiling of a repository's map.

## Context

The yeah repository carries 46 active claims after the wave i10 of
2026-12-07, and every run of the map answered with "archive 6 accepted
claim(s) or split this change". The map of the repository is honest about
what it holds: the 46 claims are active on purpose, each with a control
that bites, and no six of them name one change. The owner chose to raise
the line instead of archiving claims nobody agreed to archive - the same
move the decision of 2026-12-02 made when the rule and the practice
disagreed.

## Decision

1. The budget is 50. The meaning stands: it binds the map of one change.
2. The message of the next action reads the constant; no number of the
   rule is written twice.
3. A repository whose map outgrows the line is asked to split or archive,
   as before.

## Consequences

- The fixture of the budget builds 51 claims instead of 41: the shape of
  the fixture follows the rule it proves.
- A map between 41 and 50 claims stays quiet where it used to speak; the
  hygiene of the map stays with the owner, as the previous decision
  answered to the same objection.

## Objection

Every raise of the line weakens the pressure to keep maps small. The
answer is the same one the decision of 2026-12-02 gave: the risk
lifecycle carries the hygiene - `mathc archive` moves accepted claims out
of the active map, and high-risk open claims stay loud at any size.
