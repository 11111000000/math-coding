#!/bin/sh
# The claim human-queue covers the queue of the human: the console opens with
# the expectations, the checks, the evidence and the state of the canonical
# map, and the queue never computes a state of its own.
#
# The check is the fixtures of the queue and the controls of the queue. The
# controls of the aspect are the controls of this aspect only: a focused
# verifier does not pay for the controls of another subject.
#
# Exit 0 - the queue shows the map of the program and computes nothing.
# Exit 1 - the queue computes a state of its own or the check cannot fail.
# Exit 3 - a step was killed and the subject was not measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

# The checks of the queue need the packages of the plugin. They are installed
# only when they are missing: an installed tree is not touched again while a
# check runs.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
package_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || package_status=$?
if [ "$package_status" -ne 0 ]; then
  console_step_note "verify-human-queue: the packages of the plugin are not installed" "$package_status"
  exit "$(console_step_exit "$package_status")"
fi

# The fixtures of the queue: the queue reads the canonical map.
status=0
(cd "$PLUGIN" && ./node_modules/.bin/tsx --test test/human-queue.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-human-queue: the fixtures of the queue failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The controls of the queue: every control must catch its break.
status=0
(cd "$PLUGIN" && sh scripts/negative-controls.sh test/human-queue.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-human-queue: a negative control of the queue failed" "$status"
  exit "$(console_step_exit "$status")"
fi

echo "verify-human-queue: PASS"
