import { useState } from "react";
import type { ConsoleTheme } from "../shared/theme";
import { Text, View } from "react-native";
import type { SnapshotReady } from "../shared/schemas";
import { generationName } from "../shared/schema";
import type { AttentionModel } from "./attention";
import type { ProjectSummary, SummaryDelta } from "./summary";
import { useT } from "./i18n";
import { Badge, Body, Button, Card, Mono } from "./parts";
import { stateReasonShortKey, verdictColor, verdictKey } from "./vocabulary";

/**
 * The first screen of the console: verdict, reason, one action.
 *
 * The frame answers the question a person brings to the instrument — "what
 * do I do now?" — before any catalogue. The metadata of the observation stays
 * reachable, but folded, because it names the observer, not the next step.
 */
export function InstrumentFrame({ theme, compact, snapshot, summary, attention, delta, onRefresh, refreshing, onRun, running, runEnabled }: {
  theme: ConsoleTheme;
  compact: boolean;
  snapshot: SnapshotReady;
  summary: ProjectSummary;
  attention: AttentionModel;
  delta: SummaryDelta | null;
  onRefresh: () => void;
  refreshing: boolean;
  onRun: () => void;
  running: boolean;
  runEnabled: boolean | null;
}) {
  const t = useT();
  const [metaOpen, setMetaOpen] = useState(false);
  const agentLabel = attention.agentOnlyClaimCount > 0
    ? t("panel.can_move_without_you", { count: attention.agentOnlyClaimCount })
    : attention.agentClaimCount > 0
      ? t("attention.machine_parts", { count: attention.agentClaimCount })
      : attention.agentTaskCount > 0
        ? t("attention.agent_tasks", { count: attention.agentTaskCount })
        : t("attention.empty_delegated");
  const why = summary.attentionReasons
    .slice(0, 2)
    .map((item) => t("summary.reason_count", { count: item.count, reason: t(stateReasonShortKey(item.reason)) }))
    .join(" · ");
  const deltaParts = delta
    ? [
      delta.changedClaims.length > 0 ? t("summary.delta_changed", { count: delta.changedClaims.length }) : "",
      delta.newUncovered.length > 0 ? t("summary.delta_uncovered", { count: delta.newUncovered.length }) : "",
    ].filter((part) => part !== "").join(" · ")
    : "";
  return (
    <Card theme={theme} compact={compact}>
      <View style={{ flexDirection: compact ? "column" : "row", gap: 14, alignItems: compact ? "stretch" : "flex-start" }}>
        <View style={{ flex: 1, gap: 7 }}>
          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, alignItems: "center" }}>
            <Badge
              theme={theme}
              label={t(verdictKey(summary.verdict)).toUpperCase()}
              color={verdictColor(theme, summary.verdict)}
              icon={summary.verdict === "green" ? "Check" : summary.verdict === "red" ? "X" : "CircleHelp"}
            />
            <Badge theme={theme} label={t("panel.claims_count", { count: summary.activeClaims })} icon="Boxes" />
            <Badge theme={theme} label={t("panel.need_decision", { count: attention.humanDecisionCount })} tone={attention.humanDecisionCount > 0 ? "warn" : "neutral"} icon="UserRoundCheck" />
            <Badge theme={theme} label={agentLabel} tone={attention.agentTaskCount > 0 ? "info" : "neutral"} icon="Bot" />
            {attention.acceptedRisks.length > 0 && <Badge theme={theme} label={t("attention.accepted_risk_count", { count: attention.acceptedRisks.length })} tone="warn" icon="ShieldCheck" />}
          </View>
          <Text style={{ color: theme.colors.foreground, fontSize: compact ? 18 : 22, lineHeight: compact ? 24 : 28, fontWeight: "700" }}>
            {snapshot.map.goal?.text ?? t("state.no_goal_declared")}
          </Text>
          {why !== "" ? (
            <View style={{ gap: 2 }}>
              <Text style={{ color: theme.colors.foregroundMuted, fontSize: 10, fontWeight: "700", textTransform: "uppercase" }}>{t("summary.reason_title")}</Text>
              <Body theme={theme}>{why}</Body>
            </View>
          ) : summary.verdict === "green" ? (
            <Body theme={theme} muted>{t("summary.reason_empty")}</Body>
          ) : null}
          {delta && <Body theme={theme} muted lines={1}>{deltaParts === "" ? t("summary.delta_quiet") : deltaParts}</Body>}
        </View>
        <View style={{ flexDirection: "row", gap: 7, alignItems: "center" }}>
          <Button theme={theme} compact label={refreshing ? t("panel.refreshing") : t("common.refresh")} icon="RefreshCw" onPress={onRefresh} disabled={refreshing || running} />
          <Button theme={theme} compact label={running ? t("panel.running") : t("attention.run_checks")} icon="Play" variant="primary" onPress={onRun} disabled={running || refreshing || runEnabled !== true} />
        </View>
      </View>
      {runEnabled === false && <Body theme={theme} muted>{t("permissions.run_closed")}</Body>}
      {runEnabled === null && <Body theme={theme} muted>{t("panel.run_pending_note")}</Body>}
      <View style={{ backgroundColor: theme.colors.surface2, borderRadius: 8, padding: 10, gap: 3, borderLeftWidth: 3, borderLeftColor: theme.colors.accent }}>
        <Text style={{ color: theme.colors.foregroundMuted, fontSize: 10, fontWeight: "700", textTransform: "uppercase" }}>{t("panel.next_action_title")}</Text>
        <Text selectable style={{ color: theme.colors.foreground, fontSize: 13, lineHeight: 19, fontWeight: "600" }}>{summary.next}</Text>
      </View>
      <View style={{ gap: 6 }}>
        <Button
          theme={theme}
          compact
          label={metaOpen ? t("common.close") : t("common.inspect")}
          icon={metaOpen ? "ChevronUp" : "ChevronDown"}
          onPress={() => setMetaOpen(!metaOpen)}
        />
        <Mono theme={theme} lines={metaOpen ? undefined : 1}>
          {t("summary.meta_line", {
            time: snapshot.generatedAt,
            revision: snapshot.revision.slice(0, 12),
            generation: generationName(snapshot.map.schema_version),
          })}
        </Mono>
        <Mono theme={theme} lines={1}>
          {t("panel.tool_line", { class: snapshot.map.tool.class, fingerprint: snapshot.map.tool.fingerprint.slice(0, 12) || t("common.unknown") })}
        </Mono>
        {metaOpen && (
          <View style={{ gap: 3 }}>
            <Mono theme={theme}>{t("panel.binary_line", { path: snapshot.binary.path, version: snapshot.binary.version || t("common.unknown") })}</Mono>
            <Mono theme={theme}>{t("panel.schema_line", { generation: generationName(snapshot.map.schema_version) })}</Mono>
          </View>
        )}
      </View>
    </Card>
  );
}
