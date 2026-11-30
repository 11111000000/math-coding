#!/bin/sh
# The probe reads every page of the site in one browser, and the pages it
# reads must be the pages the way of one browser per page read: the same
# numbers, the same defects. The fixture holds that promise - the readings
# of the one browser and the readings of the many browsers are compared
# field by field, and a difference is a failure.
#
# The comparison is of the whole reading, not of a part of it: a probe that
# measures the same page differently in the two ways is a probe that cannot
# be trusted in either.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
DIST="$ROOT/site/dist"
PAGES="index.html,index.ru.html,claims/core-laws.html"

if [ ! -f "$DIST/index.html" ]; then
  if command -v dune >/dev/null 2>&1; then
    sh "$ROOT/site/build.sh" >/dev/null
  else
    printf 'ui-probe-parity: the site is not built and dune is not available\n' >&2
    exit 3
  fi
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM

python3 "$ROOT/site/ui-probe.py" --dist "$DIST" --pages "$PAGES" --width 360 \
  --scheme light > "$work/one.json"

for page in $(printf '%s' "$PAGES" | tr ',' ' '); do
  python3 "$ROOT/site/ui-probe.py" --dist "$DIST" --page "$page" --width 360 \
    --scheme light >> "$work/many.json"
done

python3 - "$work/one.json" "$work/many.json" <<'PY'
import json
import sys


def load(path):
    with open(path, encoding="utf-8") as handle:
        return [json.loads(line) for line in handle
                if line.strip().startswith("{")]


one = load(sys.argv[1])
many = load(sys.argv[2])
if len(one) != len(many):
    print("ui-probe-parity: the one browser read %d page(s), the many browsers read %d"
          % (len(one), len(many)), file=sys.stderr)
    sys.exit(1)
for index, (first, second) in enumerate(zip(one, many)):
    if json.dumps(first, sort_keys=True) != json.dumps(second, sort_keys=True):
        print("ui-probe-parity: the readings of page %d differ" % index, file=sys.stderr)
        for key in sorted(set(first) | set(second)):
            if first.get(key) != second.get(key):
                print("  %s: %s | %s" % (key, str(first.get(key))[:80], str(second.get(key))[:80]),
                      file=sys.stderr)
        sys.exit(1)
print("ui-probe-parity: the one browser reads what the many browsers read")
PY
