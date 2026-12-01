import assert from "node:assert/strict";
import { test } from "node:test";
import { buildAttentionModel } from "../client/attention";
import { buildHumanQueue } from "../client/human-queue";
import { humanActionArgv, humanActionCommand, humanActions } from "../shared/human-actions";
import type { Claim } from "../shared/domain";
import { claim, snapshot } from "./fixtures";

/**
 * A map that says the active claims exceed the budget of the project.
 *
 * The numbers are the map's own: the console never counts the claims
 * itself, and a queue that counted them would answer a question the map
 * answers.
 */
function overflowing(claims: Claim[], excess: number, state: "holds" | "refuted" = "holds") {
  const result = snapshot(claims, state);
  result.map.coverage = { ...result.map.coverage!, claim_budget: 8, claim_excess: excess };
  return result;
}

function queueOf(claims: Claim[], excess: number, state: "holds" | "refuted" = "holds") {
  const ready = overflowing(claims, excess, state);
  const attention = buildAttentionModel(ready, 1_000);
  return buildHumanQueue(ready, attention, []);
}

/**
 * The steps the program may be asked for on the same map.
 *
 * The server looks the step up in this list before it runs it, so a step the
 * console draws and a step the program accepts are the same step.
 */
function actionsOf(claims: Claim[], excess: number, state: "holds" | "refuted" = "holds") {
  const ready = overflowing(claims, excess, state);
  return humanActions(
    {
      claims: ready.claims,
      states: ready.map.states,
      policyConfigured: false,
      coverage: { claim_budget: 8, claim_excess: excess },
    },
    1_000,
  );
}

test("the map names the overflow and the queue offers the claims that hold", () => {
  const queue = queueOf([claim({ id: "settled", risk: "medium" })], 1);
  assert.equal(queue.retirement.excess, 1);
  assert.equal(queue.retirement.budget, 8);
  assert.equal(queue.retirement.candidates.length, 1);
  assert.equal(queue.retirement.candidates[0]?.claimId, "settled");
  assert.equal(queue.retirement.candidates[0]?.expectation, "the command prints hello");
});

test("a claim that does not hold is not a candidate for retirement", () => {
  const queue = queueOf([claim({ id: "broken" })], 1, "refuted");
  assert.equal(queue.retirement.candidates.length, 0);
});

test("a map within its budget offers nothing to retire", () => {
  const queue = queueOf([claim({ id: "settled" })], 0);
  assert.equal(queue.retirement.excess, 0);
  assert.equal(queue.retirement.candidates.length, 0);
});

test("the step of the retirement is a call of the program", () => {
  const step = actionsOf([claim({ id: "settled" })], 1).find((action) => action.kind === "archive");
  assert.equal(step?.kind, "archive");
  assert.equal(step?.claimId, "settled");
  const argv = humanActionArgv(step!, {
    by: "owner",
    reason: "the change was accepted",
    outcome: "",
    validForDays: "",
    recovery: "",
  });
  assert.deepEqual(argv, ["archive", "settled", "--by", "owner", "--reason", "the change was accepted"]);
  assert.equal(humanActionCommand(argv), "mathc archive settled --by owner --reason 'the change was accepted'");
});

test("the step of the retirement asks for the owner and the reason", () => {
  const step = actionsOf([claim({ id: "settled" })], 1).find((action) => action.kind === "archive");
  const fields = step?.fields.map((field) => field.name) ?? [];
  assert.deepEqual(fields, ["by", "reason"]);
});

test("a map within its budget offers no step of retirement", () => {
  const steps = actionsOf([claim({ id: "settled" })], 0);
  assert.equal(steps.filter((action) => action.kind === "archive").length, 0);
});

test("a claim that does not hold is offered no step of retirement", () => {
  const steps = actionsOf([claim({ id: "broken" })], 1, "refuted");
  assert.equal(steps.filter((action) => action.kind === "archive").length, 0);
});

test("a claim of a lower risk is read before a claim of a higher risk", () => {
  const queue = queueOf(
    [claim({ id: "high", risk: "high" }), claim({ id: "medium", risk: "medium" })],
    2,
  );
  assert.deepEqual(queue.retirement.candidates.map((candidate) => candidate.claimId), ["medium", "high"]);
});
