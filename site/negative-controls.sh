#!/bin/sh
# Every negative control tampers one thing and requires the site check to
# reject it. The controls of the map share one built site: they doctor
# copies of map.json, not the published page, and they never rebuild. The
# controls of the pages copy the built site, break one page of the copy,
# and never touch the published one. A tamper that the check does not
# catch fails the whole script.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
DIST="$ROOT/site/dist"
MAP="$DIST/map.json"

if [ ! -f "$MAP" ]; then
  echo "negative-control: the site is not built; run site/build.sh first" >&2
  exit 1
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
TOOL_VERSION=$("$ROOT/_build/default/bin/mathc.exe" --version | head -n 1)
names_of_type () {
  file=$1
  kind=$2
  sed -n "s/^type $kind = //p" "$file" \
    | tr '|' '\n' \
    | tr -d ' \t' \
    | sed 's/\([a-z0-9]\)\([A-Z]\)/\1-\2/g; y/ABCDEFGHIJKLMNOPQRSTUVWXYZ/abcdefghijklmnopqrstuvwxyz/' \
    | grep -v '^$'
}
STATES=$(names_of_type "$ROOT/lib/domain.ml" state | tr '\n' ' ')
VERDICTS=$(names_of_type "$ROOT/lib/domain.ml" verdict | tr '\n' ' ')

expect_fail () {
  label=$1
  map_copy=$2
  if "$ROOT/_build/default/site/render.exe" check "$ROOT" "$DIST" \
       "$map_copy" >/dev/null 2>"$WORK/err"; then
    echo "negative-control: the check passed on a tampered map ($label)" >&2
    exit 1
  fi
}

# The check of the pages, run against a copy of the built site.
expect_fail_pages () {
  label=$1
  copy=$2
  if sh "$ROOT/site/check.sh" --pages "$copy" "$TOOL_VERSION" \
       "$STATES" "$VERDICTS" >"$WORK/err" 2>&1; then
    echo "negative-control: the check passed on a broken site ($label)" >&2
    cat "$WORK/err" >&2
    exit 1
  fi
}

# The check of the sources, run against a copy of the sources of the site.
expect_fail_sources () {
  label=$1
  copy=$2
  if sh "$ROOT/site/check.sh" --sources "$copy" >"$WORK/err" 2>&1; then
    echo "negative-control: the check passed on sources that name a version by hand ($label)" >&2
    cat "$WORK/err" >&2
    exit 1
  fi
}

python3 - "$MAP" "$WORK" <<'PY'
import json, sys

source, work = sys.argv[1], sys.argv[2]
with open(source) as handle:
    map_document = json.load(handle)

verdict = dict(map_document)
verdict["verdict"] = "red" if verdict["verdict"] != "red" else "green"
with open(work + "/verdict.json", "w") as handle:
    json.dump(verdict, handle)

coverage = dict(map_document)
coverage["uncovered"] = list(coverage.get("uncovered", [])) + [
    "site/negative-control/tampered-file"
]
with open(work + "/uncovered.json", "w") as handle:
    json.dump(coverage, handle)

states = json.loads(json.dumps(map_document))
flipped = False
for entry in states["states"]:
    if entry["state"] != "refuted":
        entry["state"] = "refuted"
        flipped = True
        break
if not flipped:
    states["states"][0]["state"] = "holds"
with open(work + "/state.json", "w") as handle:
    json.dump(states, handle)
PY

expect_fail "verdict" "$WORK/verdict.json"
expect_fail "uncovered" "$WORK/uncovered.json"
expect_fail "state" "$WORK/state.json"

# The controls of the pages: one copy of the built site, one thing broken
# in each copy.
python3 - "$DIST" "$WORK" <<'PY'
import os, re, shutil, sys

dist, work = sys.argv[1], sys.argv[2]


def copy(name):
    """A copy of the built site: the published one is never touched."""
    target = os.path.join(work, name)
    shutil.rmtree(target, ignore_errors=True)
    shutil.copytree(dist, target)
    return target


def patch(path, pattern, replacement):
    """Break one thing of one page, and say so when there is nothing to
    break: a control that breaks nothing would pass for the wrong reason."""
    with open(path, encoding="utf-8") as handle:
        page = handle.read()
    page, hits = re.subn(pattern, replacement, page, count=1, flags=re.S)
    if hits == 0:
        raise SystemExit(
            "negative-control: %s does not carry %s" % (path, pattern))
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(page)


# The Russian page loses a section heading.
ru = copy("ru-heading")
patch(os.path.join(ru, "index.ru.html"), r"<h2>.*?</h2>", "")

# The home page loses the tool of the map.
tool = copy("no-tool")
patch(os.path.join(tool, "index.html"),
      r"<span>[^<>]{1,40}: mathc &middot; <code>[0-9a-f]{8,}</code></span>", "")

# A published page loses its canonical address.
meta = copy("no-canonical")
patch(os.path.join(meta, "index.html"), r'<link rel="canonical"[^>]*>\n', "")

# The legend loses the reason of one state.
legend = copy("no-reason")
patch(os.path.join(legend, "methodology.html"),
      r'(<tr><td><span class="v-pill v-[a-z-]+">[^<]*</span></td><td>)[^<]*(</td>)',
      r"\1\2")

