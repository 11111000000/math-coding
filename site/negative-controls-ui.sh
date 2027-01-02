#!/bin/sh
# Every control breaks one thing of the interface in a copy of the built
# site and requires the probe to reject it. The controls never touch the
# published site, and a break the probe does not catch fails the script.
#
# A control that could not measure is not a caught break: the probe exits
# with 3 when no browser answered, and that is reported as it is.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
DIST="$ROOT/site/dist"
PAGES="index.html,methodology.html"

if [ ! -f "$DIST/index.html" ]; then
  echo "negative-control-ui: the site is not built; run site/build.sh first" >&2
  exit 1
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# expect_fail LABEL COPY NEEDLE
#   The probe must reject the copy, and it must say the needle: a rejection
#   for another reason is not the sensitivity this control is about.
expect_fail () {
  label=$1
  copy=$2
  needle=$3
  status=0
  python3 "$ROOT/site/ui-probe.py" --dist "$copy" --pages "$PAGES" --width 360 \
    --scheme light --min-contrast 4.5 --min-pill-contrast 4.5 --verify \
    >"$WORK/out" 2>&1 || status=$?
  if [ "$status" -eq 0 ]; then
    echo "negative-control-ui: the probe passed on $label" >&2
    exit 1
  fi
  if [ "$status" -eq 3 ]; then
    echo "negative-control-ui: the probe could not measure $label" >&2
    cat "$WORK/out" >&2
    exit 3
  fi
  if ! grep -q "$needle" "$WORK/out"; then
    echo "negative-control-ui: the probe rejected $label for another reason" >&2
    cat "$WORK/out" >&2
    exit 1
  fi
}

copy_of () {
  mkdir -p "$WORK/$1"
  cp -R "$DIST/." "$WORK/$1/"
}

# The page loses its way past the navigation.
copy_of no-skip
sed -i '/<a class="skip-link" href="#main">/d' "$WORK/no-skip/index.html" "$WORK/no-skip/methodology.html"
expect_fail "a page without a way past its navigation" "$WORK/no-skip" \
  "offers no way past its navigation"

# A link in the text is told apart by its colour alone again.
copy_of plain-links
printf '\nmain a { text-decoration: none !important; }\n' >> "$WORK/plain-links/assets/style.css"
expect_fail "links told apart by their colour alone" "$WORK/plain-links" \
  "by its colour alone"

# The faintest label falls below AA.
copy_of faint-label
printf '\n:root { --fg-faint: #a0a0a0; }\n' >> "$WORK/faint-label/assets/style.css"
expect_fail "a label below AA" "$WORK/faint-label" \
  "the minimum is 4.5:1"

# A state pill falls below AA.
copy_of pale-pill
printf '\n:root { --outdated: #d9b25c; }\n' >> "$WORK/pale-pill/assets/style.css"
expect_fail "a pill below AA" "$WORK/pale-pill" \
  "the minimum is 4.5:1"

echo "negative-control-ui: every break of the interface was rejected for its own reason"
