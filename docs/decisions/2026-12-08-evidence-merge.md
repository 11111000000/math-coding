# ADR: evidence merge is the first step of profile-shaped gates

## Status

Accepted.

## Context

The bundle of v7 could move a whole project: `mathc bundle FILE --import`
replaced both the specification and the evidence trail. That is the right verb
for a new clone, but it is the wrong verb for a branch that already carries a
newer specification. A consumer that wants to reuse the evidence of a green
base run has to keep its own claims and import only the observations that can
answer them.

The method already has the other half of the answer: `mathc run --changed`
executes only the claims whose binding stopped holding. What was missing was a
way to put the observations of the base into the journal of the branch without
replacing the branch.

The pressure on the claim budget and the price of full gates are related. A
large repository can keep a large catalogue of knowledge, but a change should
ask a smaller question. This decision does not yet introduce the profiles
themselves; it gives them the evidence operation they need.

## Decision

1. `mathc bundle FILE --merge` merges evidence records into the current
   project. It never replaces the current specification.
2. A record is merged only when the current specification carries its claim id
   and one of its declared requirements. Unknown claims and unknown
   requirements are skipped and counted in the answer of the command.
3. A record that is already in the trail is not appended a second time. A
   newer local record of the same binding supersedes an older bundled record;
   two different records of the same binding and time refuse the merge before
   anything is written.
4. The merge does not decide freshness. The map keeps applying the same binding
   of materials, definition, verifier and environment; an imported record can
   therefore be `Holds`, `Outdated`, `Inconclusive`, or any other state the
   journal already supports.
5. `mathc run --changed` after a merge is the intended path: it pays only for
   the claims the imported evidence does not answer.

## Consequences

- CI can save a bundle from a green base, merge its records into a pull request
  or a new branch, and run only the changed bindings.
- A branch that renames, amends, or removes a claim says so: records that no
  longer answer the current specification are skipped, not silently reused.
- A local observation that is newer than the bundled observation is not buried
  under an imported one, and a same-time contradiction is a conflict, not a
  race for the last line of the journal.
- A changed environment does not create a false green: the imported record
  stays in the journal, and the map says why it does not bind.
- The whole-project `--import` remains the verb for restoring a project in a
  new clone.

## Objection

An imported record could come from a machine the current branch never sees.
That is true, and the answer is visibility rather than refusal: the record is
data, its environment and tool are named, and the map is the single place that
decides whether the record binds. The merge does not promote trust; it only
makes an observation available to the same rule of freshness.
