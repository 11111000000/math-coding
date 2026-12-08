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
import { buildProjectSummary } from "../client/summary";
import { ShapeView } from "../client/shape-view";
import { Pressable } from "react-native";

(globalThis as { IS_REACT_ACT_ENVIRONMENT?: boolean }).IS_REACT_ACT_ENVIRONMENT = true;

function shapeSnapshot() {
  const claims = [
    claim({ id: "lib-hold", scope: ["lib/"], risk: "high" }),
    claim({ id: "bin-stale", scope: ["bin/"], risk: "medium" }),
  ];
  const data = snapshot(claims);
  data.map.claims = 2;
  data.map.verdict = "unknown";
  data.map.exit = 3;
  data.map.uncovered = ["bin/uncovered.ml", "README.md"];
  data.map.states = [
    { id: "lib-hold", state: "holds", source_changed: false, reason: "tool-changed" },
    { id: "bin-stale", state: "outdated", source_changed: false, reason: "materials-changed" },
  ];
  return data;
}

test("the shape shows areas worst first and keeps holes visible", () => {
  const data = shapeSnapshot();
  const summary = buildProjectSummary(data);
  const markup = renderWithHost(createElement(ShapeView, {
    theme,
    compact: false,
    snapshot: data,
    summary,
    onSelect: () => undefined,
  }));
  const bin = markup.indexOf("bin/");
  const lib = markup.indexOf("lib/");
  assert.ok(bin >= 0 && lib >= 0, "the shape does not name the areas");
  assert.ok(bin < lib, "the shape does not read the worst area first");
  assert.ok(markup.includes("worst: outdated"), "the shape does not name the worst state");
  assert.ok(markup.includes("uncovered"), "the shape does not count the holes");
  assert.ok(markup.includes("uncovered at the project root"), "the shape does not show the root hole");
  assert.ok(markup.includes("The width of a segment"), "the shape does not explain its own strip");
});

test("the shape opens the claim behind an area", () => {
  const data = shapeSnapshot();
  const summary = buildProjectSummary(data);
  let opened: string | undefined;
  let renderer: TestRenderer.ReactTestRenderer | undefined;
  const client = new QueryClient({ defaultOptions: { queries: { retry: false, enabled: false } } });
  act(() => {
    renderer = TestRenderer.create(
      createElement(
        QueryClientProvider,
        { client },
        createElement(
          HostProvider,
          { value: host, children: createElement(LocaleProvider, {
            children: createElement(ShapeView, {
              theme,
              compact: false,
              snapshot: data,
              summary,
              onSelect: (selection) => { opened = selection.claimId; },
            }),
          }) },
        ),
      ),
    );
  });
  const open = renderer!.root.findAllByType(Pressable)
    .find((button) => button.props.accessibilityLabel === "Open");
  assert.ok(open, "the shape does not offer to open an area");
  act(() => {
    open!.props.onPress();
  });
  const claimButton = renderer!.root.findAllByType(Pressable)
    .find((button) => button.props.accessibilityLabel === "Open the claim bin-stale");
  assert.ok(claimButton, "the expanded area does not offer its claim");
  act(() => {
    claimButton!.props.onPress();
  });
  assert.equal(opened, "bin-stale");
});