# The legend loses the state the tool gained: the row of observed is gone,
# and the check must name the state it no longer sees.
noobserved = copy("no-observed")
patch(os.path.join(noobserved, "methodology.html"),
      r'<tr><td><span class="v-pill v-observed">[^<]*</span></td><td>[^<]*</td></tr>',
      "")

# The navigation names a page that the site does not have.
extra = copy("extra-page")
patch(os.path.join(extra, "index.html"), r'(<div class="nav-inner">)',
      r'\1<a class="nav-link" href="nowhere.html">nowhere</a>')

# The navigation misses a page that the site has.
missing = copy("missing-page")
patch(os.path.join(missing, "index.html"),
      r'<a class="nav-link" href="measurements.html">[^<]*</a>', "")

# The home page names a version the tool does not report.
version = copy("wrong-version")
path = os.path.join(version, "index.html")
with open(path, encoding="utf-8") as handle:
    page = handle.read()
page, hits = re.subn(r"mathc [0-9]+\.[0-9]+\.[0-9]+", "mathc 0.0.0", page)
if hits == 0:
    raise SystemExit("negative-control: the home page names no version to break")
with open(path, "w", encoding="utf-8") as handle:
    handle.write(page)

# The Russian page names itself as its own English alternate.
alternate = copy("self-alternate")
patch(os.path.join(alternate, "methodology.ru.html"),
      r'hreflang="en" href="([^"]*methodology)\.html"', r'hreflang="en" href="\1.ru.html"')

# The site without its link preview, and with a preview of another size.
import struct, zlib
nopreview = copy("no-preview")
os.remove(os.path.join(nopreview, "assets", "og-image.png"))
small = copy("small-preview")
def png(width, height):
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    raw = b"".join(b"\x00" + b"\x00" * (width * 3) for _ in range(height))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
with open(os.path.join(small, "assets", "og-image.png"), "wb") as handle:
    handle.write(png(600, 315))

# A page declares a picture of its preview that the build did not draw, and a
# page loses its structured description.
wrongpic = copy("wrong-preview")
patch(os.path.join(wrongpic, "index.html"), r"assets/og-image\.png", "assets/og-nothing.png")
nojson = copy("no-jsonld")
patch(os.path.join(nojson, "methodology.html"), r'<script type="application/ld\+json">.*?</script>\n', "")

# The sources of the site: one copy, one version written by hand.
sources = os.path.join(work, "sources")
os.makedirs(sources)
for part in ("src", "templates", "preview"):
    shutil.copytree(os.path.join(dist, "..", "..", "site", part), os.path.join(sources, part))
hand = os.path.join(sources, "src", "index.html")
with open(hand, encoding="utf-8") as handle:
    page = handle.read()
page, hits = re.subn(r"<title>", "<title>format version 7 - ", page, count=1)
if hits != 1:
    raise SystemExit("negative-control: the home page has no title to carry a version")
with open(hand, "w", encoding="utf-8") as handle:
    handle.write(page)

# The reference pages lose a verb the tool names in its summary.
noverbs = copy("no-verbs")
patch(os.path.join(noverbs, "reference.html"),
      r"<tr><td><code>archive</code></td><td>.*?</td></tr>", "")
PY

expect_fail_pages "the Russian page lost a section heading" "$WORK/ru-heading"
expect_fail_pages "the home page lost the tool of the map" "$WORK/no-tool"
expect_fail_pages "the legend lost the reason of a state" "$WORK/no-reason"
expect_fail_pages "the legend lost the observed state" "$WORK/no-observed"
expect_fail_pages "the navigation named a page that is not there" \
  "$WORK/extra-page"
expect_fail_pages "the navigation missed a page that is there" \
  "$WORK/missing-page"
expect_fail_pages "the home page named a version the tool does not report" \
  "$WORK/wrong-version"
expect_fail_pages "the Russian page named itself as its English alternate" \
  "$WORK/self-alternate"
expect_fail_sources "a version was written into a page by hand" "$WORK/sources"

if sh "$ROOT/site/check.sh" --verbs "$WORK/no-verbs" >"$WORK/err" 2>&1; then
  echo "negative-control: the check passed on reference pages that lost a verb" >&2
  cat "$WORK/err" >&2
  exit 1
fi

# Pictures older than the interface they show are refused, and pictures taken
# after it are not.
if sh "$ROOT/site/check.sh" --pictures 100 200 >"$WORK/err" 2>&1; then
  echo "negative-control: the check passed on pictures older than the interface" >&2
  exit 1
fi
if ! sh "$ROOT/site/check.sh" --pictures 200 100 >"$WORK/err" 2>&1; then
  echo "negative-control: the check refused pictures newer than the interface" >&2
  cat "$WORK/err" >&2
  exit 1
fi

for preview in no-preview small-preview wrong-preview; do
  if "$ROOT/_build/default/site/render.exe" check "$ROOT" "$WORK/$preview" "$MAP" \
       >/dev/null 2>"$WORK/err"; then
    echo "negative-control: the check passed on a site with a $preview preview" >&2
    exit 1
  fi
done
if "$ROOT/_build/default/site/render.exe" check "$ROOT" "$WORK/no-jsonld" "$MAP" \
     >/dev/null 2>"$WORK/err"; then
  echo "negative-control: the check passed on a page without its structured description" >&2
  exit 1
fi

"$ROOT/_build/default/site/render.exe" check "$ROOT" "$DIST" "$MAP"
echo "negative-control: every tampered map, every broken page, every preview that was not drawn and every hand-written version was rejected"
