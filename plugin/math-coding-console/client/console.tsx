import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useEffect, useMemo, useRef, useState } from "react";
import { Pressable, ScrollView, Text, View } from "react-native";
import { preferencesDefinition, rpcSchemas, type SnapshotReady } from "../shared/schemas";
import type { ConsoleTheme } from "../shared/theme";
import {
  emptyHumanActionValues,
  humanActionArgv,
  humanActions,
  type HumanAction,
  type HumanActionValues,
} from "../shared/human-actions";
import { attentionContext, buildAttentionModel, snapshotSeconds } from "./attention";
import { AttentionView } from "./attention-view";
import { ClaimsView } from "./claims";
import { CommandPalette } from "./command-palette";
import { CoverageView } from "./coverage";
import { ClaimDetailView } from "./detail";
import { DeltaView } from "./delta-view";
import { EvidenceView } from "./evidence";
import { FilePreview } from "./file-preview";
import { InstrumentFrame } from "./frame";
import { LegendView } from "./legend";
import { PermissionsCard } from "./permissions";
import { GraphView, type GraphSelection } from "./graph";
import { useHost } from "./host/context";
import { HumanActionForm } from "./human-action";
import { buildHumanQueue, queueEvidenceComplete } from "./human-queue";
import { errorText, renderValue, useT } from "./i18n";
import { Badge, Body, Button, Card, Empty, Mono, Note, Segmented } from "./parts";
import { previewIsOpen } from "./preview-target";
import { QueueView } from "./queue-view";
import { RunConfirmation } from "./run-confirmation";
import { runScale } from "./run-scale";
import { ShapeView } from "./shape-view";
import { buildProjectSummary, buildVisitSummary, summarizeDelta, visitMemoryOf, type ProjectSummary, type SummaryDelta } from "./summary";
import { claimFreshness } from "./trail";
import { verdictColor, verdictKey } from "./vocabulary";

const VIEWS = [
  { value: "attention", labelKey: "panel.tab_now", icon: "UserRoundCheck" },
  { value: "shape", labelKey: "panel.tab_shape", icon: "FolderTree" },
  { value: "catalog", labelKey: "panel.tab_catalog", icon: "Boxes" },
] as const;

const CATALOG_VIEWS = [
  { value: "claims", labelKey: "panel.tab_claims", icon: "Boxes" },
  { value: "proof", labelKey: "panel.tab_proof", icon: "Workflow" },
  { value: "scope", labelKey: "panel.tab_scope", icon: "FolderTree" },
  { value: "evidence", labelKey: "panel.tab_evidence", icon: "History" },
] as const;

export interface ConsolePanelProps {
  theme: ConsoleTheme;
  layout: { compact: boolean; wide?: boolean };
  workspaceId: string;
}

