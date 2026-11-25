import type { ConsoleTheme } from "../shared/theme";
import { Text, View } from "react-native";
import type { SnapshotReady } from "../shared/schemas";
import { CURRENT_GENERATION, generationName } from "../shared/schema";
import type { AttentionModel } from "./attention";
import { useT } from "./i18n";
import { Badge, Body, Button, Card, Mono } from "./parts";
import { verdictColor, verdictKey } from "./vocabulary";

export function InstrumentFrame({ theme, compact, snapshot, attention, onRefresh, refreshing, onRun, running, runEnabled, onUpgrade, upgrading }: {
  theme: ConsoleTheme;
  compact: boolean;
  snapshot: SnapshotReady;
  attention: AttentionModel;
  onRefresh: () => void;
  refreshing: boolean;
  onRun: () => void;
  running: boolean;
  runEnabled: boolean | null;
  /** Starts the agent that upgrades the project to the current schema. */
  onUpgrade: () => void;
  /** Whether that agent is being started right now. */
  upgrading: boolean;
}) {
  const t = useT();
  /**
   * The project is written in an earlier generation.
   *
   * The frame names the generation it read, and offers the upgrade: the agent
   * that moves the format, the program that performs the move, and the human
   * who decides whether the result lands. The console itself changes nothing.
   */
  const olderGeneration = snapshot.map.schema_version < CURRENT_GENERATION;
  const agentLabel = attention.agentOnlyClaimCount > 0
    ? t("panel.can_move_without_you", { count: attention.agentOnlyClaimCount })
    : attention.agentClaimCount > 0
      ? t("attention.machine_parts", { count: attention.agentClaimCount })
      : attention.agentTaskCount > 0
        ? t("attention.agent_tasks", { count: attention.agentTaskCount })
        : t("attention.empty_delegated");
  return (
    <Card theme={theme} compact={compact}>
      <View style={{ flexDirection: compact ? "column" : "row", gap: 16, alignItems: compact ? "stretch" : "flex-start" }}>
        <View style={{ flex: 1, gap: 8 }}>
          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, alignItems: "center" }}>
            <Badge theme={theme} label={t(verdictKey(snapshot.map.verdict)).toUpperCase()} color={verdictColor(theme, snapshot.map.verdict)} icon={snapshot.map.verdict === "green" ? "Check" : snapshot.map.verdict === "red" ? "X" : "CircleHelp"} />
            <Badge theme={theme} label={t("panel.claims_count", { count: snapshot.map.claims })} icon="Boxes" />
            <Badge theme={theme} label={t("panel.need_decision", { count: attention.humanDecisionCount })} tone={attention.humanDecisionCount > 0 ? "warn" : "neutral"} icon="UserRoundCheck" />
            <Badge theme={theme} label={agentLabel} tone={attention.agentTaskCount > 0 ? "info" : "neutral"} icon="Bot" />
            {attention.acceptedRisks.length > 0 && <Badge theme={theme} label={t("attention.accepted_risk_count", { count: attention.acceptedRisks.length })} tone="warn" icon="ShieldCheck" />}
          </View>
          <Text style={{ color: theme.colors.foreground, fontSize: compact ? 19 : 23, lineHeight: compact ? 25 : 30, fontWeight: "700" }}>
            {snapshot.map.goal?.text ?? t("state.no_goal_declared")}
          </Text>
          {snapshot.map.goal && (
            <Body theme={theme} muted>
              {t("panel.goal_summary", {
                owner: snapshot.map.goal.by,
                scope: snapshot.map.goal.scope.length,
                uncovered: snapshot.map.uncovered.length,
              })}
            </Body>
          )}
        </View>
        <View style={{ flexDirection: "row", gap: 7, alignItems: "center" }}>
          <Button theme={theme} compact label={refreshing ? t("panel.refreshing") : t("common.refresh")} icon="RefreshCw" onPress={onRefresh} disabled={refreshing || running} />
          <Button theme={theme} compact label={running ? t("panel.running") : t("attention.run_checks")} icon="Play" variant="primary" onPress={onRun} disabled={running || refreshing || runEnabled !== true} />
        </View>
      </View>
      {runEnabled === false && <Body theme={theme} muted>{t("permissions.run_closed")}</Body>}
      {runEnabled === null && <Body theme={theme} muted>{t("panel.run_pending_note")}</Body>}
      <View style={{ backgroundColor: theme.colors.surface2, borderRadius: 8, padding: 10, gap: 3 }}>
        <Text style={{ color: theme.colors.foregroundMuted, fontSize: 10, fontWeight: "700", textTransform: "uppercase" }}>{t("panel.next_action_title")}</Text>
        <Text style={{ color: theme.colors.foreground, fontSize: 13, lineHeight: 19 }}>{snapshot.map.next}</Text>
      </View>
        <View style={{ flexDirection: "row", flexWrap: "wrap", justifyContent: "space-between", gap: 8 }}>
        <Mono theme={theme}>{t("panel.snapshot_line", { time: snapshot.generatedAt, revision: snapshot.revision.slice(0, 12) })}</Mono>
        <Mono theme={theme}>{t("panel.binary_line", { path: snapshot.binary.path, version: snapshot.binary.version || t("common.unknown") })}</Mono>
        <Mono theme={theme}>{t("panel.tool_line", { class: snapshot.map.tool.class, fingerprint: snapshot.map.tool.fingerprint.slice(0, 12) || t("common.unknown") })}</Mono>
        <Mono theme={theme}>{t("panel.schema_line", { generation: generationName(snapshot.map.schema_version) })}</Mono>
      </View>
      {olderGeneration && (
        <View style={{ gap: 6 }}>
          <Button theme={theme} compact label={t("panel.upgrade_button")} icon="RefreshCw" onPress={onUpgrade} disabled={upgrading} />
          <Body theme={theme} muted>{t("panel.upgrade_hint")}</Body>
        </View>
      )}
    </Card>
  );
}
