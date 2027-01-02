import type { PluginTheme } from "@getpaseo/plugin";
import type { SnapshotReady } from "../shared/contracts";
import type { Claim, ClaimState, Evidence, EvidenceRecord, MathMap, Requirement } from "../shared/domain";

/**
 * The claim of the fifth generation.
 *
 * The fifth generation carried three fields the current one does not read:
 * the kind of the claim, its phase and the moments of its review. The reader
 * of that generation drops them, exactly as the program of that generation
 * dropped them when it wrote the next format.
 */
export function claimV5(): Record<string, unknown> {
  // That generation named no risk and kept no archived claim, so the file it
  // writes carries neither.
  const { risk: _risk, archived: _archived, risks: _risks, ...rest } = claim();
  return {
    ...rest,
    kind: "invariant",
    phase: "pre-merge",
    review_on: ["docs/adr.md"],
  };
}

/** The specification of the fifth generation. */
export function specV5(claims: Record<string, unknown>[] = [claimV5()]): Record<string, unknown> {
  return {
    schema_version: 5,
    goal: map([claim()]).goal,
    uncertainty_budget: 3,
    closed_waves: [],
    claims,
  };
}

/**
 * The claim of the third generation.
 *
 * The third generation named one check per claim and wrote the text of the
 * claim as its subject. It had no source, no owner and no waiver.
 */
export function claimLegacyV3(): Record<string, unknown> {
  return {
    id: "hello",
    subject: "the command prints hello",
    scope: ["scripts/", "test/"],
    check: "sh test/check.sh",
    falsifier: "another text is accepted",
    register: "fact",
    accepted: { by: "owner", reason: "the check is enough" },
  };
}

/** The claim of the fourth generation: a tree of conditions. */
export function claimLegacyV4(): Record<string, unknown> {
  return {
    id: "hello",
    subject: "the command prints hello",
    scope: ["scripts/", "test/"],
    requirements: [{ kind: "verifier", spec: "sh test/check.sh" }],
    falsifier: "another text is accepted",
    register: "fact",
    accepted: null,
  };
}

/** The specification of the generations before the fifth. */
export function specLegacy(claims: Record<string, unknown>[] = [claimLegacyV4()]): Record<string, unknown> {
  return {
    goal: { text: "test the plugin", scope: ["scripts/"], by: "owner", at: 1_790_000_000 },
    uncertainty_budget: 3,
    claims,
  };
}

export const theme: PluginTheme = {
  colors: {
    surface0: "#101010",
    surface1: "#181818",
    surface2: "#242424",
    border: "#3a3a3a",
    foreground: "#eeeeee",
    foregroundMuted: "#aaaaaa",
    accent: "#739dff",
    accentForeground: "#ffffff",
    statusSuccess: "#4cba68",
    statusWarning: "#d9a23f",
    statusDanger: "#ef6461",
  },
};

export function claim(overrides: Partial<Claim> = {}): Claim {
  return {
    id: "hello",
    text: "the command prints hello",
    scope: ["scripts/", "test/"],
    source: null,
    owner: "owner",
    requirements: [{ kind: "verifier", spec: "sh test/check.sh" }],
    falsifier: "another text is accepted",
    register: "fact",
    control: "sed -i s/hello/broken/ scripts/hello.sh",
    waiver: null,
    // A claim of the generations before the current one named no risk and
    // was not archived, and the console carries both as they were.
    risk: null,
    archived: false,
    risks: [],
    ...overrides,
  };
}

/** The digest of the program that produced the map or the record. */
export const tool = { class: "mathc", fingerprint: "e".repeat(64) };

/**
 * The digest of an unknown program.
 *
 * A record carried over from the previous format does not know the program
 * that wrote it. The migration names the class and leaves the fingerprint
 * empty rather than inventing one.
 */
export const unknownTool = { class: "mathc", fingerprint: "" };

