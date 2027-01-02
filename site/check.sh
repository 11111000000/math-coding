#!/bin/sh
# Verifier for the site-render claim: rebuild the site and confirm that
# the published pages show exactly the map of `mathc map --json`, that every
# claim of spec.json is present with its state, that the canonical
# methodology is delivered, that every local link resolves, that the two
# languages carry the same shape, and that the site names its own pages.
# It also holds what the pages cannot be trusted to keep by hand: every page
# names the version of the tool that built it, every page points at its own
# alternate in each language, and no source of the site carries a version
# written by hand.
#
# The check has three modes:
#   sh site/check.sh             build the site, check it, run the controls
#   sh site/check.sh --pages DIR check only the pages of DIR, without a build
#   sh site/check.sh --sources DIR check only the sources in DIR
# The second and the third modes are what the negative controls use: they
# copy the built site or the sources, break one thing of the copy, and
# require this check to reject it.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)

# The version of the tool is read from the tool, the way the build reads it.
tool_version () {
  "$ROOT/_build/default/bin/mathc.exe" --version | head -n 1
}

# The states and the verdicts the legend must name are the ones the domain
# defines. The lists are read from lib/domain.ml: a state the tool gains is
# a state the legend of the methodology page has to name and explain.
names_of_type () {
  file=$1
  kind=$2
  sed -n "s/^type $kind = //p" "$file" \
    | tr '|' '\n' \
    | tr -d ' \t' \
    | sed 's/\([a-z0-9]\)\([A-Z]\)/\1-\2/g; y/ABCDEFGHIJKLMNOPQRSTUVWXYZ/abcdefghijklmnopqrstuvwxyz/' \
    | grep -v '^$'
}
DOMAIN="$ROOT/lib/domain.ml"
STATES=$(names_of_type "$DOMAIN" state)
VERDICTS=$(names_of_type "$DOMAIN" verdict)

