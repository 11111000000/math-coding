# ADR: resolve the check environment once per run, and share the dune cache

## Status

Proposed. Prepared 2026-12-29 from a fresh probe; the owner has not
decided it. It changes how the environment is resolved, so it belongs to
`next` and ships through the build-change ritual (§7.12).

## Context

Each controlled claim whose environment is `nix develop` invokes
`nix develop` three times (verifier, control, post-control verifier),
because `command_in_environment` wraps every command as
`<env> sh -c <cmd>`. A probe on 2026-12-29 (fresh clone, private HOME,
seeded eval cache) measured: first `nix develop` 43.7 s (cold), after a
subject mutation 2.5 s (warm), repeat 1.8 s. The original tree: first
19.6 s, second 2.4 s. So the cold evaluation is paid once per claim at the
first call; the eval cache is keyed by a flake fingerprint stable across a
source mutation, so the post-control call is warm. The shipped eval-cache
seed (v8.0.0) only helps when the runner's HOME already holds a warm entry
for the current commit. 25 nix claims hold 50 % of the battery's machine
time. Separately, every copy rebuilds the dune project from scratch because
`_build` is not carried and the dune cache is private to each copy's HOME.

## Decision

1. The environment prefix becomes resolvable once per run: the tool
   resolves it in the original tree (for `nix develop`, via
   `nix print-dev-env`) into a reusable profile, and every copy command
   sources that profile instead of re-invoking the prefix. The cold
   evaluation is paid once per run, not once per claim. A control that
   mutates `flake.nix`/`flake.lock` invalidates the profile and forces a
   re-resolution (the environment fingerprint already covers the lock).
2. The copies share a content-addressed dune cache (seeded from the
   runner, writes stay private), so a dune claim reuses compiled artifacts
   instead of rebuilding from scratch.
3. Both are opt-in per project/spec and default off until measured, so a
   consumer that does not declare them keeps today's behaviour.

## Role dissection

- **Blind executor.** Resolve the declared environment once per run into a
  sourceable profile; wrap copy commands to source it; re-resolve when the
  environment fingerprint changes; seed a shared content-addressed dune
  cache into each copy's private HOME.
- **Discriminator.** Old and new diverge on a run of many nix claims on a
  cold cache: the old pays one cold evaluation per claim, the new pays one
  per run. They agree on a single-claim run and on a warm cache.
- **Synthesis.** Objection: resolving once could leak one claim's
  environment into another. Amendment: the profile is the toolchain, not
  the subject; it is keyed by the environment fingerprint and re-resolved
  when that changes; subject isolation (the copy) is untouched. Objection:
  a shared dune cache could leak artifacts. Amendment: the dune cache is
  content-addressed; a wrong artifact cannot match a different input.
- **Refutation.** If resolving once is wrong, a control that mutates
  `flake.nix` must force a re-resolution and the accepting fixture (a
  changed toolchain is observed) must fail when re-resolution is removed.
  If after two controlled runs the battery is not cheaper, the mechanism
  is reverted.

## Consequences

- The cold evaluation moves from per-claim to per-run; the saving is
  bounded by how often the first call is cold (estimated 6–30 % of the
  battery, to be confirmed by measurement, not promised).
- The environment prefix stops being an opaque per-command shell string;
  this is a contract change and needs the build-change ritual.
- The dune cache sharing is analogous to the shipped nix eval-cache seed
  and carries the same private-write guarantee.

## Objection

The estimated saving is a range, not a measured number, and the mechanism
changes the environment contract. The answer: ship it opt-in and default
off, measure on a quiet host, and only turn it on by default once the
saving is confirmed. The owner decides whether the contract change is
worth the measured saving.
