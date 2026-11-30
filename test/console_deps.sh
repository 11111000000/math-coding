#!/bin/sh
# The packages of the console can live in the store, and a copy of the tree
# takes them from there. The check proves that the copy takes them, that the
# packages of the store are the ones in the copy, and that a copy without
# the store still falls back to the installation.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
# shellcheck source=plugin/math-coding-console/scripts/console-packages.sh
. "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"

work=$(mktemp -d)
# The store of the check is read only, and the cleanup has to open it first.
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT HUP INT TERM

# A store that holds the packages of one project. The store is read only,
# and the copy has to live with that.
store="$work/store"
mkdir -p "$store/node_modules/.bin"
printf '#!/bin/sh\nprintf "the packages of the store\\n"\n' > "$store/node_modules/.bin/tsx"
chmod +x "$store/node_modules/.bin/tsx"
chmod -R a-w "$store"

# A copy of a tree that carries no packages.
project="$work/project"
mkdir -p "$project"

console_packages_install "$project" "$store"

if [ ! -x "$project/node_modules/.bin/tsx" ]; then
  echo "console-deps: the copy did not take the packages from the store" >&2
  exit 1
fi

# The store holds the packages, and the path of the store names the tree of
# the packages itself: the copy takes them from there as well.
other="$work/other"
mkdir -p "$other"
console_packages_install "$other" "$store/node_modules"

if [ ! -x "$other/node_modules/.bin/tsx" ]; then
  echo "console-deps: the copy did not take the packages of the tree of the store" >&2
  exit 1
fi

taken=$(cd "$project" && ./node_modules/.bin/tsx)
if [ "$taken" != "the packages of the store" ]; then
  echo "console-deps: the copy carries other packages than the store" >&2
  exit 1
fi

# The copy writes into its own packages, and the store does not let it.
if ! touch "$project/node_modules/.vite/marker" 2>/dev/null; then
  mkdir -p "$project/node_modules/.vite" 2>/dev/null || {
    echo "console-deps: the copy cannot write into its packages" >&2
    exit 1
  }
fi

# A copy that already carries the packages keeps them.
console_packages_install "$project" "$store"

# Without the store the rule installs the packages. A project without a lock
# file cannot be installed, and the rule does not swallow the failure: the
# store is an acceleration, not a cover for a broken tree.
if console_packages_install "$work/without" "" >/dev/null 2>&1; then
  echo "console-deps: the rule hid the failure of the installation" >&2
  exit 1
fi

echo "console-deps: the packages of the store reach the copy"
