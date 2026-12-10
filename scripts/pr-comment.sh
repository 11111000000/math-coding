#!/bin/sh
# Create or update one PR comment identified by the report's marker.
# Usage: pr-comment.sh REPORT REPOSITORY PR_NUMBER
set -eu

report=${1:?REPORT is required}
repository=${2:?REPOSITORY is required}
number=${3:?PR_NUMBER is required}
[ -s "$report" ] || {
  printf 'pr-comment: empty report: %s\n' "$report" >&2
  exit 2
}
marker=$(head -n 1 "$report")
case "$marker" in
  "<!--"*) ;;
  *)
    printf 'pr-comment: report does not start with an identity marker\n' >&2
    exit 2
    ;;
esac

body=$(jq -Rn --rawfile report "$report" '{body: $report}')
existing=$(${GH:-gh} api --paginate "repos/$repository/issues/$number/comments" \
  --jq '.[] | select(.body | startswith($marker)) | .id' --arg marker "$marker" 2>/dev/null || true)
comment_id=$(printf '%s\n' "$existing" | sed '/^$/d' | tail -n 1)

if [ -n "$comment_id" ]; then
  ${GH:-gh} api -X PATCH "repos/$repository/issues/comments/$comment_id" --input - <<< "$body" >/dev/null
  printf 'pr-comment: updated comment %s\n' "$comment_id"
else
  ${GH:-gh} api -X POST "repos/$repository/issues/$number/comments" --input - <<< "$body" >/dev/null
  printf 'pr-comment: created comment\n'
fi
