import { z } from "zod";
import { claimSchema, evidenceRecordSchema, generationSchema, mapSchema, EVIDENCE_OUTCOMES } from "./domain";
import { HUMAN_ACTION_KINDS } from "./human-actions";

/**
 * The canonical reason of a map state.
 *
 * Every state of `mapSchema` may carry a `reason` that says why the claim is
 * in that state. The field is optional: a host may run against an older
 * program that does not report it yet, and the console then says that the
 * reason is unknown instead of inventing one.
 */
export {
  mapSchema,
  mapStateSchema,
  stateReasonSchema,
  STATE_REASONS,
} from "./domain";
export type { MapState, StateReason } from "./domain";

/**
 * Host-neutral contracts.
 *
 * Everything in this module is plain data and Zod schemas. The Paseo plugin
 * wraps these into plugin calls and settings, and the browser host serves the
 * same contracts over local HTTP, so both hosts speak one language.
 */
export const workspaceSchema = z.strictObject({
  id: z.string().min(1),
  name: z.string().nullable(),
  directory: z.string().min(1),
});

/**
 * The program the console reads the project with.
 *
 * The programs of the generations before the current one do not report a
 * version, so the version is empty when the program says nothing. The
 * console shows that it does not know, instead of naming a version the
 * program never said.
 */
export const binarySchema = z.strictObject({ path: z.string().min(1), version: z.string() });

export const snapshotReadySchema = z.strictObject({
  status: z.literal("ready"),
  workspace: workspaceSchema,
  generatedAt: z.string(),
  binary: binarySchema,
  revision: z.string().min(1),
  map: mapSchema,
  claims: z.array(claimSchema),
  /**
   * Whether the project declares protected transitions.
   *
   * The console offers the authorization step only when the project carries a
   * policy. The program decides who may authorize; the console only knows
   * that the step exists.
   */
  policyConfigured: z.boolean(),
});

export const notInitializedSchema = z.strictObject({
  status: z.literal("not-initialized"),
  workspace: workspaceSchema,
  generatedAt: z.string(),
});

/**
 * A project the program cannot map.
 *
 * The program of the current line refuses a project of an earlier format,
 * and the console does not read a map the program did not write. The console
 * says which generation the project is written in and offers the upgrade: the
 * agent that moves the format, the program that performs the move, and the
 * human who decides whether the result lands.
 */
export const snapshotUnmappedSchema = z.strictObject({
  status: z.literal("unmapped"),
  workspace: workspaceSchema,
  generatedAt: z.string(),
  /** The generation the project is written in. */
  generation: generationSchema,
  /** The generation the console reads as the current one. */
  current: generationSchema,
  /** What the program said when it refused. */
  reason: z.string(),
});

export const snapshotOutputSchema = z.discriminatedUnion("status", [
  snapshotReadySchema,
  notInitializedSchema,
  snapshotUnmappedSchema,
]);

export const pageInput = {
  workspaceId: z.string().min(1),
  cursor: z.number().int().nonnegative().optional(),
  limit: z.number().int().positive().max(200).default(80),
};

export const pageOutput = {
  revision: z.string().min(1),
  generatedAt: z.string(),
  map: mapSchema,
  total: z.number().int().nonnegative(),
  nextCursor: z.number().int().nonnegative().nullable(),
};

export const claimDetailOutputSchema = z.strictObject({
  ...pageOutput,
  claim: claimSchema,
  records: z.array(evidenceRecordSchema),
});

export const evidencePageOutputSchema = z.strictObject({
  ...pageOutput,
  records: z.array(evidenceRecordSchema),
});

export const runOutputSchema = z.strictObject({
  snapshot: snapshotReadySchema,
  durationMs: z.number().nonnegative(),
});

export const runInputSchema = z.strictObject({
  workspaceId: z.string().min(1),
  confirmation: z.literal("RUN_CHECKS"),
});

/**
 * One manual step of the method.
 *
 * The console never performs a step of its own: it asks the program to do it.
 * The confirmation is a literal, so a request without the explicit agreement
 * of the human never reaches the project.
 */
export const humanDecisionInputSchema = z.strictObject({
  workspaceId: z.string().min(1),
  confirmation: z.literal("APPLY_HUMAN_DECISION"),
  kind: z.enum(HUMAN_ACTION_KINDS),
  claimId: z.string().min(1).optional(),
  authority: z.string().min(1).optional(),
  by: z.string().min(1).max(200),
  reason: z.string().max(4000).optional(),
  outcome: z.enum(EVIDENCE_OUTCOMES).optional(),
  validForDays: z.number().int().positive().max(3650).optional(),
  recovery: z.string().max(4000).optional(),
});

export const humanDecisionOutputSchema = z.strictObject({
  snapshot: snapshotReadySchema,
  message: z.string(),
});

/**
 * The read-only preview of one entry of the workspace.
 *
 * The console shows the subject of a claim so the human can read it without
 * leaving the panel. The answer is either the text of a file or a bounded
 * listing of a directory; it never carries a state and never changes the
 * project.
 */
export const fileContentSchema = z.strictObject({
  kind: z.literal("file"),
  path: z.string().min(1),
  content: z.string(),
  bytes: z.number().int().nonnegative(),
  truncated: z.boolean(),
  binary: z.boolean(),
});

export const directoryListingSchema = z.strictObject({
  kind: z.literal("directory"),
  path: z.string().min(1),
  entries: z.array(
    z.strictObject({ name: z.string().min(1), kind: z.enum(["file", "directory"]) }),
  ),
  truncated: z.boolean(),
});

