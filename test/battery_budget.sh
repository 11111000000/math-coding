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
# Exit 0 - the last run is within the budget, or there is no measured run
#          yet: on a clean tree the first run is the baseline.
# Exit 1 - the last run outgrows the budget.
# Exit 3 - the journal cannot be read.
#
# The last run is the last run that carried claims. A run that executed
# nothing names no price - the record of such a run says what happened, not
# what the gate costs - and the check walks over it to the run before it.
set -eu

journal=${1:-.math/v7/runs.jsonl}

# The bounds of the battery. The wall time is what a person waits for, and
# the machine time is what the machine spends. The numbers are above the
# measured run of the project: an ordinary day fits, and an ordinary
# regression does not. The heaviest day is the cold one, where the battery
# pays once for the portable toolchain: that day is a price the bounds
# cover, not a regression.
budget_wall=2400
budget_machine=3600

first_run() {
  printf 'battery-budget: no previous run to measure (%s); the first run is the baseline\n' "$journal"
}

if [ ! -f "$journal" ] || [ ! -s "$journal" ]; then
  first_run
  exit 0
fi

status=0
cost=$(python3 -c '
import json, sys
records = open(sys.argv[1]).read().splitlines()
measured = None
for line in reversed(records):
    if not line.strip():
        continue
    run = json.loads(line)
    if int(run.get("executed") or 0) > 0:
        measured = (int(run["wall_seconds"]), int(run["machine_seconds"]))
        break
if measured is None:
    sys.exit(127)
print("%d %d" % measured)
' "$journal" 2>/dev/null) || status=$?

case $status in
  0) ;;
  127)
    first_run
    exit 0
    ;;
  *)
    printf 'battery-budget: the journal cannot be read (%s)\n' "$journal" >&2
    exit 3
    ;;
esac

wall=${cost% *}
machine=${cost#* }

if [ "$wall" -gt "$budget_wall" ] || [ "$machine" -gt "$budget_machine" ]; then
  printf 'battery-budget: the last run cost %s s of wall time and %s s of machine time, the budget is %s s and %s s\n' \
    "$wall" "$machine" "$budget_wall" "$budget_machine" >&2
  exit 1
fi

printf 'battery-budget: the last run cost %s s of wall time and %s s of machine time, the budget is %s s and %s s\n' \
  "$wall" "$machine" "$budget_wall" "$budget_machine"
