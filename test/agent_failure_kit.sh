#!/bin/sh
# The agent failure kit is a subject of the method: every industry class it
# names must have a claim template, and every template must name semantic risks.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
root=$(dirname "$script_dir")
kit="$root/skills/math-coding/references/AGENT-FAILURE-KIT.md"
skill="$root/skills/math-coding/SKILL.md"
controls="$root/scripts/control-library.sh"

[ -f "$kit" ] || { printf 'agent-failure-kit: missing: %s\n' "$kit" >&2; exit 1; }
[ -f "$skill" ] || { printf 'agent-failure-kit: missing: %s\n' "$skill" >&2; exit 1; }
[ -f "$controls" ] || { printf 'agent-failure-kit: missing: %s\n' "$controls" >&2; exit 1; }

for heading in \
  'Ложное завершение' \
  'Театр принятия' \
  'CI и интеграция' \
  'Дубликаты и выход за scope' \
  'Поддерживаемость' \
  'Безопасность и зависимости' \
  'Handoff'
do
  grep -Fq "## $heading" "$kit" || {
    printf 'agent-failure-kit: missing section: %s\n' "$heading" >&2
    exit 1
  }
done

grep -Fq -- '--risks' "$kit"
grep -Fq 'AGENT-FAILURE-KIT.md' "$skill"

for mode in duplicate-block add-outside-scope add-fake-dependency weaken-ci drop-handoff
do
  grep -Fq "$mode)" "$controls" || {
    printf 'agent-failure-kit: missing control: %s\n' "$mode" >&2
    exit 1
  }
done

printf 'agent-failure-kit: PASS\n'
