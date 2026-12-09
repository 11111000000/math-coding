import { useMemo, useState } from "react";
import { Pressable, Text, View } from "react-native";
import type { Claim } from "../shared/domain";
import type { SnapshotReady } from "../shared/schemas";
import type { ConsoleTheme } from "../shared/theme";
import type { ProjectSummary, ScopeSummary } from "./summary";
import { claimFreshness, daysLeft, freshnessTone, type ClaimFreshness } from "./trail";
import type { GraphSelection } from "./graph";
import { useT } from "./i18n";
import { Badge, Button, Card, Empty, Note } from "./parts";
import { claimStateColor, claimStateIcon, claimStateKey, stateOrder } from "./vocabulary";

/**
 * The shape of the project: claims by area, worst state first.
 *
 * The row answers "where is the fire" before any catalogue: one line per
 * area, a heat strip of the states of its claims, and the holes of the
 * uncovered paths inside the same line. The strip never hides a state: the
 * width is the number of claims, and the colour is the colour of the state.
 */
export function ShapeView({ theme, compact, snapshot, summary, freshness, wide = false, onSelect }: {
  theme: ConsoleTheme;
  compact: boolean;
  snapshot: SnapshotReady;
  summary: ProjectSummary;
  /** The freshness horizon per claim, when the trail of the session is available. */
  freshness?: Map<string, ClaimFreshness>;
  /** The wide workplace draws the areas as a treemap above the rows. */
  wide?: boolean;
  onSelect: (selection: GraphSelection) => void;
}) {
  const t = useT();
  const [expanded, setExpanded] = useState<ReadonlySet<string>>(new Set());
  const scopes = useMemo(() => [...summary.scopes].sort(scopeOrder), [summary.scopes]);
  const claims = useMemo(() => new Map(snapshot.claims.map((claim) => [claim.id, claim])), [snapshot.claims]);
  const states = useMemo(() => new Map(summary.claims.map((claim) => [claim.id, claim])), [summary.claims]);
  const toggle = (scope: string) => {
    setExpanded((current) => {
      const next = new Set(current);
      if (next.has(scope)) next.delete(scope);
      else next.add(scope);
      return next;
    });
  };
  return (
    <Card theme={theme} compact={compact} title={t("shape.title")} subtitle={t("shape.subtitle")}>
      {scopes.length === 0 && summary.uncoveredRoot.length === 0 ? (
        <Empty theme={theme} title={t("shape.empty_title")} detail={t("shape.empty_detail")} icon="FolderTree" />
      ) : (
        <View style={{ gap: 10 }}>
          {wide && <ScopeTreemap theme={theme} scopes={scopes} claims={claims} onSelect={onSelect} />}
          {scopes.map((scope) => (
            <ScopeRow
              key={scope.scope}
              theme={theme}
              compact={compact}
              scope={scope}
              claims={claims}
              states={states}
              freshness={freshness}
              expanded={expanded.has(scope.scope)}
              onToggle={() => toggle(scope.scope)}
              onSelect={onSelect}
            />
          ))}
          {summary.uncoveredRoot.length > 0 && (
            <View style={{ borderWidth: 1, borderColor: theme.colors.statusWarning, borderRadius: 9, padding: compact ? 9 : 11, gap: 6 }}>
              <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center" }}>
                <Badge theme={theme} label={t("shape.root_uncovered")} tone="warn" icon="FileQuestion" />
                <Badge theme={theme} label={t("shape.uncovered_count", { count: summary.uncoveredRoot.length })} tone="warn" />
              </View>
              {summary.uncoveredRoot.map((path) => (
                <Text key={path} selectable style={{ color: theme.colors.foregroundMuted, fontSize: 11, fontFamily: "monospace" }}>{path}</Text>
              ))}
            </View>
          )}
          <Note theme={theme}>{t("shape.strip_note")}</Note>
        </View>
      )}
    </Card>
  );
}

/** Areas are read worst first, then by the size of the hole, then by name. */
function scopeOrder(a: ScopeSummary, b: ScopeSummary): number {
  return stateOrder(a.worst) - stateOrder(b.worst)
    || b.uncovered.length - a.uncovered.length
    || a.scope.localeCompare(b.scope);
}

