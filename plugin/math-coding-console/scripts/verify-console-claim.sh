#!/bin/sh
# The claim console-trust-boundary covers two projects: the Paseo plugin and
# the browser page. Neither project reads the packages of the other, so their
# checks run side by side. The steps that need the installed packages wait for
# the install, and the audit runs first because it needs no packages at all.
#
# The heavy steps run two at a time and never more. Three node processes at
# once do not fit on a small machine, and a killed step is indistinguishable
# from a broken subject: the check would refute a claim that is whole. The
# bound of scripts/negative-controls.sh keeps the same rule for the controls.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"
PAGE="$ROOT/console"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

status=0

# The audit is a rule of the build: the shared interface may not name the host
# package. It needs no packages, so a broken subject stops here.
(cd "$PLUGIN" && npm run audit:client) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console: the client audit failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The packages of both projects are installed one after another, the way
# console/scripts/check-page.sh installs them. Two installs at the same time
# need twice the memory, and on a small machine the installer is killed.
# The packages are installed only when they are missing: an installed tree is
# not touched again while a check runs, and the check does not spend the
# network on every run.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
plugin_status=0
page_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || plugin_status=$?
console_packages_install "$PAGE" "${MATHC_CONSOLE_PAGE_DEPS:-}" || page_status=$?
if [ "$plugin_status" -ne 0 ] || [ "$page_status" -ne 0 ]; then
  console_step_note "verify-console: the packages are not installed" "$plugin_status" "$page_status"
  exit "$(console_step_exit "$plugin_status" "$page_status")"
fi

# The type checks do not read each other's results, so they run side by side.
plugin_status=0
page_status=0
(cd "$PLUGIN" && npm run typecheck) &
plugin_typecheck=$!
(cd "$PAGE" && npm run typecheck) &
page_typecheck=$!
wait "$plugin_typecheck" || plugin_status=$?
wait "$page_typecheck" || page_status=$?
if [ "$plugin_status" -ne 0 ] || [ "$page_status" -ne 0 ]; then
  console_step_note "verify-console: a type check failed" "$plugin_status" "$page_status"
  exit "$(console_step_exit "$plugin_status" "$page_status")"
fi

# The negative controls need the machine to themselves: each of them runs a
# copy of the subject, and they are bounded by their own script.
status=0
(cd "$PLUGIN" && npm run test:negative) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console: a negative control failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The tests of the plugin and the check of the page follow, two at a time.
plugin_status=0
render_status=0
(cd "$PLUGIN" && npm test) &
plugin_test=$!
(cd "$PLUGIN" && npm run test:render) &
plugin_render=$!
wait "$plugin_test" || plugin_status=$?
wait "$plugin_render" || render_status=$?
if [ "$plugin_status" -ne 0 ] || [ "$render_status" -ne 0 ]; then
  console_step_note "verify-console: a test of the plugin failed" "$plugin_status" "$render_status"
  exit "$(console_step_exit "$plugin_status" "$render_status")"
fi

page_status=0
build_status=0
(cd "$PAGE" && npm test) &
page_test=$!
(cd "$PAGE" && npm run build) &
page_build=$!
wait "$page_test" || page_status=$?
wait "$page_build" || build_status=$?
if [ "$page_status" -ne 0 ] || [ "$build_status" -ne 0 ]; then
  console_step_note "verify-console: a test or the build of the page failed" "$page_status" "$build_status"
  exit "$(console_step_exit "$page_status" "$build_status")"
fi

echo "verify-console: PASS"
