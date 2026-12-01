import assert from "node:assert/strict";
import { test } from "node:test";
import { execFileSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

/**
 * The two halves of the plugin declare the same contract only when the server
 * half was started after the last change of the shared layer. The client half
 * is fetched fresh on every open of the panel; the server half is a
 * long-lived process. A change of the shared layer after the server started
 * leaves the two halves with different contracts, and the host refuses the
 * call of the panel with "claim_sets_differ": the panel is unavailable and
 * the only trace is one line in the daemon's log.
 *
 * The server names the kinds of the human actions it holds when it starts,
 * and scripts/check-plugin-contract.sh compares that list with the list the
 * sources declare. The check cannot fail, so the script is read here with a
 * list of its own.
 */
const pluginRoot = dirname(dirname(fileURLToPath(import.meta.url)));

function check(actions: string): { code: number; out: string } {
  try {
    const out = execFileSync("sh", [join(pluginRoot, "scripts/check-plugin-contract.sh")], {
      env: { ...process.env, PLUGIN_CONTRACT_ACTIONS: actions },
      encoding: "utf8",
    });
    return { code: 0, out };
  } catch (problem) {
    const failure = problem as { status?: number; stdout?: string; stderr?: string };
    return { code: failure.status ?? 1, out: `${failure.stdout ?? ""}${failure.stderr ?? ""}` };
  }
}

test("a server that holds the current contract is accepted", () => {
  const result = check("review-source record waive authorize archive");
  assert.equal(result.code, 0);
  assert.match(result.out, /current contract/);
});

test("a server that holds an older contract is refused and told to reload", () => {
  const result = check("review-source record waive");
  assert.equal(result.code, 1);
  assert.match(result.out, /reload/);
});

test("a server that named no contract cannot be told apart from a broken one", () => {
  const result = check("");
  assert.equal(result.code, 3);
  assert.match(result.out, /named no contract/);
});
