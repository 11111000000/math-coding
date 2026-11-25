import { join } from "node:path";
import type { UpgradeFacts } from "../shared/upgrade";
import { CURRENT_GENERATION, readSpec } from "../shared/schema";
import { parseJson, readBounded } from "./files";
import { runProcess } from "./process";

const MAX_SPEC_BYTES = 8 * 1024 * 1024;

/**
 * The facts of the project the brief is built from.
 *
 * The facts come from the specification of the project and from the program
 * that reads it. The program is asked two things: which version it reports,
 * and whether it can read the project at all. The second question matters:
 * the program of an earlier line refuses a project of the current format,
 * and the agent has to know that before it starts.
 */
export async function readProjectFacts(root: string, binary: string): Promise<UpgradeFacts> {
  const specPath = join(root, "spec.json");
  const spec = readSpec(parseJson(await readBounded(specPath, MAX_SPEC_BYTES), "spec.json")).value;
  const binaryVersion = await programVersion(binary, root);
  return {
    generation: spec.schema_version,
    current: CURRENT_GENERATION,
    root,
    binary,
    binaryVersion,
    goal: spec.goal?.text ?? null,
    goalOwner: spec.goal?.by ?? null,
    claims: spec.claims.length,
    claimIds: spec.claims.map((claim) => claim.id),
    goalScope: spec.goal?.scope ?? [],
    programReadsProject: true,
  };
}

/**
 * The facts of the project, with the answer of the program itself.
 *
 * The brief tells the agent whether the program can read the project, and the
 * program is the only one that can answer it: the program of an earlier line
 * refuses a project of the current format, and the agent has to hear that
 * from the program itself.
 */
export async function readUpgradeFacts(root: string, binary: string): Promise<UpgradeFacts> {
  const facts = await readProjectFacts(root, binary);
  return { ...facts, programReadsProject: await programReadsProject(binary, root) };
}

/**
 * The version the program reports.
 *
 * The programs of the generations before the current one do not report a
 * version at all, and the console carries that as unknown instead of naming
 * a version the program never said.
 */
async function programVersion(binary: string, root: string): Promise<string> {
  const result = await runProcess(binary, ["--version"], {
    cwd: root,
    timeoutMs: 10_000,
    maxBuffer: 64 * 1024,
  });
  if (result.code !== 0) return "";
  const first = result.stdout.trim().split("\n")[0]?.trim() ?? "";
  return first === "mathc 5" ? first : "";
}

/**
 * Whether the program can read the project.
 *
 * The program is asked for the map, which it computes without running a
 * single check. A refusal means the project is written in another format,
 * and the agent has to hear that from the program itself.
 */
async function programReadsProject(binary: string, root: string): Promise<boolean> {
  const result = await runProcess(binary, ["--root", root, "map", "--json"], {
    cwd: root,
    timeoutMs: 120_000,
    maxBuffer: 16 * 1024 * 1024,
  });
  return result.code !== null && [0, 1, 3].includes(result.code);
}
