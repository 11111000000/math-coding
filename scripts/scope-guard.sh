#!/bin/sh
# Refuse changed paths that no active claim scope declares.
# Usage: scope-guard.sh [--root DIR] [--base REF]
#
# The guard is a consumer verifier, not a new method verb: it turns the map's
# declared coverage into a preflight answer before work leaves the machine.
set -eu

root=.
base=${SCOPE_BASE:-origin/main}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --root) root=${2:?--root needs a path}; shift 2 ;;
    --base) base=${2:?--base needs a ref}; shift 2 ;;
    *) printf 'scope-guard: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

mathc=${MATHC:-mathc}
spec="$root/spec.json"
[ -f "$spec" ] || {
  printf 'scope-guard: no specification: %s\n' "$spec" >&2
  exit 2
}

changed=$(mktemp)
scopes=$(mktemp)
trap 'rm -f "$changed" "$scopes"' EXIT HUP INT TERM

git -C "$root" diff --name-only "$base" -- > "$changed"
git -C "$root" ls-files --others --exclude-standard -- >> "$changed"

jq -r '
  .claims[]
  | select(((.status // "active") == "active") and ((.archived // false) | not))
  | .scope[]?
' "$spec" | sed 's|^\./||' > "$scopes"

outside=0
while IFS= read -r path; do
  [ -n "$path" ] || continue
  path=${path#./}
  covered=false
  while IFS= read -r scope; do
    [ -n "$scope" ] || continue
    scope=${scope#./}
    scope=${scope%/}
    [ -n "$scope" ] || scope=.
    case "$path" in
      "$scope"|"$scope"/*)
        covered=true
        break
        ;;
    esac
  done < "$scopes"
  if [ "$covered" != true ]; then
    printf 'scope-guard: outside every active claim scope: %s\n' "$path"
    outside=$((outside + 1))
  fi
done < "$changed"

if [ "$outside" -gt 0 ]; then
  printf 'scope-guard: %s changed path(s) outside declared scope\n' "$outside" >&2
  exit 1
fi
printf 'scope-guard: every changed path is inside declared scope\n'