# The shape of the published pages.
#
# The English page and the Russian page of one page are written by hand,
# and nothing notices when one of them loses a section, a row or a step.
# The text of the two is translated, so the check compares the shape and
# not the words: the same headings in the same order, the same number of
# table rows, the same number of list items.
pages_check () {
  python3 - "$1" "$2" "$3" "$4" <<'PY'
import json
import os
import re
import sys
from html.parser import HTMLParser

# The pairs of the site: the English page and the Russian page of the same
# page. The pages of the claims are written by one template each, so they
# cannot drift apart and they are not checked here.
PAIRS = [
    ("index", "index.html", "index.ru.html"),
    ("methodology", "methodology.html", "methodology.ru.html"),
    ("workflow", "workflow.html", "workflow.ru.html"),
    ("interfaces", "interfaces.html", "interfaces.ru.html"),
    ("measurements", "measurements.html", "measurements.ru.html"),
    ("reference", "reference.html", "reference.ru.html"),
]

HEADINGS = ("h1", "h2", "h3", "h4", "h5", "h6")

NAV_BLOCK = re.compile(r'<div class="nav-inner">(.*?)</div>', re.S)
HREF = re.compile(r'href="([^"]+)"')
LEGEND_ROW = re.compile(
    r'<tr><td><span class="v-pill v-([a-z-]+)">([^<]*)</span></td><td>(.*?)</td></tr>',
    re.S)
TAGS = re.compile(r"<[^>]+>")


class Shape(HTMLParser):
    """The shape of a page: its headings, its tables and its lists."""

    def __init__(self):
        HTMLParser.__init__(self, convert_charrefs=True)
        self.headings = []
        self.tables = []
        self.lists = []
        self._heading = None
        self._tables = []
        self._lists = []

    def handle_starttag(self, tag, attrs):
        if tag in HEADINGS:
            self._heading = [int(tag[1]), []]
        elif tag == "table":
            self._tables.append(0)
        elif tag == "tr":
            if self._tables:
                self._tables[-1] += 1
        elif tag in ("ul", "ol"):
            self._lists.append(0)
        elif tag == "li":
            if self._lists:
                self._lists[-1] += 1

    def handle_endtag(self, tag):
        if tag in HEADINGS:
            if self._heading:
                level, buffer = self._heading
                self.headings.append((level, " ".join("".join(buffer).split())))
                self._heading = None
        elif tag == "table":
            if self._tables:
                self.tables.append(self._tables.pop())
        elif tag in ("ul", "ol"):
            if self._lists:
                self.lists.append(self._lists.pop())

    def handle_data(self, data):
        if self._heading:
            self._heading[1].append(data)


def read(dist, name):
    with open(os.path.join(dist, name), encoding="utf-8") as handle:
        return handle.read()


def shape(dist, name):
    parser = Shape()
    parser.feed(read(dist, name))
    return parser


def wording(heading):
    if heading is None:
        return "missing"
    return "%r (h%d)" % (heading[1], heading[0])


def pair_problems(pair, en, ru):
    """The differences of shape between the two pages of one pair."""
    problems = []
    for index in range(max(len(en.headings), len(ru.headings))):
        left = en.headings[index] if index < len(en.headings) else None
        right = ru.headings[index] if index < len(ru.headings) else None
        if left is None or right is None or left[0] != right[0]:
            problems.append(
                "the pair %s: the heading %d differs: en %s, ru %s"
                % (pair, index + 1, wording(left), wording(right)))
            break
    for index in range(max(len(en.tables), len(ru.tables))):
        left = en.tables[index] if index < len(en.tables) else None
        right = ru.tables[index] if index < len(ru.tables) else None
        if left is None or right is None or left != right:
            problems.append(
                "the pair %s: the table %d differs: en %s rows, ru %s rows"
                % (pair, index + 1, left if left is not None else "no",
                   right if right is not None else "no"))
            break
    for index in range(max(len(en.lists), len(ru.lists))):
        left = en.lists[index] if index < len(en.lists) else None
        right = ru.lists[index] if index < len(ru.lists) else None
        if left is None or right is None or left != right:
            problems.append(
                "the pair %s: the list %d differs: en %s items, ru %s items"
                % (pair, index + 1, left if left is not None else "no",
                   right if right is not None else "no"))
            break
    return problems


def normalise(name):
    """The name of the page behind a name: index.ru.html is index.html."""
    if name.endswith(".ru.html"):
        return name[:-len(".ru.html")] + ".html"
    return name


def sitemap_problems(dist):
    """The navigation is the map of the site: it must name every page of
    the site, and it must not name a page that is not there."""
    problems = []
    pages = [name for name in sorted(os.listdir(dist))
             if name.endswith(".html") and name != "404.html"
             and os.path.isfile(os.path.join(dist, name))]
    expected = set(normalise(name) for name in pages)
    for name in pages:
        block = NAV_BLOCK.search(read(dist, name))
        if not block:
            problems.append("the page %s has no navigation" % name)
            continue
        targets = []
        for href in HREF.findall(block.group(1)):
            if href.startswith(("http://", "https://", "//", "#", "mailto:")):
                continue
            targets.append(href)
        for target in targets:
            if not os.path.exists(os.path.join(dist, target)):
                problems.append(
                    "the navigation of %s names %s, which the site does not have"
                    % (name, target))
        found = set(normalise(target) for target in targets)
        for missed in sorted(expected - found):
            problems.append(
                "the navigation of %s does not name %s, which the site has"
                % (name, missed))
    return problems


def tool_problems(dist, map_document):
    """The home pages must show the tool of the map, not a name of it."""
    tool = map_document.get("tool")
    if not tool:
        return []
    pattern = re.compile(
        r'<span>[^<>]{1,40}: ' + re.escape(tool.get("class", "")) +
        r' &middot; <code>' + re.escape(tool.get("fingerprint", "")) +
        r'</code></span>')
    problems = []
    for name in ("index.html", "index.ru.html"):
        if not os.path.isfile(os.path.join(dist, name)):
            continue
        if not pattern.search(read(dist, name)):
            problems.append(
                "the page %s does not show the tool of the map (%s)"
                % (name, tool.get("class", "")))
    return problems


def legend_problems(dist, states, verdicts):
    """The legend must name every state of the tool and say why."""
    problems = []
    for name in ("methodology.html", "methodology.ru.html"):
        path = os.path.join(dist, name)
        if not os.path.isfile(path):
            continue
        rows = LEGEND_ROW.findall(read(dist, name))
        if not rows:
            problems.append("the page %s has no legend of the states" % name)
            continue
        named = [state for state, _, _ in rows]
        for state in states + verdicts:
            if state not in named:
                problems.append(
                    "the legend of %s does not name the state %s" % (name, state))
        for state, _, reason in rows:
            if not TAGS.sub("", reason).strip():
                problems.append(
                    "the legend of %s gives no reason for %s" % (name, state))
    return problems


def metadata_problems(dist):
    """Every published page must name itself and the two languages.

    The pages are found in the sitemap: a page that is not published is
    not checked, and a page that is published without its metadata is a
    defect a reader of a search result would never see.
    """
    sitemap = os.path.join(dist, "sitemap.xml")
    if not os.path.isfile(sitemap):
        return ["the site has no sitemap to check the metadata against"]
    problems = []
    for line in open(sitemap, encoding="utf-8"):
        match = re.search(r"<loc>https://11111000000.github.io/math-coding/(.*?)</loc>", line)
        if not match:
            continue
        path = match.group(1) or "index.html"
        page = os.path.join(dist, path)
        if not os.path.isfile(page):
            problems.append("the sitemap names %s, which is not published" % path)
            continue
        text = read(dist, path)
        for needle, what in (
            ('rel="canonical"', "no canonical address"),
            ('hreflang="en"', "no English alternate"),
            ('hreflang="ru"', "no Russian alternate"),
            ('property="og:image"', "no preview image"),
            ('name="twitter:card"', "no card of the preview"),
            ('name="theme-color"', "no theme colour"),
        ):
            if needle not in text:
                problems.append("the page %s has %s" % (path, what))
    return problems

def published(dist, prefix=""):
    """Every page of the site, as a path relative to the built site. The
    error page stays out: it answers an address that is not there."""
    pages = []
    for name in sorted(os.listdir(os.path.join(dist, prefix) if prefix else dist)):
        relative = prefix + "/" + name if prefix else name
        path = os.path.join(dist, relative)
        if os.path.isdir(path):
            pages.extend(published(dist, relative))
        elif name.endswith(".html") and relative != "404.html":
            pages.append(relative)
    return pages


def version_problems(dist, tool_version):
    """Every published page names the version of the tool that built it.

    The version is not written into a page: the build replaces a marker
    with the line the tool prints. A page that does not carry the line of
    this build carries either nothing or a version of another day.
    """
    problems = []
    for relative in published(dist):
        text = read(dist, relative)
        if tool_version not in text:
            problems.append(
                "the page %s does not name the tool of the build (%s)"
                % (relative, tool_version))
    return problems


ALTERNATE = re.compile(
    r'<link rel="alternate" hreflang="([a-z-]+)" href="([^"]+)">')
CANONICAL = re.compile(r'<link rel="canonical" href="([^"]+)">')


def alternates_problems(dist):
    """Every page points at its own alternate in each language.

    The English alternate is the page without the Russian suffix, the
    Russian alternate is the page with it, and the default is the English
    one. A page that names itself as its own alternate tells a search
    engine that the two languages are one.
    """
    problems = []
    for relative in published(dist):
        text = read(dist, relative)
        canonical = CANONICAL.search(text)
        if not canonical:
            continue  # the metadata check names the page without an address
        address = canonical.group(1)
        if address.endswith(".ru.html"):
            english, russian = address[:-len(".ru.html")] + ".html", address
        else:
            english, russian = address, address[:-len(".html")] + ".ru.html"
        expected = {"en": english, "ru": russian, "x-default": english}
        found = dict(ALTERNATE.findall(text))
        for language, target in sorted(expected.items()):
            if found.get(language) != target:
                problems.append(
                    "the page %s names %s as its %s alternate, not %s"
                    % (relative, found.get(language, "nothing"), language, target))
    return problems


def main():
    dist = sys.argv[1]
    tool_version = sys.argv[2] if len(sys.argv) > 2 else ""
    states = sys.argv[3].split() if len(sys.argv) > 3 else []
    verdicts = sys.argv[4].split() if len(sys.argv) > 4 else []
    problems = []
    for pair, en_name, ru_name in PAIRS:
        if not os.path.isfile(os.path.join(dist, en_name)) or \
           not os.path.isfile(os.path.join(dist, ru_name)):
            problems.append("the pair %s: a page of the pair is missing" % pair)
            continue
        problems.extend(pair_problems(pair, shape(dist, en_name),
                                      shape(dist, ru_name)))
    problems.extend(sitemap_problems(dist))
    map_path = os.path.join(dist, "map.json")
    if os.path.isfile(map_path):
        with open(map_path, encoding="utf-8") as handle:
            problems.extend(tool_problems(dist, json.load(handle)))
    else:
        problems.append("the site has no map to show")
    problems.extend(legend_problems(dist, states, verdicts))
    if not states or not verdicts:
        problems.append("the states of the domain were not given to the check")
    problems.extend(metadata_problems(dist))
    problems.extend(alternates_problems(dist))
    if tool_version:
        problems.extend(version_problems(dist, tool_version))
    else:
        problems.append("the version of the tool was not given to the check")
    for problem in problems:
        print("check: %s" % problem)
    if problems:
        return 1
    print("check: the two languages carry the same shape, the site names its "
          "own pages, every page names the tool of the build, and the legend "
          "names every state")
    return 0


sys.exit(main())
PY
}

