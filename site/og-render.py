#!/usr/bin/env python3
"""Draw the link previews of the site with a browser.

Every page of the site has a preview of its own, in each language of the
page: the picture a messenger or a search result shows next to the link. The
previews are drawn on every build from one template (site/preview/og.html)
and one manifest of the words of each page (site/preview/og.json), from the
typefaces of the page. A picture committed to the repository carries the
versions of the day it was drawn for as long as nobody redraws it; a picture
that is drawn on every build holds what the build holds.

The template names the typefaces by their files in the site. The files are
inlined into the page before the browser opens it, so the browser needs
nothing but the page itself: no server, no network, no installed font.

Usage:
    og-render.py --manifest site/preview/og.json --out-dir site/dist/assets \
                 --format 8 --tool "mathc 8.1.0" [--chrome PATH]

Exit 0 - every preview was drawn at 1200x630.
Exit 1 - a marker the manifest or the template names was not replaced, or the
         browser ran and a picture is missing or of another size.
Exit 2 - the invocation is wrong.
Exit 3 - no browser was found: the pictures could not be drawn.
"""

import argparse
import base64
import importlib.util
import json
import os
import re
import struct
import subprocess
import sys
import tempfile

WIDTH, HEIGHT = 1200, 630
FONTS = "../src/assets/fonts/"
FONT = re.compile(r'url\("(' + re.escape(FONTS) + r'[^"]+\.woff2)"\)')
MARKER = re.compile(r"@[A-Z_]+@")


def load_probe():
    """The lookup of the browser is the one the probe of the interface uses:
    one list, one order, one variable of the environment."""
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


def title_size(title):
    """The longest title gets the smallest type: a title is never cut."""
    if len(title) <= 14:
        return 92
    if len(title) <= 26:
        return 74
    if len(title) <= 44:
        return 60
    return 52


def draw(browser, source, base, out, values):
    page = source
    for marker, value in values.items():
        page = page.replace(marker, value)
    left = sorted(set(MARKER.findall(page)))
    if left:
        raise SystemExit("og-render: the page names a marker the build does not replace: %s"
                         % ", ".join(left))
    page = inline_fonts(page, base)
    if os.path.exists(out):
        os.remove(out)
    with tempfile.TemporaryDirectory(prefix="mathc-og-") as work:
        stamped = os.path.join(work, "og.html")
        with open(stamped, "w", encoding="utf-8") as handle:
            handle.write(page)
        result = subprocess.run(
            [browser, "--headless", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
             "--virtual-time-budget=4000", "--window-size=%d,%d" % (WIDTH, HEIGHT),
             "--screenshot=%s" % os.path.abspath(out), "file://%s" % stamped],
            capture_output=True, text=True, timeout=300)
    if not os.path.isfile(out):
        raise SystemExit("og-render: the browser drew no picture for %s (exit %d)"
                         % (out, result.returncode))
    with open(out, "rb") as handle:
        header = handle.read(24)
    size = None
    if header[:8] == b"\x89PNG\r\n\x1a\n" and len(header) == 24:
        size = struct.unpack(">II", header[16:24])
    if size != (WIDTH, HEIGHT):
        raise SystemExit("og-render: the picture %s is %s, not %dx%d"
                         % (out, size, WIDTH, HEIGHT))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", required=True, help="the words of every page")
    parser.add_argument("--template", default="", help="the page of a preview")
    parser.add_argument("--out-dir", required=True, help="where the pictures are written")
    parser.add_argument("--format", required=True, dest="format_version",
                        help="the version of the format of the build")
    parser.add_argument("--tool", required=True,
                        help="the line the tool prints for --version")
    parser.add_argument("--chrome", default="", help="the browser to use")
    args = parser.parse_args()

    here = os.path.dirname(os.path.abspath(__file__))
    template = args.template or os.path.join(here, "preview", "og.html")
    with open(args.manifest, encoding="utf-8") as handle:
        manifest = json.load(handle)
    if not manifest:
        raise SystemExit("og-render: the manifest names no page")
    source = open(template, encoding="utf-8").read()
    chrome = load_probe().find_chrome(args.chrome)
    if chrome is None:
        print("og-render: no browser was found; the link previews cannot be drawn "
              "(set CHROME=/path/to/chromium)", file=sys.stderr)
        return 3

    drawn = 0
    for entry in manifest:
        for lang in ("en", "ru"):
            words = entry.get(lang)
            if not words:
                raise SystemExit("og-render: the manifest names no words for %s in %s"
                                 % (entry.get("page"), lang))
            name = entry["file"] + (".ru" if lang == "ru" else "") + ".png"
            out = os.path.join(args.out_dir, name)
            draw(chrome, source, os.path.dirname(os.path.abspath(template)), out, {
                "@OG_LANG@": lang,
                "@OG_TITLE@": words["title"],
                "@OG_LINE@": words["line"],
                "@OG_TAG@": words["tag"],
                "@OG_LEDE@": words["lede"],
                "@OG_SIZE@": str(title_size(words["title"])),
                "@FORMAT_VERSION@": args.format_version,
                "@TOOL_VERSION@": args.tool,
            })
            drawn += 1
            print("og-render: %s" % name)
    print("og-render: %d preview(s) drawn at %dx%d" % (drawn, WIDTH, HEIGHT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
