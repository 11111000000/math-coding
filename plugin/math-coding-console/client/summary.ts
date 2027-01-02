import { CLAIM_RISKS, type ClaimState, type StateReason, type Verdict } from "../shared/domain";
import type { SnapshotReady } from "../shared/schemas";
import { stateOrder } from "./vocabulary";

/**
 * The summary of the project as one glance.
 *
 * The model compresses the canonical map; it never invents a number the map
 * did not report. Every count is derived from the claims and the states the
 * snapshot already carries, so the summary is a presentation of the contract,
 * not a second version of it.
 */
export interface ReasonCount {
  reason: StateReason;
  count: number;
}

/** One claim of the summary, as the map reports it. */
export interface ClaimStateEntry {
  id: string;
  state: ClaimState;
  reason?: StateReason;
  risk: ClaimRisk | null;
  scopes: string[];
}

export type ClaimRisk = (typeof CLAIM_RISKS)[number];

/** One area of the project: a scope row of the shape layer. */
export interface ScopeSummary {
  scope: string;
  claimIds: string[];
  worst: ClaimState;
  worstReason?: StateReason;
  counts: Array<{ state: ClaimState; count: number }>;
  highRisk: string[];
  uncovered: string[];
}

export interface ProjectSummary {
  verdict: Verdict;
  activeClaims: number;
  archivedClaims: number;
  claims: ClaimStateEntry[];
  /** Claims that hold on a changed observer, or do not hold, grouped by reason. */
  attentionReasons: ReasonCount[];
  risk: { low: number; medium: number; high: number; unknown: number };
  scopes: ScopeSummary[];
  /** Uncovered paths that sit at the project root, outside any scope row. */
  uncoveredRoot: string[];
  next: string;
}

/** The change between two summaries of the same project. */
export interface SummaryDelta {
  verdictChanged: boolean;
  verdictFrom: Verdict;
  verdictTo: Verdict;
  changedClaims: Array<{ id: string; from: ClaimState; to: ClaimState }>;
  /** Claims the current snapshot reads for the first time in this session. */
  addedClaims: string[];
  /** Claims that left the active map since the previous snapshot. */
  removedClaims: string[];
  /** Claims whose named risk changed, including a risk that appeared or vanished. */
  riskChanges: Array<{ id: string; from: ClaimRisk | null; to: ClaimRisk | null }>;
  newUncovered: string[];
  /** Whether anything moved at all; a quiet line is not a movement. */
  hasMovement: boolean;
}

/**
 * The top segment of a path.
 *
 * `lib/` names one area, `lib/foo.ml` belongs to the area of `lib/`, and a
 * file at the root names itself.
 */
function scopeOf(path: string): string {
  const separator = path.indexOf("/");
  return separator === -1 ? path : path.slice(0, separator + 1);
}

function worstState(entries: ClaimStateEntry[]): ClaimState | undefined {
  return entries.reduce<ClaimState | undefined>(
    (worst, entry) => (worst === undefined || stateOrder(entry.state) < stateOrder(worst) ? entry.state : worst),
    undefined,
  );
}

/**
 * The reasons that deserve the first glance.
 *
 * A claim that holds on a changed observer is not a failure, but it is not
 * the ordinary current hold either, so its reason stays visible in the
 * summary. A claim that does not hold names its own reason. The order keeps
 * the most severe reason first, so the caller never has to sort again.
 */
const ATTENTION_STATES: ReadonlySet<ClaimState> = new Set(["refuted", "outdated", "inconclusive", "never-checked", "not-checkable", "waived", "accepted-by-a-person"]);

function reasonSeverity(reason: StateReason): number {
  switch (reason) {
    case "refuted": return 0;
    case "source-changed": return 1;
    case "materials-changed": return 2;
    case "verifier-changed": return 3;
    case "definition-changed": return 4;
    case "environment-changed": return 5;
    case "expired": return 6;
    case "not-run": return 7;
    case "inconclusive": return 8;
    case "infrastructure-error": return 9;
    case "copy-failed": return 10;
    case "waived": return 11;
    case "tool-changed": return 12;
    case "never-checked": return 13;
    case "not-checkable": return 14;
    case "observed": return 15;
    case "current": return 16;
  }
}

