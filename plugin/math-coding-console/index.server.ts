import type { PluginServerContext } from "@getpaseo/plugin/server";
import { claimDetailRpc,
  evidencePageRpc,
  filePreviewRpc,
  humanDecisionRpc,
  preferences,
  runChecksRpc,
  snapshotRpc,
} from "./shared/contracts";
import { HUMAN_ACTION_KINDS } from "./shared/human-actions";
import { ConsoleOperations } from "./server/core/operations";
import { PaseoOperationsHost } from "./server/paseo/service";

/**
 * The kinds of the human actions this half of the plugin holds, named at
 * startup.
 *
 * The client half of the plugin is fetched fresh on every open of the panel;
 * this half is a long-lived process. A change of the shared layer after this
 * process started leaves the two halves with different contracts, and the
 * host refuses the call of the panel with "claim_sets_differ": the panel is
 * unavailable and the only trace is one line in the daemon's log.
 *
 * Naming the kinds lets the check in scripts/check-plugin-contract.sh tell
 * that case apart from a panel that is broken.
 */
const HELD_ACTIONS = HUMAN_ACTION_KINDS.join(" ");

export default function contribute(server: PluginServerContext) {
  // Naming the actions the server holds lets the check compare the two
  // halves by content, not by the time of a run.
  console.log(`[math-coding-console] actions ${HELD_ACTIONS}`);
  const settings = server.registerSettings(preferences);
  const operations = new ConsoleOperations();
  server.handle(snapshotRpc, async ({ workspaceId }, { paseo }) =>
    operations.snapshot(new PaseoOperationsHost(paseo, settings), workspaceId));
  server.handle(claimDetailRpc, async (input, { paseo }) =>
    operations.claimDetail(new PaseoOperationsHost(paseo, settings), input));
  server.handle(evidencePageRpc, async (input, { paseo }) =>
    operations.evidence(new PaseoOperationsHost(paseo, settings), input));
  server.handle(runChecksRpc, async (input, { paseo }) =>
    operations.run(new PaseoOperationsHost(paseo, settings), input));
  server.handle(filePreviewRpc, async (input, { paseo }) =>
    operations.filePreview(new PaseoOperationsHost(paseo, settings), input));
  server.handle(humanDecisionRpc, async (input, { paseo }) =>
    operations.humanDecision(new PaseoOperationsHost(paseo, settings), input));
  return () => {};
}
