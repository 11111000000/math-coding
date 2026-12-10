#!/bin/sh
# The control library is a subject of the method: it has to mutate the file it
# is asked to mutate, and a verifier has to notice the mutation.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
root=$(dirname "$script_dir")
work=$(mktemp)
trap 'rm -f "$work"' EXIT

printf 'expected\n' > "$work"
sh "$root/scripts/control-library.sh" break-string "$work"
grep -q broken "$work"
! grep -q expected "$work"

printf 'let x = true\n' > "$work"
sh "$root/scripts/control-library.sh" invert-boolean "$work"
grep -q 'let x = false' "$work"

printf 'if not condition\n  ()\n' > "$work"
sh "$root/scripts/control-library.sh" drop-check "$work"
! grep -q 'if not condition' "$work"

printf 'one line\n' > "$work"
sh "$root/scripts/control-library.sh" duplicate-block "$work"
[ "$(grep -c '^one line$' "$work")" -eq 2 ]

scope=$(mktemp -d)
trap 'rm -rf "$work" "$scope"' EXIT
sh "$root/scripts/control-library.sh" add-outside-scope "$scope"
grep -q 'outside the declared scope' "$scope/mathc-control-outside.txt"

printf '' > "$work"
sh "$root/scripts/control-library.sh" add-fake-dependency "$work"
grep -q 'mathc-fake-control-package==999.0.0' "$work"

printf 'run: dune runtest\n' > "$work"
sh "$root/scripts/control-library.sh" weaken-ci "$work"
grep -q 'run: true' "$work"
! grep -q 'dune runtest' "$work"

printf 'next: close the claim\n' > "$work"
sh "$root/scripts/control-library.sh" drop-handoff "$work"
! grep -q '^next:' "$work"
