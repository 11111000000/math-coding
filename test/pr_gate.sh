#!/bin/sh
# The PR gate is a subject of the method: its report must expose Unknown and
# uncovered work, its comment must update one thread, and its guards must
# refuse changes outside declared scope and exact duplicates.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
root=$(dirname "$script_dir")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM

# --- the evidence handoff ------------------------------------------------

fake_mathc="$work/mathc"
cat > "$fake_mathc" <<'FAKE'
#!/bin/sh
case "$*" in
  *run*--changed*)
    exit 3
    ;;
  *map*--json*)
    printf '%s\n' '{"verdict":"unknown","states":[{"id":"one","state":"holds"},{"id":"two","state":"outdated"}],"active_claims":2,"uncovered":["uncovered.txt"],"next":"inspect uncovered.txt","tool":{"class":"mathc","fingerprint":"tool"},"hints":[{"id":"freshness.two","severity":"action","closure":"rerun the claim","claims":["two"]}]}'
    ;;

  *context*--json*)
    printf '%s\n' '{"goal":{"text":"the context"},"coverage":{"active_claims":2}}'
    ;;
  *bundle*)
    for last in "$@"; do :; done
    printf '{"evidence":true}\n' > "$last"
    ;;
  *)
    exit 0
    ;;
esac
FAKE
chmod +x "$fake_mathc"

report="$work/pr-evidence.md"
bundle="$work/pr-evidence.json"
MATHC="$fake_mathc" sh "$root/scripts/pr-evidence.sh" report "$work" "$report" "$bundle"
grep -q 'mathc-evidence-gate:v1' "$report"
grep -Fq '**Verdict:** `unknown`' "$report"
grep -q 'holds: 1, outdated: 1' "$report"
grep -Fq '**Uncovered files:** 1' "$report"
grep -q 'inspect uncovered.txt' "$report"
grep -Fq '**Hints:** 1' "$report"
grep -Fq '`freshness.two` — action: rerun the claim' "$report"
test -s "$bundle"

MATHC="$fake_mathc" sh "$root/scripts/pr-evidence.sh" changed "$work" "$report" "$bundle"
grep -Fq '**Gate:** changed' "$report"

# --- one PR comment, not a thread of reports -----------------------------

fake_gh="$work/gh"
calls="$work/gh-calls"
: > "$calls"
cat > "$fake_gh" <<FAKE
#!/bin/sh
printf '%s\\n' "\$*" >> "$calls"
case "\$*" in
  *--paginate*)
    printf '99\\n'
    ;;
  esac
FAKE
chmod +x "$fake_gh"
GH="$fake_gh" sh "$root/scripts/pr-comment.sh" "$report" owner/repository 7
grep -q 'repos/owner/repository/issues/7/comments' "$calls"
grep -q 'repos/owner/repository/issues/comments/99' "$calls"

# --- changed paths stay inside declared scopes ---------------------------

repo="$work/scope"
git init -q "$repo"
git -C "$repo" config user.email test@example.com
git -C "$repo" config user.name test
mkdir -p "$repo/src" "$repo/docs"
printf 'base\n' > "$repo/README.md"
cat > "$repo/spec.json" <<'JSON'
{"schema_version":7,"goal":null,"claims":[{"id":"one","scope":["src/"],"status":"active","archived":false}]}
JSON
git -C "$repo" add README.md spec.json
git -C "$repo" commit -qm base
base=$(git -C "$repo" rev-parse HEAD)
printf 'subject\n' > "$repo/src/subject.txt"
printf 'outside\n' > "$repo/docs/outside.txt"

if SCOPE_BASE="$base" sh "$root/scripts/scope-guard.sh" --root "$repo" > "$work/scope.out" 2>&1; then
  printf 'scope-guard: an outside path was accepted\n' >&2
  cat "$work/scope.out" >&2
  exit 1
fi
grep -q 'docs/outside.txt' "$work/scope.out"

rm "$repo/docs/outside.txt"
SCOPE_BASE="$base" sh "$root/scripts/scope-guard.sh" --root "$repo"

# --- duplicate preflight -------------------------------------------------

changed="$work/changed.txt"
printf 'src/a.txt\nsrc/b.txt\nsrc/c.txt\n' > "$changed"
fake_gh="$work/duplicate-gh"
cat > "$fake_gh" <<'FAKE'
#!/bin/sh
printf '%s\n' '[{"number":12,"title":"the same task","files":[{"path":"src/a.txt"},{"path":"src/b.txt"},{"path":"src/c.txt"}]}]'
FAKE
chmod +x "$fake_gh"
if DUPLICATE_PR_GH="$fake_gh" sh "$root/scripts/duplicate-pr-guard.sh" \
  --repo owner/repository --title 'The Same Task' --changed "$changed" \
  > "$work/duplicate.out" 2>&1; then
  printf 'duplicate-pr-guard: an exact duplicate was accepted\n' >&2
  exit 1
fi
grep -q '#12 the same task' "$work/duplicate.out"

cat > "$fake_gh" <<'FAKE'
#!/bin/sh
printf '%s\n' '[{"number":13,"title":"a neighbouring task","files":[{"path":"src/a.txt"}]}]'
FAKE
chmod +x "$fake_gh"
DUPLICATE_PR_GH="$fake_gh" sh "$root/scripts/duplicate-pr-guard.sh" \
  --repo owner/repository --title 'a new task' --changed "$changed"

printf 'pr-gate: PASS\n'