# The sources of the site carry no version written by hand. The versions a
# reader sees are the versions of the build: the renderer replaces the
# markers of a page with the format of the specification and the line the
# tool prints. A version typed into a page is a version of the day it was
# typed, and the history of this site is a list of such days.
#
# One escape stands: an element that carries data-version-note="..." may
# name a version, because some true sentences are about a version - the
# generations the console of this tree reads, for example. The note is the
# reason, and a note without a reason is not an escape.
sources_check () {
  python3 - "$1" <<'PY'
import os
import re
import sys

VERSION = re.compile(
    r"(?:\bversion\s+\d"
    r"|\bformat\s+(?:version\s+)?\d"
    r"|\bформата\s+\d"
    r"|\bверси\w*\s+(?:схемы\s+)?\d"
    r"|\bсхем\w*\s+\d"
    r"|\bmathc\s+\d"
    r"|\bschema(?:_version)?\s+\d"
    r"|\.math/v\d)", re.I)
NOTE = re.compile(
    r'<(p|li|td|th|span|small|div)\b[^>]*\bdata-version-note="[^"]+"[^>]*>.*?</\1>',
    re.S)
SOURCES = ("src", "templates", "preview")

root = sys.argv[1]
problems = []
for part in SOURCES:
    for directory, _, names in os.walk(os.path.join(root, part)):
        for name in sorted(names):
            if not name.endswith((".html", ".svg", ".css")):
                continue
            path = os.path.join(directory, name)
            with open(path, encoding="utf-8") as handle:
                text = NOTE.sub("", handle.read())
            for match in VERSION.finditer(text):
                line = text.count("\n", 0, match.start()) + 1
                problems.append("%s:%d names %r by hand" % (
                    os.path.relpath(path, root), line, match.group(0)))
for problem in problems:
    print("check: %s" % problem)
if problems:
    sys.exit(1)
print("check: no source of the site names a version by hand")
PY
}

