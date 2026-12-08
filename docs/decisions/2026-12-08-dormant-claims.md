# ADR: dormant claims keep the active map finite without erasing history

## Status

Accepted. The owner accepted the separation of the active gate from the
catalogue of claims on 2026-12-08.

## Context

The active map has a budget because a change that needs more than a bounded
number of claims is several changes. The budget is a property of the gate, not
of the memory of the project. Before this decision, the only way to move a
claim out of that gate was `archive`, and an archived claim left both the map
and the run. That was honest for a change that had been accepted, but it made
the budget a deletion rule for important documentation: a claim that was still
relevant but not part of the current gate had to choose between hiding from
every run and staying in the active map forever.

## Decision

1. A claim has one of three statuses: `active`, `dormant`, or `archived`.
2. The ordinary map, verdict, budget, coverage, and run see `active` claims
   only.
3. A `dormant` claim is known but not asserted by the ordinary gate. It does
   not count toward the claim budget, does not provide ordinary coverage, and
   does not make the ordinary verdict green.
4. `mathc run --all` executes the machine checks of `active` and `dormant`
   claims. The same run and the same freshness rules apply; no old evidence is
   promoted by the change of profile.
5. `mathc map --all` reports the states of `active` and `dormant` claims. The
   ordinary map remains the only map the default gate reads.
6. `archived` remains terminal history. A dormant claim is not archived: it is
   paused, not accepted or obsolete.

## Consequences

- A project can keep important claims available for a full run without
  keeping them in the ordinary gate.
- The budget stops being a reason to archive a still-relevant claim. The owner
  has to choose the status that matches the meaning: active, dormant, or
  archived.
- A dormant claim that becomes stale is visible in `map --all`; it cannot be
  silently promoted by the ordinary map.
- The format gains a `status` field. The old `archived` boolean remains the
  compatibility view of the same lifecycle: `archived` is true only for
  archived claims.

## Objection

This adds a third state to a method that already has many states. The answer
is the separation it buys: the active map stays finite, the catalogue stays
auditable, and the full run remains explicit. Without the third state, the
budget would continue to erase claims that the project still needs.
