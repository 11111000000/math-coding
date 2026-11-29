import assert from "node:assert/strict";
import { test } from "node:test";
import { journalPath, readEvidence, readMap, readSpec } from "../shared/schema";
import {
  claim,
  claimLegacyV3,
  claimLegacyV4,
  claimV5,
  claimV7,
  evidenceLegacyV3,
  evidenceLegacyV4,
  evidenceV5,
  evidenceV7,
  map,
  mapLegacy,
  mapV5,
  mapV6,
  mapV7,
  rawEvidence,
  specLegacy,
  specV5,
  specV6,
  specV7,
} from "./fixtures";

/**
 * The console reads the generations that exist.
 *
 * A project on disk is written in the schema of its own generation. The
 * console reads the current generation and the ones before it, so a project
 * of a previous line is shown instead of being refused. Every reader is
 * strict about the format it reads: a field of another generation is an
 * error, not silence.
 */

test("the specification of the current generation is read", () => {
  const read = readSpec(specV7());
  assert.equal(read.generation, 7);
  assert.equal(read.value.claims.length, 1);
  assert.equal(read.value.claims[0]?.id, "hello");
  // The current generation names the risk of a claim, and the console keeps
  // that name.
  assert.equal(read.value.claims[0]?.risk, "high");
  assert.equal(read.value.claims[0]?.archived, false);
  assert.deepEqual(read.value.claims[0]?.risks, ["cli", "delivery"]);
});

test("the specification of the generation before the current one keeps an unknown risk", () => {
  const read = readSpec(specV6());
  assert.equal(read.generation, 6);
  // That generation named no risk, so the console carries the risk as
  // unknown and does not choose a level for the claim.
  assert.equal(read.value.claims[0]?.risk, null);
  assert.equal(read.value.claims[0]?.archived, false);
  assert.deepEqual(read.value.claims[0]?.risks, []);
});

test("the specification of the fifth generation is read and its dead fields are dropped", () => {
  const read = readSpec(specV5());
  assert.equal(read.generation, 5);
  assert.equal(read.value.claims.length, 1);
  const claim5 = read.value.claims[0];
  assert.equal(claim5?.text, "the command prints hello");
  assert.deepEqual(claim5?.requirements, [{ kind: "verifier", spec: "sh test/check.sh" }]);
  assert.equal("kind" in (claim5 ?? {}), false);
  assert.equal("phase" in (claim5 ?? {}), false);
  assert.equal("review_on" in (claim5 ?? {}), false);
});

test("the specification of the third generation is read as the claim it declared", () => {
  const read = readSpec(specLegacy([claimLegacyV3()]));
  assert.equal(read.generation, 3);
  const claim3 = read.value.claims[0];
  assert.equal(claim3?.text, "the command prints hello");
  assert.deepEqual(claim3?.requirements, [{ kind: "verifier", spec: "sh test/check.sh" }]);
  // The only person that generation named for a claim is the person who
  // accepted it.
  assert.equal(claim3?.owner, "owner");
  assert.equal(claim3?.source, null);
  assert.equal(claim3?.waiver, null);
});

test("the specification of the fourth generation is read as a tree of conditions", () => {
  const read = readSpec(specLegacy([claimLegacyV4()]));
  assert.equal(read.generation, 4);
  assert.deepEqual(read.value.claims[0]?.requirements, [{ kind: "verifier", spec: "sh test/check.sh" }]);
});

test("a specification of the generations before the fifth without claims is the fourth", () => {
  const read = readSpec(specLegacy([]));
  assert.equal(read.generation, 4);
  assert.deepEqual(read.value.claims, []);
});

test("a specification of a generation the console does not know is refused", () => {
  assert.throws(() => readSpec({ schema_version: 8, goal: null, claims: [] }), /unsupported schema_version 8/);
  assert.throws(() => readSpec({ schema_version: 2, goal: null, claims: [] }), /unsupported schema_version 2/);
});

test("a field of another generation is refused in the claim of every generation", () => {
  // The risk belongs to the current generation: a specification of the
  // generation before it that carries a risk is refused instead of read.
  assert.throws(() => readSpec({ schema_version: 6, goal: null, claims: [claimV7()] }), /validation/);
  assert.throws(() => readSpec({ schema_version: 7, goal: null, claims: [{ ...claimV7(), kind: "acceptance" }] }), /validation/);
  assert.throws(() => readSpec({ schema_version: 7, goal: null, claims: [{ ...claimV7(), phase: "pre-merge" }] }), /validation/);
});

test("a field of another generation is refused instead of ignored", () => {
  assert.throws(() => readSpec({ schema_version: 6, goal: null, claims: [], uncertainty_budget: 3 }), /validation/);
  assert.throws(() => readSpec({ schema_version: 5, goal: null, claims: [claim()], kind: "invariant" }), /validation/);
  assert.throws(() => readSpec({ ...specLegacy(), surprise: true }), /validation/);
});

test("the map of the current generation is read with the observer it names", () => {
  const read = readMap(map([claim()]));
  assert.equal(read.generation, 7);
  assert.equal(read.value.tool.class, "mathc");
  assert.equal(read.value.tool.fingerprint.length, 64);
  // The current generation counts the archived claims and names the risk.
  assert.equal(read.value.archived_claims, 0);
  assert.equal(read.value.coverage?.high, 1);
  assert.deepEqual(read.value.risk_coverage?.high_risk_open, ["hello"]);
});

