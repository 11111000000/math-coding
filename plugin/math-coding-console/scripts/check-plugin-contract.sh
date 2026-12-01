#!/bin/sh
# The two halves of the plugin declare the same contract only when the server
# half was started after the last change of the shared layer.
#
# The client half is fetched fresh on every open of the panel; the server half
# is a long-lived process. A change of the shared layer after the server
# started leaves the two halves with different contracts, and the host refuses
# the call of the panel with "claim_sets_differ": the panel is unavailable and
# the only trace is one line in the daemon's log.
#
# The server names the kinds of the human actions it holds when it starts.
# This check compares that list with the list the sources declare: it knows
# the difference between a panel that is stale and a panel that is broken.
#
# Usage: sh scripts/check-plugin-contract.sh [PLUGIN_ID]
# PLUGIN_CONTRACT_ACTIONS overrides the list the server reported (for the
#   fixtures of this check).
# Exit 0 - the running server holds the current contract.
# Exit 1 - the running server holds a different contract; reload the plugin.
# Exit 3 - the contract of the running server cannot be read.
set -eu

PLUGIN=${1:-math-coding-console}
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

if [ -n "${PLUGIN_CONTRACT_ACTIONS+set}" ]; then
  served=$PLUGIN_CONTRACT_ACTIONS
else
  served=$(paseo plugin logs "$PLUGIN" 2>/dev/null | grep -aE '\[math-coding-console\] actions ' | tail -1 | sed 's/.*actions //' || true)
fi

declared=$(sed -n 's/^export const HUMAN_ACTION_KINDS = \[\(.*\)\] as const;/\1/p' \
  "$root/shared/human-actions.ts" | tr -d '"' | tr ',' ' ' | tr -s ' ')

norm() {
  printf '%s\n' "$1" | tr -s ' ' '\n' | sed '/^$/d' | LC_ALL=C sort | tr '\n' ' '
}

if [ -z "$(norm "$served")" ]; then
  printf 'check-plugin-contract: the running server of %s named no contract; reload it\n' "$PLUGIN" >&2
  exit 3
fi

if [ "$(norm "$served")" != "$(norm "$declared")" ]; then
  printf 'check-plugin-contract: the running server of %s holds different actions than the sources declare; reload it\n  sh scripts/reload-plugin.sh %s\n  declared: %s\n  served:   %s\n' \
    "$PLUGIN" "$PLUGIN" "$declared" "$served" >&2
  exit 1
fi

printf 'check-plugin-contract: the running server of %s holds the current contract\n' "$PLUGIN"
