#!/bin/sh
# The claim console-generations covers the generations of the project: the
# console reads the project in the schema of its own generation, names the
# generation it read, and fills nothing that the generation did not write.
#
# The check is the fixtures of the generations and the controls of the
# generations. The controls of the aspect are the controls of this aspect
# only: a focused verifier does not pay for the controls of another subject.
#
# Exit 0 - every generation the console reads is read as it was written.
# Exit 1 - a generation is read as another one or the check cannot fail.
# Exit 3 - a step was killed and the subject was not measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

# The checks of the generations need the packages of the plugin. They are
# installed only when they are missing: an installed tree is not touched again
# while a check runs.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
package_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || package_status=$?
if [ "$package_status" -ne 0 ]; then
  console_step_note "verify-console-generations: the packages of the plugin are not installed" "$package_status"
  exit "$(console_step_exit "$package_status")"
fi

# The fixtures of the generations: every generation is read as it was written.
status=0
(cd "$PLUGIN" && ./node_modules/.bin/tsx --test test/generations.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console-generations: the fixtures of the generations failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The controls of the generations: every control must catch its break.
status=0
(cd "$PLUGIN" && sh scripts/negative-controls.sh test/generations.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console-generations: a negative control of the generations failed" "$status"
  exit "$(console_step_exit "$status")"
fi

echo "verify-console-generations: PASS"