interface TreemapRect {
  scope: ScopeSummary;
  x: number;
  y: number;
  width: number;
  height: number;
}

/**
 * The slice-and-dice of the areas.
 *
 * The weight of an area is its claims plus its holes: an uncovered path
 * occupies space too. The split alternates along the longer side, so the
 * rectangles stay readable without any library.
 */
function sliceAreas(scopes: ScopeSummary[], x: number, y: number, width: number, height: number): TreemapRect[] {
  if (scopes.length === 0) return [];
  if (scopes.length === 1) return [{ scope: scopes[0]!, x, y, width, height }];
  const weightOf = (scope: ScopeSummary) => scope.claimIds.length + scope.uncovered.length;
  const total = scopes.reduce((sum, scope) => sum + weightOf(scope), 0);
  let acc = 0;
  let index = 0;
  while (index < scopes.length - 1 && acc + weightOf(scopes[index]!) < total / 2) {
    acc += weightOf(scopes[index]!);
    index += 1;
  }
  const head = scopes.slice(0, index + 1);
  const tail = scopes.slice(index + 1);
  const headWeight = head.reduce((sum, scope) => sum + weightOf(scope), 0);
  const fraction = headWeight / total;
  if (width >= height) {
    return [...sliceAreas(head, x, y, width * fraction, height), ...sliceAreas(tail, x + width * fraction, y, width * (1 - fraction), height)];
  }
  return [...sliceAreas(head, x, y, width, height * fraction), ...sliceAreas(tail, x, y + height * fraction, width, height * (1 - fraction))];
}

/** The treemap of the wide workplace: every area is a rectangle, holes included. */
function ScopeTreemap({ theme, scopes, claims, onSelect }: {
  theme: ConsoleTheme;
  scopes: ScopeSummary[];
  claims: Map<string, Claim>;
  onSelect: (selection: GraphSelection) => void;
}) {
  const t = useT();
  const [size, setSize] = useState({ width: 0, height: 0 });
  const weighted = useMemo(() => [...scopes].sort((a, b) => (b.claimIds.length + b.uncovered.length) - (a.claimIds.length + a.uncovered.length)), [scopes]);
  const rects = size.width > 0 && size.height > 0 ? sliceAreas(weighted, 0, 0, size.width, size.height) : [];
  return (
    <View
      onLayout={(event) => setSize({ width: event.nativeEvent.layout.width, height: 300 })}
      style={{ height: 300, flexDirection: "row", flexWrap: "wrap", borderWidth: 1, borderColor: theme.colors.border, borderRadius: 10, overflow: "hidden" }}
    >
      {rects.map((rect) => {
        const worst = rect.scope.worst;
        return (
          <Pressable
            key={rect.scope.scope}
            accessibilityRole="button"
            accessibilityLabel={t("shape.open_claim", { claim: rect.scope.scope })}
            onPress={() => onSelect({ claimId: rect.scope.claimIds[0] ?? rect.scope.scope })}
            style={{
              position: "absolute",
              left: rect.x,
              top: rect.y,
              width: rect.width,
              height: rect.height,
              backgroundColor: claimStateColor(theme, worst),
              opacity: 0.82,
              borderWidth: 1,
              borderColor: theme.colors.surface0,
              padding: 8,
            }}
          >
            <Text numberOfLines={1} style={{ color: theme.colors.accentForeground, fontSize: 12, fontWeight: "700" }}>{rect.scope.scope}</Text>
            <Text style={{ color: theme.colors.accentForeground, fontSize: 10, opacity: 0.9 }}>{t("shape.claims_count", { count: rect.scope.claimIds.length })}</Text>
            {rect.scope.uncovered.length > 0 && <Text style={{ color: theme.colors.accentForeground, fontSize: 10 }}>{t("shape.uncovered_count", { count: rect.scope.uncovered.length })}</Text>}
          </Pressable>
        );
      })}
    </View>
  );
}

