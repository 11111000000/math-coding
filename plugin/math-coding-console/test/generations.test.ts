import assert from "node:assert/strict";
import { test } from "node:test";
import { journalPath, readEvidence, readMap, readSpec } from "../shared/schema";
import {
  claim,
  claimLegacyV3,
  claimLegacyV4,
  claimV5,
  claimV7,
  claimV8,
  evidenceLegacyV3,
  evidenceLegacyV4,
  evidenceV5,
  evidenceV7,
  evidenceV8,
  map,
  mapLegacy,
  mapV5,
  mapV6,
  mapV7,
  mapV8,
  rawEvidence,
  specLegacy,
  specV5,
  specV6,
  specV7,
  specV8,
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

test("the specification of the current generation is read with what its claims name", () => {
  const read = readSpec(specV8());
  assert.equal(read.generation, 8);
  assert.equal(read.value.schema_version, 8);
  const claim8 = read.value.claims[0];
  assert.equal(claim8?.id, "hello");
  assert.equal(claim8?.risk, "high");
  assert.equal(claim8?.status, "active");
  // The eighth generation names what the control catches, the twin control
  // and the artifact, and the console keeps all three as they are written.
  assert.equal(claim8?.catches, "the dedupe of a retry is removed");
  assert.equal(claim8?.control_twin, "sed -i 's/log //' scripts/hello.sh");
  assert.deepEqual(claim8?.artifact, { path: "dist/checksums.txt", digest: "f".repeat(64) });
  // The budget of the active map and the roads of the isolated copies belong
  // to the program: the reader accepts them and carries nothing of them.
  assert.equal("claim_budget" in read.value, false);
  assert.equal("copy_excludes" in read.value, false);
});

test("a claim of the eighth generation without its new fields is still a claim of that generation", () => {
  const read = readSpec(specV8([{ ...claimV7(), status: "active" }]));
  assert.equal(read.generation, 8);
  assert.equal(read.value.claims[0]?.catches, undefined);
  assert.equal(read.value.claims[0]?.artifact, undefined);
});

test("a field of the eighth generation is refused by the reader of the seventh", () => {
  assert.throws(() => readSpec({ ...specV7(), claims: [{ ...claimV7(), catches: "anything" }] }), /validation/);
  assert.throws(() => readSpec({ ...specV7(), claims: [{ ...claimV7(), control_twin: "anything" }] }), /validation/);
  assert.throws(
    () => readSpec({ ...specV7(), claims: [{ ...claimV7(), artifact: { path: "a", digest: "b" } }] }),
    /validation/,
  );
  assert.throws(() => readSpec({ ...specV7(), claim_budget: 60 }), /validation/);
});

test("the specification of the generation before the current one is read", () => {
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
  assert.throws(() => readSpec({ schema_version: 9, goal: null, claims: [] }), /unsupported schema_version 9/);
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

test("the map of the eighth generation is read with its hints and its stale waivers", () => {
  const read = readMap(mapV8([claimV8()], "outdated"));
  assert.equal(read.generation, 8);
  assert.equal(read.value.schema_version, 8);
  // The eighth generation counts the waivers that cover nothing and derives
  // its hints from the evidence; the console carries both as the map wrote them.
  assert.equal(read.value.coverage?.stale_waivers, 0);
  assert.equal(read.value.hints?.length, 1);
  assert.equal(read.value.hints?.[0]?.id, "freshness.batch");
  assert.equal(read.value.hints?.[0]?.command, "mathc run");
  assert.equal(read.value.hints?.[0]?.needs_human, false);
  assert.equal(read.value.states[0]?.reason, "materials-changed");
});

test("a map of the eighth generation without its hints is not a map of that generation", () => {
  const { hints: _hints, ...withoutHints } = mapV8();
  assert.throws(() => readMap(withoutHints), /validation/);
  const { stale_waivers: _stale, ...coverage } = (mapV8() as { coverage: Record<string, unknown> }).coverage;
  assert.throws(() => readMap({ ...mapV8(), coverage }), /validation/);
});

test("a hint of the eighth generation is read as it is written", () => {
  const read = readMap({
    ...mapV8(),
    hints: [{
      id: "coverage.test/a.ml",
      severity: "warning",
      trigger: ["uncovered:test/a.ml"],
      cause: "the file is inside the aim and outside every active claim",
      effect: "a change there is checked by nothing",
      closure: "declare a claim or narrow the aim",
      command: null,
      claims: [],
      needs_human: true,
    }],
  });
  assert.equal(read.value.hints?.[0]?.severity, "warning");
  assert.equal(read.value.hints?.[0]?.command, null);
  assert.equal(read.value.hints?.[0]?.needs_human, true);
  // A severity the generation does not write is refused, not read.
  const unknown = { ...mapV8(), hints: [{ ...(mapV8() as { hints: Record<string, unknown>[] }).hints[0] }] };
  (unknown.hints[0] as Record<string, unknown>).severity = "urgent";
  assert.throws(() => readMap(unknown), /validation/);
});

test("the reason of a control that could not run is read in every generation that writes it", () => {
  const state = { id: "hello", state: "inconclusive", source_changed: false, reason: "copy-failed" };
  assert.equal(readMap({ ...mapV8(), states: [state] }).value.states[0]?.reason, "copy-failed");
  assert.equal(readMap({ ...mapV7(), states: [state] }).value.states[0]?.reason, "copy-failed");
});

test("the map of the seventh generation is read with the observer it names", () => {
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
  assert.throws(() => readMap({ ...map([claim()]), schema_version: 9 }), /unsupported schema_version 9/);
});

test("the record of the eighth generation is read with the reach of the twin control", () => {
  const read = readEvidence(evidenceV8(), [claim()]);
  assert.equal(read.generation, 8);
  assert.equal(read.value.schema_version, 8);
  assert.equal(read.value.twin_reach, "invisible");
  assert.equal(read.value.tool.fingerprint.length, 64);
  // A record of that generation without the reach of the twin is still a
  // record of that generation: the reach is written only when there is a twin.
  const { twin_reach: _twin, ...withoutTwin } = evidenceV8();
  assert.equal(readEvidence(withoutTwin, [claim()]).value.twin_reach, null);
});

test("a record of the eighth generation is refused by the reader of the seventh", () => {
  assert.throws(() => readEvidence({ ...evidenceV7(), twin_reach: "invisible" }, [claim()]), /validation/);
});

test("the record of the seventh generation is read with the producer it names", () => {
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
  assert.throws(() => readEvidence({ ...rawEvidence(), schema_version: 9 }, [claim()]), /unsupported evidence schema_version 9/);
});

test("the journal of a project is read in the place of its generation", () => {
  // The eighth generation changed the format of the records and kept the
  // journal where the seventh one lay.
  assert.equal(journalPath("/project", 8), "/project/.math/v7/evidence.jsonl");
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
