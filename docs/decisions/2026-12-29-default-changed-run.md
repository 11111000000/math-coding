# ADR: the daily gate defaults to the partial run

## Status

Proposed. Prepared 2026-12-29 from the measured cycle-speed analysis; the
owner has not decided it. It changes the contract of `run`, so it belongs
to `next` and ships through the build-change ritual (§7.12), not to `main`.

## Context

The measurement of 2026-12-24 (session rollouts + run journals): 70 % of
`run` invocations in agent sessions are full batteries, and they hold
63–77 % of the gate wall. A full re-observation of an unchanged subject
adds 0.32 % of observations (39 non-pass out of 12 214 repeats). The
partial run `run --changed` already selects exactly the claims whose
binding stopped holding, by the same freshness rule as the map, so it
cannot skip a stale observation. The documents already name `--changed`
the daily gate, but the tool's default and two of the three surfaces
(MCP `run`, the console) still run the full battery, so the fast path is
opt-in and the slow path is what agents actually get.

## Decision

1. `mathc run` without flags executes the partial selection (today's
   `--changed`). The full battery becomes the explicit `--full` (or
   `--all` for active+dormant). `--changed` stays as a compatible alias.
2. The MCP `run` tool gains `scope: changed|full|all`, default `changed`,
   and asks approval only for the commands it is about to execute.
3. The console's ordinary run uses the partial selection; a full run is a
   separate, named action.
4. The release ritual and the schedule keep the full battery: a release,
   a toolchain/lock change, and the weekly pass run `--full`/`--all`.

## Role dissection

- **Blind executor.** Given only this text: flip the default selection in
  `bin/commands.ml`, add the MCP `scope` argument, point the console's
  ordinary run at the partial selection, and keep `--full`/`--all` for the
  release and the schedule. No knowledge of the originating analysis is
  needed.
- **Discriminator.** Old and new diverge on a tree where one claim is
  stale and 56 hold: the old default re-runs all 57, the new runs 1. They
  agree on a tree where every claim is stale (both run everything) and on
  an explicit `--full` (both run everything).
- **Synthesis.** Objection: a partial default could hide a stale claim.
  Amendment: the selection is the map's own freshness rule, so a stale
  claim is always selected; nothing stale is skipped. Objection: the
  release must be full. Amendment: the release and the schedule explicitly
  pass `--full`/`--all`; the default only changes the everyday path.
- **Refutation.** If the default is wrong, the control
  `sed -i 's/let changed = false/let changed = true/' ...` inverted back
  must make the accepting fixture (one stale claim of many runs only that
  claim) fail. If after two controlled runs no consumer's everyday gate
  gets cheaper, the default is not worth its contract change and is
  reverted.

## Consequences

- The everyday gate drops from the full battery to the stale subset; the
  measured 63–77 % wall held by full runs is the ceiling of the saving.
- Consumers that scripted `mathc run` expecting a full battery now get a
  partial one; the CHANGELOG names this under "what stopped working" and
  the release ritual re-runs full before the tag.
- The empty-journal hint (already shipped) names the case where a partial
  run in a fresh tree is the full battery wearing a partial name.

## Objection

Flipping a default is a contract change that every consumer feels at
once. The answer is the same one the budget decisions gave: the everyday
path should be the cheap honest one, and the expensive path stays explicit
where it is actually required (release, schedule, toolchain change). The
owner weighs cost against risk coverage; this ADR is the place to decide
it, not the tool's default.