test("the state the current generation added is read as a state of its own", () => {
  const read = readMap(mapV7());
  assert.equal(read.generation, 7);
  assert.equal(read.value.states[0]?.state, "observed");
  assert.equal(read.value.states[0]?.reason, "observed");
});

test("the map of the generation before the current one is read as it is", () => {
  const read = readMap(mapV6());
  assert.equal(read.generation, 6);
  assert.equal(read.value.tool.class, "mathc");
  // That map counts no archived claim and names no risk.
  assert.equal(read.value.archived_claims, undefined);
  assert.equal(read.value.coverage, undefined);
});

test("a map of the current generation without the digest of the program is refused", () => {
  const { tool: _tool, ...withoutTool } = map([claim()]);
  assert.throws(() => readMap(withoutTool), /validation/);
  assert.throws(() => readMap({ ...map([claim()]), tool: { class: "mathc", fingerprint: "" } }), /validation/);
});

test("the map of the fifth generation is read with an unknown observer", () => {
  const read = readMap(mapV5());
  assert.equal(read.generation, 5);
  assert.equal(read.value.tool.class, "mathc");
  assert.equal(read.value.tool.fingerprint, "");
  assert.equal(read.value.states[0]?.state, "holds");
});

test("the map of the fifth generation keeps the reason of that generation", () => {
  const read = readMap({
    ...mapV5(),
    states: [{ id: "hello", state: "not-checkable", source_changed: false, reason: "not-checkable" }],
  });
  assert.equal(read.value.states[0]?.state, "not-checkable");
  assert.equal(read.value.states[0]?.reason, "not-checkable");
});

test("the map of the fourth generation keeps the words of that generation", () => {
  const read = readMap({
    ...mapLegacy(),
    states: [{ id: "hello", state: "not checkable" }],
  });
  assert.equal(read.generation, 4);
  assert.equal(read.value.tool.fingerprint, "");
  assert.equal(read.value.states[0]?.state, "not-checkable");
  // That map does not say whether the source of a claim changed.
  assert.equal(read.value.states[0]?.source_changed, null);
  assert.equal(read.value.next, "");
  assert.deepEqual(read.value.uncovered, ["docs/other.md"]);
});

test("a map of a generation the console does not know is refused", () => {
  assert.throws(() => readMap({ ...map([claim()]), schema_version: 8 }), /unsupported schema_version 8/);
});

test("the record of the current generation is read with the producer it names", () => {
  const read = readEvidence(evidenceV7(), [claim()]);
  assert.equal(read.generation, 7);
  assert.equal(read.value.tool.fingerprint.length, 64);
  assert.equal(read.value.independence, "fresh-context");
});

test("the record of the fifth generation is read with an unknown producer", () => {
  const read = readEvidence(evidenceV5(), [claim()]);
  assert.equal(read.generation, 5);
  assert.equal(read.value.tool.class, "mathc");
  assert.equal(read.value.tool.fingerprint, "");
});

test("the record of the third generation takes the condition from the claim it speaks about", () => {
  const read = readEvidence(evidenceLegacyV3(), [claim()]);
  assert.equal(read.generation, 3);
  assert.equal(read.value.claim_id, "hello");
  assert.deepEqual(read.value.requirement, { kind: "verifier", spec: "sh test/check.sh" });
  assert.equal(read.value.outcome, "pass");
  assert.equal(read.value.issued_at, 1_790_000_100);
  // That record binds itself to nothing it does not name.
  assert.equal(read.value.materials_digest, "");
  assert.equal(read.value.environment, null);
  assert.equal(read.value.independence, null);
  assert.equal(read.value.tool.fingerprint, "");
});

test("the record of the fourth generation names its condition and its reach", () => {
  const read = readEvidence(evidenceLegacyV4(), [claim()]);
  assert.equal(read.generation, 4);
  assert.deepEqual(read.value.requirement, { kind: "verifier", spec: "sh test/check.sh" });
  assert.equal(read.value.outcome, "fail");
  assert.equal(read.value.control_reach, "subject");
  assert.equal(read.value.producer.class, "process");
});

test("a record of a generation the console does not know is refused", () => {
  assert.throws(() => readEvidence({ ...rawEvidence(), schema_version: 8 }, [claim()]), /unsupported evidence schema_version 8/);
});

test("the journal of a project is read in the place of its generation", () => {
  assert.equal(journalPath("/project", 7), "/project/.math/v7/evidence.jsonl");
  assert.equal(journalPath("/project", 6), "/project/.math/v6/evidence.jsonl");
  assert.equal(journalPath("/project", 5), "/project/.math/v5/evidence.jsonl");
  assert.equal(journalPath("/project", 4), "/project/.math/trail.jsonl");
  assert.equal(journalPath("/project", 3), "/project/.math/trail.jsonl");
});

test("the claim of the fifth generation keeps the fields the current one reads", () => {
  const read = readSpec({
    schema_version: 5,
    goal: null,
    claims: [{
      ...claimV5(),
      owner: "owner",
      source: { kind: "madr", path: "docs/adr.md", section: null, digest: "e".repeat(64), review: null },
    }],
  });
  assert.equal(read.value.claims[0]?.owner, "owner");
  assert.equal(read.value.claims[0]?.source?.path, "docs/adr.md");
});
