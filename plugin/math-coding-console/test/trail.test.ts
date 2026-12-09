import assert from "node:assert/strict";
import { test } from "node:test";
import { claimFreshness, daysLeft, freshnessTone, runHistory } from "../client/trail";
import { evidence } from "./fixtures";

const DAY = 86_400;
const now = 1_800_000_000;

function record(overrides: Parameters<typeof evidence>[0]) {
  return evidence(overrides);
}

test("the horizon is the earliest declared expiry of the newest evidence per requirement", () => {
  const records = [
    record({ claim_id: "a", requirementPaths: ["0"], issued_at: now - 2 * DAY, valid_until: now + 5 * DAY }),
    record({ claim_id: "a", requirementPaths: ["0"], issued_at: now - DAY, valid_until: now + 10 * DAY }),
    record({ claim_id: "a", requirementPaths: ["1"], issued_at: now - DAY, valid_until: now + 2 * DAY }),
  ];
  const map = claimFreshness(records, now);
  const fresh = map.get("a");
  assert.ok(fresh, "the claim without freshness is absent");
  assert.equal(fresh.latestAt, now - DAY);
  assert.equal(fresh.horizon, now + 2 * DAY);
});

test("records without a declared expiry invent no horizon", () => {
  const records = [record({ claim_id: "a", requirementPaths: ["0"], valid_until: null })];
  const fresh = claimFreshness(records, now).get("a");
  assert.ok(fresh);
  assert.equal(fresh.horizon, null);
  assert.equal(freshnessTone(fresh.horizon, now), null);
});

test("the tone counts the days: expired is bad, three days warn, the rest good", () => {
  assert.equal(freshnessTone(now - DAY, now), "bad");
  assert.equal(freshnessTone(now + 2 * DAY, now), "warn");
  assert.equal(freshnessTone(now + 30 * DAY, now), "good");
  assert.equal(daysLeft(now + 2 * DAY + 3600, now), 2);
});

test("a run is as weak as its weakest record, oldest first", () => {
  const records = [
    record({ producer: { class: "mathc", identity: "fixture", run: "run-1" }, issued_at: 100, outcome: "pass" }),
    record({ producer: { class: "mathc", identity: "fixture", run: "run-1" }, issued_at: 200, outcome: "fail" }),
    record({ producer: { class: "mathc", identity: "fixture", run: "run-2" }, issued_at: 300, outcome: "pass" }),
    record({ producer: { class: "mathc", identity: "fixture", run: null }, issued_at: 400, outcome: "pass" }),
  ];
  const runs = runHistory(records);
  assert.deepEqual(runs.map((run) => run.run), ["run-1", "run-2"]);
  assert.equal(runs[0]?.outcome, "fail");
  assert.equal(runs[0]?.records, 2);
  assert.equal(runs[1]?.outcome, "pass");
});
