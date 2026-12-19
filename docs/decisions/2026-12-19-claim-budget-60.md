# ADR: the budget of the active map rises to 60

## Status

Accepted. The owner raised the budget of the active map from 50 to 60 on
2026-12-19. The meaning the previous decisions gave the line is unchanged:
the budget binds one change - the line where a change is asked to split -
not the ceiling of a repository's map.

## Context

The yeah repository carries 56 active claims on 2026-12-19, after the
kernel batch of the waves i158-i161 and the wire batch of the waves
i162-i168, and every run of the map answered with "archive 6 accepted
claim(s) or split this change" and the verdict unknown. The map of the
repository is honest about what it holds: the 56 claims are active on
purpose, each with a control that bites, and no six of them name one
change. The owner chose to raise the line instead of freezing claims
nobody agreed to freeze - the same move the decisions of 2026-12-02 and
2026-12-07 made when the rule and the practice disagreed.

## Decision

1. The budget is 60. The meaning stands: it binds the map of one change.
2. The message of the next action reads the constant; no number of the
   rule is written twice.
3. A repository whose map outgrows the line is asked to split or freeze,
   as before.

## Consequences

- The fixture of the budget builds 61 claims instead of 51: the shape of
  the fixture follows the rule it proves.
- A map between 51 and 60 claims stays quiet where it used to speak; the
  hygiene of the map stays with the owner, as the previous decisions
  answered to the same objection.
- The v8 line of the tool (`next`) still carries the constant of 50 on
  2026-12-19: the raise must travel to it with its next sync, or the v8
  consumers regress to the noise this decision removes.

## Objection

Every raise of the line weakens the pressure to keep maps small. The
answer is the same one the decision of 2026-12-02 gave: the risk
lifecycle carries the hygiene - `mathc archive` moves accepted claims out
of the active map, `mathc dormant` freezes stable ones into the full run,
and high-risk open claims stay loud at any size.
