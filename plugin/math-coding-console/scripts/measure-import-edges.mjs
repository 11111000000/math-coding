// The size of the import graph of the panel, measured the way the host
// builds it.
//
// The host compiles the panel before every reload, and the price of that
// compilation is paid per resolved import edge of the graph: every edge is
// resolved twice, once when the file is read and once when the import is
// resolved, and in the working directory of the host every resolution walks
// the tree of directories from the root of the store. The graph is the part
// the project writes, so the graph is what a budget can hold.
//
// The options below are the options of the host: the same entries, the same
// externals, the same platforms. A number measured with other options would
// be a number about another graph.
//
// Usage: node scripts/measure-import-edges.mjs
// Prints one measurement per line:
//   edges=<n> inputs=<n> client_edges=<n> server_edges=<n> seconds=<s>
import { build } from "esbuild";

// The packages the host supplies; they stay outside the bundle.
const SDK = [
  "@getpaseo/plugin",
  "@getpaseo/plugin/server",
  "@getpaseo/plugin/server/provider",
  "@getpaseo/plugin/server/usage",
  "@getpaseo/plugin/server/acp",
  "@getpaseo/plugin/client",
  "@getpaseo/plugin/client/ui",
  "@getpaseo/plugin/client/react-native",
];

const CLIENT_EXTERNAL = [
  ...SDK,
  "@tanstack/react-query",
  "react",
  "react/jsx-runtime",
  "react-native",
  "zod",
];

const SERVER_EXTERNAL = [...SDK, "zod"];

async function measure(entry, options) {
  const result = await build({
    entryPoints: [entry],
    bundle: true,
    format: "cjs",
    jsx: "automatic",
    loader: { ".svg": "text" },
    metafile: true,
    treeShaking: true,
    write: false,
    logLevel: "silent",
    ...options,
  });
  const inputs = result.metafile.inputs;
  const edges = Object.values(inputs).reduce(
    (total, input) => total + (input.imports?.length ?? 0),
    0,
  );
  return { edges, inputs: Object.keys(inputs).length };
}

const started = Date.now();
const client = await measure("index.client.tsx", {
  platform: "neutral",
  target: "es2020",
  mainFields: ["module", "main"],
  supported: { "async-await": false },
  external: CLIENT_EXTERNAL,
});
const server = await measure("index.server.ts", {
  platform: "node",
  target: "node20",
  external: SERVER_EXTERNAL,
});
const seconds = (Date.now() - started) / 1000;

console.log(`edges=${client.edges + server.edges}`);
console.log(`inputs=${client.inputs + server.inputs}`);
console.log(`client_edges=${client.edges}`);
console.log(`server_edges=${server.edges}`);
console.log(`seconds=${seconds.toFixed(3)}`);
