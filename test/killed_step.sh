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
# The fixture builds a copy of the tree in which a step kills itself and a
# step fails on its own, and it asks every check of the console what it makes
# of that: the claim must stay unknown where a step was killed, and it must
# be refuted where a step failed on its own. Against the scripts before the
# rule the fixture fails.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(dirname "$script_dir")
work=$(mktemp -d "${TMPDIR:-/tmp}/mathc-killed-step.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM

# The rule lives in one place, and the rule is checked first.
. "$root/plugin/math-coding-console/scripts/console-steps.sh"
[ "$(console_step_exit 0)" = 0 ]
[ "$(console_step_exit 1)" = 1 ]
# A step that failed on its own refutes the claim, whatever code it ended
# with: the type check of a project ends with 2 when it finds an error, and
# a script that ended with 2 would tell the method that it could not
# measure. It did measure, and it measured a broken subject.
[ "$(console_step_exit 2)" = 1 ]
[ "$(console_step_exit 3)" = 3 ]
[ "$(console_step_exit 126)" = 3 ]
[ "$(console_step_exit 143)" = 3 ]
[ "$(console_step_exit 0 1)" = 1 ]
[ "$(console_step_exit 1 143)" = 3 ]

# The fixture asks the scripts themselves, and not the helper of the rule:
# the rule is proved by what the checks of the console do with a step that
# was killed, and not by the code that names the killed step.
# make_copy DIRECTORY KILLED PAGE
#   A copy of the tree in which the type check of the plugin and the type
#   check of the page are the two commands that are named.
make_copy() {
  copy=$1
  plugin_typecheck=$2
  page_typecheck=$3
  mkdir -p "$copy/plugin/math-coding-console" "$copy/console/scripts"
  cp -R "$root/plugin/math-coding-console/scripts" "$root/plugin/math-coding-console/shared" \
        "$root/plugin/math-coding-console/client" "$copy/plugin/math-coding-console/"
  cp "$root/plugin/math-coding-console/package.json" \
     "$root/plugin-math-coding-console/tsconfig.json" "$copy/plugin/math-coding-console/" 2>/dev/null || \
     cp "$root/plugin/math-coding-console/package.json" \
        "$root/plugin/math-coding-console/tsconfig.json" \
        "$root/plugin/math-coding-console/index.client.tsx" "$copy/plugin/math-coding-console/"
  cp "$root/console/package.json" "$root/console/tsconfig.json" "$copy/console/"
  cp "$root/console/scripts/check-page.sh" "$root/console/scripts/bundle-copies.mjs" "$copy/console/scripts/"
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

# kill_tsx COPY
#   The step of the copy of the plugin kills itself. The checks of the plugin
#   run their fixtures with the binary of the tests.
kill_tsx() {
  printf '#!/bin/sh\nkill -TERM $$\n' > "$1/plugin/math-coding-console/node_modules/.bin/tsx"
  chmod +x "$1/plugin/math-coding-console/node_modules/.bin/tsx"
}

# fail_tsx COPY
#   The step of the copy of the plugin fails on its own.
fail_tsx() {
  printf '#!/bin/sh\nexit 1\n' > "$1/plugin/math-coding-console/node_modules/.bin/tsx"
  chmod +x "$1/plugin/math-coding-console/node_modules/.bin/tsx"
}

# fail_with_two_tsx COPY
#   The step of the copy of the plugin fails with the code of the type check
#   of a project that found an error.
fail_with_two_tsx() {
  printf '#!/bin/sh\nexit 2\n' > "$1/plugin/math-coding-console/node_modules/.bin/tsx"
  chmod +x "$1/plugin/math-coding-console/node_modules/.bin/tsx"
}

# kill_build COPY
#   The build of the page of the copy kills itself.
kill_build() {
  printf '#!/bin/sh\nkill -TERM $$\n' > "$1/console/killed.sh"
  chmod +x "$1/console/killed.sh"
  sed -i 's|"build": "vite build"|"build": "sh killed.sh"|' "$1/console/package.json"
}

# fail_build COPY
#   The build of the page of the copy fails on its own.
fail_build() {
  printf '#!/bin/sh\nexit 1\n' > "$1/console/failed.sh"
  chmod +x "$1/console/failed.sh"
  sed -i 's|"build": "vite build"|"build": "sh failed.sh"|' "$1/console/package.json"
}

# expect_killed PATH REPORT
#   The script must end with 3 and must name the step that was killed: the
#   claim stays unknown and the next action of the map names it.
expect_killed() {
  path=$1
  report=$2
  code=0
  sh "$path" > "$report" 2>&1 || code=$?
  if [ "$code" -ne 3 ]; then
    echo "killed-step: $path read the killed step as the code $code instead of 3" >&2
    cat "$report" >&2
    exit 1
  fi
  grep -q "was killed" "$report" || {
    echo "killed-step: $path did not name the killed step in the report" >&2
    cat "$report" >&2
    exit 1
  }
}

# expect_failed PATH REPORT
#   The script must end with 1: a step that failed on its own still refutes
#   the claim.
expect_failed() {
  path=$1
  report=$2
  code=0
  sh "$path" > "$report" 2>&1 || code=$?
  if [ "$code" -ne 1 ]; then
    echo "killed-step: $path read the failed step as the code $code instead of 1" >&2
    cat "$report" >&2
    exit 1
  fi
}

# --- the whole console ------------------------------------------------------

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

# --- the permissions, the sheet of the host, the decision of the human -------

for name in verify-console-permissions.sh verify-host-sheet.sh verify-human-decision.sh; do
  copy="$work/${name%.sh}"
  make_copy "$copy" "exit 0" "exit 0"
  kill_tsx "$copy"
  expect_killed "$copy/plugin/math-coding-console/scripts/$name" "$copy.log"

  copy="$work/${name%.sh}-failed"
  make_copy "$copy" "exit 0" "exit 0"
  fail_tsx "$copy"
  expect_failed "$copy/plugin/math-coding-console/scripts/$name" "$copy.log"
done

# The step failed with the code of a type check that found an error: the
# claim is refuted as well, and the check does not say that it could not
# measure.
copy="$work/failed-with-two"
make_copy "$copy" "exit 0" "exit 0"
fail_with_two_tsx "$copy"
expect_failed "$copy/plugin/math-coding-console/scripts/verify-console-generations.sh" "$copy.log"

# --- the page ---------------------------------------------------------------

page="$work/page"
make_copy "$page" "exit 0" "exit 0"
kill_build "$page"
expect_killed "$page/console/scripts/check-page.sh" "$page.log"

page="$work/page-failed"
make_copy "$page" "exit 0" "exit 0"
fail_build "$page"
expect_failed "$page/console/scripts/check-page.sh" "$page.log"

echo "killed-step: PASS"
