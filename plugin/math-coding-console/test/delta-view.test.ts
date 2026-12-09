import assert from "node:assert/strict";
import { test } from "node:test";
import { createElement } from "react";
import { act } from "react";
import TestRenderer from "react-test-renderer";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { claim, snapshot, theme } from "./fixtures";
import { host, renderWithHost } from "./host-stub";
// The stub is loaded first: it draws the interface with react-native-web, so
// the component must be read after the stub replaced react-native.
import { HostProvider } from "../client/host/context";
import { LocaleProvider } from "../client/i18n/provider";
import { buildProjectSummary, summarizeDelta, type SummaryDelta } from "../client/summary";
import { DeltaView } from "../client/delta-view";
// The stub is loaded first: it draws the interface with react-native-web, so
// the component must be read after the stub replaced react-native.
import { Pressable } from "react-native";

(globalThis as { IS_REACT_ACT_ENVIRONMENT?: boolean }).IS_REACT_ACT_ENVIRONMENT = true;

function movedDelta(): SummaryDelta {
  const previousData = snapshot([claim({ id: "stale", scope: ["bin/"], risk: "low" })]);
  previousData.map.states = [{ id: "stale", state: "outdated", source_changed: false, reason: "materials-changed" }];
  const currentData = snapshot([claim({ id: "stale", scope: ["bin/"], risk: "high" }), claim({ id: "joining", scope: ["bin/"] })]);
  currentData.map.claims = 2;
  currentData.map.verdict = "unknown";
  currentData.map.exit = 3;
  currentData.map.uncovered = ["bin/new-gap.ml"];
  currentData.map.states = [
    { id: "stale", state: "holds", source_changed: false, reason: "current" },
    { id: "joining", state: "never-checked", source_changed: false },
  ];
  return summarizeDelta(buildProjectSummary(previousData), buildProjectSummary(currentData));
}

test("the movement card counts the change without naming a cause", () => {
  const markup = renderWithHost(createElement(DeltaView, { theme, compact: false, delta: movedDelta() }));
  assert.ok(markup.includes("Movement"), "the card does not name the movement");
  assert.ok(markup.includes("since the previous snapshot of this session"), "the card hides the reach of the comparison");
  assert.ok(markup.includes("verdict: green → unknown"), "the card does not name the verdict change");
  assert.ok(markup.includes("1 claim changed state"), "the card does not count the changed claims");
  assert.ok(markup.includes("1 risk change"), "the card does not count the risk changes");
  assert.ok(markup.includes("1 claim joined the map"), "the card does not count the joined claims");
  assert.ok(markup.includes("1 path became uncovered"), "the card does not count the new holes");
  assert.ok(!markup.includes("materials changed"), "the collapsed card names a cause the delta must not carry");
});

test("a quiet comparison says so and offers no expansion", () => {
  const summary = buildProjectSummary(snapshot([claim({ id: "quiet" })]));
  const delta = summarizeDelta(summary, buildProjectSummary(snapshot([claim({ id: "quiet" })])));
  const markup = renderWithHost(createElement(DeltaView, { theme, compact: false, delta }));
  assert.ok(markup.includes("No movement since the last snapshot."), "the quiet card invents movement");
  assert.ok(!markup.includes("Inspect"), "the quiet card offers an expansion it does not have");
});

test("the expansion names the claims, risks and holes that moved", () => {
  let renderer: TestRenderer.ReactTestRenderer | undefined;
  const client = new QueryClient({ defaultOptions: { queries: { retry: false, enabled: false } } });
  act(() => {
    renderer = TestRenderer.create(
      createElement(
        QueryClientProvider,
        { client },
        createElement(
          HostProvider,
          { value: host, children: createElement(LocaleProvider, { children: createElement(DeltaView, {
            theme,
            compact: false,
            delta: movedDelta(),
          }) }) },
        ),
      ),
    );
  });
  const inspect = renderer!.root.findAllByType(Pressable)
    .find((button) => button.props.accessibilityLabel === "Inspect");
  assert.ok(inspect, "the card does not offer its detail");
  act(() => {
    inspect!.props.onPress();
  });
  const markup = JSON.stringify(renderer!.toJSON());
  assert.ok(markup.includes("stale"), "the expansion does not name the claim that moved");
  assert.ok(markup.includes("outdated") && markup.includes("holds"), "the expansion does not show both states");
  assert.ok(markup.includes("risk: low → high"), "the expansion does not show the risk change");
  assert.ok(markup.includes("joining"), "the expansion does not name the joined claim");
  assert.ok(markup.includes("bin/new-gap.ml"), "the expansion does not name the new hole");
  assert.ok(markup.includes("the evidence trail keeps the full history"), "the expansion hides the reach of the comparison");
});