# The pictures of the console show the interface of this tree. A script
# takes them from the built page; a change of the interface after the last
# take makes a picture the picture of another interface. The dates are the
# dates of the commits, so a fresh checkout reads the same as an old one. A
# history too shallow to date them says so and holds nobody.
pictures_check () {
  shots_at=$1
  sources_at=$2
  if [ -z "$shots_at" ] || [ -z "$sources_at" ]; then
    echo "check: the history is too shallow to date the pictures of the console"
    return 0
  fi
  if [ "$shots_at" -lt "$sources_at" ]; then
    echo "check: the pictures of the console are older than its interface; take them again: sh console/scripts/shoot.sh"
    return 1
  fi
  echo "check: the pictures of the console are not older than its interface"
}

# The verbs of the reference pages are the verbs of the tool, in both
# directions: a verb the table names is a verb the tool answers for, and a
# verb the tool names in its summary is a verb the pages name. The pages are
# rendered from the help of the tool, and this check holds the rendering to
# the tool it was rendered from.
verbs_check () {
  python3 - "$1" "$2" <<'PY'
import re
import subprocess
import sys

dist, mathc = sys.argv[1], sys.argv[2]
problems = []
texts = {}
verbs_of = {}
for name in ("reference.html", "reference.ru.html"):
    with open(dist + "/" + name, encoding="utf-8") as handle:
        texts[name] = handle.read()
    named = set()
    # A verb is documented where the page gives it a cell or a bullet of its
    # own: a word inside the sentence of another verb is not a verb the page
    # teaches. help is the verb that describes verbs: the pages name it in
    # their prose, and it has no row of a table to resolve.
    for cell in re.finditer(r"<td>((?:<code>[^<]*</code>(?: / )?)+)</td>", texts[name]):
        for span in re.findall(r"<code>([^<]*)</code>", cell.group(1)):
            words = span.split()
            token = words[0] if words else ""
            # A verb is the first word of a cell of its own: numbers name
            # exit codes, and words inside the sentence of another verb are
            # not verbs the page teaches.
            if re.fullmatch(r"[a-z][a-z-]*", token) and token != "help":
                named.add(token)
    for bullet in re.findall(r"<li><code>mathc ([a-z-]+)", texts[name]):
        if bullet != "help":
            named.add(bullet)
    verbs_of[name] = named

summary = subprocess.run([mathc, "--help"], capture_output=True, text=True).stdout
known = set()
for line in summary.splitlines():
    if not line.startswith("  mathc "):
        continue
    # The first alternative of a line is the command itself; a later
    # alternative is a verb only when it names its tool again - "add|remove"
    # are arguments of copy-excludes, not verbs.
    for index, alternative in enumerate(line[len("  mathc "):].split("|")):
        words = alternative.strip().split()
        if not words:
            continue
        if index > 0 and words[0].startswith("mathc "):
            words[0] = words[0][len("mathc "):]
        elif index > 0:
            continue
        verb = words[0]
        if re.fullmatch(r"[a-z][a-z-]*", verb) and verb != "help":
            known.add(verb)

for verb in sorted(named):
    answer = subprocess.run([mathc, "help", verb], capture_output=True, text=True)
    if answer.returncode != 0:
        problems.append("the reference pages name %s, the tool does not answer for it" % verb)
for verb in sorted(known):
    for name in sorted(verbs_of):
        if verb not in verbs_of[name]:
            problems.append("the tool names %s, %s does not" % (verb, name))
for problem in problems:
    print("check: %s" % problem)
if problems:
    sys.exit(1)
print("check: the verbs of the reference pages are the verbs of the tool")
PY
}

