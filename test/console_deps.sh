#!/bin/sh
# The packages of the console can be prepared before the copies are made, and
# a copy of the tree takes them from there. The check proves that the copy
# takes them, that the packages of the prepared tree are the ones in the copy,
# that the copy can write into its own packages, and that a copy without the
# prepared tree still falls back to the installation.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
# shellcheck source=plugin/math-coding-console/scripts/console-packages.sh
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"

work=$(mktemp -d)
# The prepared tree of the check is read only, and the cleanup has to open it first.
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT HUP INT TERM

# A prepared tree of the packages of one project. The tree is read only,
# and the copy has to live with that.
prepared="$work/prepared"
mkdir -p "$prepared/.bin"
printf '#!/bin/sh\nprintf "the packages of the prepared tree\\n"\n' > "$prepared/.bin/tsx"
chmod +x "$prepared/.bin/tsx"
chmod -R a-w "$prepared"

# A copy of a tree that carries no packages.
project="$work/project"
mkdir -p "$project"

console_packages_install "$project" "$prepared"

if [ ! -x "$project/node_modules/.bin/tsx" ]; then
  echo "console-deps: the copy did not take the packages of the prepared tree" >&2
  exit 1
fi

taken=$(cd "$project" && ./node_modules/.bin/tsx)
if [ "$taken" != "the packages of the prepared tree" ]; then
  echo "console-deps: the copy carries other packages than the prepared tree" >&2
  exit 1
fi

# The copy writes into its own packages, and the prepared tree does not let it.
if ! touch "$project/node_modules/.vite/marker" 2>/dev/null; then
  mkdir -p "$project/node_modules/.vite" 2>/dev/null || {
    echo "console-deps: the copy cannot write into its packages" >&2
    exit 1
  }
fi

# A copy that already carries the packages keeps them.
console_packages_install "$project" "$prepared"

# Without the prepared tree the rule installs the packages. A project without
# a lock file cannot be installed, and the rule does not swallow the failure:
# the prepared tree is an acceleration, not a cover for a broken tree.
if console_packages_install "$work/without" "" >/dev/null 2>&1; then
  echo "console-deps: the rule hid the failure of the installation" >&2
  exit 1
fi

echo "console-deps: the prepared packages reach the copy"
