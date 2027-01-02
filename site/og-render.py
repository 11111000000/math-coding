#!/usr/bin/env python3
"""Draw the link preview of the site with a browser.

The preview is a picture of the page: it is drawn on every build, from the
typefaces of the page, and it carries the versions of the build. A picture
committed to the repository carries the versions of the day it was drawn
for as long as nobody redraws it; a picture that is drawn on every build
holds what the build holds.

The source page names the typefaces by their files in the site. The files
are inlined into the page before the browser opens it, so the browser needs
nothing but the page itself: no server, no network, no installed font.

Usage:
    og-render.py --page site/preview/og.html --out site/dist/assets/og-image.png
                 --format 8 --tool "mathc 8.1.0" [--chrome PATH]

Exit 0 - the preview was drawn at 1200x630.
Exit 1 - a marker of the build was not replaced, or the browser ran and the
         picture is missing or of another size.
Exit 3 - no browser was found: the picture could not be taken.
"""

import argparse
import base64
import importlib.util
import os
import re
import struct
import subprocess
import sys
import tempfile

WIDTH, HEIGHT = 1200, 630
FONT = re.compile(r'url\("([^"]+\.woff2)"\)')
MARKER = re.compile(r"@[A-Z_]+@")


def load_probe():
    """The lookup of the browser is the one the probe of the interface uses:
    one list, one order, one variable of the environment. The file carries a
    hyphen in its name, so it is loaded by its path."""
    here = os.path.dirname(os.path.abspath(__file__))
    spec = importlib.util.spec_from_file_location(
        "ui_probe", os.path.join(here, "ui-probe.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def inline_fonts(page, base):
    """Every typeface the page names becomes a part of the page."""
    def replace(match):
        with open(os.path.join(base, match.group(1)), "rb") as handle:
            data = base64.b64encode(handle.read()).decode("ascii")
        return 'url("data:font/woff2;base64,%s")' % data
    return FONT.sub(replace, page)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--page", required=True, help="the source of the preview")
    parser.add_argument("--out", required=True, help="the PNG the build publishes")
    parser.add_argument("--format", required=True, dest="format_version",
                        help="the version of the format of the build")
    parser.add_argument("--tool", required=True,
                        help="the line the tool prints for --version")
    parser.add_argument("--chrome", default="", help="the browser to use")
    args = parser.parse_args()

    chrome = load_probe().find_chrome(args.chrome)
    if chrome is None:
        print("og-render: no browser was found; the link preview cannot be drawn "
              "(set CHROME=/path/to/chromium)", file=sys.stderr)
        return 3

    with open(args.page, encoding="utf-8") as handle:
        source = handle.read()
    for marker, value in (("@FORMAT_VERSION@", args.format_version),
                          ("@TOOL_VERSION@", args.tool)):
        source = source.replace(marker, value)
    left = sorted(set(MARKER.findall(source)))
    if left:
        print("og-render: the page names a marker the build does not replace: %s"
              % ", ".join(left), file=sys.stderr)
        return 1

    page = inline_fonts(source, os.path.dirname(os.path.abspath(args.page)))
    out = os.path.abspath(args.out)
    # A picture of an earlier build is removed before the browser runs: a
    # browser that draws nothing must not pass for one that drew.
    if os.path.exists(out):
        os.remove(out)
    with tempfile.TemporaryDirectory(prefix="mathc-og-") as work:
        stamped = os.path.join(work, "og.html")
        with open(stamped, "w", encoding="utf-8") as handle:
            handle.write(page)
        result = subprocess.run(
            [chrome, "--headless", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
             "--virtual-time-budget=4000", "--window-size=%d,%d" % (WIDTH, HEIGHT),
             "--screenshot=%s" % out, "file://%s" % stamped],
            capture_output=True, text=True, timeout=300)

    if not os.path.isfile(out):
        print("og-render: the browser drew no picture (exit %d)" % result.returncode,
              file=sys.stderr)
        return 1
    with open(out, "rb") as handle:
        header = handle.read(24)
    size = None
    if header[:8] == b"\x89PNG\r\n\x1a\n" and len(header) == 24:
        size = struct.unpack(">II", header[16:24])
    if size != (WIDTH, HEIGHT):
        print("og-render: the picture is %s, not %dx%d" % (size, WIDTH, HEIGHT),
              file=sys.stderr)
        return 1
    print("og-render: the link preview was drawn at %dx%d" % size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
