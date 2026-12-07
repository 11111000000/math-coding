#!/bin/sh
# The report of the quality of the method must stay what it declares: a
# proposal that collects the observed state, not a canon and not a decision
# of the owner. It holds the sections it promises; a section that disappears
# leaves the reader without the part they were promised. The report holds
# eight numbered sections, the last one naming the limits of the analysis.
#
# Exit 0 - the report is present and holds its declared shape.
# Exit 1 - the report is missing, loses a promised section, or stops
#          declaring what it is.

set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
REPORT="$ROOT/docs/METHOD-QUALITY-REPORT.md"
failures=0

fail() {
  printf 'method-quality-report: %s\n' "$1" >&2
  failures=$((failures + 1))
}

if [ ! -f "$REPORT" ]; then
  printf 'method-quality-report: the report is missing\n' >&2
  exit 1
fi

grep -qF '# Отчёт о качестве, эффективности и надёжности методологии' "$REPORT" ||
  fail 'the report does not carry its title'
grep -q '^## Статус' "$REPORT" ||
  fail 'the report states no status'
grep -qF 'Документ — предложение' "$REPORT" ||
  fail 'the report stops declaring that it is a proposal and not a decision'

sections=$(grep -cE '^## [0-9]+\.' "$REPORT" || true)
if [ "$sections" -ne 8 ]; then
  fail "the report holds $sections numbered sections, not the eight it promises"
fi
for number in 1 2 3 4 5 6 7 8; do
  grep -qE "^## $number\." "$REPORT" ||
    fail "the report has no section $number"
done

for part in 4.1 4.2 4.3 4.4 4.5 5.1 5.2 5.3 6.1; do
  grep -qF "### $part " "$REPORT" ||
    fail "the report has no subsection $part"
done

if [ "$failures" -ne 0 ]; then
  printf 'method-quality-report: %d failure(s)\n' "$failures" >&2
  exit 1
fi

printf 'method-quality-report: PASS\n'
