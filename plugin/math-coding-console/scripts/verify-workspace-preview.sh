#!/bin/sh
# The claim workspace-preview covers the files of the subject: the console
# shows the files of the repository and reads no file outside it.
#
# The check is the fixtures of the files, of the preview and of the boundary
# of the workspace. The controls of the aspect are the controls of this
# aspect only: a focused verifier does not pay for the controls of another
# subject.
#
# Exit 0 - the console reads the files of the subject and no file outside it.
# Exit 1 - a file outside the workspace can be read or the check cannot fail.
# Exit 3 - a step was killed and the subject was not measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

# The checks of the files need the packages of the plugin. They are installed
# only when they are missing: an installed tree is not touched again while a
# check runs.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
package_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || package_status=$?
if [ "$package_status" -ne 0 ]; then
  console_step_note "verify-workspace-preview: the packages of the plugin are not installed" "$package_status"
  exit "$(console_step_exit "$package_status")"
fi

# The fixtures of the files of the subject: the boundary of the workspace, the
# preview of a file and the target of the preview.
status=0
(cd "$PLUGIN" && ./node_modules/.bin/tsx --test test/workspace-file.test.ts test/preview-target.test.ts test/file-preview.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-workspace-preview: the fixtures of the files of the subject failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The controls of the files of the subject: every control must catch its break.
status=0
(cd "$PLUGIN" && sh scripts/negative-controls.sh test/workspace-file.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-workspace-preview: a negative control of the files of the subject failed" "$status"
  exit "$(console_step_exit "$status")"
fi

echo "verify-workspace-preview: PASS"