export function ConsolePanel({ theme, layout, workspaceId }: ConsolePanelProps) {
  const compact = layout.compact;
  const wide = layout.wide ?? false;
  const { Modal, copyText, openSettings, useRpc, useSettings, useToast } = useHost();
  const t = useT();
  const queryClient = useQueryClient();
  const toast = useToast();
  const fetchSnapshot = useRpc(rpcSchemas.snapshot);
  const fetchEvidence = useRpc(rpcSchemas.evidence);
  const runChecks = useRpc(rpcSchemas.run);
  const applyDecision = useRpc(rpcSchemas.humanDecision);
  const settings = useSettings(preferencesDefinition);
  const [view, setView] = useState("attention");
  const [catalogView, setCatalogView] = useState("claims");
  const [showScopeGraph, setShowScopeGraph] = useState(false);
  const [expanded, setExpanded] = useState<ReadonlySet<string>>(new Set());
  const [selected, setSelected] = useState<GraphSelection | null>(null);
  const [confirmRun, setConfirmRun] = useState(false);
  const [decision, setDecision] = useState<{ action: HumanAction; values: HumanActionValues } | null>(null);
  const [previewPath, setPreviewPath] = useState<string | null>(null);
  const [paletteOpen, setPaletteOpen] = useState(false);
  const [delta, setDelta] = useState<SummaryDelta | null>(null);
  const [deltaVisit, setDeltaVisit] = useState(false);
  const lastSummary = useRef<ProjectSummary | null>(null);
  const visitSaved = useRef<string | null>(null);
  const autoRefreshSeconds = settings.status === "ready" ? settings.values?.autoRefreshSeconds ?? 0 : 0;
  const decisionsEnabled = settings.status === "ready" ? settings.values?.allowHumanDecisions ?? null : null;
  const run = useMutation({
    mutationFn: (vars: { full?: boolean }) =>
      runChecks({ workspaceId, confirmation: "RUN_CHECKS", full: vars.full }),
    onSuccess: ({ snapshot }) => {
      queryClient.setQueryData(["mathcoding-snapshot", workspaceId], snapshot);
      setConfirmRun(false);
      setView("attention");
      const holds = snapshot.map.states.filter((state) => state.state === "holds").length;
      toast.show(t("toast.checks_finished", { verdict: t(verdictKey(snapshot.map.verdict)), holds }), {
        variant: snapshot.map.verdict === "green" ? "success" : snapshot.map.verdict === "red" ? "error" : "warning",
      });
      void queryClient.invalidateQueries({ queryKey: ["mathcoding-claim", workspaceId] });
      void queryClient.invalidateQueries({ queryKey: ["mathcoding-evidence", workspaceId] });
      void queryClient.invalidateQueries({ queryKey: ["mathcoding-queue-evidence", workspaceId] });
    },
  });
  const decisionMutation = useMutation({
    mutationFn: (input: Parameters<typeof applyDecision>[0]) => applyDecision(input),
    onSuccess: ({ snapshot, message }) => {
      queryClient.setQueryData(["mathcoding-snapshot", workspaceId], snapshot);
      setDecision(null);
      toast.show(message.length > 0 ? message : t("toast.decision_recorded"), { variant: "success" });
      void queryClient.invalidateQueries({ queryKey: ["mathcoding-claim", workspaceId] });
      void queryClient.invalidateQueries({ queryKey: ["mathcoding-evidence", workspaceId] });
      void queryClient.invalidateQueries({ queryKey: ["mathcoding-queue-evidence", workspaceId] });
    },
  });
  const snapshotQuery = useQuery({
    queryKey: ["mathcoding-snapshot", workspaceId],
    queryFn: () => fetchSnapshot({ workspaceId }),
    retry: false,
    refetchOnWindowFocus: true,
    refetchInterval: !run.isPending && autoRefreshSeconds > 0 ? autoRefreshSeconds * 1000 : false,
  });
  const refresh = () => {
    void queryClient.invalidateQueries({ queryKey: ["mathcoding-snapshot", workspaceId] });
    void queryClient.invalidateQueries({ queryKey: ["mathcoding-claim", workspaceId] });
    void queryClient.invalidateQueries({ queryKey: ["mathcoding-evidence", workspaceId] });
    void queryClient.invalidateQueries({ queryKey: ["mathcoding-queue-evidence", workspaceId] });
  };
  const toggleClaim = (claimId: string) => {
    setExpanded((current) => {
      const next = new Set(current);
      if (next.has(claimId)) next.delete(claimId);
      else next.add(claimId);
      return next;
    });
  };
  const snapshot = snapshotQuery.data?.status === "ready" ? snapshotQuery.data : undefined;
  const canonicalNow = snapshot ? snapshotSeconds(snapshot) : 0;
  const attention = useMemo(() => snapshot ? buildAttentionModel(snapshot, canonicalNow) : undefined, [snapshot, canonicalNow]);
  const briefContext = useMemo(() => snapshot && attention ? attentionContext(snapshot, attention) : undefined, [snapshot, attention]);
  const scale = useMemo(() => snapshot ? runScale(snapshot) : undefined, [snapshot]);
  const summary = useMemo(() => snapshot ? buildProjectSummary(snapshot) : undefined, [snapshot]);
  useEffect(() => {
    if (!summary) return;
    if (lastSummary.current) {
      setDelta(summarizeDelta(lastSummary.current, summary));
      setDeltaVisit(false);
    }
    lastSummary.current = summary;
  }, [summary]);
  /**
   * The movement since the last visit.
   *
   * The note the human's previous visit left in the preferences names the
   * states they saw; the card compares them with what the map says now and
   * names itself honestly: this movement is since the last visit, and the
   * trail of the project keeps the fuller history.
   */
  const lastVisit = settings.status === "ready" ? settings.values?.lastVisit ?? null : null;
  useEffect(() => {
    if (!summary || !snapshot || !lastVisit || delta) return;
    if (lastVisit.revision === snapshot.revision) return;
    setDelta(summarizeDelta(buildVisitSummary(lastVisit), summary));
    setDeltaVisit(true);
  }, [summary, snapshot, lastVisit, delta]);
  /** The console writes the note for the next visit once per revision. */
  useEffect(() => {
    if (!summary || !snapshot || settings.status !== "ready") return;
    if (settings.values === undefined || settings.revision === undefined || settings.save === undefined) return;
    if (visitSaved.current === snapshot.revision) return;
    visitSaved.current = snapshot.revision;
    void settings.save(
      { ...settings.values, lastVisit: visitMemoryOf(summary, snapshot.revision, Math.floor(Date.now() / 1000)) },
      settings.revision,
    );
  }, [summary, snapshot, settings.status, settings.values, settings.revision]);
  /**
   * The newest evidence of every condition of every claim.
   *
   * The trail is read newest first. The console keeps reading pages until
   * every condition has a record, so a condition never looks untested
   * because a page ended too early. When the trail is longer than the pages
   * the console reads, it says so instead of showing an untested condition
   * as if it had no evidence at all.
   */
  const evidenceQuery = useQuery({
    queryKey: ["mathcoding-queue-evidence", workspaceId, snapshot?.revision],
    queryFn: async () => {
      const records = [] as Awaited<ReturnType<typeof fetchEvidence>>["records"];
      let cursor = 0;
      let exhausted = false;
      for (let page = 0; page < 10; page += 1) {
        const result = await fetchEvidence({ workspaceId, cursor, limit: 200 });
        records.push(...result.records);
        if (!snapshot || queueEvidenceComplete(records, snapshot.claims)) break;
        if (result.nextCursor === null) { exhausted = true; break; }
        cursor = result.nextCursor;
      }
      return {
        records,
        complete: snapshot ? queueEvidenceComplete(records, snapshot.claims) : true,
        exhausted,
      };
    },
    enabled: Boolean(snapshot),
    retry: false,
  });
  const queue = useMemo(
    () => snapshot && attention ? buildHumanQueue(snapshot, attention, evidenceQuery.data?.records ?? []) : undefined,
    [snapshot, attention, evidenceQuery.data],
  );
  const freshness = useMemo(
    () => snapshot ? claimFreshness(evidenceQuery.data?.records ?? [], canonicalNow) : undefined,
    [snapshot, canonicalNow, evidenceQuery.data],
  );
  /**
   * The manual steps of the method for the current map.
   *
   * The steps come from the canonical map and from the declared
   * specification. The console offers them; the program performs them.
   */
  const actions = useMemo(
    () => snapshot
      ? humanActions(
        {
          claims: snapshot.claims,
          states: snapshot.map.states,
          policyConfigured: snapshot.policyConfigured,
          coverage: snapshot.map.coverage
            ? { claim_budget: snapshot.map.coverage.claim_budget, claim_excess: snapshot.map.coverage.claim_excess }
            : undefined,
        },
        canonicalNow,
      )
      : [],
    [snapshot, canonicalNow],
  );
  const openDecision = (action: HumanAction) => {
    const owner = renderValue(t, action.owner);
    const by = owner !== "" ? owner : snapshot?.map.goal?.by ?? "";
    setDecision({ action, values: { ...emptyHumanActionValues(), by } });
  };
  const confirmDecision = () => {
    if (!decision) return;
    const action = decision.action;
    const values = decision.values;
    try {
      humanActionArgv(action, values);
    } catch (problem) {
      toast.error(errorText(t, problem));
      return;
    }
    const days = values.validForDays.trim();
    decisionMutation.mutate({
      workspaceId,
      confirmation: "APPLY_HUMAN_DECISION",
      kind: action.kind,
      claimId: action.claimId ?? undefined,
      authority: action.authority ?? undefined,
      by: values.by.trim(),
      reason: values.reason.trim() === "" ? undefined : values.reason.trim(),
      outcome: values.outcome === "" ? undefined : values.outcome,
      validForDays: days === "" ? undefined : Number(days),
      recovery: values.recovery.trim() === "" ? undefined : values.recovery.trim(),
    });
  };
  const runEnabled = settings.status === "ready" ? settings.values?.allowRunChecks ?? null : null;
  const snapshotError = snapshotQuery.error ? String(snapshotQuery.error) : null;
  const workspaceBusy = snapshotError?.includes("busy") ?? false;
  const views = VIEWS.map((option) => ({ value: option.value, label: t(option.labelKey), icon: option.icon }));
  const catalogViews = CATALOG_VIEWS.map((option) => ({ value: option.value, label: t(option.labelKey), icon: option.icon }));
  /** Ctrl+K (or Cmd+K) opens the palette where a keyboard exists. */
  useEffect(() => {
    const global = globalThis as { addEventListener?: (type: string, listener: (event: { key: string; ctrlKey?: boolean; metaKey?: boolean; preventDefault?: () => void }) => void) => void; removeEventListener?: (type: string, listener: (event: { key: string; ctrlKey?: boolean; metaKey?: boolean; preventDefault?: () => void }) => void) => void };
    if (typeof global.addEventListener !== "function") return;
    const listener = (event: { key: string; ctrlKey?: boolean; metaKey?: boolean; preventDefault?: () => void }) => {
      if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === "k") {
        event.preventDefault?.();
        setPaletteOpen((open) => !open);
      }
    };
    global.addEventListener("keydown", listener);
    return () => global.removeEventListener?.("keydown", listener);
  }, []);
  return (
    <View style={{ flex: 1, backgroundColor: theme.colors.surface0 }}>
      {snapshotQuery.isPending ? (
        <Empty theme={theme} title={t("panel.loading_map")} detail={t("panel.loading_map_detail")} icon="Workflow" />
      ) : snapshotQuery.isError ? (
        <View style={{ padding: compact ? 14 : 22, gap: 12 }}>
          <Empty theme={theme} title={workspaceBusy ? t("panel.busy_title") : t("panel.unavailable_title")} detail={workspaceBusy ? t("panel.busy_detail") : t("panel.unavailable_detail")} icon={workspaceBusy ? "Clock3" : "ShieldX"} />
          <Note theme={theme} tone="bad">{t("panel.refresh_failed", { error: snapshotError ?? "" })}</Note>
          <Button theme={theme} label={t("panel.retry_snapshot")} icon="RefreshCw" onPress={refresh} />
        </View>
      ) : snapshotQuery.data?.status === "not-initialized" ? (
        <View style={{ padding: compact ? 14 : 22 }}>
          <Card theme={theme} compact={compact}>
            <Empty theme={theme} title={t("panel.not_initialized_title")} detail={snapshotQuery.data.workspace.directory} icon="Map" />
            <Body theme={theme} muted>{t("panel.not_initialized_body")}</Body>
            <Mono theme={theme}>mathc init</Mono>
            <Button
              theme={theme}
              compact
              label={t("panel.copy_init")}
              icon="Clipboard"
              onPress={() => {
                void copyText("mathc init").then(() => toast.show(t("panel.init_copied"))).catch(() => toast.error(t("toast.brief_not_copied")));
              }}
            />
          </Card>
        </View>
      ) : snapshot && attention && briefContext ? (
        <View style={{ flex: 1, flexDirection: compact && !wide ? "column" : "row" }}>
          <View style={{ flex: 1 }}>
            <ScrollView nestedScrollEnabled stickyHeaderIndices={[0]} contentContainerStyle={{ padding: compact ? 10 : 16, gap: 10 }}>
              {summary && snapshot && (
                <NowBar theme={theme} compact={compact} snapshot={snapshot} onSearch={() => setPaletteOpen(true)} onRun={() => setConfirmRun(true)} running={run.isPending} runEnabled={runEnabled} />
              )}
              {summary && (
                <InstrumentFrame theme={theme} compact={compact} snapshot={snapshot} summary={summary} attention={attention} onRefresh={refresh} refreshing={snapshotQuery.isFetching} onRun={() => setConfirmRun(true)} running={run.isPending} runEnabled={runEnabled} />
              )}
              <Segmented theme={theme} options={views} value={view} onChange={(value) => { setView(value); if (value !== "catalog") setShowScopeGraph(false); }} />
              {view === "attention" && queue && briefContext && (wide ? (
                <View style={{ flexDirection: "row", alignItems: "flex-start", gap: 10 }}>
                  <View style={{ flex: 1, gap: 10 }}>
                    {delta && <DeltaView theme={theme} compact={compact} delta={delta} visit={deltaVisit} />}
                  </View>
                  <View style={{ flex: 1, gap: 10 }}>
                    <QueueView
                      theme={theme}
                      compact={compact}
                      queue={queue}
                      context={briefContext}
                      actions={actions}
                      decisionsEnabled={decisionsEnabled === true}
                      onTakeAction={openDecision}
                      onOpenFile={setPreviewPath}
                      onSelect={setSelected}
                      trailComplete={evidenceQuery.data?.complete ?? true}
                      trailExhausted={evidenceQuery.data?.exhausted ?? true}
                    />
                    <AttentionView theme={theme} compact={compact} model={attention} context={briefContext} now={canonicalNow} onSelect={setSelected} onRun={() => setConfirmRun(true)} runEnabled={runEnabled === true} />
                    <PermissionsCard theme={theme} compact={compact} runEnabled={runEnabled} decisionsEnabled={decisionsEnabled} onOpenSettings={openSettings} />
                    <LegendView theme={theme} compact={compact} />
                  </View>
                </View>
              ) : (
                <>
                  {delta && <DeltaView theme={theme} compact={compact} delta={delta} visit={deltaVisit} />}
                  <QueueView
                    theme={theme}
                    compact={compact}
                    queue={queue}
                    context={briefContext}
                    actions={actions}
                    decisionsEnabled={decisionsEnabled === true}
                    onTakeAction={openDecision}
                    onOpenFile={setPreviewPath}
                    onSelect={setSelected}
                    trailComplete={evidenceQuery.data?.complete ?? true}
                    trailExhausted={evidenceQuery.data?.exhausted ?? true}
                  />
                  <AttentionView theme={theme} compact={compact} model={attention} context={briefContext} now={canonicalNow} onSelect={setSelected} onRun={() => setConfirmRun(true)} runEnabled={runEnabled === true} />
                  <PermissionsCard theme={theme} compact={compact} runEnabled={runEnabled} decisionsEnabled={decisionsEnabled} onOpenSettings={openSettings} />
                  <LegendView theme={theme} compact={compact} />
                </>
                )
              )}
              {view === "shape" && summary && (
                <ShapeView theme={theme} compact={compact} snapshot={snapshot} summary={summary} freshness={freshness} wide={wide} onSelect={setSelected} />
              )}
              {view === "catalog" && (
                <>
                  <Segmented
                    theme={theme}
                    options={catalogViews}
                    value={catalogView}
                    onChange={(value) => { setCatalogView(value); setShowScopeGraph(false); }}
                  />
                  {catalogView === "claims" && <ClaimsView theme={theme} compact={compact} snapshot={snapshot} onSelect={setSelected} />}
                  {catalogView === "proof" && <GraphView theme={theme} compact={compact} snapshot={snapshot} mode="proof" expanded={expanded} onToggleClaim={toggleClaim} selected={selected} onSelect={setSelected} />}
                  {catalogView === "scope" && (
                    showScopeGraph
                      ? <GraphView theme={theme} compact={compact} snapshot={snapshot} mode="scope" expanded={expanded} onToggleClaim={toggleClaim} selected={selected} onSelect={setSelected} onClose={() => setShowScopeGraph(false)} />
                      : <CoverageView theme={theme} compact={compact} snapshot={snapshot} onSelect={setSelected} onOpenScope={() => setShowScopeGraph(true)} />
                  )}
                  {catalogView === "evidence" && <EvidenceView theme={theme} compact={compact} snapshot={snapshot} />}
                </>
              )}
            </ScrollView>
          </View>
          {selected && (
            <ClaimDetailView theme={theme} compact={compact} snapshot={snapshot} selection={selected} onClose={() => setSelected(null)} onSelect={setSelected} onRefresh={refresh} onOpenFile={setPreviewPath} />
          )}
        </View>
      ) : null}
      {previewIsOpen(previewPath) && (
        <FilePreview theme={theme} compact={compact} workspaceId={workspaceId} path={previewPath} onClose={() => setPreviewPath(null)} />
      )}
      <Modal title={t("panel.run_modal_title")} open={confirmRun} onOpenChange={(open) => { if (!run.isPending) setConfirmRun(open); }}>
        <RunConfirmation
          theme={theme}
          scale={scale}
          running={run.isPending}
          error={run.isError ? run.error : null}
          onCancel={() => setConfirmRun(false)}
          onRun={() => run.mutate({})}
          onRunFull={() => run.mutate({ full: true })}
        />
      </Modal>
      {decision && (
        <Modal title={t("panel.decision_modal_title")} open onOpenChange={(open) => { if (!open && !decisionMutation.isPending) setDecision(null); }}>
          <HumanActionForm
            theme={theme}
            action={decision.action}
            values={decision.values}
            onChange={(values) => setDecision({ action: decision.action, values })}
            running={decisionMutation.isPending}
            error={decisionMutation.isError ? decisionMutation.error : null}
            onCancel={() => setDecision(null)}
            onConfirm={confirmDecision}
          />
        </Modal>
      )}
      {snapshot && (
        <CommandPalette
          theme={theme}
          snapshot={snapshot}
          visible={paletteOpen}
          onClose={() => setPaletteOpen(false)}
          onSelect={(claimId) => setSelected({ claimId })}
          onOpenFile={setPreviewPath}
          onTab={(tab) => setView(tab)}
          onRun={() => setConfirmRun(true)}
          runEnabled={runEnabled === true}
        />
      )}
    </View>
  );
}

