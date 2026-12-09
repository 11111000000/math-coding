#!/bin/sh
# A library of negative controls for common classes of change.
# Usage: control-library.sh MODE FILE
set -eu

mode=${1:?mode}
file=${2:?file}

case "$mode" in
  invert-boolean)
    sed -i 's/= true/= false/g' "$file"
    ;;
  break-constant)
    sed -i 's/let bound = [0-9][0-9]*/let bound = 0/' "$file"
    ;;
  drop-check)
    sed -i '/if not condition/,+1d' "$file"
    ;;
  break-string)
    sed -i 's/expected/broken/' "$file"
    ;;
  duplicate-block)
    sed -i '1{h;G}' "$file"
    ;;
  add-outside-scope)
    [ -d "$file" ] || {
      printf 'control-library: add-outside-scope needs a directory: %s\n' "$file" >&2
      exit 2
    }
    printf 'outside the declared scope\n' > "$file/mathc-control-outside.txt"
    ;;
  add-fake-dependency)
    printf 'mathc-fake-control-package==999.0.0\n' >> "$file"
    ;;
  weaken-ci)
    sed -i 's/dune runtest/true/g' "$file"
    ;;
  drop-handoff)
    sed -i '/^next:/d' "$file"
    ;;
  *)
    printf 'control-library: unknown mode: %s\n' "$mode" >&2
    exit 2
    ;;
esac
