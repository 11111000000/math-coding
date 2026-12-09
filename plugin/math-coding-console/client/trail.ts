import type { EvidenceOutcome, EvidenceRecord } from "../shared/domain";

/**
 * The freshness of one claim, read from the trail.
 *
 * The horizon is the earliest declared expiry among the newest record of
 * every requirement of the claim. A claim whose newest records declare no
 * expiry does not get an invented date: its horizon stays unknown, and the
 * interface says so instead of counting days that nobody promised.
 */
export interface ClaimFreshness {
  claimId: string;
  latestAt: number;
  horizon: number | null;
}

/** One run of the checks, as the trail remembers it. */
export interface RunSummary {
  run: string;
  at: number;
  /** The worst outcome of the run: one failed claim fails the run. */
  outcome: EvidenceOutcome;
  records: number;
}

/** The worst outcome first; a run is as weak as its weakest record. */
const OUTCOME_SEVERITY: EvidenceOutcome[] = ["fail", "inconclusive", "infrastructure-error", "not-run", "pass"];

function worstOutcome(a: EvidenceOutcome, b: EvidenceOutcome): EvidenceOutcome {
  return OUTCOME_SEVERITY.indexOf(a) <= OUTCOME_SEVERITY.indexOf(b) ? a : b;
}

/**
 * The freshness horizon of every claim.
 *
 * The newest record of every requirement of the claim is found first; the
 * horizon is the earliest of their declared expiries. Records without a
 * declared expiry do not shorten the horizon and do not invent one.
 */
export function claimFreshness(records: EvidenceRecord[], now: number): Map<string, ClaimFreshness> {
  const latestByClaimRequirement = new Map<string, Map<string, EvidenceRecord>>();
  for (const record of records) {
    const byRequirement = latestByClaimRequirement.get(record.claim_id) ?? new Map<string, EvidenceRecord>();
    const key = record.requirementPaths.filter((path) => path !== null).join(">") || "0";
    const current = byRequirement.get(key);
    if (current === undefined || record.issued_at > current.issued_at) {
      byRequirement.set(key, record);
    }
    latestByClaimRequirement.set(record.claim_id, byRequirement);
  }
  const result = new Map<string, ClaimFreshness>();
  for (const [claimId, byRequirement] of latestByClaimRequirement) {
    const newest = [...byRequirement.values()];
    const latestAt = Math.max(...newest.map((record) => record.issued_at));
    const horizons = newest.map((record) => record.valid_until).filter((value): value is number => value !== null);
    result.set(claimId, {
      claimId,
      latestAt,
      horizon: horizons.length > 0 ? Math.min(...horizons) : null,
    });
  }
  return result;
}

/**
 * The runs of the checks, oldest first, the newest last.
 *
 * A run is named by its producer identity in the trail; its moment is the
 * newest record it produced, and its outcome is the worst outcome it carries.
 * Runs whose records fell outside the given window are simply absent: the
 * timeline shows the trail it was given, never a history it did not read.
 */
export function runHistory(records: EvidenceRecord[], limit = 20): RunSummary[] {
  const byRun = new Map<string, RunSummary>();
  for (const record of records) {
    if (record.producer.run === null) continue;
    const run = record.producer.run;
    const current = byRun.get(run);
    if (current === undefined) {
      byRun.set(run, { run, at: record.issued_at, outcome: record.outcome, records: 1 });
      continue;
    }
    current.records += 1;
    current.at = Math.max(current.at, record.issued_at);
    current.outcome = worstOutcome(current.outcome, record.outcome);
  }
  return [...byRun.values()].sort((a, b) => a.at - b.at).slice(-limit);
}

/** The days left before the horizon, rounded down; negative means expired. */
export function daysLeft(horizon: number, now: number): number {
  return Math.floor((horizon - now) / 86400);
}

/** The tone of the horizon: expired is bad, three days are a warning. */
export function freshnessTone(horizon: number | null, now: number): "good" | "warn" | "bad" | null {
  if (horizon === null) return null;
  const days = daysLeft(horizon, now);
  if (days < 0) return "bad";
  if (days <= 3) return "warn";
  return "good";
}
