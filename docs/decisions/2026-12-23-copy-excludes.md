# ADR: the copy excludes declared artifacts

## Status

Accepted by the owner on this branch. The first candidate was proposed on
2026-12-23; Revision 2 was approved for implementation on 2026-12-24.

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
## Revision 2 - the checkout also skips the road

The first implementation paid the excluded checkout price and swept it away.
That was honest, but it contradicted the reason for the decision. The copy
now configures a non-cone sparse checkout before `git checkout --detach
HEAD`: `/*` includes the top level and each declared road is negated. The
readback skips excluded roads because their absence is the contract, not a
lost write. `mathc copy-excludes` declares the same boundary through a verb
instead of a hidden JSON edit.
