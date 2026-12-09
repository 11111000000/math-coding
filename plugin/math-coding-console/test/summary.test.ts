import assert from "node:assert/strict";
import { test } from "node:test";
import { buildProjectSummary, buildVisitSummary, summarizeDelta, visitMemoryOf } from "../client/summary";
import { claim, snapshot } from "./fixtures";

function stateSnapshot() {
  const claims = [
    claim({ id: "fresh", scope: ["lib/"], risk: "low" }),
    claim({ id: "tool", scope: ["lib/"], risk: "high" }),
    claim({ id: "stale", scope: ["bin/"], risk: "medium" }),
  ];
  const data = snapshot(claims);
  data.map.claims = 3;
  data.map.verdict = "unknown";
  data.map.exit = 3;
  data.map.uncovered = ["bin/uncovered.ml", "README.md"];
  data.map.states = [
    { id: "fresh", state: "holds", source_changed: false, reason: "current" },
    { id: "tool", state: "holds", source_changed: false, reason: "tool-changed" },
    { id: "stale", state: "outdated", source_changed: false, reason: "materials-changed" },
  ];
  return data;
}

test("the summary counts reasons without inventing a fresh green", () => {
  const summary = buildProjectSummary(stateSnapshot());
  assert.equal(summary.verdict, "unknown");
  assert.deepEqual(summary.attentionReasons, [
    { reason: "materials-changed", count: 1 },
    { reason: "tool-changed", count: 1 },
  ]);
  assert.deepEqual(summary.risk, { low: 1, medium: 1, high: 1, unknown: 0 });
});

test("the summary groups scopes and keeps uncovered visible as holes", () => {
  const summary = buildProjectSummary(stateSnapshot());
  const lib = summary.scopes.find((scope) => scope.scope === "lib/");
  const bin = summary.scopes.find((scope) => scope.scope === "bin/");
  assert.deepEqual(lib?.claimIds, ["fresh", "tool"]);
  assert.equal(lib?.worst, "holds");
  assert.deepEqual(lib?.counts, [{ state: "holds", count: 2 }]);
  assert.deepEqual(lib?.highRisk, ["tool"]);
  assert.equal(bin?.worst, "outdated");
  assert.deepEqual(bin?.uncovered, ["bin/uncovered.ml"]);
  assert.deepEqual(summary.uncoveredRoot, ["README.md"]);
});

test("a claim absent from the map states is never-checked, not guessed", () => {
  const data = snapshot([claim({ id: "absent", scope: ["lib/"] })]);
  data.map.states = [];
  const summary = buildProjectSummary(data);
  assert.equal(summary.claims[0]?.state, "never-checked");
  assert.deepEqual(summary.attentionReasons, [{ reason: "never-checked", count: 1 }]);
});

test("a claim of an older generation without risk is counted as unknown", () => {
  const summary = buildProjectSummary(snapshot([claim({ id: "legacy", risk: null })]));
  assert.deepEqual(summary.risk, { low: 0, medium: 0, high: 0, unknown: 1 });
});

test("the delta names movement, never a cause", () => {
  const previous = buildProjectSummary(stateSnapshot());
  const currentData = stateSnapshot();
  currentData.map.verdict = "green";
  currentData.map.exit = 0;
  currentData.map.uncovered = ["bin/uncovered.ml", "README.md", "lib/new-gap.ml"];
  currentData.map.states = [
    { id: "fresh", state: "holds", source_changed: false, reason: "current" },
    { id: "tool", state: "holds", source_changed: false, reason: "current" },
    { id: "stale", state: "holds", source_changed: false, reason: "current" },
  ];
  const current = buildProjectSummary(currentData);
  const delta = summarizeDelta(previous, current);
  assert.equal(delta.verdictChanged, true);
  assert.deepEqual(delta.changedClaims.map((item) => item.id), ["stale"]);
  assert.deepEqual(delta.changedClaims[0], { id: "stale", from: "outdated", to: "holds" });
  assert.deepEqual(delta.newUncovered, ["lib/new-gap.ml"]);
});

test("the delta names claims that joined, left or changed risk", () => {
  const previousData = stateSnapshot();
  previousData.claims = [
    claim({ id: "fresh", scope: ["lib/"], risk: "low" }),
    claim({ id: "tool", scope: ["lib/"], risk: "high" }),
    claim({ id: "stale", scope: ["bin/"], risk: "medium" }),
    claim({ id: "leaving", scope: ["lib/"], risk: "low" }),
  ];
  previousData.map.claims = 4;
  previousData.map.states = [
    { id: "fresh", state: "holds", source_changed: false, reason: "current" },
    { id: "tool", state: "holds", source_changed: false, reason: "tool-changed" },
    { id: "stale", state: "outdated", source_changed: false, reason: "materials-changed" },
    { id: "leaving", state: "holds", source_changed: false, reason: "current" },
  ];
  const previous = buildProjectSummary(previousData);
  const currentData = stateSnapshot();
  currentData.claims = [
    claim({ id: "fresh", scope: ["lib/"], risk: "high" }),
    claim({ id: "tool", scope: ["lib/"], risk: "high" }),
    claim({ id: "stale", scope: ["bin/"], risk: "medium" }),
    claim({ id: "joining", scope: ["lib/"], risk: "low" }),
  ];
  currentData.map.claims = 4;
  currentData.map.states = [
    { id: "fresh", state: "holds", source_changed: false, reason: "current" },
    { id: "tool", state: "holds", source_changed: false, reason: "current" },
    { id: "stale", state: "outdated", source_changed: false, reason: "materials-changed" },
    { id: "joining", state: "never-checked", source_changed: false },
  ];
  const current = buildProjectSummary(currentData);
  const delta = summarizeDelta(previous, current);
  assert.deepEqual(delta.addedClaims, ["joining"]);
  assert.deepEqual(delta.removedClaims, ["leaving"]);
  assert.deepEqual(delta.riskChanges, [{ id: "fresh", from: "low", to: "high" }]);
  assert.equal(delta.hasMovement, true);
});

test("a quiet comparison is not a movement", () => {
  const summary = buildProjectSummary(stateSnapshot());
  const delta = summarizeDelta(summary, buildProjectSummary(stateSnapshot()));
  assert.equal(delta.verdictChanged, false);
  assert.deepEqual(delta.changedClaims, []);
  assert.deepEqual(delta.riskChanges, []);
  assert.deepEqual(delta.addedClaims, []);
  assert.deepEqual(delta.removedClaims, []);
  assert.deepEqual(delta.newUncovered, []);
  assert.equal(delta.hasMovement, false);
});

test("the memory of a visit rebuilds enough of the previous for the movement card", () => {
  const summary = buildProjectSummary(stateSnapshot());
  const memory = visitMemoryOf(summary, "a".repeat(64), 1_000);
  assert.equal(memory.verdict, "unknown");
  assert.deepEqual(memory.uncovered.sort(), ["README.md", "bin/uncovered.ml"]);
  const currentData = stateSnapshot();
  currentData.map.states = [
    { id: "fresh", state: "holds", source_changed: false, reason: "current" },
    { id: "tool", state: "holds", source_changed: false, reason: "current" },
    { id: "stale", state: "holds", source_changed: false, reason: "current" },
  ];
  const current = buildProjectSummary(currentData);
  const delta = summarizeDelta(buildVisitSummary(memory), current);
  assert.deepEqual(delta.changedClaims.map((item) => item.id), ["stale"]);
  assert.equal(delta.hasMovement, true);
});
