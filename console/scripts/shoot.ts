import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { startConsoleServer } from "../src/server";

/**
 * The pictures of the console for the site.
 *
 * The pictures are taken from the local page over a demonstration project
 * whose every state was computed by the tool (site/demo-project.sh), in both
 * languages of the interface, on every call. A picture is never edited by
 * hand: what the page draws is what the picture shows, and a change of the
 * interface reaches the site the next time this script runs.
 *
 * The elements of a picture are found by their place and their look, never
 * by the words of one language: the same finding serves the English page and
 * the Russian one. The two names that are words - a path of the demonstration
 * project and the id of one of its claims - are the same in every language.
 *
 * Usage (tsx console/scripts/shoot.ts):
 *   --demo DIR       the demonstration project
 *   --mathc PATH     the program that computed the states of the project
 *   --out DIR        where the pictures are written (WebP)
 *   --width PX       the width of the window the page is drawn in (1000)
 *   --locales a,b    the languages of the interface (en,ru)
 *   --only a,b       the names of the pictures to take (all)
 *   --debug          print what the page holds instead of taking a picture
 *
 * Exit 0 - every picture was taken.
 * Exit 1 - an element a picture needs was not found on the page.
 * Exit 2 - the invocation is wrong.
 * Exit 3 - no browser was found: the pictures could not be taken.
 */

interface Rect { x: number; y: number; w: number; h: number }

/** A picture: the tabs it needs, what it opens, and the element it frames. */
interface Shot {
  name: string;
  tab?: number;
  subtab?: number;
  open?: "claim" | "file" | "settings" | "run";
  frame: string;
  /** The permission the picture needs; every other stays closed. */
  allowRunChecks?: boolean;
}

const SHOTS: Shot[] = [
  { name: "head", frame: "head" },
  { name: "queue-source", frame: "queue0" },
  { name: "queue-refuted", frame: "queue1" },
  { name: "queue-review", frame: "queue2" },
  { name: "manual-steps", frame: "section1" },
  { name: "obligations", frame: "section3" },
  { name: "accept-result", frame: "section4" },
  { name: "accepted-risk", frame: "section6" },
  { name: "console-can-do", frame: "section7" },
  { name: "shape", tab: 1, frame: "section0" },
  { name: "catalog-claims", tab: 2, frame: "catalog" },
  { name: "proof-graph", tab: 2, subtab: 1, frame: "section0" },
  { name: "scope", tab: 2, subtab: 2, frame: "section0" },
  { name: "evidence", tab: 2, subtab: 3, frame: "evidence" },
  { name: "claim-detail", tab: 2, open: "claim", frame: "detail" },
  { name: "file-preview", open: "file", frame: "dialog" },
  { name: "settings", open: "settings", frame: "first" },
  { name: "run-confirmation", open: "run", frame: "dialog", allowRunChecks: true },
];

function findBrowser(): string | null {
  const candidates = [process.env.CHROME ?? "", "chromium", "chromium-browser", "google-chrome",
    "google-chrome-stable", "chrome", "/usr/bin/google-chrome", "/usr/bin/google-chrome-stable",
    "/usr/bin/chromium", "/usr/bin/chromium-browser", "/snap/bin/chromium", "/opt/google/chrome/chrome"]
    .filter(Boolean);
  for (const name of candidates) {
    if (name.startsWith("/")) {
      if (existsSync(name)) return name;
      continue;
    }
    for (const dir of (process.env.PATH ?? "").split(":")) {
      const path = join(dir, name);
      if (existsSync(path)) return path;
    }
  }
  return null;
}

/**
 * The helpers the page evaluates.
 *
 * A section is a card of the page: a background and a frame. An item is a
 * card inside a section: a frame and no background of its own. A bar is a
 * short section: the three tabs of the page, or the four tabs of the catalog.
 */
