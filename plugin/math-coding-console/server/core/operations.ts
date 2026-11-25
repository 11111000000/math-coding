import { CodedError, detailOf, isCoded } from "../../shared/errors";
import { isAbsolute, join } from "node:path";
import type {
  ClaimDetail,
  EvidencePage,
  FilePreview,
  HumanDecisionInput,
  HumanDecisionOutput,
  Preferences,
  Snapshot,
  SnapshotReady,
  UpgradeOutput,
} from "../../shared/schemas";
import { evidencePage, newestFirst } from "../evidence";
import { pathExists } from "../files";
import { readProjectFacts, readUpgradeFacts } from "../upgrade";
import { upgradeBranch, upgradeBrief, upgradeTitle } from "../../shared/upgrade";
import { applyHumanDecision } from "./human-decision";
import { loadProject, type ProjectSnapshot } from "../project";
import { readWorkspaceEntry } from "../workspace-file";

export interface WorkspaceInfo {
  id: string;
  name: string | null;
  directory: string;
}

export interface RuntimeSettings {
  binary: string;
  allowRunChecks: boolean;
  /**
   * Whether the console may record a decision of the human.
   *
   * A decision of the human writes into the project. The permission is closed
   * by default and opened by the human in the settings of the host.
   */
  allowHumanDecisions: boolean;
  /**
   * The model of the agent that upgrades a project.
   *
   * The console does not choose a model on its own: the human names one in
   * the settings of the host, in the form `provider/model`.
   */
  upgradeProvider: string;
}

/** The request to open an agent that does the work. */
export interface AgentRequest {
  /** The workspace the agent works in. */
  workspaceId: string;
  /** The title of the agent. */
  title: string;
  /** The brief the agent receives. */
  prompt: string;
  /** The branch the agent works on. */
  branch: string;
}

/** The answer of the host: an agent was opened, or it could not be. */
export interface AgentResult {
  opened: boolean;
  agentId: string | null;
}

/**
 * A host resolves a request to a concrete project on disk.
 *
 * Resolution is split in two on purpose. The workspace is resolved first, so
 * an uninitialised project is reported as such without reading settings; the
 * runtime settings are resolved afterwards, inside the operation, so an
 * invalid binary override never hides the project state.
 *
 * The Paseo host resolves the workspace through the SDK, the browser host
 * resolves the project it was started for. The operations below are identical
 * for both.
 */
export interface OperationsHost {
  resolveWorkspace(workspaceId: string): Promise<WorkspaceInfo>;
  resolveRuntime(workspace: WorkspaceInfo): Promise<RuntimeSettings>;
  /**
   * Opens an agent that does the work the console cannot do itself.
   *
   * A host that cannot open an agent says so and returns that it did not open
   * one; the console then carries the brief to the human by hand.
   */
  openAgent(request: AgentRequest): Promise<AgentResult>;
}

export function binaryFromPreferences(values: Preferences): string {
  const configured = values.binaryPath.trim();
  if (configured === "") return "mathc";
  if (!isAbsolute(configured)) throw new CodedError("binary_path_not_absolute");
  return configured;
}

function readySnapshot(workspace: WorkspaceInfo, project: ProjectSnapshot): SnapshotReady {
  return {
    status: "ready",
    workspace,
    generatedAt: project.generatedAt,
    binary: project.binary,
    revision: project.revision,
    map: project.map,
    claims: project.claims,
    policyConfigured: project.policyConfigured,
  };
}

function page(records: import("../../shared/domain").EvidenceRecord[], cursor: number | undefined, limit: number) {
  return evidencePage(newestFirst(records), cursor, limit);
}

export class ConsoleOperations {
  private readonly tails = new Map<string, Promise<void>>();
  private readonly depths = new Map<string, number>();

  private async exclusive<T>(key: string, operation: () => Promise<T>): Promise<T> {
    const depth = this.depths.get(key) ?? 0;
    if (depth >= 2) throw new CodedError("workspace_busy");
    this.depths.set(key, depth + 1);
    const previous = this.tails.get(key) ?? Promise.resolve();
    const result = previous.catch(() => undefined).then(operation);
    const tail = result.then(() => undefined, () => undefined);
    this.tails.set(key, tail);
    try {
      return await result;
    } finally {
      const remaining = (this.depths.get(key) ?? 1) - 1;
      if (remaining <= 0) this.depths.delete(key);
      else this.depths.set(key, remaining);
      if (this.tails.get(key) === tail) this.tails.delete(key);
    }
  }

  async snapshot(host: OperationsHost, workspaceId: string): Promise<Snapshot> {
    const workspace = await host.resolveWorkspace(workspaceId);
    return this.exclusive(workspace.directory, async () => {
      if (!(await pathExists(join(workspace.directory, "spec.json")))) {
        return { status: "not-initialized", workspace, generatedAt: new Date().toISOString() };
      }
      const runtime = await host.resolveRuntime(workspace);
      try {
        const project = await loadProject(workspace.directory, runtime.binary);
        return readySnapshot(workspace, project);
      } catch (error) {
        if (!isCoded(error, "program_cannot_map_project")) throw error;
        // The program refused the project: it is written in another format.
        // The console names the generation and offers the upgrade, and it does
        // not read a map the program did not write.
        const facts = await readProjectFacts(workspace.directory, runtime.binary);
        return {
          status: "unmapped",
          workspace,
          generatedAt: new Date().toISOString(),
          generation: facts.generation,
          current: facts.current,
          reason: detailOf(error),
        };
      }
    });
  }

