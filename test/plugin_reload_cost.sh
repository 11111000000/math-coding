#!/bin/sh
# The price of the reload of the panel.
#
# The host compiles the panel before every reload, and it pays for that
# compilation per resolved import edge of the graph: every edge is resolved
# twice, once when the file is read and once when the import is resolved,
# and in the working directory of the host every resolution walks the tree of
# directories from the root of the store. One edge of the graph costs the
# person who waits for the panel far more than the reading of a file.
#
# The graph is the part this project writes, so the graph is what a budget
# can hold. The seconds of the build are measured and printed, and they are
# not compared: the seconds are the mood of the machine, and a check that
# fails when the machine is busy refutes a panel that is whole.
#
# Usage: sh test/plugin_reload_cost.sh
# Exit 0 - the graph of the panel is within the declared budget.
# Exit 1 - the graph of the panel outgrows the declared budget.
# Exit 3 - the price cannot be measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

# The budget of the graph. The graph of the panel holds 304 edges today: the
# attention-first screen added the trail, the movement, the legend and the
# palette, and the host pays for every edge twice, in the tree of the store.
# The budget is above the graph of today and below the graph that would make
# the wait of a person twice as long.
budget_edges=340

# The packages of the panel carry the measuring instrument. A copy of the
# tree carries no packages, and the rule of the packages is in one place.
# shellcheck source=plugin/math-coding-console/scripts/console-packages.sh
. "$PLUGIN/scripts/console-packages.sh"
if ! console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}"; then
  printf 'plugin-reload-cost: the packages of the panel are not there, the price cannot be measured\n' >&2
  exit 3
fi

measurement=$(cd "$PLUGIN" && node scripts/measure-import-edges.mjs) || {
  printf 'plugin-reload-cost: the graph of the panel could not be measured\n' >&2
  exit 3
}

edges=$(printf '%s\n' "$measurement" | sed -n 's/^edges=\([0-9]*\)$/\1/p')
inputs=$(printf '%s\n' "$measurement" | sed -n 's/^inputs=\([0-9]*\)$/\1/p')
seconds=$(printf '%s\n' "$measurement" | sed -n 's/^seconds=\([0-9.]*\)$/\1/p')

if [ -z "$edges" ] || [ -z "$inputs" ]; then
  printf 'plugin-reload-cost: the measurement of the graph is unreadable\n' >&2
  exit 3
fi

if [ "$edges" -gt "$budget_edges" ]; then
  printf 'plugin-reload-cost: the graph of the panel holds %s edges, the budget is %s\n' \
    "$edges" "$budget_edges" >&2
  exit 1
fi

printf 'plugin-reload-cost: the graph of the panel holds %s edges in %s files, the budget is %s; the build took %s s\n' \
  "$edges" "$inputs" "$budget_edges" "${seconds:-unknown}"
