#!/bin/sh
# The packages of the JavaScript projects of this repository.
#
# The checks of the console run in copies of the tree, and a copy of the
# tree carries no packages: every copy installs them again. The rule of the
# installation lives here and not in five copies of it, and the cache of the
# downloads keeps the network out of the copies.
#
# The store can hold the packages as well. When it does, the copy takes them
# from there: the network is left outside the check, and the packages of
# every copy are the same value and not a fresh installation. The path of
# the store is named by the caller, because the store holds one tree per
# project and the caller knows which project it installs.
#
# Usage:
#   . "$ROOT/plugin/math-coding-console/scripts/console-packages.sh"
#   console_packages_install "$PROJECT" "$STORE_PATH"

console_packages_install() {
  project=$1
  store=${2:-}
  if [ -x "$project/node_modules/.bin/tsx" ]; then
    return 0
  fi
  if [ -n "$store" ] && [ -d "$store" ]; then
    # The store holds the packages: the copy takes them from there. The
    # links of the packages are relative, and the copy keeps the tree, so
    # they keep pointing at the same files. The store is read only, and the
    # copy writes into its own packages: the directories of the copy are
    # opened for writing, and the files stay as they are, for a check reads
    # them and does not change them.
    if [ -d "$store/node_modules" ]; then
      packages="$store/node_modules"
    else
      packages="$store"
    fi
    mkdir -p "$project/node_modules" || return 1
    tar -C "$packages" -cf - . | tar -C "$project/node_modules" -xf - || return 1
    find "$project/node_modules" -type d -exec chmod u+w {} + || return 1
    return 0
  fi
  (cd "$project" && npm ci --ignore-scripts --no-audit --no-fund --prefer-offline >/dev/null)
}
