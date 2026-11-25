import assert from "node:assert/strict";
import { mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test, type TestContext } from "node:test";
import type { PluginHandlerContext } from "@getpaseo/plugin/server";
import { ConsoleOperations, type AgentRequest, type OperationsHost } from "../server/core/operations";
import { PaseoOperationsHost } from "../server/paseo/service";
import { upgradeBranch, upgradeBrief, upgradeTitle, type UpgradeFacts } from "../shared/upgrade";
import { claim, map, snapshot, theme } from "./fixtures";
import { renderWithHost } from "./host-stub";
import { createElement } from "react";
import { buildAttentionModel } from "../client/attention";

type Paseo = PluginHandlerContext["paseo"];

/** The settings of the host, with the model of the upgrade agent. */
function hostSettings(upgradeProvider: string) {
  return {
    read: async () => ({
      status: "ready" as const,
      revision: "revision-1",
      values: { binaryPath: "", allowRunChecks: false, autoRefreshSeconds: 30 as const, upgradeProvider },
    }),
    subscribe: () => () => undefined,
  };
}

/**
 * The upgrade of a project to the current schema.
 *
 * The console does not upgrade anything: it reads the project, builds the
 * brief of the agent that does the work, and hands that agent to the host. The
 * checks below say that the brief carries the facts and the order of the
 * method, that the agent is opened with it, and that the console asks for a
 * named model instead of choosing one.
 */

function facts(overrides: Partial<UpgradeFacts> = {}): UpgradeFacts {
  return {
    generation: 5,
    current: 6,
    root: "/project",
    binary: "/usr/local/bin/mathc",
    binaryVersion: "mathc 5",
    goal: "the project keeps its promises",
    goalOwner: "owner",
    claims: 1,
    claimIds: ["hello"],
    goalScope: ["src/"],
    programReadsProject: false,
    ...overrides,
  };
}

async function temp(t: TestContext): Promise<string> {
  const root = await mkdtemp(join(tmpdir(), "mathc-upgrade-"));
  t.after(() => rm(root, { recursive: true, force: true }));
  return root;
}

/** A program that refuses the project the way a program of a later line does. */
async function refusingProgram(root: string): Promise<string> {
  const binary = join(root, "mathc");
  await writeFile(binary, `#!/usr/bin/env node
if (process.argv[2] === "--version") { process.stdout.write("mathc 5\\n"); process.exit(0); }
process.stderr.write("mathc: the standing specification is of the previous version of the format\\n");
process.exit(5);
`, { mode: 0o755 });
  return binary;
}

/** The host of the operations, with the agents it was asked to open. */
function hostFor(root: string, binary: string, opened: AgentRequest[], provider = "codex/gpt-5.5"): OperationsHost {
  return {
    resolveWorkspace: async (workspaceId: string) => ({ id: workspaceId, name: "Fixture", directory: root }),
    resolveRuntime: async () => ({
      binary,
      allowRunChecks: false,
      allowHumanDecisions: false,
      upgradeProvider: provider,
    }),
    openAgent: async (request: AgentRequest) => {
      opened.push(request);
      return { opened: true, agentId: "agent-1" };
    },
  };
}

/**
 * The host of Paseo, with the agents it was asked to open.
 *
 * The agent is opened through the SDK of Paseo, in the workspace of the
 * project, on a branch of its own.
 */
function paseoFor(root: string, opened: AgentRequest[]): Paseo {
  return {
    workspaces: {
      ref: (workspaceId: string) => ({
        refresh: async () => ({ id: workspaceId, name: "Fixture", workspaceDirectory: root }),
        agents: {
          create: async (options: {
            config: { provider: string };
            prompt: string;
            title?: string;
            worktree?: { mode: string; newBranch?: string };
          }) => {
            opened.push({
              workspaceId,
              title: options.title ?? "",
              prompt: options.prompt,
              branch: options.worktree?.newBranch ?? "",
            });
            return { id: "agent-1" };
          },
        },
      }),
    },
  } as unknown as Paseo;
}

test("the brief names the generation, the facts and the order of the method", () => {
  const brief = upgradeBrief(facts());
  assert.match(brief, /Schema generation: v5/);
  assert.match(brief, /Project root: \/project/);
  assert.match(brief, /Claims: 1 \(hello\)/);
  assert.match(brief, /The program can read the project: no, it refuses it/);
  assert.ok(brief.indexOf("mathc migrate") < brief.indexOf("mathc run"), "the migration comes before the run");
  assert.match(brief, /Do not invent a verdict/);
  assert.match(brief, /references\/UPGRADE\.md/);
});

test("the brief of a project without a number says that the program has no migrator", () => {
  const brief = upgradeBrief(facts({ generation: 3, programReadsProject: true }));
  assert.match(brief, /Schema generation: v3/);
  assert.match(brief, /no migrator/);
  assert.match(brief, /mathc goal/);
});

