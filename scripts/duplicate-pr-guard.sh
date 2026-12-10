#!/bin/sh
# Preflight for duplicate pull requests.
# Usage:
#   duplicate-pr-guard.sh --title TITLE --changed FILE [--exclude NUMBER] [--repo OWNER/NAME]
#
# DUPLICATE_PR_GH overrides the gh executable for tests and air-gapped wrappers.
# Exact title matches and three shared files are blocking; one shared file is a
# warning, because a human still decides whether two tasks are the same task.
set -eu

title=
changed_file=
exclude=0
repository=${GITHUB_REPOSITORY:-}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --title) title=${2:?--title needs text}; shift 2 ;;
    --changed) changed_file=${2:?--changed needs a file}; shift 2 ;;
    --exclude) exclude=${2:?--exclude needs a number}; shift 2 ;;
    --repo) repository=${2:?--repo needs OWNER/NAME}; shift 2 ;;
    *) printf 'duplicate-pr-guard: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

[ -n "$title" ] || { printf 'duplicate-pr-guard: --title is required\n' >&2; exit 2; }
[ -s "$changed_file" ] || { printf 'duplicate-pr-guard: --changed needs a non-empty file of paths\n' >&2; exit 2; }
[ -n "$repository" ] || { printf 'duplicate-pr-guard: set GITHUB_REPOSITORY or pass --repo OWNER/NAME\n' >&2; exit 2; }

gh=${DUPLICATE_PR_GH:-gh}
list=$("$gh" pr list --repo "$repository" --state open --limit 100 \
  --json number,title,files)

candidates=$(printf '%s\n' "$list" | jq -r \
  --argjson exclude "$exclude" '
  .[]
  | select(.number != $exclude)
  | [(.number | tostring), (.title // ""), ([.files[]?.path] | join(","))]
  | @tsv')

if [ -z "$candidates" ]; then
  printf 'duplicate-pr-guard: no open pull request shares the change\n'
  exit 0
fi

rows=$(mktemp)
human=$(mktemp)
trap 'rm -f "$rows" "$human"' EXIT HUP INT TERM

while IFS="$(printf '\t')" read -r number candidate_title paths; do
  shared=0
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    if printf '%s\n' "$paths" | grep -Fqx "$path"; then
      shared=$((shared + 1))
    fi
  done < "$changed_file"

  title_match=false
  lower_title=$(printf '%s' "$title" | tr '[:upper:]' '[:lower:]')
  lower_candidate=$(printf '%s' "$candidate_title" | tr '[:upper:]' '[:lower:]')
  [ "$lower_title" = "$lower_candidate" ] && title_match=true

  printf '%s\t%s\t%s\t%s\t%s\n' \
    "$title_match" "$shared" "$number" "$candidate_title" "$paths" >> "$rows"
  printf 'duplicate-pr-guard: #%s %s (title=%s, shared=%s: %s)\n' \
    "$number" "$candidate_title" "$title_match" "$shared" "$paths" >> "$human"
done <<DUPLICATE_CANDIDATES
$candidates
DUPLICATE_CANDIDATES

cat "$human"

blocking=$(awk -F '\t' '$1 == "true" || $2 >= 3 { count++ } END { print count + 0 }' "$rows")
if [ "$blocking" -gt 0 ]; then
  printf 'duplicate-pr-guard: %s blocking duplicate candidate(s)\n' "$blocking" >&2
  exit 1
fi
printf 'duplicate-pr-guard: candidates need human review; no blocking duplicate\n'