export function map(claims: Claim[], state: ClaimState = "holds"): MathMap {
  const verdict = claims.length === 0 ? "vacant" : state === "refuted" ? "red" : state === "holds" ? "green" : "unknown";
  return {
    schema_version: 7,
    verdict,
    exit: verdict === "green" ? 0 : verdict === "red" ? 1 : 3,
    claims: claims.length,
    archived_claims: 0,
    goal: { text: "test the plugin", scope: ["scripts/", "test/"], by: "owner", at: 1_790_000_000, reason: null },
    tool,
    states: claims.map((item) => ({
      id: item.id,
      state,
      source_changed: false,
      reason: state === "observed" ? "observed" : "current",
    })),
    uncovered: [],
    coverage: {
      active_claims: claims.length,
      archived_claims: 0,
      low: 0,
      medium: 0,
      high: claims.length,
      high_risk_open: claims.map((item) => item.id),
      claim_budget: 8,
      claim_excess: 0,
      observed: claims.filter((item) => item.risk === null).length,
      file_uncovered: 0,
      semantic_risks: [],
    },
    risk_coverage: {
      low: 0,
      medium: 0,
      high: claims.length,
      high_risk_open: claims.map((item) => item.id),
    },
    next: verdict === "green" ? "next: scope covered" : "next: check the claim",
  };
}

/**
 * The map of the generation before the current one.
 *
 * That map counts no archived claim and names no risk: the fields of the
 * current generation did not exist when it was written.
 */
export function mapV6(claims: Claim[] = [claim()], state: ClaimState = "holds"): Record<string, unknown> {
  return {
    schema_version: 6,
    verdict: claims.length === 0 ? "vacant" : state === "refuted" ? "red" : state === "holds" ? "green" : "unknown",
    exit: state === "refuted" ? 1 : state === "holds" ? 0 : 3,
    claims: claims.length,
    goal: { text: "test the plugin", scope: ["scripts/", "test/"], by: "owner", at: 1_790_000_000, reason: null },
    tool,
    states: claims.map((item) => ({ id: item.id, state, source_changed: false })),
    uncovered: [],
    next: "next: scope covered",
  };
}

export function snapshot(claims: Claim[] = [claim()], state: ClaimState = "holds"): SnapshotReady {
  return {
    status: "ready",
    workspace: { id: "workspace-1", name: "Fixture", directory: "/tmp/fixture" },
    generatedAt: "2026-11-14T00:00:00.000Z",
    binary: { path: "mathc", version: "mathc 7.3.0" },
    revision: "a".repeat(64),
    map: map(claims, state),
    claims,
    policyConfigured: false,
  };
}

export function rawEvidence(overrides: Partial<Evidence> = {}): Evidence {
  return {
    schema_version: 6,
    claim_id: "hello",
    requirement: { kind: "verifier", spec: "sh test/check.sh" },
    candidate_tree: "a".repeat(40),
    materials_digest: "a".repeat(64),
    definition_digest: "b".repeat(64),
    verifier_digest: "c".repeat(64),
    environment: { class: "local", fingerprint: "d".repeat(64) },
    tool,
    producer: { class: "process", identity: "fixture", run: "run-1" },
    independence: "fresh-context",
    outcome: "pass",
    issued_at: 1_790_000_100,
    valid_until: null,
    evidence_ref: null,
    control_reach: "subject",
    ...overrides,
  };
}

export function evidence(overrides: Partial<EvidenceRecord> = {}): EvidenceRecord {
  return {
    ...rawEvidence(),
    sequence: 0,
    requirementPaths: ["0"],
    ...overrides,
  };
}

export function nestedClaim(): Claim {
  const requirements: Requirement[] = [{
    all: [
      { kind: "verifier", spec: "sh test/a.sh" },
      { any: [{ kind: "review", spec: "owner", minimum_independence: "external" }, { kind: "verifier", spec: "sh test/b.sh" }] },
    ],
  }];
  return claim({ id: "nested", requirements, source: { kind: "madr", path: "docs/adr.md", section: "Decision", digest: "e".repeat(64), review: null } });
}

/**
 * The claim of the generation before the current one.
 *
 * That generation names the risk of a claim, says whether the claim
 * is archived and names the semantic risks of the claim.
 */
