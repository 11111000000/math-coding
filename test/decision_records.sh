#!/bin/sh
# The decision record of the method must be whole: every decision the current
# line rests on is present, and every record states its status - an accepted
# decision is recorded as accepted, and a proposal does not present itself as
# a decision. A record that lies about its status misleads the reader the way
# a stale map misleads the agent.
#
# Exit 0 - the record is whole and in step with itself.
# Exit 1 - a record is missing, unknown to the check, or states the wrong
#          status or title.

set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
RECORDS="$ROOT/docs/decisions"
failures=0

fail() {
  printf 'decision-records: %s\n' "$1" >&2
  failures=$((failures + 1))
}

expect() {
  # expect FILE TITLE STATUS
  file=$1
  title=$2
  status=$3
  if [ ! -f "$RECORDS/$file" ]; then
    fail "$file is missing from the record"
    return
  fi
  if [ -n "$title" ]; then
    grep -qF "$title" "$RECORDS/$file" ||
      fail "$file does not carry its title"
  fi
  if [ -n "$status" ]; then
    grep -qE "$status" "$RECORDS/$file" ||
      fail "$file does not state the status the record promised"
  fi
  grep -q '^## Status' "$RECORDS/$file" ||
    fail "$file states no status"
}

expect '2026-11-26-risk-scaled-method.md' \
  '# ADR: risk-scaled Math Coding' '^Accepted by the owner'
expect '2026-11-28-console-aspect-verifiers.md' \
  '# ADR: the claims of the console keep their own aspect' '^Accepted\.'
expect '2026-11-28-killed-step-is-not-a-broken-subject.md' \
  '# ADR: a killed step is not a broken subject' '^Accepted\.'
expect '2026-11-28-parallel-claims.md' \
  '# ADR: the claims of one battery at the same time' '^Accepted\.'
expect '2026-12-02-claim-budget.md' \
  '# ADR: the budget of the active map' '^Accepted\.'
expect '2026-12-03-v730-release-scope.md' \
  '# ADR: the scope of v7.3.0' '^Accepted for release preparation\.'
expect '2026-12-03-verifier-strength-and-control-twin.md' \
  '# ADR: the declared strength of a verifier and the control twin' '^Accepted by the owner on 2026-12-13\.'
expect '2026-12-07-claim-budget-50.md' \
  '# ADR: the budget of the active map rises to 50' '^Accepted\.'
expect '2026-12-08-dormant-claims.md' \
  '# ADR: dormant claims keep the active map finite without erasing history' '^Accepted\.'
expect '2026-12-08-evidence-merge.md' \
  '# ADR: evidence merge is the first step of profile-shaped gates' '^Accepted\.'
expect '2026-12-10-waiver-liveness.md' \
  '# ADR: the map names waivers that no longer apply' '^Accepted\.'
expect '2026-12-10-definition-delta.md' \
  '# ADR: the context names what changed in a definition' '^Accepted\.'
expect '2026-12-23-copy-excludes.md' \
  '# ADR: the copy excludes declared artifacts' '^Accepted by the owner on this branch\.'

expect '2026-12-19-claim-budget-60.md' \
  '# ADR: the budget of the active map rises to 60' '^Accepted\.'
expect '2026-12-21-claim-budget-per-project.md' \
  '# ADR: the claim budget becomes a project setting' '^Accepted\.'
expect '2026-12-23-copy-verification.md' \
  '# ADR: the copy is read back before it carries a check' '^Accepted\.'
expect '2026-12-23-clone-fallback.md' \
  '# ADR: a linked clone falls back to copied objects' '^Accepted\.'
expect '2026-12-23-copy-skips-clean-checkout.md' \
  '# ADR: the copy skips what the checkout already wrote' '^Accepted\.'
expect '2026-12-23-environment-verb.md' \
  '# ADR: the specification names its environment through a verb' '^Accepted\.'
expect '2026-12-23-disk-budget.md' \
  '# ADR: the run names its disk before it spends it' '^Accepted\.'
expect '2026-12-23-not-run-hints.md' \
  '# ADR: a not-run check names the declaration that closes it' '^Accepted\.'
expect '2026-12-23-typed-artifact-subject.md' \
  '# ADR: Typed artifact subject' '^Accepted on this branch'
expect '2026-12-29-default-changed-run.md' \
  '# ADR: the daily gate defaults to the partial run' '^Accepted by the owner on 2026-12-30\.'
expect '2026-12-29-resolve-environment-once.md' \
  '# ADR: resolve the check environment once per run, and share the dune cache' '^Accepted by the owner on 2026-12-30\.'

# The record grows only through a decision: a file the check does not know is
# a decision nobody declared, and the fixture follows the rule it proves.
expected=' 2026-11-26-risk-scaled-method.md 2026-11-28-console-aspect-verifiers.md 2026-11-28-killed-step-is-not-a-broken-subject.md 2026-11-28-parallel-claims.md 2026-12-02-claim-budget.md 2026-12-03-v730-release-scope.md 2026-12-03-verifier-strength-and-control-twin.md 2026-12-07-claim-budget-50.md 2026-12-08-dormant-claims.md 2026-12-08-evidence-merge.md 2026-12-10-waiver-liveness.md 2026-12-10-definition-delta.md 2026-12-23-copy-excludes.md 2026-12-19-claim-budget-60.md 2026-12-21-claim-budget-per-project.md 2026-12-23-copy-verification.md 2026-12-23-clone-fallback.md 2026-12-23-copy-skips-clean-checkout.md 2026-12-23-environment-verb.md 2026-12-23-disk-budget.md 2026-12-23-not-run-hints.md 2026-12-23-typed-artifact-subject.md 2026-12-29-default-changed-run.md 2026-12-29-resolve-environment-once.md '
known=0
for path in "$RECORDS"/*.md; do
  [ -f "$path" ] || continue
  name=${path##*/}
  case "$expected" in
    *" $name "*)
      known=$((known + 1)) ;;
    *)
      fail "the record grew a file the check does not know: $name" ;;
  esac
done
[ "$known" -eq 24 ] ||
  fail "the record holds $known known decisions, not the twenty-four promised"

if [ "$failures" -ne 0 ]; then
  printf 'decision-records: %d failure(s)\n' "$failures" >&2
  exit 1
fi

printf 'decision-records: PASS\n'
