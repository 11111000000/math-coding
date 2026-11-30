#!/bin/sh
# The claim host-sheet covers the sheet of the host: the surface of the host
# has to reach the content of the sheet, because the host draws the sheet
# outside the tree of the panel. The focused check draws the content of the
# sheet in a tree of its own and asks the claim detail of the queue to appear
# there; the render check draws every view of the console, the sheet of the
# host among them.
#
# Exit 3 - a step was killed and the subject was not measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

cd "$PLUGIN"

# The check needs the packages of the plugin. Without them it cannot start,
# and the control of the claim would look like a caught break. They are
# installed only when they are missing: an installed tree is not touched again
# while a check runs.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

package_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || package_status=$?
if [ "$package_status" -ne 0 ]; then
  console_step_note "verify-host-sheet: the packages of the plugin are not installed" "$package_status"
  exit "$(console_step_exit "$package_status")"
fi

status=0
./node_modules/.bin/tsx --test test/host-sheet.test.ts || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-host-sheet: the fixtures of the sheet of the host failed" "$status"
  exit "$(console_step_exit "$status")"
fi

status=0
./node_modules/.bin/tsx scripts/render-check.tsx || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-host-sheet: the render check failed" "$status"
  exit "$(console_step_exit "$status")"
fi

echo "verify-host-sheet: PASS"