export function claimV7(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id: "hello",
    text: "the command prints hello",
    scope: ["scripts/", "test/"],
    source: null,
    owner: "owner",
    risk: "high",
    archived: false,
    requirements: [{ kind: "verifier", spec: "sh test/check.sh" }],
    falsifier: "another text is accepted",
    register: "fact",
    control: "sed -i s/hello/broken/ scripts/hello.sh",
    waiver: null,
    environment: "nix develop -c",
    risks: ["cli", "delivery"],
    ...overrides,
  };
}

/**
 * The claim of the generation before the current one, as that generation
 * writes it.
 *
 * That generation names no risk and keeps no archived claim, so the file it
 * writes carries neither: a file that carries them belongs to another
 * generation and is refused.
 */
export function claimFileV6(overrides: Partial<Claim> = {}): Record<string, unknown> {
  const { risk: _risk, archived: _archived, risks: _risks, ...rest } = claim(overrides);
  return rest;
}

/** The specification of the generation before the current one. */
export function specV6(claims: Record<string, unknown>[] = [claimFileV6()]): Record<string, unknown> {
  return {
    schema_version: 6,
    goal: { text: "test the plugin", scope: ["scripts/"], by: "owner", at: 1_790_000_000 },
    claims,
  };
}

/** The specification of the generation before the current one. */
export function specV7(claims: Record<string, unknown>[] = [claimV7()]): Record<string, unknown> {
  return {
    schema_version: 7,
    goal: { text: "test the plugin", scope: ["scripts/"], by: "owner", at: 1_790_000_000 },
    claims,
  };
}

/**
 * The map of the generation before the current one.
 *
 * That map knows the state its generation added: a claim that an
 * existing check observed without a negative control is observed and not
 * held. The map also counts the archived claims and names the risk of the
 * map.
 */
export function mapV7(claims: Record<string, unknown>[] = [claimV7()], state = "observed"): Record<string, unknown> {
  return {
    schema_version: 7,
    verdict: "unknown",
    exit: 3,
    claims: claims.length,
    archived_claims: 0,
    goal: { text: "test the plugin", scope: ["scripts/"], by: "owner", at: 1_790_000_000, reason: null },
    tool,
    states: claims.map((item) => ({ id: item.id, state, source_changed: false, reason: "observed" })),
    uncovered: [],
    coverage: {
      active_claims: claims.length,
      archived_claims: 0,
      low: 0,
      medium: 0,
      high: claims.length,
      high_risk_open: claims.map((item) => item.id),
      claim_budget: 8,
      claim_excess: 0,
      observed: claims.length,
      file_uncovered: 0,
      semantic_risks: [{ label: "cli", claims: claims.length, open: claims.length }],
    },
    risk_coverage: {
      low: 0,
      medium: 0,
      high: claims.length,
      high_risk_open: claims.map((item) => item.id),
    },
    next: "next: review the claim",
  };
}

/** The record of the generation before the current one. */
export function evidenceV7(overrides: Partial<Evidence> = {}): Evidence {
  return { ...rawEvidence(), schema_version: 7, ...overrides };
}

/**
 * The claim of the current generation.
 *
 * The eighth generation adds what a control is declared to catch, the twin
 * control that must stay invisible to the verifier, and the artifact a claim
 * may be bound to. A claim of the seventh generation carries none of them.
 */
export function claimV8(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    ...claimV7(),
    status: "active",
    catches: "the dedupe of a retry is removed",
    control_twin: "sed -i 's/log //' scripts/hello.sh",
    artifact: { path: "dist/checksums.txt", digest: "f".repeat(64) },
    ...overrides,
  };
}

/**
 * The specification of the current generation.
 *
 * The generation may bound the budget of the active map and name the roads
 * the isolated copies never write; the program owns both.
 */
export function specV8(claims: Record<string, unknown>[] = [claimV8()]): Record<string, unknown> {
  return {
    schema_version: 8,
    goal: { text: "test the plugin", scope: ["scripts/"], by: "owner", at: 1_790_000_000 },
    claims,
    claim_budget: 60,
    copy_excludes: ["node_modules/"],
  };
}

/** A hint of the map of the current generation. */
export function hint(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id: "freshness.batch",
    severity: "action",
    trigger: ["reason:materials-changed"],
    cause: "evidence bindings stopped matching the current subject or environment",
    effect: "the verdict remains unknown while stale claims cannot authorize work",
    closure: "run the changed claims only; the full battery stays before a release",
    command: "mathc run",
    claims: ["hello"],
    needs_human: false,
    ...overrides,
  };
}

