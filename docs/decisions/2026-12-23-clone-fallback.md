# ADR: a linked clone falls back to copied objects

## Status

Accepted. The owner ordered the fallback first, before the copy-skip
optimization, on 2026-12-23: «Сначала почини EXDEV-fallback в with_copy».

## Context

The comment of `with_copy` promised that «a filesystem that cannot lend a
link falls back to a copy of its own: the copy is then slower, never
different». The field broke that promise on 2026-12-23: `git clone --local`
died with `Invalid cross-device link` (EXDEV) when the objects of the source
live on a filesystem that will not lend hard links, and every claim of the
affected tree answered infrastructure-error. Git does not fall back on its
own - the promise was the tool's to keep.

The objection was recorded and rejected: always cloning with
`--no-hardlinks` removes the failure but makes the common same-filesystem
clone pay the copy of the whole object store. Probing the devices upfront was
rejected too: a worktree keeps its objects in a gitdir the probe would have
to resolve, and the failure mode is not only EXDEV - any filesystem that
refuses hard links must be covered.

## Decision

1. The linked clone stays the first attempt: `git clone --local
   --no-checkout`, the cheap path every ordinary run takes.
2. When it fails, the partial destination is swept away and the clone is
   tried once more with `git clone --local --no-hardlinks --no-checkout`,
   which copies the objects it cannot lend.
3. The second clone carries a longer budget (300 s): copying a large object
   store is the honest price of the slower path.
4. When both fail, the copy is refused as an infrastructure error that names
   the second failure and the first; no check runs on a tree whose copy was
   never built.

## Consequences

- The accepting fixture makes the linked clone fail the way the field made
  it fail and proves the fallback still builds a whole copy.
- The rejecting fixture makes every clone fail and proves the refusal names
  the clone instead of inventing a verdict.
- The negative control makes the fallback lie about its own failure: the
  check then runs on a copy that was never built, and the fixture falls.
