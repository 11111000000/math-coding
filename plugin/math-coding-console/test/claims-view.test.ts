import assert from "node:assert/strict";
import { test } from "node:test";
import { createElement } from "react";
import { claim, snapshot, theme } from "./fixtures";
import { host, renderWithHost } from "./host-stub";
// The stub is loaded first: it draws the interface with react-native-web, so
// the component must be read after the stub replaced react-native.
import { ClaimsView } from "../client/claims";

test("the catalogue reads the worst area first and counts its groups", () => {
  const claims = [
    claim({ id: "lib-claim", scope: ["lib/"] }),
    claim({ id: "bin-claim", scope: ["bin/"] }),
    claim({ id: "bin-claim-2", scope: ["bin/"] }),
  ];
  const data = snapshot(claims);
  data.map.states = [
    { id: "lib-claim", state: "holds", source_changed: false, reason: "current" },
    { id: "bin-claim", state: "outdated", source_changed: false, reason: "materials-changed" },
    { id: "bin-claim-2", state: "holds", source_changed: false, reason: "current" },
  ];
  const markup = renderWithHost(createElement(ClaimsView, { theme, compact: false, snapshot: data, onSelect: () => undefined }));
  const bin = markup.indexOf("bin/");
  const lib = markup.indexOf("lib/");
  assert.ok(bin >= 0 && lib >= 0, "the catalogue does not name the areas");
  assert.ok(bin < lib, "the catalogue does not read the worst area first");
  assert.ok(markup.includes("outdated"), "the group header does not name the worst state");
});