/**
 * The map of the current generation.
 *
 * The eighth generation counts the waivers that cover nothing and derives
 * its hints from the evidence: a map where every claim holds carries none,
 * and a map with a stale claim carries the hint that names it.
 */
export function mapV8(
  claims: Record<string, unknown>[] = [claimV8()],
  state = "holds",
): Record<string, unknown> {
  const verdict = claims.length === 0 ? "vacant" : state === "refuted" ? "red" : state === "holds" ? "green" : "unknown";
  const open = state === "holds" ? [] : claims.map((item) => item.id);
  return {
    schema_version: 8,
    verdict,
    exit: verdict === "green" ? 0 : verdict === "red" ? 1 : 3,
    claims: claims.length,
    active_claims: claims.length,
    dormant_claims: 0,
    archived_claims: 0,
    goal: { text: "test the plugin", scope: ["scripts/"], by: "owner", at: 1_790_000_000, reason: null },
    tool,
    states: claims.map((item) => ({
      id: item.id,
      state,
      source_changed: false,
      reason: state === "holds" ? "current" : "materials-changed",
    })),
    uncovered: [],
    coverage: {
      active_claims: claims.length,
      dormant_claims: 0,
      archived_claims: 0,
      low: 0,
      medium: 0,
      high: claims.length,
      high_risk_open: open,
      claim_budget: 60,
      claim_excess: 0,
      stale_dormant_claims: 0,
      stale_waivers: 0,
      observed: 0,
      file_uncovered: 0,
      semantic_risks: [],
    },
    risk_coverage: { low: 0, medium: 0, high: claims.length, high_risk_open: open },
    hints: state === "holds" ? [] : [hint({ claims: claims.map((item) => item.id) })],
    next: verdict === "green" ? "next: scope covered" : "next: run the changed claims",
  };
}

/** The record of the current generation: it names the reach of the twin control. */
export function evidenceV8(overrides: Partial<Evidence> = {}): Evidence {
  return { ...rawEvidence(), schema_version: 8, twin_reach: "invisible", ...overrides };
}

/**
 * The map of the fifth generation.
 *
 * That map names no observer: the program of that generation did not put
 * its own digest into the map it wrote.
 */
export function mapV5(claims: Claim[] = [claim()], state: ClaimState = "holds"): Record<string, unknown> {
  const current = mapV6(claims, state);
  const { tool: _tool, ...withoutTool } = current;
  return { ...withoutTool, schema_version: 5 };
}

/**
 * The map of the fourth generation.
 *
 * That map names no observer, no reason of a state and no next step, and it
 * counts the uncovered paths instead of naming them one by one.
 */
export function mapLegacy(claims: Claim[] = [claim()]): Record<string, unknown> {
  return {
    verdict: "green",
    exit: 0,
    claims: claims.length,
    uncertainty_consumed: 0,
    uncertainty_budget: 3,
    uncovered: 1,
    uncovered_paths: ["docs/other.md"],
    goal: { text: "test the plugin", scope: ["scripts/"], by: "owner" },
    states: claims.map((item) => ({ id: item.id, state: "holds" })),
  };
}

/** The record of the fifth generation: it names no producer. */
export function evidenceV5(): Record<string, unknown> {
  const { tool: _tool, ...withoutTool } = rawEvidence();
  return { ...withoutTool, schema_version: 5 };
}

/** The record of the third generation. */
export function evidenceLegacyV3(): Record<string, unknown> {
  return {
    claim: "hello",
    outcome: "verified",
    bound_to: "a".repeat(40),
    reason: null,
    at: "1790000100",
  };
}

/** The record of the fourth generation. */
export function evidenceLegacyV4(): Record<string, unknown> {
  return {
    claim: "hello",
    kind: "verifier",
    requirement: "sh test/check.sh",
    outcome: "falsified",
    bound_to: "a".repeat(40),
    producer: "sh test/check.sh",
    reason: null,
    at_commit: "b".repeat(40),
    at: "1790000200",
    valid_until: null,
    control: "falsified",
    reach: "subject",
  };
}