test("the title and the branch say which generations the upgrade bridges", () => {
  const current = facts({ generation: 3 });
  assert.equal(upgradeTitle(current), "Upgrade the project from v3 to v6");
  assert.equal(upgradeBranch(current), "chore/upgrade-schema-v3-to-v6");
});

test("the upgrade opens an agent with the brief and does not touch the project", async (t) => {
  const root = await temp(t);
  await writeFile(join(root, "spec.json"), JSON.stringify({ schema_version: 5, goal: map([claim()]).goal, claims: [claim()] }));
  const binary = join(root, "mathc-v5");
  await writeFile(binary, `#!/usr/bin/env node
if (process.argv[2] === "--version") { process.stdout.write("mathc 5\\n"); process.exit(0); }
process.stdout.write(JSON.stringify(${JSON.stringify(map([claim()]))}));
process.exit(0);
`, { mode: 0o755 });
  const opened: AgentRequest[] = [];
  const operations = new ConsoleOperations();
  const before = await readFile(join(root, "spec.json"), "utf8");
  const host = new PaseoOperationsHost(paseoFor(root, opened), hostSettings("codex/gpt-5.5") as never);
  const result = await operations.upgrade(host, { workspaceId: "workspace-1" });
  assert.equal(result.opened, true);
  assert.equal(result.agentId, "agent-1");
  assert.equal(result.generation, 5);
  assert.equal(result.current, 6);
  assert.equal(opened.length, 1);
  assert.match(opened[0]?.prompt ?? "", /Schema generation: v5/);
  assert.equal(opened[0]?.branch, "chore/upgrade-schema-v5-to-v6");
  assert.equal(await readFile(join(root, "spec.json"), "utf8"), before);
});

test("the upgrade refuses without a named model instead of choosing one", async (t) => {
  const root = await temp(t);
  await writeFile(join(root, "spec.json"), JSON.stringify({ schema_version: 5, goal: map([claim()]).goal, claims: [claim()] }));
  const binary = join(root, "mathc-v5");
  await writeFile(binary, `#!/usr/bin/env node
if (process.argv[2] === "--version") { process.stdout.write("mathc 5\\n"); process.exit(0); }
process.stdout.write(JSON.stringify(${JSON.stringify(map([claim()]))}));
process.exit(0);
`, { mode: 0o755 });
  const opened: AgentRequest[] = [];
  const operations = new ConsoleOperations();
  const host = new PaseoOperationsHost(paseoFor(root, opened), hostSettings("") as never);
  await assert.rejects(
    operations.upgrade(host, { workspaceId: "workspace-1" }),
    /upgrade_provider_missing/,
  );
  assert.equal(opened.length, 0);
});

test("a project the program refuses is named, not read as a verdict", async (t) => {
  const root = await temp(t);
  await writeFile(join(root, "spec.json"), JSON.stringify({ schema_version: 5, goal: map([claim()]).goal, claims: [claim()] }));
  const binary = await refusingProgram(root);
  const operations = new ConsoleOperations();
  const result = await operations.snapshot(hostFor(root, binary, []), "workspace-1");
  assert.equal(result.status, "unmapped");
  if (result.status === "unmapped") {
    assert.equal(result.generation, 5);
    assert.equal(result.current, 6);
    assert.match(result.reason, /previous version/);
  }
});

/**
 * The frame offers the upgrade of a project of an earlier generation.
 *
 * The button appears where the project is older than the generation the
 * console reads, and it does not appear where the project is current: there
 * is nothing to upgrade.
 */
test("the frame offers the upgrade only for a project of an earlier generation", async () => {
  const { InstrumentFrame } = await import("../client/frame");
  const older = snapshot();
  older.map = { ...older.map, schema_version: 5 };
  const attention = buildAttentionModel(older, 1_000);
  const markup = renderWithHost(createElement(InstrumentFrame, {
    theme,
    compact: false,
    snapshot: older,
    attention,
    onRefresh: () => undefined,
    refreshing: false,
    onRun: () => undefined,
    running: false,
    runEnabled: true,
    onUpgrade: () => undefined,
    upgrading: false,
  }));
  assert.ok(markup.includes("Upgrade the project"), "the frame does not offer the upgrade of an older project");

  const current = snapshot();
  const currentMarkup = renderWithHost(createElement(InstrumentFrame, {
    theme,
    compact: false,
    snapshot: current,
    attention: buildAttentionModel(current, 1_000),
    onRefresh: () => undefined,
    refreshing: false,
    onRun: () => undefined,
    running: false,
    runEnabled: true,
    onUpgrade: () => undefined,
    upgrading: false,
  }));
  assert.equal(currentMarkup.includes("Upgrade the project"), false, "the frame offers the upgrade of a current project");
});