/**
 * The bar that never scrolls away: the verdict, the next action, the search.
 *
 * The answer to "what do I do now" is pinned to the top of the panel, so the
 * depth below never buries it.
 */
function NowBar({ theme, compact, snapshot, onSearch, onRun, running, runEnabled }: {
  theme: ConsoleTheme;
  compact: boolean;
  snapshot: NonNullable<SnapshotReady>;
  onSearch: () => void;
  onRun: () => void;
  running: boolean;
  runEnabled: boolean | null;
}) {
  const t = useT();
  return (
    <View style={{
      flexDirection: "row",
      alignItems: "center",
      gap: 8,
      backgroundColor: theme.colors.surface0,
      borderBottomWidth: 1,
      borderBottomColor: theme.colors.border,
      paddingHorizontal: compact ? 10 : 16,
      paddingVertical: 7,
    }}>
      <Badge theme={theme} label={t(verdictKey(snapshot.map.verdict)).toUpperCase()} color={verdictColor(theme, snapshot.map.verdict)} icon={snapshot.map.verdict === "green" ? "Check" : snapshot.map.verdict === "red" ? "X" : "CircleHelp"} />
      <Text numberOfLines={1} style={{ color: theme.colors.foregroundMuted, fontSize: 12, flex: 1, minWidth: 0 }}>{snapshot.map.next}</Text>
      <Pressable accessibilityRole="button" accessibilityLabel={t("palette.open")} onPress={onSearch} style={{ paddingHorizontal: 8, paddingVertical: 5 }}>
        <Text style={{ color: theme.colors.accent, fontSize: 12, fontWeight: "600" }}>{t("palette.open")}</Text>
      </Pressable>
      <Button theme={theme} compact label={running ? t("panel.running") : compact ? t("panel.run_compact") : t("attention.run_checks")} icon="Play" onPress={onRun} disabled={running || runEnabled !== true} />
    </View>
  );
}
