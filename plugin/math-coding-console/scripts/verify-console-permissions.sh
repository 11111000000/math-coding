#!/bin/sh
# The console names the permission that is closed.
#
# Two permissions of the host are closed by default: the run of the checks of
# the project and the record of a decision of the human. A button that is
# closed without a reason is a button nobody can read, so the console names the
# switch that opens it and offers the way to the settings of the host.
#
# The check reads the fixtures of the permissions and the negative controls of
# the permissions. Every control breaks one line of the subject and asks the
# check to fail: a check that still passes means the break went unnoticed, and
# a check that cannot fail proves nothing.
#
# Exit 0 - every closed action names the switch that opens it, and the console
#          opens the settings of the host.
# Exit 1 - a closed action has no reason, the console offers no way to the
#          settings, or the check cannot fail.
# Exit 3 - a step was killed and the subject was not measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

# The checks of the permissions need the packages of the plugin. They are
# installed only when they are missing: an installed tree is not touched again
# while a check runs.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

package_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || package_status=$?
if [ "$package_status" -ne 0 ]; then
  console_step_note "verify-console-permissions: the packages of the plugin are not installed" "$package_status"
  exit "$(console_step_exit "$package_status")"
fi

# The fixtures of the permissions: the panel names the switch of every closed
# permission, says what always works, and opens the settings of the host when
# the human asks for them.
status=0
(cd "$PLUGIN" && ./node_modules/.bin/tsx --test test/permissions.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console-permissions: the fixtures of the permissions failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The negative controls of the permissions: each of them must catch its break.
status=0
(cd "$PLUGIN" && sh scripts/negative-controls.sh test/permissions.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console-permissions: a negative control of the permissions failed" "$status"
  exit "$(console_step_exit "$status")"
fi

echo "verify-console-permissions: PASS"
