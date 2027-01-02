#!/bin/sh
# The demonstration project of the screenshots of the console: a payment
# service in which one claim holds, one is refuted, one has a changed source,
# one waits for a human review and one is an accepted risk.
#
# Every state is computed by the tool from a real run: the script declares
# the claims, runs them, changes one source, accepts one risk, and the map
# says what came out. Nothing is written into the journal by hand, so a
# picture of this project shows what the console draws for a project that
# exists.
#
# Usage: demo-project.sh DIR MATHC
#   DIR   a directory that does not exist yet; the project is created there
#   MATHC the path of the mathc binary that computes the states
set -eu

DIR=$1
MATHC=$2
MATHC=$(CDPATH= cd -- "$(dirname -- "$MATHC")" && pwd)/$(basename "$MATHC")

if [ -e "$DIR" ]; then
  echo "demo-project: $DIR already exists" >&2
  exit 2
fi

mkdir -p "$DIR/src" "$DIR/test" "$DIR/docs/adr" "$DIR/config" "$DIR/scripts"
cd "$DIR"
git init -q
git config user.email demo@example.invalid
git config user.name "demo project"

printf 'charge: once\n' > src/payments.txt
printf 'retry: dedupe\n' > test/payments.txt
cat > docs/adr/0001-retry-policy.md <<'ADR'
# Retry policy

## Context

A charge can be retried by the gateway when the answer of the service is
lost. Before this record a retried charge could be applied twice.

## Decision

A retried charge is never applied twice. Every retry carries the id of the
first attempt, and the ledger refuses an id it already knows.

## Consequences

The ledger keeps the id of every applied charge. A retry whose id is known
answers with the result of the first attempt and changes nothing.
ADR
# The service refunds more than it received: the claim about it is refuted.
printf 'refund = paid + fee\n' > config/refunds.txt
printf 'payout: confirmed by the finance owner\n' > config/payouts.txt
printf '#!/bin/sh\n# The reader of the legacy export is not written yet.\nexit 2\n' > scripts/legacy-import.sh
chmod +x scripts/legacy-import.sh
git add -A
git commit -qm "the payment service as it is"

run () { "$MATHC" --root "$DIR" "$@"; }

run init >/dev/null
run goal "the payment service never refunds more than it received and every retry follows the decision record" "src/,test/,docs/,config/,scripts/" owner >/dev/null

# A risky change with a check that proved it can fail: holds.
run add retry-safety "a retried charge is never applied twice" "src/payments.txt,test/payments.txt" "a duplicate charge passes the check" fact \
  --requirement "verifier:grep -q dedupe test/payments.txt" \
  --control "sed -i 's/dedupe/double/' test/payments.txt" \
  --risk high >/dev/null

# A check the service fails: refuted.
run add refund-ceiling "a refund never exceeds the paid order total" "config/refunds.txt" "a refund above the paid total is accepted" fact \
  --requirement "verifier:grep -q 'refund <= paid' config/refunds.txt" \
  --control "sed -i 's/refund <= paid/refund <= paid + fee/' config/refunds.txt" \
  --risk high >/dev/null

# A claim bound to a decision record: holds, and then the record changes.
run add retry-policy "the retry budget follows the decision record" "docs/adr/0001-retry-policy.md" "the code retries without the limit the record names" fact \
  --requirement "verifier:grep -q 'never applied twice' docs/adr/0001-retry-policy.md" \
  --control "sed -i 's/never applied twice/applied twice/' docs/adr/0001-retry-policy.md" \
  --source docs/adr/0001-retry-policy.md \
  --risk high >/dev/null

# A judgment: only a person can settle it.
run add payout-review "the finance owner confirms every payout above one thousand" "config/payouts.txt" "a payout above one thousand is confirmed by nobody" judgment \
  --requirement "review:owner" >/dev/null

# A check that cannot decide yet: inconclusive, and the owner accepts the risk for a while.
run add legacy-import "the warehouse still reads the legacy export" "scripts/legacy-import.sh" "the legacy export is not read" fact \
  --requirement "verifier:sh scripts/legacy-import.sh" \
  --risk medium >/dev/null

# The run exits with the verdict: a refuted claim makes it exit 1, and that
# is the result this project is built to show.
status=0
run run >/dev/null 2>&1 || status=$?
case "$status" in
  0 | 1 | 3) ;;
  *) echo "demo-project: the run exited $status" >&2; exit "$status" ;;
esac

# The decision record grows: the claim bound to it is outdated until a person
# reviews the source again.
printf '\n## The budget of the retries\n\nThe budget of the retries is three.\n' >> docs/adr/0001-retry-policy.md

run waive legacy-import --by owner --reason "the legacy export is frozen until the warehouse migrates" \
  --valid-for 30 --recovery "write the reader of the export and run the claim again" >/dev/null

git add -A
git commit -qm "the claims of the service and the change of the record"

echo "demo-project: $(run map | head -n 1)"