if [ "${1:-}" = "--verbs" ]; then
  verbs_check "$2" "$ROOT/_build/default/bin/mathc.exe"
  exit 0
fi

if [ "${1:-}" = "--pictures" ]; then
  pictures_check "$2" "$3"
  exit $?
fi

if [ "${1:-}" = "--pages" ]; then
  if [ -z "${5:-}" ]; then
    printf 'check: --pages needs the tool version and the states of the domain: --pages DIR TOOL_VERSION STATES VERDICTS\n' >&2
    exit 2
  fi
  pages_check "$2" "$3" "$4" "$5"
  exit 0
fi

if [ "${1:-}" = "--sources" ]; then
  sources_check "$2"
  exit 0
fi

sh "$ROOT/site/build.sh" >/dev/null
"$ROOT/_build/default/site/render.exe" check "$ROOT" "$ROOT/site/dist" \
  "$ROOT/site/dist/map.json"
pages_check "$ROOT/site/dist" "$(tool_version)" "$STATES" "$VERDICTS"
sources_check "$ROOT/site"
verbs_check "$ROOT/site/dist" "$ROOT/_build/default/bin/mathc.exe"
# The pictures date by the commits that last touched them and the interface.
# Pictures or an interface still uncommitted have no date yet: the check
# waits for the commit instead of dating what may still change.
PICTURES=site/src/assets/shots
INTERFACE="plugin/math-coding-console/client plugin/math-coding-console/shared console/src console/scripts/shoot.ts site/demo-project.sh"
# shellcheck disable=SC2086
if [ -n "$(git -C "$ROOT" status --porcelain -- $PICTURES $INTERFACE 2>/dev/null)" ]; then
  echo "check: the pictures of the console or its interface are not committed; their dates are not known yet"
else
  pictures_check \
    "$(git -C "$ROOT" log -1 --format=%ct -- $PICTURES 2>/dev/null || true)" \
    "$(git -C "$ROOT" log -1 --format=%ct -- $INTERFACE 2>/dev/null || true)"
fi
sh "$ROOT/site/negative-controls.sh"
