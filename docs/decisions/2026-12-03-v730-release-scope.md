# ADR: the scope of v7.3.0

## Status

Accepted for release preparation. The format stays at schema 7. The owner
asked for the next minor version after the field-analysis batch; the version
of the product, not the version of the format, moves to 7.3.0.

## Context

The tag `v7.2.0` names the previous build. After that tag, `main` received
one coherent batch of fixes from the field analysis: the isolated copy owns
its `HOME` and `XDG` paths and explains its own failure, `doctor` names its
build, the next action names a partial run for several stale claims, the map
reads the journal as a stream, `compact` turns the journal page, and `amend`
records a claim edit with its owner and reason. The proposal of a control
twin stays a separate proposed ADR, because it needs schema 8 and the release
ritual.

## Decision

Release this already-merged hardening as product version 7.3.0:

1. name the product `7.3.0` in `bin/version.ml` and in the installer fixture;
2. write the usual release answer in `CHANGELOG.md`: what changed, what
   stopped working, and what to do instead;
3. run the build, all tests, and the real user scenario before the merge;
4. merge `main` into `next`, because `next` must contain the release line;
5. tag only the release merge.

## Explicitly out of scope

- **The control twin.** Its ADR stays `Proposed`. The second controlled run
  must show that the distinction changes a consumer decision; otherwise the
  fields are not introduced.
- **The utility verdict.** The observation windows and human outcomes are
  owner work in the field lab. This release can improve friction and memory,
  but it cannot honestly declare usefulness.
- **Schema 8.** No claim field, evidence field, migration, or codec contract
  changes.

## Consequences

Consumers of schema 7 need no migration. After installing the new binary they
run `mathc run --changed`, because the tool fingerprint changed. The active
release line and the improvement line are reconciled before the release tag,
so `next` contains `main`.
