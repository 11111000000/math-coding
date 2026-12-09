import { useState } from "react";
import { Text, View } from "react-native";
import type { ClaimState } from "../shared/domain";
import type { MessageKey } from "../shared/message";
import type { ConsoleTheme } from "../shared/theme";
import { useT } from "./i18n";
import { Badge, Body, Button, Card } from "./parts";
import { claimStateColor, claimStateIcon, claimStateKey } from "./vocabulary";

/** The states the legend reads aloud, in the order a newcomer meets them. */
const LEGEND_STATES: ClaimState[] = ["holds", "observed", "outdated", "inconclusive", "never-checked", "refuted", "waived", "not-checkable"];

/** The sentence about each state, keyed by the state itself. */
const LEGEND_TEXT: Record<ClaimState, MessageKey> = {
  holds: "legend.holds",
  observed: "legend.observed",
  outdated: "legend.outdated",
  inconclusive: "legend.inconclusive",
  "never-checked": "legend.never_checked",
  refuted: "legend.refuted",
  waived: "legend.waived",
  "not-checkable": "legend.not_checkable",
  "accepted-by-a-person": "legend.not_checkable",
};

/**
 * The legend of the console: what the colours and the words mean.
 *
 * It is folded by default, because a reader who knows the words does not need
 * it; it is one tap away, because a reader who does not should never guess.
 */
export function LegendView({ theme, compact }: {
  theme: ConsoleTheme;
  compact: boolean;
}) {
  const t = useT();
  const [open, setOpen] = useState(false);
  return (
    <Card theme={theme} compact={compact} title={t("legend.title")} subtitle={t("legend.subtitle")}>
      <Button
        theme={theme}
        compact
        label={open ? t("common.close") : t("common.open")}
        icon={open ? "ChevronUp" : "ChevronDown"}
        onPress={() => setOpen(!open)}
      />
      {open && (
        <View style={{ gap: 8 }}>
          {LEGEND_STATES.map((state) => (
            <View key={state} style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, alignItems: "center" }}>
              <Badge theme={theme} label={t(claimStateKey(state))} color={claimStateColor(theme, state)} icon={claimStateIcon(state)} />
              <Body theme={theme} muted>{t(LEGEND_TEXT[state])}</Body>
            </View>
          ))}
          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, alignItems: "center" }}>
            <Badge theme={theme} label={t("legend.tool_changed_word")} tone="warn" icon="GitCommitHorizontal" />
            <Body theme={theme} muted>{t("legend.tool_changed")}</Body>
          </View>
          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, alignItems: "center" }}>
            <View style={{ width: 22, height: 10, borderRadius: 4, backgroundColor: theme.colors.statusWarning, opacity: 0.45 }} />
            <Body theme={theme} muted>{t("legend.uncovered")}</Body>
          </View>
          <Text style={{ color: theme.colors.foregroundMuted, fontSize: 11 }}>{t("legend.verdict_line")}</Text>
        </View>
      )}
    </Card>
  );
}
