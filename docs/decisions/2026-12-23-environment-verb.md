# ADR: the specification names its environment through a verb

## Status

Accepted. The owner picked the verb and its place in the plan on 2026-12-23:
«Продолжай план: M4 (глагол environment)».

## Context

The format carried a project-level `environment` from the beginning, and the
run honoured it: `effective_environment` gives every claim the prefix of the
specification unless the claim names its own. But no verb could set it -
`init` writes the field empty, and `add`/`amend` name only the environment
of one claim. A project whose checks need one prefix had to amend every
claim by hand; the yeah repository met exactly that on 2026-12-23, where ten
checks called a bare `emacs` that the agent shell did not carry, and the
honest fix was a line the tool could not write.

The objection was recorded and rejected: keeping the field per-claim only
preserves locality, but the locality of a toolchain is the project, not the
claim - the shell, the nix profile and the PATH belong to the tree, and the
claim that truly needs another prefix still names its own and wins.

## Decision

1. `mathc environment ENV` sets the environment prefix of the
   specification; every verifier and control of the project runs under it
   unless a claim names its own.
2. The value follows the rule of the format: a non-empty single line of at
   most 512 characters; the empty string and a line break are refused.
3. Replacing an environment requires `--reason`, the way replacing the aim
   does; the first setting does not.

## Consequences

- The accepting fixture proves the field reaches a claim that has no
  environment of its own, through a real run with a control that bites.
- The precedence fixture proves a claim with its own environment keeps it.
- The refusing fixtures prove the missing value, the empty value, the line
  break and the replacement without a reason are refused.
- The verb grows the entry point for agents: the page of this repository
  carries 3814 characters now, and the bound of the entry point moves to
  3900 - the room for one verb more, not for a page of prose.
- The negative control breaks the fallback of `effective_environment`: the
  claim then loses the environment of the specification and the fixture
  falls.