export const filePreviewOutputSchema = z.discriminatedUnion("kind", [
  fileContentSchema,
  directoryListingSchema,
]);

export const filePreviewInputSchema = z.strictObject({
  workspaceId: z.string().min(1),
  path: z.string().min(1).max(4096),
  maxBytes: z.number().int().positive().max(1_048_576).default(131_072),
});

/**
 * The upgrade of a project to the current schema.
 *
 * The console does not upgrade anything itself: it reads the project, builds
 * the brief of the agent that does the work, and hands it to the host. The
 * answer says which generation the project is written in, what the brief
 * says, and whether an agent was opened for it. A host that cannot open an
 * agent (the local page) says so and returns the brief, so the human can
 * carry it to an agent by hand.
 */
export const upgradeInputSchema = z.strictObject({
  workspaceId: z.string().min(1),
});

export const upgradeOutputSchema = z.strictObject({
  /** The generation the project is written in. */
  generation: generationSchema,
  /** The generation the console reads as the current one. */
  current: generationSchema,
  /** The title of the agent that upgrades the project. */
  title: z.string().min(1),
  /** The brief the agent receives. */
  brief: z.string().min(1),
  /** Whether an agent was opened for the brief. */
  opened: z.boolean(),
  /** The agent that was opened, when one was. */
  agentId: z.string().nullable(),
});

export const rpcSchemas = {
  snapshot: {
    name: "mathcoding.snapshot",
    input: z.strictObject({ workspaceId: z.string().min(1) }),
    output: snapshotOutputSchema,
  },
  claim: {
    name: "mathcoding.claim",
    input: z.strictObject({ ...pageInput, claimId: z.string().min(1) }),
    output: claimDetailOutputSchema,
  },
  evidence: {
    name: "mathcoding.evidence",
    input: z.strictObject(pageInput),
    output: evidencePageOutputSchema,
  },
  run: {
    name: "mathcoding.run",
    input: runInputSchema,
    output: runOutputSchema,
  },
  file: {
    name: "mathcoding.file",
    input: filePreviewInputSchema,
    output: filePreviewOutputSchema,
  },
  humanDecision: {
    name: "mathcoding.human-decision",
    input: humanDecisionInputSchema,
    output: humanDecisionOutputSchema,
  },
  upgrade: {
    name: "mathcoding.upgrade",
    input: upgradeInputSchema,
    output: upgradeOutputSchema,
  },
} as const;

export type RpcName = (typeof rpcSchemas)[keyof typeof rpcSchemas]["name"];

export const preferencesDefinition = {
  id: "general",
  scope: "host" as const,
  version: 5,
  migrate(values: unknown, fromVersion: number): unknown {
    if (typeof values !== "object" || values === null || Array.isArray(values)) {
      return values;
    }
    const record = values as Record<string, unknown>;
    if (fromVersion === 1) {
      // The first version had no explicit permission to run checks either.
      return { ...record, allowRunChecks: false, allowHumanDecisions: false };
    }
    if (fromVersion === 2) {
      // The permission to run checks is kept; the permission to record a human
      // decision is a new one and therefore starts closed.
      return { ...record, allowHumanDecisions: false };
    }
    if (fromVersion === 3) {
      // The language of the interface is a new preference. It follows the host
      // until the human chooses another one.
      return { ...record, locale: "auto" };
    }
    if (fromVersion === 4) {
      // The model of the agent that upgrades a project is a new preference.
      // It stays empty until the human names one, because the console does
      // not choose a model on its own.
      return { ...record, upgradeProvider: "" };
    }
    return values;
  },
  schema: z.strictObject({
    binaryPath: z.string().max(4096).default(""),
    /**
     * The model of the agent that upgrades a project.
     *
     * The console opens an agent through the host, and the host asks for a
     * provider and a model. The console does not guess them: the human names
     * one here, in the same form the host uses, `provider/model`. Without it
     * the button says what is missing instead of opening an agent of an
     * unknown model.
     */
    upgradeProvider: z.string().max(200).default(""),
    allowRunChecks: z.boolean().default(false),
    /**
     * Whether the console may record a decision of the human.
     *
     * A decision of the human is a journal entry in the project. It is closed
     * by default: the human opens it in the settings of the host.
     */
    allowHumanDecisions: z.boolean().default(false),
    /**
     * The language of the interface.
     *
     * `auto` follows the language of the host application. An explicit
     * language overrides it for everything the console draws itself; the
     * labels the host draws itself always follow the host.
     */
    locale: z.enum(["auto", "en", "ru"]).default("auto"),
    autoRefreshSeconds: z.union([
      z.literal(0),
      z.literal(15),
      z.literal(30),
      z.literal(60),
    ]).default(30),
  }),
};

export type PreferencesValues = z.output<typeof preferencesDefinition.schema>;

export type SnapshotReady = z.output<typeof snapshotReadySchema>;
export type Snapshot = z.output<typeof snapshotOutputSchema>;
export type UpgradeOutput = z.output<typeof upgradeOutputSchema>;
export type ClaimDetail = z.output<typeof claimDetailOutputSchema>;
export type EvidencePage = z.output<typeof evidencePageOutputSchema>;
export type FilePreview = z.output<typeof filePreviewOutputSchema>;
export type Preferences = z.output<typeof preferencesDefinition.schema>;
export type HumanDecisionInput = z.output<typeof humanDecisionInputSchema>;
export type HumanDecisionOutput = z.output<typeof humanDecisionOutputSchema>;