function ScopeRow({ theme, compact, scope, claims, states, freshness, expanded, onToggle, onSelect }: {
  theme: ConsoleTheme;
  compact: boolean;
  scope: ScopeSummary;
  claims: Map<string, Claim>;
  states: Map<string, ProjectSummary["claims"][number]>;
  freshness: Map<string, ClaimFreshness> | undefined;
  expanded: boolean;
  onToggle: () => void;
  onSelect: (selection: GraphSelection) => void;
}) {
  const t = useT();
  const total = scope.claimIds.length + scope.uncovered.length;
  const horizons = freshness === undefined ? [] : scope.claimIds
    .map((id) => freshness.get(id)?.horizon)
    .filter((horizon): horizon is number => horizon !== undefined && horizon !== null);
  const nearest = horizons.length > 0 ? Math.min(...horizons) : null;
  const segments = [
    ...scope.counts.map((count) => ({ count: count.count, color: claimStateColor(theme, count.state), label: t(claimStateKey(count.state)) })),
    ...scope.uncovered.map(() => ({ count: 1, color: theme.colors.statusWarning, label: t("shape.uncovered_segment") })),
  ];
  return (
    <View style={{ borderWidth: 1, borderColor: theme.colors.border, borderRadius: 9, padding: compact ? 9 : 11, gap: 7 }}>
      <Text
        selectable
        numberOfLines={1}
        ellipsizeMode="middle"
        style={{ color: theme.colors.foreground, fontSize: 13, fontWeight: "700", fontFamily: "monospace", width: "100%" }}
      >
        {scope.scope}
      </Text>
      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center" }}>
        <Badge theme={theme} label={t("shape.worst", { state: t(claimStateKey(scope.worst)) })} color={claimStateColor(theme, scope.worst)} icon={claimStateIcon(scope.worst)} />
        <Badge theme={theme} label={t("shape.claims_count", { count: scope.claimIds.length })} icon="Boxes" />
        {scope.highRisk.length > 0 && <Badge theme={theme} label={t("shape.high_risk", { count: scope.highRisk.length })} tone="bad" icon="ShieldAlert" />}
        {scope.uncovered.length > 0 && <Badge theme={theme} label={t("shape.uncovered_count", { count: scope.uncovered.length })} tone="warn" icon="FileQuestion" />}
        {nearest !== null && (() => {
          const tone = freshnessTone(nearest, Date.now() / 1000) ?? "good";
          const days = daysLeft(nearest, Date.now() / 1000);
          return <Badge theme={theme} label={days < 0 ? t("freshness.horizon_expired") : t("freshness.horizon_in", { count: days })} tone={tone} icon="Clock3" />;
        })()}
      </View>
      {total > 0 && (
        <View style={{ flexDirection: "row", height: 8, borderRadius: 4, overflow: "hidden", borderWidth: 1, borderColor: theme.colors.border }}>
          {segments.map((segment, index) => (
            <View
              key={index}
              accessibilityLabel={segment.label}
              style={{ flex: Math.max(segment.count, 1), backgroundColor: segment.color, opacity: segment.label === t("shape.uncovered_segment") ? 0.45 : 1 }}
            />
          ))}
        </View>
      )}
      <Button
        theme={theme}
        compact
        label={expanded ? t("common.close") : t("common.open")}
        icon={expanded ? "ChevronUp" : "ChevronDown"}
        onPress={onToggle}
      />
      {expanded && (
        <View style={{ gap: 4 }}>
          {scope.claimIds
            .map((id) => ({ id, claim: claims.get(id), state: states.get(id)?.state ?? "never-checked" }))
            .sort((a, b) => stateOrder(a.state) - stateOrder(b.state) || a.id.localeCompare(b.id))
            .map(({ id, claim }) => (
              <Pressable
                key={id}
                accessibilityRole="button"
                accessibilityLabel={t("shape.open_claim", { claim: id })}
                onPress={() => onSelect({ claimId: id })}
                style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, alignItems: "center", paddingVertical: 4, borderRadius: 7, backgroundColor: theme.colors.surface2, paddingHorizontal: 8 }}
              >
                <Text selectable style={{ color: theme.colors.foreground, fontSize: 12, fontWeight: "600" }}>{id}</Text>
                {claim && <Text numberOfLines={1} style={{ color: theme.colors.foregroundMuted, fontSize: 11, flex: 1 }}>{claim.text}</Text>}
              </Pressable>
            ))}
          {scope.uncovered.map((path) => (
            <Text key={path} selectable style={{ color: theme.colors.foregroundMuted, fontSize: 11, fontFamily: "monospace" }}>{path}</Text>
          ))}
        </View>
      )}
    </View>
  );
}
