#!/bin/sh
# The price of the gate of the project.
#
# The battery is the whole map over every claim, and it costs the machine the
# time the last run took. The price is declared here and checked here, the
# way the style bounds are declared: a price that nobody reads is not a
# price. The check reads the journal of the runs and refuses a run that
# outgrows the declared budget, so the gate of the project cannot double its
# own cost without anyone noticing.
#
# Usage: sh test/battery_budget.sh [JOURNAL]
# Exit 0 - the last run is within the budget.
# Exit 1 - the last run outgrows the budget.
# Exit 3 - the journal cannot be read.
# Exit 127 - there is no run to measure.
set -eu

journal=${1:-.math/v7/runs.jsonl}

# The bounds of the battery. The wall time is what a person waits for, and
# the machine time is what the machine spends. The numbers are above the
# measured run of the project: an ordinary day fits, and an ordinary
# regression does not.
budget_wall=1500
budget_machine=2400

if [ ! -f "$journal" ]; then
  printf 'battery-budget: there is no run to measure (%s)\n' "$journal" >&2
  exit 127
fi

last=$(tail -n 1 "$journal")
if [ -z "$last" ]; then
  printf 'battery-budget: the journal of the runs is empty (%s)\n' "$journal" >&2
  exit 127
fi

cost=$(printf '%s' "$last" | python3 -c '
import json, sys
run = json.load(sys.stdin)
print(int(run["wall_seconds"]), int(run["machine_seconds"]))
' 2>/dev/null) || cost=""

if [ -z "$cost" ]; then
  printf 'battery-budget: the journal cannot be read (%s)\n' "$journal" >&2
  exit 3
fi

wall=${cost% *}
machine=${cost#* }

if [ "$wall" -gt "$budget_wall" ] || [ "$machine" -gt "$budget_machine" ]; then
  printf 'battery-budget: the last run cost %s s of wall time and %s s of machine time, the budget is %s s and %s s\n' \
    "$wall" "$machine" "$budget_wall" "$budget_machine" >&2
  exit 1
fi

printf 'battery-budget: the last run cost %s s of wall time and %s s of machine time, the budget is %s s and %s s\n' \
  "$wall" "$machine" "$budget_wall" "$budget_machine"
