#!/bin/sh
# The main checkout of math-coding stays on main.
#
# Agents work in their own worktrees (AGENTS.md, "Общий checkout"). When a
# branch is left behind in the shared checkout, the guard waits for a quiet
# period, moves the unfinished work into a labelled stash — nothing is thrown
# away — and returns the checkout to main. A checkout that is already on main
# is untouched, and an active workspace (files modified recently) is never
# disturbed.
#
# Exit 0 - nothing to do or the checkout was returned to main.

set -u

MAIN="${MATHC_GUARD_MAIN:-/home/az/Projects/math-coding}"
QUIET_SECONDS="${MATHC_GUARD_QUIET:-1800}"
LOG="$MAIN/.git/main-checkout-guard.log"

cd "$MAIN" || exit 0
branch=$(git branch --show-current)
if [ "$branch" = "main" ] || [ -z "$branch" ]; then
  exit 0
fi

# Any live process whose working directory is inside the checkout means an
# operation is running — dune, nix, a site build. The guard waits, because a
# stash under a running check breaks the check the way a broken step breaks
# a measurement.
guard_pid=$$
alive=0
for proc in /proc/[0-9]*; do
  pid=${proc#/proc/}
  [ "$pid" = "$guard_pid" ] && continue
  target=$(readlink "$proc/cwd" 2>/dev/null) || continue
  case "$target" in
    "$MAIN"|"$MAIN"/*)
      alive=1
      break
      ;;
  esac
done
if [ "$alive" = "1" ]; then
  exit 0
fi

# A workspace somebody edited recently is alive: the guard waits.
recent=$(find . \
  -path ./.git -prune -o \
  -path ./node_modules -prune -o \
  -path ./console/node_modules -prune -o \
  -path ./plugin/math-coding-console/node_modules -prune -o \
  -path ./_build -prune -o \
  -path ./.math -prune -o \
  -path ./dist -prune -o \
  -type f -newermt "-${QUIET_SECONDS} seconds" -print 2>/dev/null | head -1)
if [ -n "$recent" ]; then
  exit 0
fi

note() {
  printf '%s guard: %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$1" >> "$LOG"
}

if [ -n "$(git status --porcelain)" ]; then
  if git stash push --include-untracked -m "main-checkout-guard: WIP of $branch, $(date -u '+%Y-%m-%dT%H:%M:%SZ')" >/dev/null 2>&1; then
    note "branch $branch had unfinished work; it is stashed as 'main-checkout-guard: WIP of $branch'"
  else
    note "branch $branch had unfinished work that could not be stashed; the checkout stays as it is"
    exit 0
  fi
else
  note "branch $branch was left checked out with a clean tree"
fi

if git checkout main >/dev/null 2>&1; then
  note "the main checkout is back on main"
else
  note "git checkout main failed; the checkout stays on $branch"
fi
