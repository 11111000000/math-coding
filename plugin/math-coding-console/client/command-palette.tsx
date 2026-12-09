import { useEffect, useMemo, useState } from "react";
import { Pressable, Text, View } from "react-native";
import type { ClaimState } from "../shared/domain";
import { rpcSchemas, type SnapshotReady } from "../shared/schemas";
import type { ConsoleTheme } from "../shared/theme";
import { useHost } from "./host/context";
import { useT } from "./i18n";
import { Badge, Empty, SearchBox } from "./parts";
import { claimStateColor, claimStateIcon, claimStateKey } from "./vocabulary";

export type PaletteTab = "attention" | "shape" | "catalog";

interface PaletteRow {
  key: string;
  kind: "claim" | "file" | "tab" | "action";
  title: string;
  detail: string;
  state?: ClaimState;
  activate: () => void;
}

/**
 * The palette: one input for every place the console can go.
 *
 * It searches what the snapshot already carries — claims, the files the
 * claims name, the tabs, the actions — and goes there on one tap. It opens
 * with Ctrl+K where a keyboard exists, and with the search button everywhere.
 */
export function CommandPalette({ theme, snapshot, visible, onClose, onSelect, onOpenFile, onTab, onRun, runEnabled }: {
  theme: ConsoleTheme;
  snapshot: SnapshotReady;
  visible: boolean;
  onClose: () => void;
  onSelect: (claimId: string) => void;
  onOpenFile: (path: string) => void;
  onTab: (tab: PaletteTab) => void;
  onRun: () => void;
  runEnabled: boolean;
}) {
  const { Modal, useRpc } = useHost();
  const t = useT();
  const [query, setQuery] = useState("");
  const fetchFile = useRpc(rpcSchemas.file);
  useEffect(() => { if (visible) setQuery(""); }, [visible]);
  useEffect(() => {
    if (!visible) return;
    const global = globalThis as { addEventListener?: (type: string, listener: (event: { key: string; ctrlKey?: boolean; metaKey?: boolean; preventDefault?: () => void }) => void) => void; removeEventListener?: (type: string, listener: (event: { key: string; ctrlKey?: boolean; metaKey?: boolean; preventDefault?: () => void }) => void) => void };
    if (typeof global.addEventListener !== "function") return;
    const listener = (event: { key: string; ctrlKey?: boolean; metaKey?: boolean; preventDefault?: () => void }) => {
      if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === "k") {
        event.preventDefault?.();
        onClose();
      }
      if (event.key === "Escape") onClose();
    };
    global.addEventListener("keydown", listener);
    return () => global.removeEventListener?.("keydown", listener);
  }, [visible, onClose]);
  const states = useMemo(() => new Map(snapshot.map.states.map((state) => [state.id, state.state])), [snapshot]);
  const rows = useMemo<PaletteRow[]>(() => {
    const normalized = query.trim().toLowerCase();
    const all: PaletteRow[] = [
      ...snapshot.claims.map((claim) => {
        const state = states.get(claim.id);
        return {
          key: `claim:${claim.id}`,
          kind: "claim" as const,
          title: claim.id,
          detail: claim.text,
          state,
          activate: () => { onClose(); onSelect(claim.id); },
        };
      }),
      ...[...new Set(snapshot.claims.flatMap((claim) => claim.source ? [claim.source.path] : []))].map((path) => ({
        key: `file:${path}`,
        kind: "file" as const,
        title: path,
        detail: t("palette.file_source"),
        activate: () => {
          void fetchFile({ workspaceId: snapshot.workspace.id, path }).then(() => onOpenFile(path)).catch(() => onOpenFile(path));
        },
      })),
      ...([
        ["attention", t("panel.tab_now")],
        ["shape", t("panel.tab_shape")],
        ["catalog", t("panel.tab_catalog")],
      ] as Array<[PaletteTab, string]>).map(([tab, label]) => ({
        key: `tab:${tab}`,
        kind: "tab" as const,
        title: label,
        detail: t("palette.tab_detail"),
        activate: () => { onClose(); onTab(tab); },
      })),
      {
        key: "action:run",
        kind: "action",
        title: t("attention.run_checks"),
        detail: t("palette.action_detail"),
        activate: () => { onClose(); onRun(); },
      },
    ];
    if (normalized === "") return all.slice(0, 12);
    return all.filter((row) => `${row.title} ${row.detail}`.toLowerCase().includes(normalized)).slice(0, 12);
  }, [query, snapshot, states, t, onClose, onSelect, onOpenFile, onTab, onRun, fetchFile, snapshot.workspace.id, runEnabled]);
  const runEnabledNote = rows.some((row) => row.key === "action:run") && !runEnabled;
  if (!visible) return null;
  return (
    <Modal title={t("palette.title")} open onOpenChange={(open) => { if (!open) onClose(); }}>
      <View style={{ gap: 10 }}>
        <SearchBox theme={theme} value={query} onChange={setQuery} placeholder={t("palette.placeholder")} />
        {rows.length === 0 ? (
          <Empty theme={theme} title={t("palette.empty_title")} detail={t("palette.empty_detail")} icon="SearchX" />
        ) : (
          <View style={{ gap: 4 }}>
            {rows.map((row) => (
              <Pressable
                key={row.key}
                accessibilityRole="button"
                accessibilityLabel={`${row.kind}: ${row.title}`}
                onPress={row.activate}
                style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, alignItems: "center", padding: 9, borderRadius: 8, backgroundColor: theme.colors.surface2 }}
              >
                {row.state && <Badge theme={theme} label={t(claimStateKey(row.state))} color={claimStateColor(theme, row.state)} icon={claimStateIcon(row.state)} />}
                <Text selectable style={{ color: theme.colors.foreground, fontSize: 13, fontWeight: "600" }}>{row.title}</Text>
                <Text numberOfLines={1} style={{ color: theme.colors.foregroundMuted, fontSize: 11, flex: 1 }}>{row.detail}</Text>
                {row.key === "action:run" && !runEnabled && <Badge theme={theme} label={t("permissions.off")} tone="neutral" />}
              </Pressable>
            ))}
          </View>
        )}
        <Text style={{ color: theme.colors.foregroundMuted, fontSize: 11 }}>{runEnabledNote ? t("palette.run_closed_note") : t("palette.hint")}</Text>
      </View>
    </Modal>
  );
}
