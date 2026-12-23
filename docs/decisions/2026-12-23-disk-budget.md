# ADR: the run names its disk before it spends it

## Status

Accepted. The owner ordered the disk budget as the next item of the plan on
2026-12-23, after the second ENOSPC of the day: «Продолжай план: M2
(дисковый бюджет — сегодня он спас бы гейт)».

## Context

The day saw the same death twice. The gates of yeah-mobile died on a disk
that was 94% full: the copy of a claim needs the whole tree, the tree
carried 2.9 GB of tracked artifacts, and the runs answered ENOSPC - a
truncated copy, observations bound to nothing, garbage evidence appended to
the journal. The same evening the tool's own battery died the same way: the
claim `the-environment-has-a-verb` answered `copy-failed` with 8.1 GB of
orphaned copies on the disk, and the estimate that would have refused the
run at the door did not exist.

The objection was recorded and rejected: an estimate can be wrong - nix
grows the store during the run, and the tail is unpredictable. Rejected as a
reason to skip the check: the estimate catches the dominant term of the
cost, and the unpredictable tail is exactly what the machine's reserve is
for; a run that cannot promise its own copies has no business starting.

## Decision

1. `run` reads the weight of the tree and the free space of the disk that
   carries the copies before the first claim executes.
2. The estimate of the cost is `workers × tree size`; the machine names the
   reserve that must stay free behind the copies through
   `MATHC_MIN_FREE_MB` (MiB; absent names 0; a lie is refused, never
   replaced by a default).
3. When free space is below the estimate plus the reserve, the run refuses
   at the door with both numbers - a usage error, not an observation.

## Consequences

- The fixtures prove the estimate refusal, the reserve refusal, the fit,
  the named lie in the environment and the refusal at the door of a real
  run.
- The negative control makes the comparison accept a starved disk: the
  starved fixtures then pass and the fixtures of the refusal fall.
- The estimate does not cover what grows during the run; the reserve the
  machine names is the honest answer to the tail.
