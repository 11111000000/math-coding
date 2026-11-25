import type { Generation } from "./domain";
import { generationName } from "./schema";

/**
 * The brief of the agent that upgrades a project.
 *
 * The console does not upgrade anything: it reads the project, names the
 * generation it is written in and hands the facts to an agent. The agent
 * drives the program, the program performs the move of the format, and the
 * human decides whether the result lands.
 *
 * The brief is written in English and is self-contained: the agent reads it
 * and works without the skill of the method being installed. The skill holds
 * the longer protocol, and the brief names it.
 */

/** What the console knows about the project it offers to upgrade. */
export interface UpgradeFacts {
  /** The generation the project is written in. */
  generation: Generation;
  /** The generation the console reads as the current one. */
  current: Generation;
  /** The root of the project. */
  root: string;
  /** The program the console reads the project with. */
  binary: string;
  /** The version the program reports, or the empty string when it reports none. */
  binaryVersion: string;
  /** The aim of the project, when it has one. */
  goal: string | null;
  /** The owner of the aim. */
  goalOwner: string | null;
  /** The number of claims of the project. */
  claims: number;
  /** The ids of the claims, so the agent knows what it carries over. */
  claimIds: string[];
  /** The paths of the scope of the aim. */
  goalScope: string[];
  /** Whether the program of the project can read the project. */
  programReadsProject: boolean;
}

/** The title of the agent that upgrades the project. */
export function upgradeTitle(facts: UpgradeFacts): string {
  return `Upgrade the project from ${generationName(facts.generation)} to ${generationName(facts.current)}`;
}

/**
 * The brief the agent receives.
 *
 * The facts come from the project and from the program. The order of the
 * steps is the order of the method: the program of the current line comes
 * first, then the move of the format, then the observations again, then the
 * page for agents. The rules at the end are the rules of the method, and the
 * agent is told not to work around a refusal of the program.
 */
export function upgradeBrief(facts: UpgradeFacts): string {
  const lines: string[] = [];
  lines.push(`Upgrade this project to the current Math Coding schema (${generationName(facts.current)}).`);
  lines.push("");
  lines.push("WHAT THE PROJECT IS");
  lines.push(`- Schema generation: ${generationName(facts.generation)} (the project is written in the format of that generation)`);
  lines.push(`- Project root: ${facts.root}`);
  lines.push(`- Program the console reads the project with: ${facts.binary}${facts.binaryVersion === "" ? " (it reports no version)" : ` (reports "${facts.binaryVersion}")`}`);
  lines.push(`- Aim: ${facts.goal ?? "no aim is declared"}${facts.goalOwner === null ? "" : ` (owner ${facts.goalOwner})`}`);
  lines.push(`- Scope of the aim: ${facts.goalScope.length > 0 ? facts.goalScope.join(", ") : "none"}`);
  lines.push(`- Claims: ${facts.claims}${facts.claimIds.length > 0 ? ` (${facts.claimIds.join(", ")})` : ""}`);
  lines.push(`- The program can read the project: ${facts.programReadsProject ? "yes" : "no, it refuses it"}`);
  lines.push("");
  lines.push("WHAT TO DO, IN THIS ORDER");
  lines.push("1. The program of the current line must be in place BEFORE the format moves. A program of an earlier line cannot read a specification of the current format, and the gate of the project falls on it. Check the program you will use (`mathc --version`) and put the current one in place first; the release of the method and its ritual say how.");
  lines.push("2. Move the format with the program, never by hand: `mathc migrate`. It reads the previous version and writes the current one, moves the journals into the place of the current generation and rewrites the block for agents. Editing spec.json or a journal yourself is a second implementation of the method, and it is refused here.");
  if (facts.generation < 5) {
    lines.push("   - This project is of a generation the program has no migrator for. Read its spec.json, rebuild it through the program's own verbs (`mathc goal`, `mathc add`), and say in the report which fields of the old claims could not be carried over. The old claims name their text as `subject`, one check per claim or a tree of conditions, and an acceptance of a person; the current claim names its text, a tree of conditions, an owner, a control and a waiver.");
  }
  lines.push("3. The observations of the previous format do not carry over: the move changes what a claim is, so every record of the old journal is stale. Run the checks again (`mathc run`) and deal with what fails. A check that fails after the move is a fact about the project, not noise: fix it or report it.");
  lines.push("4. Refresh the page for agents: `mathc install` rewrites only the marked block of AGENTS.md.");
  lines.push("5. Work on a branch and commit the change; do not merge it yourself. The move changes the contract of the project, and the human decides whether it lands.");
  lines.push("");
  lines.push("WHAT DONE MEANS");
  lines.push("- `mathc --root . map` names a green verdict, or names exactly the claims that still need a person.");
  lines.push("- Every claim of the previous generation is either carried over or named in the report as not carried over.");
  lines.push("- The block for agents in AGENTS.md names the current generation, and the claim count of the project is the one of the block.");
  lines.push("");
  lines.push("RULES");
  lines.push("- The program performs the steps. Do not write the specification or the journal by hand.");
  lines.push("- Do not invent a verdict, a state or a reason: they come from `mathc map --json`.");
  lines.push("- If the program refuses, report what it said and stop. Do not work around a refusal.");
  lines.push("- The journals live outside the version control, so the observations of the main checkout are produced by the run of the main checkout, after the branch lands.");
  lines.push("");
  lines.push("The longer protocol of the method lives in the skill: skills/math-coding/references/UPGRADE.md. The steps above are the whole of it.");
  return lines.join("\n");
}

/**
 * The branch the agent works on.
 *
 * The name says what the branch does and which generations it bridges, so a
 * human reading the list of branches knows what it is without opening it.
 */
export function upgradeBranch(facts: UpgradeFacts): string {
  return `chore/upgrade-schema-${generationName(facts.generation)}-to-${generationName(facts.current)}`;
}
