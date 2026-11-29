#!/bin/sh
# A step of a check can be killed without the subject being broken: the
# machine kills a step when it runs out of budget, and the host kills build
# and test work when the host is saturated. The death of a step is not a
# measurement of the subject.
#
# The canon says what the code of a verifier means: a signal, a timeout and
# the other codes are an infrastructure error, and not a refutation. A check
# that turns the death of a step into its own code 1 refutes a claim that is
# whole.
#
# The fixture builds a copy of the tree in which the type check of the plugin
# kills itself and the type check of the page fails on its own, and it asks
# the verifier of the console what it makes of that: the claim must stay
# unknown, not be refuted. The second copy has type checks that fail on
# their own, and there the verifier must refute the claim.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
root=$(dirname "$script_dir")
work=$(mktemp -d "${TMPDIR:-/tmp}/mathc-killed-step.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM

# The rule lives in one place, and the rule is checked first.
. "$root/plugin/math-coding-console/scripts/console-steps.sh"
[ "$(console_step_exit 0)" = 0 ]
[ "$(console_step_exit 1)" = 1 ]
[ "$(console_step_exit 2)" = 2 ]
[ "$(console_step_exit 3)" = 3 ]
[ "$(console_step_exit 126)" = 3 ]
[ "$(console_step_exit 143)" = 3 ]
[ "$(console_step_exit 0 1)" = 1 ]
[ "$(console_step_exit 1 143)" = 3 ]

# make_copy DIRECTORY KILLED PAGE
#   A copy of the tree in which the type check of the plugin and the type
#   check of the page are the two commands that are named.
make_copy() {
  copy=$1
  plugin_typecheck=$2
  page_typecheck=$3
  mkdir -p "$copy/plugin/math-coding-console" "$copy/console"
  cp -R "$root/plugin/math-coding-console/scripts" "$root/plugin/math-coding-console/shared" \
        "$root/plugin/math-coding-console/client" "$copy/plugin/math-coding-console/"
  cp "$root/plugin/math-coding-console/package.json" \
     "$root/plugin/math-coding-console/tsconfig.json" \
     "$root/plugin/math-coding-console/index.client.tsx" "$copy/plugin/math-coding-console/"
  cp "$root/console/package.json" "$root/console/tsconfig.json" "$copy/console/"
  # The packages are not needed: the check dies before it uses them. The
  # helper of the installation only asks for the binary of the tests.
  for project in "$copy/plugin/math-coding-console" "$copy/console"; do
    mkdir -p "$project/node_modules/.bin"
    printf '#!/bin/sh\nexit 0\n' > "$project/node_modules/.bin/tsx"
    chmod +x "$project/node_modules/.bin/tsx"
  done
  # A step that kills itself: the shell of the step kills itself, and the
  # code of the step is the code of the signal.
  printf '#!/bin/sh\nkill -TERM $$\n' > "$copy/plugin/math-coding-console/killed.sh"
  chmod +x "$copy/plugin/math-coding-console/killed.sh"
  sed -i "s|\"typecheck\": \"tsc --noEmit\"|\"typecheck\": \"$plugin_typecheck\"|" \
    "$copy/plugin/math-coding-console/package.json"
  sed -i "s|\"typecheck\": \"tsc --noEmit\"|\"typecheck\": \"$page_typecheck\"|" \
    "$copy/console/package.json"
}

# The step was killed: the claim stays unknown.
killed="$work/killed"
make_copy "$killed" "sh killed.sh" "exit 1"
code=0
sh "$killed/plugin/math-coding-console/scripts/verify-console-claim.sh" \
  > "$work/killed.log" 2>&1 || code=$?
if [ "$code" -ne 3 ]; then
  echo "killed-step: the killed step was read as the code $code instead of 3" >&2
  cat "$work/killed.log" >&2
  exit 1
fi
grep -q "was killed" "$work/killed.log" || {
  echo "killed-step: the killed step was not named in the report" >&2
  cat "$work/killed.log" >&2
  exit 1
}

# The step failed on its own: the claim is refuted.
failed="$work/failed"
make_copy "$failed" "exit 1" "exit 1"
code=0
sh "$failed/plugin/math-coding-console/scripts/verify-console-claim.sh" \
  > "$work/failed.log" 2>&1 || code=$?
if [ "$code" -ne 1 ]; then
  echo "killed-step: the failed step was read as the code $code instead of 1" >&2
  cat "$work/failed.log" >&2
  exit 1
fi
grep -q "a type check failed" "$work/failed.log" || {
  echo "killed-step: the failed step was not named in the report" >&2
  cat "$work/failed.log" >&2
  exit 1
}

echo "killed-step: PASS"