const HELPERS = String.raw`
  const textOf = (el) => (el.textContent || '').replace(/\s+/g, ' ').trim();
  const look = (el) => getComputedStyle(el);
  const box = (el) => el.getBoundingClientRect();
  const isSection = (el) => look(el).borderTopWidth === '1px' && look(el).backgroundColor === 'rgb(245, 246, 248)';
  const isItem = (el) => look(el).borderTopWidth === '1px' && look(el).backgroundColor === 'rgba(0, 0, 0, 0)'
    && box(el).height > 40 && box(el).width > 200;
  const all = (pred) => Array.from(document.querySelectorAll('div')).filter(pred);
  const topmost = (found) => found.filter((el) => !found.some((other) => other !== el && other.contains(el)));
  const sections = () => topmost(all(isSection));
  const bars = () => sections().filter((el) => box(el).height < 60);
  const tabBar = () => bars().find((el) => el.children.length === 3);
  const subBar = () => bars().find((el) => el.children.length >= 4);
  const head = () => sections()[0];
  const content = () => sections().filter((el) => el !== head() && !bars().includes(el)
    && box(el).top >= box(tabBar()).bottom - 1);
  const items = (section) => (section ? topmost(Array.from(section.querySelectorAll('div')).filter(isItem)) : []);
  const buttons = (scope) => Array.from((scope || document).querySelectorAll('button'));
  const rect = (el, pad) => {
    if (!el) return null;
    const r = box(el);
    const p = pad || 0;
    return { x: Math.max(0, r.left - p), y: Math.max(0, r.top - p), w: r.width + 2 * p, h: r.height + 2 * p };
  };
  const union = (list) => {
    const rects = list.map(box);
    const x = Math.min(...rects.map((r) => r.left));
    const y = Math.min(...rects.map((r) => r.top));
    return { x, y, w: Math.max(...rects.map((r) => r.right)) - x, h: Math.max(...rects.map((r) => r.bottom)) - y };
  };
  const grown = (r, pad) => ({ x: r.x - pad, y: r.y - pad, w: r.w + 2 * pad, h: r.h + 2 * pad });
  const backdrop = () => topmost(all((el) => look(el).position === 'fixed'
    && box(el).width >= window.innerWidth - 1 && box(el).height > 100))[0] || null;
  window.__frame = (name) => {
    const c = content();
    const byIndex = (list, index) => (list && list[index] ? rect(list[index], 8) : null);
    switch (name) {
      case 'head': {
        const bar = rect(head() && head().previousElementSibling, 0);
        const card = rect(head(), 0);
        return bar && card ? { x: card.x, y: bar.y, w: card.w, h: card.y + card.h - bar.y } : null;
      }
      case 'queue0': case 'queue1': case 'queue2':
        return byIndex(items(c[0]), Number(name.slice(5)));
      // The screen the settings button opens above the page.
      case 'first': return sections().length ? rect(sections()[0], 8) : null;
      case 'section0': return byIndex(c, 0);
      case 'section1': return byIndex(c, 1);
      case 'section3': return byIndex(c, 3);
      case 'section4': return byIndex(c, 4);
      case 'section6': return byIndex(c, 6);
      case 'section7': return byIndex(c, 7);
      case 'catalog':
        // The list of the catalog: its filter panel and the first two cards.
        return c.length >= 3 ? grown(union([c[0], c[1], c[2]]), 8) : null;
      case 'evidence':
        // The journal: its history, its runs and the first observations.
        return c.length >= 4 ? grown(union(c.slice(0, 4)), 8) : null;
      case 'detail': {
        // The column of the claim that opened beside the catalog: its first
        // four cards, from the state down to the decision boundary.
        const column = sections().filter((el) => el !== head() && !bars().includes(el)
          && box(el).left > window.innerWidth / 2);
        return column.length >= 4 ? grown(union(column.slice(0, 4)), 4) : null;
      }
      case 'dialog': {
        // What an action opened over the page: the card inside the layer
        // that covers the page.
        const layer = backdrop();
        const dialog = layer ? Array.from(layer.querySelectorAll('div')).find(isSection) : null;
        return dialog ? rect(dialog, 0) : null;
      }
      default: return null;
    }
  };
  window.__act = (what, index) => {
    if (what === 'tab') { const bar = tabBar(); if (!bar || !bar.children[index]) return false; bar.children[index].click(); return true; }
    if (what === 'subtab') { const bar = subBar(); if (!bar || !bar.children[index]) return false; bar.children[index].click(); return true; }
    const every = buttons(document);
    let button = null;
    if (index === 'settings') button = every[0] || null;
    // The second button of the head card is the run of the head; the first
    // refreshes the map.
    if (index === 'run') button = buttons(head())[1] || null;
    if (index === 'file') button = every.find((b) => textOf(b) === 'docs/adr/0001-retry-policy.md') || null;
    if (index === 'claim') button = every.find((b) => box(b).width > 500 && textOf(b).includes('refund-ceiling')) || null;
    if (!button) return false;
    button.click();
    return true;
  };
  window.__outline = () => {
    const out = [];
    for (const section of sections()) {
      const r = box(section);
      out.push('section [' + Math.round(r.left) + ',' + Math.round(r.top) + ' ' + Math.round(r.width) + 'x' + Math.round(r.height) + '] '
        + JSON.stringify(textOf(section).slice(0, 40)) + ' items=' + items(section).length + ' buttons=' + section.querySelectorAll('button').length);
      for (const item of items(section)) {
        const q = box(item);
        out.push('  item [' + Math.round(q.left) + ',' + Math.round(q.top) + ' ' + Math.round(q.width) + 'x' + Math.round(q.height) + '] '
          + JSON.stringify(textOf(item).slice(0, 40)) + ' buttons=' + Array.from(item.querySelectorAll('button')).map((b) => textOf(b)).join('|'));
      }
    }
    const layer = backdrop();
    out.push('backdrop ' + (layer ? JSON.stringify([Math.round(box(layer).left), Math.round(box(layer).top), Math.round(box(layer).width),
      Math.round(box(layer).height), look(layer).backgroundColor]) : 'none'));
    out.push('buttons ' + JSON.stringify(buttons(document).map((b) => textOf(b))));
    return out;
  };
`;

