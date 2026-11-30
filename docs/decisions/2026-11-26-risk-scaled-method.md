# ADR: risk-scaled Math Coding

## Status

Accepted by the owner on 2026-11-26. The judgment of the owner about this
decision was closed on 2026-11-30: the risk-scaled method and the bounded
active lifecycle are accepted as they are, and the decision is recorded in the
journal of the project. The claim of the decision leaves the active map, because
a decision of a person is not measured by a machine.

## Context

The first controlled pilot found that full protocol cost was not justified for
every change. File coverage alone said nothing about semantic risk, and an
uncontrolled list of permanent claims made the map hard to use.

## Decision

Use four levels. Level 0 is ordinary CI. Level 1 records an `Observed` check
without a negative control. Level 2 uses a negative control and may reach
`Holds`. Level 3 adds a portable bundle and explicit environment. Claims declare
`risk`, semantic `risks`, and `archived`; a claim budget makes long-lived
accumulation visible.

## Consequences

Low- and medium-risk work gets a cheaper honest loop. High-risk work keeps the
strict gate. Active claims must stay small or be archived after acceptance. A
human owner must separately review whether the scaled method actually helps;
that remains `method-usefulness`, not a machine verdict.

## Owner weights

The owner weighs the next phase as follows:

| Criterion | Weight |
|---|---:|
| Utility measurement | 2 |
| Cost | 1 |
| Risk coverage | 2 |
| Adoption | 1 |

Measurement completeness and risk coverage therefore dominate trade-offs; cost
and adoption are tie-breakers, not reasons to weaken the gate.
