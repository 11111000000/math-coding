#!/bin/sh
# The easement verifier review must keep the sections and the facts it
# promises, and must keep declaring that it is research, not a decision of
# the owner. A review that drops its status, a section, or a verified fact
# misleads the reader the way a stale map misleads an agent.
#
# Exit 0 - the review is whole and in step with itself.
# Exit 1 - the review lost its status, a promised section, or a fact it
#          names as verified.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
REVIEW="$ROOT/docs/EASEMENT-VERIFIER-REVIEW.md"
failures=0

fail() {
  printf 'easement-review: %s\n' "$1" >&2
  failures=$((failures + 1))
}

if [ ! -f "$REVIEW" ]; then
  printf 'easement-review: the review is missing\n' >&2
  exit 1
fi

# --- the review carries its title and its status -----------------------------

grep -q '^# Разбор easement как кандидата во внешние верификаторы' "$REVIEW" ||
  fail "the review has no title"
grep -q '^## Статус' "$REVIEW" ||
  fail "the review states no status"
grep -q 'не канон и не решение владельца' "$REVIEW" ||
  fail "the review stops declaring that it is not a decision"

# --- the review keeps the nine sections it promises ---------------------------

sections=$(grep -cE '^## [0-9]+\.' "$REVIEW" || true)
if [ "$sections" -ne 9 ]; then
  fail "the review holds $sections numbered sections, not the nine it promises"
fi
for number in 1 2 3 4 5 6 7 8 9; do
  grep -qE "^## $number\." "$REVIEW" ||
    fail "the review has no section $number"
done

# --- the review keeps the facts it names as verified --------------------------

for fact in \
  '0\.11\.4' \
  '12f5fc680238d94387a277f85f52ffa221e010ba' \
  'abfa525' \
  'suppression-reason' \
  'unmatched' \
  '--require-evidence' \
  'tree-sitter' \
  'evidence gap' \
  'approve' \
  'mokevnin/easement'
do
  grep -qE -- "$fact" "$REVIEW" ||
    fail "the review lost the verified fact: $fact"
done

# --- the review names the composition experiment it proposes ------------------

grep -q 'mathc add easement-arch' "$REVIEW" ||
  fail "the review lost the composition experiment it proposes"
grep -q 'verifier:easement check --require-evidence' "$REVIEW" ||
  fail "the review lost the verifier of the experiment"

if [ "$failures" -gt 0 ]; then
  printf 'easement-review: %d defect(s) in the review\n' "$failures" >&2
  exit 1
fi

printf 'easement-review: the review is whole\n'
