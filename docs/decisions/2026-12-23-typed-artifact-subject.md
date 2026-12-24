# ADR: Typed artifact subject

## Status

Accepted on this branch by the method owner.

## Date

2026-12-23.

## Context

The field run on 2026-12-23 exposed a subject-boundary defect. A packaged APK
was the bytes a verifier had to observe, but it was either outside the
repository, a symlink into a build tree, or an ignored file. In all three
forms the repository digest could not see the negative control's mutation, so
the method honestly answered `inconclusive` instead of `Holds`. The interim
road—copying the artifact into a project-local ignored file—made the subject
fragile and made the negative control look like an edit to an untracked
intermediate.

The method already had two rules that pointed at the answer:

1. A machine `Holds` requires a fresh context and a negative control that
   reaches the exact subject.
2. Dependencies and build products are excluded from the repository copy only
   when they are not the subject. When an external byte sequence is the
   subject, its identity must be declared.

## Decision

A claim may declare one artifact as part of its subject:

```json
{
  "artifact": {
    "path": "/absolute/or/project/relative/file",
    "digest": "lowercase sha256"
  }
}
```

The artifact must be a regular file and must not be a symlink. Its digest is
part of the definition digest and the materials digest. Before a run, mathc
validates the bytes at the declared road and adds their weight to the disk
budget. During an isolated run mathc copies the declared bytes to a private
copy-local road, `.mathc/claim-artifact`, and gives both the verifier and the
negative control the environment name `MATHC_ARTIFACT`.

A control reaches the subject only when it changes the copy-local artifact (or
another file inside the repository scope) and the verifier rejects that
change. The original artifact is never a control victim. If a claim declares
an artifact, its verifier and control must both name `$MATHC_ARTIFACT`; a
half-used artifact is refused at the door.

## Consequences

* External artifacts no longer need an ignored in-tree twin to carry evidence.
* The negative control has a stable subject and cannot escape the isolated
  copy through an absolute road.
* Freshness binds the repository scope and the artifact bytes as one subject.
* The disk estimate now names the artifact weight before the first check.
* Existing claims without `artifact` keep their old digest and run unchanged.

## Rejection

The decision is wrong if a control that mutates `MATHC_ARTIFACT` leaves the
evidence inconclusive, if the original artifact changes during a control, or
if a declared artifact digest stops making evidence stale. The fixtures in
`test/artifact.ml` answer those three cases.

## Rite

This changes the method contract. It enters the branch with codec fixtures,
run fixtures, a disk-budget fixture and claims on the new behavior. It does
not migrate to format v8: `artifact` is additive, absent by default, and old
v7 specifications remain valid.
