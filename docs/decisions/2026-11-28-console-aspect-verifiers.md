# ADR: the claims of the console keep their own aspect

## Status

Accepted. The owner decided on 2026-11-29: the rule holds for the five checks of the console, and every claim of the console keeps its own aspect while the battery of the console became a claim of its own.

## Context

The battery of the project spent 786.2 s of machine time in 34 claims on the
line of improvements (run of 2026-11-28). Four claims carry 505.9 s of it:

| Claim | Machine time |
|---|---:|
| console-generations | 135.1 s |
| workspace-preview | 133.5 s |
| human-queue | 132.2 s |
| console-trust-boundary | 105.1 s |

All four have the same scope (`console/` and `plugin/math-coding-console/`)
and the same verifier (`sh plugin/math-coding-console/scripts/verify-console-claim.sh`).
That script runs the whole battery of the console: the client audit, the type
checks of both projects, the negative controls of everything, the 184 tests of
the plugin, the render check, the tests of the page and the build of the page.

The claims themselves are not duplicates. Each of them asserts something of its
own and each of them has a control of its own, and the controls break
different lines of the subject:

| Claim | Its control breaks |
|---|---|
| console-trust-boundary | the forbidden import of the host in `client/parts.ts` |
| human-queue | the state the queue shows in `client/` |
| workspace-preview | `refuseOutside` in `server/workspace` |
| console-generations | the fingerprint in `server/sha` |

So the meaning is not duplicated. The price is: every one of the four claims
pays for the whole battery, twice - once for the check and once for the
control in the copy of the tree.

## What the project already does elsewhere

The lighter claims of the console have a focused verifier already, and it
follows the same rule the method states:

- `verify-console-permissions.sh` runs `test/permissions.test.ts` and the
  negative controls of that file alone;
- `verify-host-sheet.sh` runs `test/host-sheet.test.ts` and the render check;
- `scripts/negative-controls.sh` takes the name of the check whose controls
  are wanted, and its own comment says why: "The filter keeps a focused
  verifier to its own controls, so the controls of one subject do not stand
  in for the controls of another."

The focused verifiers are the pattern of the project. The four heavy claims
are the ones that do not follow it.

## The decision

Each of the four claims gets a verifier of its own aspect, and the parts that
are common to all of them become a claim of their own:

| Claim | Focused check | Its own controls |
|---|---|---|
| console-trust-boundary | the client audit and `test/contracts.test.ts` | the audit control, the four controls of `contracts.test.ts` |
| human-queue | `test/human-queue.test.ts` | the control of `human-queue.test.ts` |
| workspace-preview | `test/workspace-file.test.ts`, `test/preview-target.test.ts`, `test/file-preview.test.ts` | a control of its own is to be written for the workspace |
| console-generations | `test/generations.test.ts` | the two controls of `generations.test.ts` |
| the console as a whole (new claim) | the audit, the type checks, the 184 tests, the render check, the tests and the build of the page | the controls of everything, without a filter |

The filter of the negative controls fails when it covers no control at all
("no control covers '<FILTER>'"), so a focused verifier of an aspect that has
no control of its own cannot be written until that control exists. The
workspace is the one aspect that needs a control to be written.

## What it must not change

- The claim still runs its check in the working tree, and the control of the
  claim still breaks the subject and asks the check to fail. The check of a
  focused aspect must still fail when the control of that claim is applied.
- The claim still asserts what it asserts. A focused check that covers only
  part of the text of its claim is a weaker claim, and a weaker claim must be
  written as a weaker claim, with its own text.
- The shared part stays a claim. The type checks, the whole suite, the render
  check and the build of the page are not covered by the check of any aspect,
  and a check that nobody claims proves nothing.

## What it costs and what it buys

The whole battery of the console was measured on this machine on 2026-11-28:
three runs, 58 s, 55 s and 58 s, all of them green. The price of one claim of
the console in the runner is 105.1 s to 135.1 s, and that is the battery paid
twice - once for the check in the tree and once for the control in the copy.

Four claims pay it twice each: eight batteries, and the four claims carry
505.9 s of the 786.2 s of the battery of the project.

After the change the four claims pay for their own aspect twice, and the
battery is paid once, by a claim of its own:

| | Before | After |
|---|---:|---:|
| battery of the console | 8 x 58 s ≈ 464 s | 4 aspects x 2 x ~12 s + 1 x 2 x 58 s ≈ 212 s |
| share of the battery of the project | 64 % | about 27 % |

The measurement of the price after the change is the run of the battery with
the new verifiers; the number of this document is the price before the
change.

The floor of the gate does not move with this: the slowest single claim
(135.1 s) cannot be divided between the jobs of the runner, and the claims of
the console are the slowest ones. The floor moves only when a claim itself
becomes cheaper, and this is that step.
