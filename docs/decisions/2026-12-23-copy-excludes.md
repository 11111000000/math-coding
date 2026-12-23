# ADR: the copy excludes declared artifacts

## Status

Proposed. The owner ordered the preparation on 2026-12-23: «Готовь S1b в
next через §7.12». The ritual's deployment steps - the candidate into the
channel, the consumers' field trial - wait for the owner's decision; this
candidate is the first step of that ritual.

## Context

The copy of a claim carries the whole tree, and the yeah-mobile tree
carries 2.9 GB of tracked APK artifacts that no check of the current line
reads: every claim of every run wrote them, the runs died on ENOSPC with
8.1 GB of orphaned copies, and the disk stayed 94% full. The exclusion of
declared artifacts from the copies is the contract answer (the disk budget
of this morning is the guard, not the cure).

The roles before the decision. The blind executor applies the rule by the
text: copies skip the declared paths; a claim whose scope names an excluded
path is refused with the path's name. The discriminator looks for the case
where old and new rules diverge: a check that reads an excluded path - the
splash gates of yeah-mobile read pinned APKs - fails on the copy and the
original answers copy-failed, honestly inconclusive, never green. The
synthesis adds the named refusal and the declared-path rule to the text.
The refutation: if the copy's verification of this morning (the size and
the scope digest) is present on this line, an excluded scope names itself
and the claim refuses before the check - the rule refutes itself if it
pretends the copy still carries the subject.

## Decision

1. The specification carries `copy_excludes`: project paths or directory
   prefixes that the isolated copies never materialize.
2. Digests and the map are untouched: the excluded paths live in the tree,
   and only a claim that names one as its subject is refused.
3. The entries follow the rules of project paths: relative, no traversal,
   no empty entries; the codec refuses the rest.

## Consequences

- The accepting fixture proves the copy carries its subject and not the
  excluded weight, through a real run with a control that bites.
- The interlock fixture proves a scope that names an excluded path is
  refused with the path's name.
- The invalid-entry fixture proves the codec refuses what is not a relative
  project path.
- The checkout of HEAD still writes the excluded bytes once; skipping that
  write is the follow-up that reconciles with the materialization redesign
  of the main line.
