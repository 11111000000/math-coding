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
# This script reloads the server half, so that both halves read the same
# sources.
#
# Usage: sh scripts/reload-plugin.sh [PLUGIN_ID]
# Exit 0 - the plugin is loaded again.
# Exit 1 - the plugin did not become ready.
set -eu

PLUGIN=${1:-math-coding-console}

before=$(paseo plugin logs "$PLUGIN" 2>/dev/null | wc -l)

if ! paseo plugin reload "$PLUGIN" 2>/dev/null; then
  printf 'reload-plugin: the reload of %s failed\n' "$PLUGIN" >&2
  exit 1
fi

attempt=0
while [ "$attempt" -lt 60 ]; do
  after=$(paseo plugin logs "$PLUGIN" 2>/dev/null | wc -l)
  if [ "$after" -gt "$before" ] && \
     paseo plugin logs "$PLUGIN" 2>/dev/null | tail -n "$((after - before))" | grep -q 'Plugin ready'; then
    printf 'reload-plugin: %s is loaded again\n' "$PLUGIN"
    exit 0
  fi
  attempt=$((attempt + 1))
  sleep 1
done

printf 'reload-plugin: %s did not become ready\n' "$PLUGIN" >&2
exit 1
