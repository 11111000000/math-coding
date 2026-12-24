#!/bin/sh
# Build the machine-readable and human-readable evidence handoff for a PR.
#
# Usage:
#   pr-evidence.sh report  ROOT REPORT BUNDLE   # explain existing evidence
#   pr-evidence.sh changed ROOT REPORT BUNDLE   # run --changed, then report
#
# The script never hides Unknown, outdated or uncovered work: a green verdict
# is only one line of the handoff, not permission to stop reading.
set -eu

mode=${1:?usage: pr-evidence.sh report|changed ROOT REPORT BUNDLE}
shift
root=${1:?ROOT is required}
report=${2:?REPORT is required}
bundle=${3:?BUNDLE is required}
mathc=${MATHC:-mathc}
status=evidence

case "$mode" in
  report) ;;
  changed)
    status=0
    "$mathc" --root "$root" run --changed || status=$?
    case "$status" in
      0|1|3) ;;
      *)
        printf 'pr-evidence: mathc run --changed stopped with status %s\n' "$status" >&2
        exit "$status"
        ;;
    esac
    ;;
  *)
    printf 'pr-evidence: unknown mode: %s\n' "$mode" >&2
    exit 2
    ;;
esac

map_file=$(mktemp)
context_file=$(mktemp)
trap 'rm -f "$map_file" "$context_file"' EXIT HUP INT TERM
"$mathc" --root "$root" map --json > "$map_file"
"$mathc" --root "$root" context --json > "$context_file"
"$mathc" --root "$root" bundle "$bundle"
mkdir -p "$(dirname "$report")"

jq -rn \
  --slurpfile map "$map_file" \
  --slurpfile context "$context_file" \
  --arg mode "$mode" \
  --arg status "$status" '
  ($map[0] // {}) as $m
  | ($context[0] // {}) as $c
  | ($m.states // []) as $states
  | ($states | group_by(.state) | map("\(.[0].state): \(length)") | join(", ")) as $state_line
  | ($m.uncovered // []) as $uncovered
  | (($uncovered | length) == 0) as $covered
  | ($m.next // "no next action") as $next
  | ($m.hints // []) as $hints
  | ($hints | length) as $hint_count
  | ($hints | .[0:10] | map("- `\(.id)` — \(.severity): \(.closure)") | join("\n")) as $hint_lines
  | "<!-- mathc-evidence-gate:v1 -->",
    "## Math Coding evidence gate",
    "",
    "- **Gate:** \($mode)",
    "- **Verdict:** `\($m.verdict // "unknown")`",
    "- **States:** \($state_line)",
    "- **Active claims:** \($m.active_claims // 0)",
    "- **Uncovered files:** \($uncovered | length)",
    "- **Next:** \($next)",
    (if $hint_count == 0 then "- **Hints:** none" else "- **Hints:** \($hint_count)\n\n\($hint_lines)" end),
    "- **Tool:** \($m.tool.class // "mathc") `\($m.tool.fingerprint // "unknown")`",
    "",
    "Unknown and outdated states are not green. Read them before accepting the change.",
    "",
    "<details>",
    "<summary>Declared scope and machine context</summary>",
    "",
    "```json",
    ($c | tostring),
    "```",
    "",
    "</details>"
  ' > "$report"

printf 'pr-evidence: report written to %s\n' "$report"
exit 0
