import { isAbsolute } from "node:path";
import type { PluginHandlerContext, PluginSettings } from "@getpaseo/plugin/server";
import { CodedError } from "../../shared/errors";
import { preferencesDefinition, type Preferences } from "../../shared/schemas";
import {
  binaryFromPreferences,
  type AgentRequest,
  type AgentResult,
  type OperationsHost,
  type RuntimeSettings,
  type WorkspaceInfo,
} from "../core/operations";

type Paseo = PluginHandlerContext["paseo"];
type Settings = PluginSettings<typeof preferencesDefinition.schema>;

async function resolveWorkspace(paseo: Paseo, workspaceId: string): Promise<WorkspaceInfo> {
  const workspace = await paseo.workspaces.ref(workspaceId).refresh();
  if (!workspace || !workspace.workspaceDirectory || !isAbsolute(workspace.workspaceDirectory)) {
    throw new Error("The workspace is unavailable or has no absolute project directory");
  }
  return { id: workspace.id, name: workspace.name, directory: workspace.workspaceDirectory };
}

async function preferenceValues(settings: Settings): Promise<Preferences> {
  const state = await settings.read();
  if (state.status !== "ready") throw new Error(`Math Coding settings are invalid: ${state.error}`);
  return state.values;
}

/**
 * Resolves a Paseo workspace to a project on disk.
 *
 * The browser host resolves a project the same way, but from its own process
 * arguments instead of the workspace SDK.
 */
export class PaseoOperationsHost implements OperationsHost {
  constructor(
    private readonly paseo: Paseo,
    private readonly settings: Settings,
  ) {}

  async resolveWorkspace(workspaceId: string): Promise<WorkspaceInfo> {
    return resolveWorkspace(this.paseo, workspaceId);
  }

  async resolveRuntime(_workspace: WorkspaceInfo): Promise<RuntimeSettings> {
    const values = await preferenceValues(this.settings);
    return {
      binary: binaryFromPreferences(values),
      allowRunChecks: values.allowRunChecks,
      allowHumanDecisions: values.allowHumanDecisions,
      upgradeProvider: values.upgradeProvider,
    };
  }

  /**
   * Opens an agent in the workspace of the project.
   *
   * The agent works on a branch of its own, so the human sees the change of
   * the project before it lands. The console does not choose the model: the
   * human names it in the settings of the host, and without a name the
   * console says what is missing instead of opening an agent of an unknown
   * model.
   */
  async openAgent(request: AgentRequest): Promise<AgentResult> {
    const values = await preferenceValues(this.settings);
    const provider = values.upgradeProvider.trim();
    if (provider === "") throw new CodedError("upgrade_provider_missing");
    const handle = await this.paseo.workspaces.ref(request.workspaceId).agents.create({
      config: { provider },
      prompt: request.prompt,
      title: request.title,
      worktree: { mode: "branch-off", newBranch: request.branch },
    });
    return { opened: true, agentId: handle.id };
  }
}