async function main(): Promise<number> {
  const args = process.argv.slice(2);
  const option = (name: string, fallback: string): string => {
    const at = args.indexOf(name);
    return at === -1 ? fallback : args[at + 1];
  };
  const debug = args.includes("--debug");
  const demo = option("--demo", "");
  const mathc = option("--mathc", "");
  const out = option("--out", "");
  const width = Number(option("--width", "1000"));
  const locales = option("--locales", "en,ru").split(",").filter(Boolean);
  const only = option("--only", "").split(",").filter(Boolean);
  if (!demo || !mathc || !out) {
    console.error("shoot: --demo, --mathc and --out are required");
    return 2;
  }
  const browser = findBrowser();
  if (!browser) {
    console.error("shoot: no browser was found (set CHROME=/path/to/chromium)");
    return 3;
  }

  // The program is reached by its name: the directory of the binary leads
  // the PATH, and the page names the program as "mathc".
  const absolute = resolve(mathc);
  process.env.PATH = `${dirname(absolute)}:${process.env.PATH ?? ""}`;
  const work = mkdtempSync(join(tmpdir(), "mathc-shoot-"));
  const profile = join(work, "profile");
  const chrome = spawn(browser, ["--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
    "--remote-debugging-port=0", `--user-data-dir=${profile}`, `--window-size=${width},900`, "about:blank"], { stdio: "ignore" });
  process.on("exit", () => chrome.kill("SIGTERM"));
  const portFile = join(profile, "DevToolsActivePort");
  for (let i = 0; i < 150 && !existsSync(portFile); i++) await new Promise((resolve) => setTimeout(resolve, 100));
  const port = readFileSync(portFile, "utf8").split("\n")[0].trim();
  const target = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: "PUT" }))
    .json() as { webSocketDebuggerUrl: string };
  const socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise<void>((resolve) => { socket.onopen = () => resolve(); });
  let sequence = 0;
  const waiting = new Map<number, (message: { result?: unknown; error?: { message: string } }) => void>();
  socket.onmessage = (event) => {
    const message = JSON.parse(String(event.data)) as { id?: number; result?: unknown; error?: { message: string } };
    if (message.id !== undefined && waiting.has(message.id)) {
      waiting.get(message.id)!(message);
      waiting.delete(message.id);
    }
  };
  const send = (method: string, params: object = {}): Promise<any> => new Promise((resolve, reject) => {
    const id = ++sequence;
    waiting.set(id, (message) => (message.error
      ? reject(new Error(`${method}: ${message.error.message}`))
      : resolve(message.result)));
    socket.send(JSON.stringify({ id, method, params }));
  });
  const evaluate = async <T>(expression: string): Promise<T> => {
    const result = await send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true });
    if (result.exceptionDetails) {
      throw new Error(result.exceptionDetails.exception?.description ?? result.exceptionDetails.text);
    }
    return result.result.value as T;
  };
  const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
  await send("Page.enable");
  await send("Runtime.enable");
  // The window is as tall as the page: the page does not scroll inside
  // itself, and a picture is cut from one drawing of the whole page.
  await send("Emulation.setDeviceMetricsOverride", { width, height: 5200, deviceScaleFactor: 1, mobile: false });

  let failures = 0;
  let taken = 0;
  for (const locale of locales) {
    const wanted = SHOTS.filter((shot) => only.length === 0 || only.includes(shot.name));
    for (const shot of wanted) {
      const settingsPath = join(work, `settings-${locale}-${shot.name}.json`);
      writeFileSync(settingsPath, JSON.stringify({
        version: 5,
        // The binary is left to the PATH of this process: the settings of the
        // picture then show the default a reader sees, not a path of the
        // machine that took the picture.
        values: { binaryPath: "", allowRunChecks: shot.allowRunChecks ?? false, allowHumanDecisions: false, locale },
      }));
      const server = await startConsoleServer({ root: demo, port: 0, settingsPath });
      try {
        await send("Page.navigate", { url: server.url });
        await pause(3200);
        await evaluate(HELPERS);
        const step = async (condition: boolean, what: string) => {
          if (condition) return;
          throw new Error(`the ${what} was not found`);
        };
        if (shot.tab !== undefined) {
          await step(await evaluate(`window.__act('tab', ${shot.tab})`), "tab bar");
          await pause(1500);
        }
        if (shot.subtab !== undefined) {
          await step(await evaluate(`window.__act('subtab', ${shot.subtab})`), "second tab bar");
          await pause(1500);
        }
        if (shot.open) {
          await step(await evaluate(`window.__act('open', '${shot.open}')`), `button for ${shot.open}`);
          await pause(1200);
        }
        if (debug) {
          console.log(`--- ${locale} ${shot.name}`);
          console.log((await evaluate<string[]>("window.__outline()")).join("\n"));
          continue;
        }
        const frame = await evaluate<Rect | null>(`window.__frame('${shot.frame}')`);
        if (!frame || frame.w < 50 || frame.h < 30) throw new Error(`the frame '${shot.frame}' was not found`);
        const picture = await send("Page.captureScreenshot", {
          format: "png",
          clip: { x: frame.x, y: frame.y, width: frame.w, height: frame.h, scale: 1 },
          captureBeyondViewport: true,
        });
        // The page itself turns the picture into WebP: no other tool is
        // needed, and the browser that drew the picture encodes it.
        const webp = await evaluate<string>(`(async () => {
          const image = new Image();
          image.src = 'data:image/png;base64,${picture.data}';
          await image.decode();
          const canvas = document.createElement('canvas');
          canvas.width = image.width;
          canvas.height = image.height;
          canvas.getContext('2d').drawImage(image, 0, 0);
          return canvas.toDataURL('image/webp', 0.85).split(',')[1];
        })()`);
        const file = join(out, `${shot.name}${locale === "en" ? "" : ".ru"}.webp`);
        writeFileSync(file, Buffer.from(webp, "base64"));
        taken += 1;
        console.log(`shoot: ${file} ${Math.round(frame.w)}x${Math.round(frame.h)}`);
      } catch (error) {
        failures += 1;
        console.error(`shoot: ${shot.name} (${locale}): ${error instanceof Error ? error.message : String(error)}`);
      } finally {
        await server.close();
      }
    }
  }
  chrome.kill("SIGTERM");
  if (failures > 0) {
    console.error(`shoot: ${failures} picture(s) were not taken`);
    return 1;
  }
  console.log(`shoot: ${taken} picture(s) taken`);
  return 0;
}

main().then((code) => process.exit(code), (error) => {
  console.error(error);
  process.exit(1);
});
