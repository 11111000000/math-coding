import { useState } from "react";
import { Text, View } from "react-native";
import type { ConsoleTheme } from "../shared/theme";
import type { ClaimRisk, SummaryDelta } from "./summary";
import type { ClaimState } from "../shared/domain";
import { useT } from "./i18n";
import { Badge, Body, Button, Card, Mono, Note } from "./parts";
import { claimStateColor, claimStateIcon, claimStateKey, verdictColor, verdictKey } from "./vocabulary";

/**
 * The movement layer of the screen «Now».
 *
 * The card says what changed between two snapshots the session read: states,
 * risks, claims that joined or left, and paths that became uncovered. The
 * comparison is honest about its own reach — it never pretends to be the
 * history of the project, because the evidence trail is the history.
 */
export function DeltaView({ theme, compact, delta, visit = false, initiallyExpanded = false }: {
  theme: ConsoleTheme;
  compact: boolean;
  delta: SummaryDelta;
  /** The movement is since the human's last visit, not since this session. */
  visit?: boolean;
  initiallyExpanded?: boolean;
}) {
  const t = useT();
  const [expanded, setExpanded] = useState(initiallyExpanded);
  return (
    <Card
      theme={theme}
      compact={compact}
      title={t("delta.title")}
      subtitle={visit ? t("delta.subtitle_visit") : t("delta.subtitle")}
      right={<Badge theme={theme} label={delta.hasMovement ? t("delta.moved") : t("delta.quiet_badge")} tone={delta.hasMovement ? "info" : "good"} icon={delta.hasMovement ? "Activity" : "Check"} />}
    >
      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center" }}>
        {delta.verdictChanged && (
          <Badge
            theme={theme}
            label={t("delta.verdict_change", { from: t(verdictKey(delta.verdictFrom)), to: t(verdictKey(delta.verdictTo)) })}
            color={verdictColor(theme, delta.verdictTo)}
            icon="GitBranch"
          />
        )}
        {delta.changedClaims.length > 0 && <Badge theme={theme} label={t("summary.delta_changed", { count: delta.changedClaims.length })} icon="RefreshCw" />}
        {delta.riskChanges.length > 0 && <Badge theme={theme} label={t("delta.risk_changes", { count: delta.riskChanges.length })} tone="warn" icon="ShieldAlert" />}
        {delta.addedClaims.length > 0 && <Badge theme={theme} label={t("delta.claims_added", { count: delta.addedClaims.length })} tone="good" icon="Plus" />}
        {delta.removedClaims.length > 0 && <Badge theme={theme} label={t("delta.claims_removed", { count: delta.removedClaims.length })} tone="neutral" icon="Minus" />}
        {delta.newUncovered.length > 0 && <Badge theme={theme} label={t("summary.delta_uncovered", { count: delta.newUncovered.length })} tone="warn" icon="FileQuestion" />}
        {!delta.hasMovement && <Body theme={theme} muted>{t("summary.delta_quiet")}</Body>}
      </View>
      {delta.hasMovement && (
        <Button
          theme={theme}
          compact
          label={expanded ? t("common.close") : t("common.inspect")}
          icon={expanded ? "ChevronUp" : "ChevronDown"}
          onPress={() => setExpanded(!expanded)}
        />
      )}
      {expanded && (
        <View style={{ gap: 10 }}>
          {delta.changedClaims.map((claim) => (
            <ClaimStateRow key={claim.id} theme={theme} id={claim.id} from={claim.from} to={claim.to} />
          ))}
          {delta.riskChanges.map((change) => (
            <View key={change.id} style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center" }}>
              <Text selectable style={{ color: theme.colors.foreground, fontSize: 12, fontWeight: "600" }}>{change.id}</Text>
              <Body theme={theme} muted>{t("delta.risk_line", { from: riskWord(change.from, t), to: riskWord(change.to, t) })}</Body>
            </View>
          ))}
          {delta.addedClaims.map((id) => (
            <View key={id} style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center" }}>
              <Text selectable style={{ color: theme.colors.foreground, fontSize: 12, fontWeight: "600" }}>{id}</Text>
              <Badge theme={theme} label={t("delta.added_label")} tone="good" icon="Plus" />
            </View>
          ))}
          {delta.removedClaims.map((id) => (
            <View key={id} style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center" }}>
              <Text selectable style={{ color: theme.colors.foregroundMuted, fontSize: 12, fontWeight: "600" }}>{id}</Text>
              <Badge theme={theme} label={t("delta.removed_label")} icon="Minus" />
            </View>
          ))}
          {delta.newUncovered.map((path) => (
            <Mono key={path} theme={theme}>{path}</Mono>
          ))}
          <Note theme={theme}>{t("delta.scope_note")}</Note>
        </View>
      )}
    </Card>
  );
}

function ClaimStateRow({ theme, id, from, to }: {
  theme: ConsoleTheme;
  id: string;
  from: ClaimState;
  to: ClaimState;
}) {
  const t = useT();
  return (
    <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center" }}>
      <Text selectable style={{ color: theme.colors.foreground, fontSize: 12, fontWeight: "600", minWidth: 90 }}>{id}</Text>
      <Badge theme={theme} label={t(claimStateKey(from))} color={claimStateColor(theme, from)} icon={claimStateIcon(from)} />
      <Text style={{ color: theme.colors.foregroundMuted, fontSize: 12 }}>→</Text>
      <Badge theme={theme} label={t(claimStateKey(to))} color={claimStateColor(theme, to)} icon={claimStateIcon(to)} />
    </View>
  );
}

function riskWord(risk: ClaimRisk | null, t: ReturnType<typeof useT>): string {
  return risk ?? t("common.unknown");
}
