# ADR: the copy skips what the checkout already wrote

## Status

Accepted. The owner sent the method down this path on 2026-12-23, after the
EXDEV fallback: «Продолжай план: S1a (копия без переписывания)».

## Context

The copy of a claim was built in two full writes: the checkout of HEAD wrote
every tracked file, and the materialization loop wrote every repository file
over it again. The second write of a clean tracked file bought nothing - the
checkout had already put the same bytes in their place. Measured on this host
on 2026-12-23: rewriting 200 MB of a clean file cost 194 ms, and the
yeah-mobile tree carries 2.9 GB of clean tracked artifacts, so its battery
paid for every byte of them twice on every claim of every run.

The objection was recorded and rejected: comparing the contents of every
file before copying it would also spare the write, but it pays a read of
both sides for every clean file to save one write of it - the win comes from
not touching a clean file at all. Reading `git status --porcelain` was
rejected too: its quoting and rename records are a parser of their own, while
`git diff --name-only -z HEAD` and `git ls-files -z --others` name the two
sets the copy needs in NUL-terminated records the tool already reads.

## Decision

1. The copy asks git which files the checkout of HEAD does not already
   carry: `git diff --name-only -z HEAD` (modified, staged, mode-changed)
   and `git ls-files -z --others --exclude-standard` (untracked).
2. The materialization loop writes exactly that set; a clean tracked file
   is not rewritten.
3. A tree without a commit has nothing checked out: every repository file
   is materialized, exactly as before.
4. A git that cannot name the set refuses the copy as an infrastructure
   error - the set is a fact of the subject, not a guess the tool may widen
   silently.

## Consequences

- The copy of a clean tree writes once, not twice; the disk space of the
  copy is unchanged (the checkout still writes every tracked file), so the
  exclusion of declared artifacts remains a separate decision (S1b).
- The decision fixture proves the set: clean excluded, changed, untracked
  and staged included. The integration fixture proves the copy still
  describes the same subject. The refusing fixture proves a failed read
  does not fall back to rewriting everything.
- The negative control breaks the read: the tool then refuses the copy and
  the fixtures fall.
