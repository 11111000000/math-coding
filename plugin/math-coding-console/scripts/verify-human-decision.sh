#!/bin/sh
# The console performs the manual steps of the method.
#
# The console is a view over the program, not a second implementation of the
# method. A step the human takes is therefore a call of `mathc` itself, with
# the arguments the program declares, and the state after the step is the
# state the program reports.
#
# The check reads the fixtures of the decision and the negative controls of the
# decision. Every control breaks one line of the subject and asks the check to
# fail: a check that still passes means the break went unnoticed, and a check
# that cannot fail proves nothing.
#
# Exit 0 - the steps come from the canonical map and are performed by the
#          program itself.
# Exit 1 - a step is offered that the map does not hold, a decision is made
#          without the confirmation of the human, or the check cannot fail.
# Exit 3 - a step was killed and the subject was not measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

# The checks of the decision need the packages of the plugin. They are
# installed only when they are missing: an installed tree is not touched again
# while a check runs.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

package_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || package_status=$?
if [ "$package_status" -ne 0 ]; then
  console_step_note "verify-human-decision: the packages of the plugin are not installed" "$package_status"
  exit "$(console_step_exit "$package_status")"
fi

# The fixtures of the decision: the steps are read from the canonical map, the
# program performs them with the arguments it declares, and the state after
# the step is the state the program reports.
status=0
(cd "$PLUGIN" && ./node_modules/.bin/tsx --test test/human-decision.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-human-decision: the fixtures of the decision failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The negative controls of the decision: each of them must catch its break.
status=0
(cd "$PLUGIN" && sh scripts/negative-controls.sh test/human-decision.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-human-decision: a negative control of the decision failed" "$status"
  exit "$(console_step_exit "$status")"
fi

echo "verify-human-decision: PASS"
