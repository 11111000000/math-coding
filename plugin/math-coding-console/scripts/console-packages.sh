#!/bin/sh
# The packages of the JavaScript projects of this repository.
#
# The checks of the console run in copies of the tree, and a copy of the
# tree carries no packages: every copy installs them again. The rule of the
# installation lives here and not in five copies of it, and the cache of the
# downloads keeps the network out of the copies.
#
# The packages can also be prepared before the copies are made: the job
# installs them once, and the copy takes the prepared tree. The network is
# left outside the copy, and every copy carries the same packages.
#
# Usage:
#   . "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
#   console_packages_install "$PROJECT" "$PREPARED"

console_packages_install() {
  project=$1
  prepared=${2:-}
  if [ -x "$project/node_modules/.bin/tsx" ]; then
    return 0
  fi
  if [ -n "$prepared" ] && [ -d "$prepared" ]; then
    # The prepared tree holds the packages: the copy takes them from there.
    # The links of the packages are relative, and the copy keeps the tree, so
    # they keep pointing at the same files. The copy writes into its own
    # packages, so the directories of the copy are opened for writing, and
    # the files stay as they are, for a check reads them and does not change
    # them.
    mkdir -p "$project/node_modules" || return 1
    tar -C "$prepared" -cf - . | tar -C "$project/node_modules" -xf - || return 1
    find "$project/node_modules" -type d -exec chmod u+w {} + || return 1
    return 0
  fi
  (cd "$project" && npm ci --ignore-scripts --no-audit --no-fund --prefer-offline >/dev/null)
}
