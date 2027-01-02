#!/bin/sh
# The pictures of the console for the site, taken anew.
#
# The pictures show the local page over a demonstration project whose every
# state the tool computed. They are taken in both languages of the interface
# and written into site/src/assets/shots as WebP; a picture of a shot that no
# longer exists is removed with them. Run this after a change of the
# interface: the check of the site refuses pictures older than the interface
# they show.
#
# Usage:
#   sh console/scripts/shoot.sh [MATHC]
#     MATHC  the mathc binary; the build of this tree by default
#
# Exit 0 - the pictures were taken.
# Exit 1 - a picture was not taken.
# Exit 2 - the binary or the packages are not there.
# Exit 3 - no browser was found.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
CONSOLE="$ROOT/console"
PLUGIN="$ROOT/plugin/math-coding-console"
OUT="$ROOT/site/src/assets/shots"
MATHC=${1:-$ROOT/_build/default/bin/mathc.exe}

if [ ! -x "$MATHC" ]; then
  echo "shoot: $MATHC is not executable; build it first: dune build --root . bin/mathc.exe" >&2
  exit 2
fi

. "$PLUGIN/scripts/console-packages.sh"
console_packages_install "$PLUGIN" "${MATHC_CONSOLE_PLUGIN_DEPS:-}"
console_packages_install "$CONSOLE" "${MATHC_CONSOLE_PAGE_DEPS:-}"

(cd "$CONSOLE" && npm run build >/dev/null)

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

# The program is copied under its plain name before the project is built:
# the trail of the demonstration project names the producer by the path the
# program ran from, and a picture should show a program called mathc, not a
# directory of the machine that took the picture.
mkdir -p "$WORK/bin"
cp "$MATHC" "$WORK/bin/mathc"

sh "$ROOT/site/demo-project.sh" "$WORK/demo" "$WORK/bin/mathc"

mkdir -p "$OUT"
find "$OUT" -maxdepth 1 -type f \( -name '*.webp' -o -name '*.png' \) -delete

status=0
(cd "$CONSOLE" && ./node_modules/.bin/tsx scripts/shoot.ts \
   --demo "$WORK/demo" --mathc "$WORK/bin/mathc" --out "$OUT") || status=$?
[ "$status" -eq 0 ] || exit "$status"
echo "shoot: the pictures of the console are in site/src/assets/shots"
