# ADR: a killed step is not a broken subject

## Status

Accepted. The owner decided on 2026-11-29: the rule holds for the five checks of the console, and every claim of the console keeps its own aspect while the battery of the console became a claim of its own.

## Context

The verifier of the console claims ran three times on the line of
improvements on 2026-11-28. Two of the three runs failed with the same
message and no diagnostics at all:

```
> math-coding-console-page@0.0.0 typecheck
> tsc --noEmit

> math-coding-console@0.0.0 typecheck
> tsc --noEmit

verify-console: a type check failed
```

There was no error of TypeScript in either run, and the same type checks pass
when they are run one after another. The host tells who killed the step:

```
Nov 28 23:38:03 paseo-fork-storm[5892]: fork storm contained: signalled=1
  (reason=heavy_tool_budget) killed: pid=1507 comm=node
Nov 28 23:40:40 paseo-fork-storm[484]: fork storm contained: signalled=1
  (reason=heavy_tool_budget) killed: pid=5980 comm=node
Nov 28 23:41:22 paseo-fork-storm[2367]: fork storm contained: signalled=1
  (reason=heavy_tool_budget) killed: pid=6191 comm=node
Nov 28 23:43:52 paseo-fork-storm[4792]: fork storm contained: signalled=1
  (reason=heavy_tool_budget) killed: pid=1105 comm=node
```

The guard of the host kills build and test work when the CPU of the host is
saturated or when the cgroup grows past its budget. The cgroup itself killed
nothing: `oom_kill 0` in `memory.events` of `paseo.service`.

The script turns the death of the step into its own exit code 1. The method
reads the exit code of a verifier like this:

| Exit code | Outcome |
|---|---|
| 0 | Pass |
| 1 | Fail - the claim is refuted |
| 2, 3 | Inconclusive - the claim stays unknown |
| 126, 127 | Not run |
| 128 + signal | Infrastructure error |

So the death of a step becomes the refutation of a whole claim, although the
method has a state for exactly this: the step could not be measured.

## What the project already says about it

The verifier of the console says it in its own comment:

> The heavy steps run two at a time and never more. Three node processes at
> once do not fit on a small machine, and a killed step is indistinguishable
> from a broken subject: the check would refute a claim that is whole.

The rule of the site does the same thing with its own code: exit 3 means "the
check could not measure (no browser, no python). That is not evidence of
success, so the claim stays unknown instead of green."

## The decision

The scripts of the console say that a killed step is not a broken subject:

- the steps run the binary of the project and not `npm run`, so that the exit
  code of the step is the exit code of the tool and not the code of the
  wrapper (`npm` turns the death of a child into 1);
- a step that ended with 128 + a signal is reported as "the step was killed"
  and the script ends with 3, so that the claim stays unknown instead of
  being refuted;
- the same rule holds for the page, the permissions, the sheet of the host and
  the decision of the human.

The rule is the one the method already has: a measurement that could not be
made is not a measurement of a broken subject.

## What it costs

Nothing is lost: a claim that could not be checked stays unknown, and the
next action of the map names it. What is lost is the false refutation of a
claim that is whole - the reading that sends a human to a subject that is not
broken.

## What it does not explain

The eight tests of the plugin that failed in the copies of the tree in the
run of 2026-11-28 are not explained by this: the same tests pass in the tree
itself (184 of 184 in the job of the quick gate) and in a copy that was made
the same way (184 of 184). A runner of the platform may kill a step of the
copy as well, and then the same rule applies to it - but that is a guess
until it is measured on a runner.
