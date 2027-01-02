#!/bin/sh
# The canonical methodology is one text in two languages.
#
# METHODOLOGY.md is written in Russian and METHODOLOGY.en.md in English, and
# both are normative. A translation that silently lost a section, a list
# item, a table row, a number or a code span would be a second method in a
# second language. This check holds the two texts to one shape: the same
# headings in the same order, the same lists of the same length, the same
# number of table rows and code blocks, and the same code spans and numbers.
# It does not check the words: that is what a reader does.
#
# Exit 0 - the two texts have one shape.
# Exit 1 - they differ in shape, and the difference is named.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
# The paths may be named: a control breaks a copy of the text, not the text.
RU=${1:-$ROOT/skills/math-coding/references/METHODOLOGY.md}
EN=${2:-$ROOT/skills/math-coding/references/METHODOLOGY.en.md}

python3 - "$RU" "$EN" <<'PY'
import re
import sys
from collections import Counter


def shape(path):
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    headings, lists, rows, fences = [], [], 0, 0
    current, in_fence = None, False
    for line in text.split("\n"):
        if line.startswith("```"):
            in_fence = not in_fence
            fences += 1
            continue
        if in_fence:
            continue
        heading = re.match(r"^(#{1,6}) ", line)
        if heading:
            headings.append(len(heading.group(1)))
            current = None
            continue
        if re.match(r"^\s*([-*]|\d+\.)\s", line):
            if current is None:
                current = []
                lists.append(current)
            current.append("ol" if re.match(r"^\s*\d+\.", line) else "ul")
            continue
        if line.startswith("|"):
            rows += 1
        # A list continues through its indented lines and through an empty
        # line; any other line ends it.
        if line.strip() == "" or (current is not None and line[:1] in (" ", "\t")):
            continue
        current = None
    prose = re.sub(r"```.*?```", "", text, flags=re.S)
    return {
        "headings": headings,
        "lists": [(len(items), items[0]) for items in lists],
        "rows": rows,
        "code blocks": fences // 2,
        "code spans": Counter(re.findall(r"`[^`]+`", prose)),
        "numbers": Counter(re.findall(r"\d+(?:[.,]\d+)?", prose)),
    }


ru, en = (shape(path) for path in sys.argv[1:3])
problems = []
for key in ("headings", "lists", "rows", "code blocks"):
    if ru[key] != en[key]:
        problems.append("the %s differ: ru %s, en %s" % (key, ru[key], en[key]))
for key in ("code spans", "numbers"):
    lost, added = ru[key] - en[key], en[key] - ru[key]
    if lost:
        problems.append("the English text lost %s: %s" % (key, dict(lost)))
    if added:
        problems.append("the English text added %s: %s" % (key, dict(added)))
for problem in problems:
    print("methodology-sync: %s" % problem)
if problems:
    sys.exit(1)
print("methodology-sync: %d headings, %d lists, %d table rows and one shape in both languages"
      % (len(ru["headings"]), len(ru["lists"]), ru["rows"]))
PY
