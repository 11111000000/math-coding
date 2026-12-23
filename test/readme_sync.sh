#!/bin/sh
# The two READMEs are one document in two languages, not two documents.
#
# The English and the Russian front pages describe the same tool. A command
# that appears in one and is missing from the other is drift, and the reader
# of the lagging page follows a contract the tool no longer has. These
# checks hold the pair to the same structure and the same commands; they do
# not check the translation itself.
#
# Exit 0 - the pair is in step.
# Exit 1 - the pair has drifted apart.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
EN="$ROOT/README.md"
RU="$ROOT/README_ru.md"
failures=0

fail() {
  printf 'readme-sync: %s\n' "$1" >&2
  failures=$((failures + 1))
}

for file in "$EN" "$RU"; do
  if [ ! -f "$file" ]; then
    printf 'readme-sync: %s is missing\n' "$file" >&2
    exit 1
  fi
done

# --- the pair carries the table stakes of a serious project -----------------

grep -q 'actions/workflows/ci.yml/badge.svg' "$EN" ||
  fail "the English README carries no CI badge"
grep -q '\[MIT\](LICENSE)' "$EN" ||
  fail "the English README names no license"
grep -q '\[MIT\](LICENSE)' "$RU" ||
  fail "the Russian README names no license"
grep -q '^## License$' "$EN" ||
  fail "the English README has no License section"
grep -q '^## Лицензия$' "$RU" ||
  fail "the Russian README has no License section"
grep -q 'README_ru.md' "$EN" ||
  fail "the English README does not link the Russian one"
grep -q 'README.md' "$RU" ||
  fail "the Russian README does not link the English one"
if [ ! -f "$ROOT/LICENSE" ]; then
  fail "the repository carries no LICENSE file"
fi
if [ ! -s "$ROOT/docs/DEVELOPMENT.md" ]; then
  fail "the development notes are missing from docs/DEVELOPMENT.md"
fi
grep -q 'docs/DEVELOPMENT.md' "$EN" ||
  fail "the English README does not link the development notes"
grep -q 'docs/DEVELOPMENT.md' "$RU" ||
  fail "the Russian README does not link the development notes"
grep -q 'nodejs-slim' "$ROOT/docs/DEVELOPMENT.md" ||
  fail "the development notes lost the dev-shell environment"
grep -q 'MATHC_CONSOLE_PLUGIN_DEPS' "$ROOT/docs/DEVELOPMENT.md" ||
  fail "the development notes lost the package-preparation rule"

# --- the pair holds the same sections, level for level ----------------------

en_levels=$(grep '^#' "$EN" | sed 's/ .*//' | tr '\n' ' ')
ru_levels=$(grep '^#' "$RU" | sed 's/ .*//' | tr '\n' ' ')
if [ "$en_levels" != "$ru_levels" ]; then
  fail "the heading levels differ: en=[$en_levels] ru=[$ru_levels]"
fi

en_fences=$(grep -c '^```' "$EN" || true)
ru_fences=$(grep -c '^```' "$RU" || true)
if [ "$en_fences" -ne "$ru_fences" ]; then
  fail "the code fences differ: en has $en_fences, ru has $ru_fences"
fi
if [ $((en_fences % 2)) -ne 0 ]; then
  fail "the English README leaves a code fence open ($en_fences markers)"
fi

# --- the pair commands the same tool ----------------------------------------

commands_of() {
  grep -oE 'mathc (help )?(--)?[a-z][a-z-]*' "$1" | sort -u
}

en_commands=$(commands_of "$EN" | tr '\n' ' ')
ru_commands=$(commands_of "$RU" | tr '\n' ' ')
if [ "$en_commands" != "$ru_commands" ]; then
  fail "the mathc commands differ: en=[$en_commands] ru=[$ru_commands]"
fi

flags_of() {
  grep -oE -- '--(changed|all|json|risk|by|reason|control|requirement|valid-for|import|merge)' "$1" | sort -u
}

en_flags=$(flags_of "$EN" | tr '\n' ' ')
ru_flags=$(flags_of "$RU" | tr '\n' ' ')
if [ "$en_flags" != "$ru_flags" ]; then
  fail "the command flags differ: en=[$en_flags] ru=[$ru_flags]"
fi

if [ "$failures" -gt 0 ]; then
  printf 'readme-sync: %d defect(s) in the pair\n' "$failures" >&2
  exit 1
fi

printf 'readme-sync: the pair is in step\n'
