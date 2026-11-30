#!/bin/sh
# The claim console-trust-boundary covers the boundary of the trust: the
# shared interface may not name the host package, and the contracts of the
# host and of the page are one contract.
#
# The check is the audit of the client and the contracts of the interface.
# The controls of the aspect are the control of the audit and the controls of
# the contracts, and they are the controls of this aspect only: a focused
# verifier does not pay for the controls of another subject.
#
# Exit 0 - the shared interface names no host package and the contracts hold.
# Exit 1 - the audit or a contract does not hold.
# Exit 3 - a step was killed and the subject was not measured.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
PLUGIN="$ROOT/plugin/math-coding-console"

# The rule of a step that was killed lives in one place: the death of a step
# is not a measurement of the subject.
. "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"

# The checks of the boundary need the packages of the plugin. They are
# installed only when they are missing: an installed tree is not touched again
# while a check runs.
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
package_status=0
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}" || package_status=$?
if [ "$package_status" -ne 0 ]; then
  console_step_note "verify-console-trust-boundary: the packages of the plugin are not installed" "$package_status"
  exit "$(console_step_exit "$package_status")"
fi

# The audit of the client: the shared interface may not name the host package.
status=0
(cd "$PLUGIN" && sh scripts/audit-client.sh) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console-trust-boundary: the audit of the client failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The contracts of the interface: the host and the page speak one contract.
status=0
(cd "$PLUGIN" && ./node_modules/.bin/tsx --test test/contracts.test.ts) || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console-trust-boundary: the contracts of the interface failed" "$status"
  exit "$(console_step_exit "$status")"
fi

# The controls of the aspect: the control of the audit and the controls of the
# contracts. Every control must catch its break.
status=0
(cd "$PLUGIN" && sh scripts/negative-controls.sh "test/contracts.test.ts -") || status=$?
if [ "$status" -ne 0 ]; then
  console_step_note "verify-console-trust-boundary: a negative control of the boundary failed" "$status"
  exit "$(console_step_exit "$status")"
fi

echo "verify-console-trust-boundary: PASS"