export function buildProjectSummary(snapshot: SnapshotReady): ProjectSummary {
  const states = new Map(snapshot.map.states.map((state) => [state.id, state]));
  const claims: ClaimStateEntry[] = snapshot.claims.map((claim) => ({
    id: claim.id,
    state: states.get(claim.id)?.state ?? "never-checked",
    reason: states.get(claim.id)?.reason,
    risk: claim.risk ?? null,
    scopes: claim.scope.map(scopeOf),
  }));
  const byId = new Map(claims.map((claim) => [claim.id, claim]));

  const attentionReasons = new Map<StateReason, number>();
  for (const claim of claims) {
    const reason = claim.reason ?? (claim.state === "never-checked" ? "never-checked" : "current");
    if (ATTENTION_STATES.has(claim.state) || (claim.state === "holds" && reason !== "current") || claim.state === "observed") {
      attentionReasons.set(reason, (attentionReasons.get(reason) ?? 0) + 1);
    }
  }

  const scopeNames = new Set<string>();
  for (const claim of snapshot.claims) {
    for (const path of claim.scope) scopeNames.add(scopeOf(path));
  }
  for (const path of snapshot.map.uncovered) scopeNames.add(scopeOf(path));

  const scopes: ScopeSummary[] = [...scopeNames].sort((a, b) => a.localeCompare(b)).map((scope) => {
    const members = snapshot.claims
      .filter((claim) => claim.scope.some((path) => scopeOf(path) === scope))
      .map((claim) => byId.get(claim.id))
      .filter((claim): claim is ClaimStateEntry => claim !== undefined);
    const counts = new Map<ClaimState, number>();
    for (const member of members) counts.set(member.state, (counts.get(member.state) ?? 0) + 1);
    const worst = worstState(members) ?? "never-checked";
    const worstReason = members.find((member) => member.state === worst)?.reason;
    return {
      scope,
      claimIds: members.map((member) => member.id),
      worst,
      worstReason,
      counts: [...counts.entries()].map(([state, count]) => ({ state, count })).sort((a, b) => stateOrder(a.state) - stateOrder(b.state)),
      highRisk: members.filter((member) => member.risk === "high").map((member) => member.id),
      uncovered: snapshot.map.uncovered.filter((path) => scopeOf(path) === scope).sort(),
    };
  });

  const risk = { low: 0, medium: 0, high: 0, unknown: 0 };
  for (const claim of claims) {
    if (claim.risk === "low") risk.low += 1;
    else if (claim.risk === "medium") risk.medium += 1;
    else if (claim.risk === "high") risk.high += 1;
    else risk.unknown += 1;
  }

  return {
    verdict: snapshot.map.verdict,
    activeClaims: snapshot.map.claims,
    archivedClaims: snapshot.map.archived_claims ?? 0,
    claims,
    attentionReasons: [...attentionReasons.entries()]
      .map(([reason, count]) => ({ reason, count }))
      .sort((a, b) => reasonSeverity(a.reason) - reasonSeverity(b.reason)),
    risk,
    scopes,
    uncoveredRoot: snapshot.map.uncovered.filter((path) => !path.includes("/")).sort(),
    next: snapshot.map.next,
  };
}

/**
 * The movement between two summaries.
 *
 * The delta names the claims whose state changed, the claims that entered or
 * left the map, the risks that changed and the paths that became uncovered.
 * It never says why: the reason belongs to the claim, and the summary of the
 * current snapshot already carries it.
 */
export function summarizeDelta(previous: ProjectSummary, current: ProjectSummary): SummaryDelta {
  const before = new Map(previous.claims.map((claim) => [claim.id, claim]));
  const after = new Map(current.claims.map((claim) => [claim.id, claim]));
  const changedClaims = current.claims
    .filter((claim) => before.has(claim.id) && before.get(claim.id)?.state !== claim.state)
    .map((claim) => ({ id: claim.id, from: before.get(claim.id)?.state ?? "never-checked", to: claim.state }));
  const addedClaims = current.claims
    .filter((claim) => !before.has(claim.id))
    .map((claim) => claim.id);
  const removedClaims = previous.claims
    .filter((claim) => !after.has(claim.id))
    .map((claim) => claim.id);
  const riskChanges = current.claims
    .filter((claim) => before.get(claim.id) !== undefined && before.get(claim.id)?.risk !== claim.risk)
    .map((claim) => ({ id: claim.id, from: before.get(claim.id)?.risk ?? null, to: claim.risk }));
  const uncoveredBefore = new Set(previous.scopes.flatMap((scope) => scope.uncovered).concat(previous.uncoveredRoot));
  const newUncovered = current.scopes
    .flatMap((scope) => scope.uncovered)
    .concat(current.uncoveredRoot)
    .filter((path) => !uncoveredBefore.has(path));
  const verdictChanged = previous.verdict !== current.verdict;
  return {
    verdictChanged,
    verdictFrom: previous.verdict,
    verdictTo: current.verdict,
    changedClaims,
    addedClaims,
    removedClaims,
    riskChanges,
    newUncovered,
    hasMovement: verdictChanged
      || changedClaims.length > 0
      || addedClaims.length > 0
      || removedClaims.length > 0
      || riskChanges.length > 0
      || newUncovered.length > 0,
  };
}

/**
 * The memory of one visit, as the preferences of the host carry it.
 *
 * It keeps what the movement card needs — the states, the risks and the
 * uncovered paths the human saw — and nothing else. It is not a smaller map:
 * it is the note the visitor leaves for their own next visit.
 */
export interface VisitMemory {
  revision: string;
  at: number;
  verdict: Verdict;
  states: Record<string, { state: ClaimState; risk: ClaimRisk | null }>;
  uncovered: string[];
}

/** The note the console writes at the end of a visit. */
export function visitMemoryOf(summary: ProjectSummary, revision: string, at: number): VisitMemory {
  const states: VisitMemory["states"] = {};
  for (const claim of summary.claims) states[claim.id] = { state: claim.state, risk: claim.risk };
  return {
    revision,
    at,
    verdict: summary.verdict,
    states,
    uncovered: [...new Set(summary.scopes.flatMap((scope) => scope.uncovered).concat(summary.uncoveredRoot))],
  };
}

/**
 * The previous, rebuilt from the note of the last visit.
 *
 * The rebuilt summary is honest about its narrowness: it carries the states,
 * risks and uncovered paths the note kept, and leaves the rest empty, because
 * the movement card compares exactly these three and no more.
 */
export function buildVisitSummary(memory: VisitMemory): ProjectSummary {
  const claims: ClaimStateEntry[] = Object.entries(memory.states).map(([id, entry]) => ({
    id,
    state: entry.state,
    risk: entry.risk,
    scopes: [],
  }));
  return {
    verdict: memory.verdict,
    activeClaims: claims.length,
    archivedClaims: 0,
    claims,
    attentionReasons: [],
    risk: { low: 0, medium: 0, high: 0, unknown: 0 },
    scopes: [],
    uncoveredRoot: memory.uncovered,
    next: "",
  };
}