  async claimDetail(
    host: OperationsHost,
    input: { workspaceId: string; claimId: string; cursor?: number; limit: number },
  ): Promise<ClaimDetail> {
    const workspace = await host.resolveWorkspace(input.workspaceId);
    return this.exclusive(workspace.directory, async () => {
      const runtime = await host.resolveRuntime(workspace);
      const project = await loadProject(workspace.directory, runtime.binary, "map", true);
      const claim = project.claims.find((item) => item.id === input.claimId);
      if (!claim) throw new Error(`Unknown claim: ${input.claimId}`);
      const records = (project.records ?? []).filter((record) => record.claim_id === input.claimId);
      const selected = page(records, input.cursor, input.limit);
      return {
        revision: project.revision,
        generatedAt: project.generatedAt,
        map: project.map,
        claim,
        total: records.length,
        nextCursor: selected.nextCursor,
        records: selected.records,
      };
    });
  }

  async evidence(
    host: OperationsHost,
    input: { workspaceId: string; cursor?: number; limit: number },
  ): Promise<EvidencePage> {
    const workspace = await host.resolveWorkspace(input.workspaceId);
    return this.exclusive(workspace.directory, async () => {
      const runtime = await host.resolveRuntime(workspace);
      const project = await loadProject(workspace.directory, runtime.binary, "map", true);
      const selected = page(project.records ?? [], input.cursor, input.limit);
      return {
        revision: project.revision,
        generatedAt: project.generatedAt,
        map: project.map,
        total: project.records?.length ?? 0,
        nextCursor: selected.nextCursor,
        records: selected.records,
      };
    });
  }

  async run(
    host: OperationsHost,
    input: { workspaceId: string; confirmation: "RUN_CHECKS" },
  ): Promise<{ snapshot: SnapshotReady; durationMs: number }> {
    if (input.confirmation !== "RUN_CHECKS") throw new CodedError("run_checks_needs_confirmation");
    const workspace = await host.resolveWorkspace(input.workspaceId);
    return this.exclusive(workspace.directory, async () => {
      const runtime = await host.resolveRuntime(workspace);
      if (!runtime.allowRunChecks) {
        throw new CodedError("run_checks_disabled");
      }
      const project = await loadProject(workspace.directory, runtime.binary, "run");
      return { snapshot: readySnapshot(workspace, project), durationMs: project.durationMs };
    });
  }

  /**
   * The read-only preview of one entry of the workspace.
   *
   * The console shows the subject of a claim so the human can read it without
   * leaving the panel. The read is bounded and stays inside the workspace.
   */
  async filePreview(
    host: OperationsHost,
    input: { workspaceId: string; path: string; maxBytes: number },
  ): Promise<FilePreview> {
    const workspace = await host.resolveWorkspace(input.workspaceId);
    return this.exclusive(workspace.directory, async () => {
      return readWorkspaceEntry(workspace.directory, input.path, input.maxBytes);
    });
  }

  /**
   * Record one decision of the human.
   *
   * The decision is performed by the program, never by the console. The
   * console checks three things before it runs anything: the explicit
   * agreement of the human, the permission of the host, and the presence of
   * the step in the current canonical map. The state after the decision is the
   * one the program reports.
   */
  async humanDecision(host: OperationsHost, input: HumanDecisionInput): Promise<HumanDecisionOutput> {
    if (input.confirmation !== "APPLY_HUMAN_DECISION") {
      throw new CodedError("human_decision_needs_confirmation");
    }
    const workspace = await host.resolveWorkspace(input.workspaceId);
    return this.exclusive(workspace.directory, async () => {
      const runtime = await host.resolveRuntime(workspace);
      if (!runtime.allowHumanDecisions) {
        throw new CodedError("human_decisions_disabled");
      }
      const result = await applyHumanDecision(workspace.directory, runtime.binary, input);
      return { snapshot: readySnapshot(workspace, result.snapshot), message: result.message };
    });
  }

  /**
   * The upgrade of a project to the current schema.
   *
   * The console reads the project, builds the brief of the agent that does
   * the work and asks the host to open that agent. It does not change the
   * project itself: the program moves the format, and the human decides
   * whether the result lands.
   */
  async upgrade(host: OperationsHost, input: { workspaceId: string }): Promise<UpgradeOutput> {
    const workspace = await host.resolveWorkspace(input.workspaceId);
    return this.exclusive(workspace.directory, async () => {
      const runtime = await host.resolveRuntime(workspace);
      const facts = await readUpgradeFacts(workspace.directory, runtime.binary);
      const brief = upgradeBrief(facts);
      const title = upgradeTitle(facts);
      const agent = await host.openAgent({
        workspaceId: workspace.id,
        title,
        prompt: brief,
        branch: upgradeBranch(facts),
      });
      return {
        generation: facts.generation,
        current: facts.current,
        title,
        brief,
        opened: agent.opened,
        agentId: agent.agentId,
      };
    });
  }
}
