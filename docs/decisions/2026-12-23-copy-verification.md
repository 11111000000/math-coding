# ADR: the copy is read back before it carries a check

## Status

Accepted. The owner sent the method to work on the evidence of the live
yeah sessions on 2026-12-23 («Go ahead with the plan»), and this is the
first item of that plan: the root of reliability.

## Context

Three live sessions in yeah and yeah-mobile hit the same wall from three
sides. A full disk stopped a copy mid-flight; a byte-compile then read a
truncated `lib/yeah-state.el` inside `/tmp/mathc-v7-…/checkout`; and the run
appended observations that bound to the digests of the original tree. The
tool already refused a copy it could not build - a failed clone, a failed
checkout, a failed `git add` ends the copy. It did not refuse a copy that
was built and then broken: a sweep of a dead run, a disk that filled after
the write, or a filesystem that lost the write left the checkout shorter
than the tree, and the check observed a subject that never stood there.

The cost of the fix is one extra read of the scope files per claim. The
objection was recorded and rejected: the cheaper alternative is to trust the
copy because the write succeeded, and that trust is exactly the assumption
the field broke. Evidence must never bind to a subject nobody read back.

## Decision

1. `with_copy` reads the copy back after staging and before the check:
   the size of every repository file must match the tree.
2. When the claim names its scope, the digest of the copy's scope must equal
   the digest of the tree - the same subject the evidence binds to.
3. A copy that disagrees is an infrastructure error and never executes the
   check; the refusal names the file it lost or the subject it replaced.

## Consequences

- The size layer catches truncation with two `stat` calls per file; the
  digest layer catches an equal-size replacement that sizes cannot see.
- The fixtures prove both layers separately, and the negative control
  disables the comparison: the truncated copy then runs the check and the
  test falls.
- The extra read of the scope is the price of the binding between evidence
  and subject; the contract-changing exclusion of heavy artifacts from
  copies is a separate decision and a separate ritual (§7.12).
