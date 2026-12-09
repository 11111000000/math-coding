#!/bin/sh
# Prepare the tree for a run of the battery.
#
# A run executes every claim in a copy of the tree, and a copy carries no
# packages and no caches. What a copy cannot carry, the tree can prepare
# before the run: the packages of the console, which the copies take from
# the prepared trees the way the CI job hands them over, and the store
# paths of the heavy packages. The portable package is the heaviest claim
# of the battery: its static toolchain costs about half an hour of
# compilation, and `nix build --no-link` leaves no root behind, so the
# collector of garbage may take the build away between runs. This script
# builds with out-links in the state of the user, and the roots keep the
# derivations in the store. The same rule as keep-dev-shell.sh, one claim
# heavier.
#
# Usage:
#   eval "$(sh scripts/prepare-battery.sh)"   # prepare and take the exports
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$ROOT"

state="${XDG_STATE_HOME:-$HOME/.local/state}/mathc/gc-roots"
mkdir -p "$state"

if command -v nix >/dev/null 2>&1; then
  nix build .#default .#stand .#portable \
    --out-link "$state/default" \
    --out-link "$state/stand" \
    --out-link "$state/portable"
fi

# The rule of the installation lives in one script, the same one the
# checks and the CI job use. An installed tree is not touched again.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
console_packages_install "$ROOT/plugin/math-coding-console"
console_packages_install "$ROOT/console"

printf 'export MATHC_CONSOLE_PLUGIN_DEPS=%s\n' "$ROOT/plugin/math-coding-console/node_modules"
printf 'export MATHC_CONSOLE_PAGE_DEPS=%s\n' "$ROOT/console/node_modules"
