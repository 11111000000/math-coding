#!/usr/bin/env python3
"""Collect the words of the tool for the reference pages of the site.

The site writes no verb, no exit code and no line of help of its own: this
script asks the binary for its summary and for the page of every verb the
summary names, and writes them as JSON for the renderer. A verb the summary
names and no page answers for stops the collection: the site would then
teach a verb the tool does not describe.

Usage: help-dump.py MATHC > help.json
"""

import json
import re
import subprocess
import sys

VERB = re.compile(r"[a-z][a-z-]*")


def words_of(mathc, *arguments):
    result = subprocess.run([mathc, *arguments], capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(
            "help-dump: mathc %s exited %d: %s"
            % (" ".join(arguments), result.returncode, result.stderr.strip()))
    return result.stdout


def main():
    mathc = sys.argv[1]
    summary = words_of(mathc, "--help").rstrip("\n")
    verbs = []
    for line in summary.splitlines():
        if not line.startswith("  mathc "):
            continue
        # The first alternative of a line is the command itself; a later
        # alternative is a verb only when it names the tool again.
        for index, alternative in enumerate(line[len("  mathc "):].split("|")):
            words = alternative.strip().split()
            if not words:
                continue
            if index > 0 and words[0] == "mathc":
                words = words[1:]
            elif index > 0:
                continue
            if not words:
                continue
            name = words[0]
            if not VERB.fullmatch(name):
                continue
            page = words_of(mathc, "help", name).strip()
            own = page.rsplit("\n\n", 1)[-1].strip().splitlines()[0]
            # The page of a verb is one line: the usage, then a colon or a
            # semicolon with a space after it, then the words. A colon inside
            # the usage, as in verifier:CMD, is not the end of the usage.
            cuts = [at for at in (own.find(": "), own.find("; ")) if at != -1]
            if not cuts:
                raise SystemExit("help-dump: the page of %s has no description" % name)
            cut = min(cuts)
            usage, text = own[:cut].strip(), own[cut + 1:].strip()
            verbs.append({"name": name, "usage": usage, "text": text})
    exits = []
    in_exits = False
    for line in summary.splitlines():
        if line.startswith("Exit codes:"):
            in_exits = True
            continue
        if in_exits and line.strip():
            match = re.match(r"^(.*?)\s+(\d+)$", line.strip())
            if not match:
                raise SystemExit("help-dump: an exit code line has no code: %r" % line)
            exits.append({"meaning": match.group(1), "code": match.group(2)})
    if not verbs or not exits:
        raise SystemExit("help-dump: the summary of the tool names no verb or no exit code")
    json.dump({"summary": summary, "verbs": verbs, "exits": exits}, sys.stdout,
              ensure_ascii=False, indent=1)
    print()


if __name__ == "__main__":
    main()
