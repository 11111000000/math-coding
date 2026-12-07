#!/usr/bin/env python3
"""Update the daily experiment status line on the measurements pages.

Reads the laboratory snapshot (a path argument; no lab data is committed
into this repository) and rewrites the data-experiment-status line in both
language versions. Deterministic for a given snapshot and date; refuses to
touch the pages when the marker or the input is malformed.
"""

import argparse
import datetime
import json
import pathlib
import re
import sys

MARKER = re.compile(r'(<p class="muted" data-experiment-status>)(.*?)(</p>)', re.S)


def fail(message):
    print(f"experiment-status: {message}", file=sys.stderr)
    raise SystemExit(2)


def plural(days):
    return "day" if days == 1 else "days"


def build_lines(end, today):
    remaining = (end - today).days
    stamp = today.isoformat()
    if remaining > 0:
        ru = (f"Окно наблюдения повторного сравнения &mdash; до {end.isoformat()}; "
              f"осталось {remaining} дн. (обновлено {stamp}).")
        en = (f"The observation window of the repeat comparison runs until {end.isoformat()}; "
              f"{remaining} {plural(remaining)} left (updated {stamp}).")
    else:
        ru = (f"Окно наблюдения повторного сравнения закрыто {end.isoformat()}; "
              f"вердикт по preregistered порогам готовится (обновлено {stamp}).")
        en = (f"The observation window of the repeat comparison closed on {end.isoformat()}; "
              f"the verdict against the preregistered thresholds is being prepared (updated {stamp}).")
    return ru, en


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--status", required=True, help="path to experiment-status.json")
    parser.add_argument("--src", default="site/src", help="directory with the measurements pages")
    parser.add_argument("--today", default=datetime.date.today().isoformat())
    args = parser.parse_args()

    try:
        snapshot = json.loads(pathlib.Path(args.status).read_text(encoding="utf-8"))
        end = datetime.date.fromisoformat(snapshot["experiment"]["observation_window"]["end"])
        today = datetime.date.fromisoformat(args.today)
    except (OSError, KeyError, ValueError, json.JSONDecodeError) as error:
        fail(f"cannot read the snapshot: {error}")

    ru_line, en_line = build_lines(end, today)
    for name, line in (("measurements.ru.html", ru_line), ("measurements.html", en_line)):
        path = pathlib.Path(args.src) / name
        try:
            content = path.read_text(encoding="utf-8")
        except OSError as error:
            fail(f"cannot read {name}: {error}")
        updated, count = MARKER.subn(lambda match: match.group(1) + line + match.group(3), content)
        if count != 1:
            fail(f"{name}: expected exactly one data-experiment-status marker, found {count}")
        path.write_text(updated, encoding="utf-8")
    print(f"experiment-status: updated both pages for {today.isoformat()}")


if __name__ == "__main__":
    main()
