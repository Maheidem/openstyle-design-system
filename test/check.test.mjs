import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { test } from "node:test";
import { checkApp } from "../scripts/check.mjs";
import { contrastRatio, normalizeColor, readJson } from "../scripts/lib.mjs";

const tokens = readJson("tokens/tokens.json");

/** A folder with the files given, removed after the test. */
function app(t, files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "ds-"));
  t.after(() => fs.rmSync(root, { recursive: true }));
  for (const [name, text] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(root, name)), { recursive: true });
    fs.writeFileSync(path.join(root, name), text);
  }
  return root;
}
const config = (palette, rules = []) => ({ palette: { knownDrift: {}, ...palette }, rules });

test("the three color syntaxes agree", () => {
  assert.equal(normalizeColor("rgba(91, 141, 239, 0.16)"), normalizeColor("0x295B8DEF"));
  assert.equal(normalizeColor("#e4574d"), normalizeColor("0xFFE4574D"));
  assert.equal(normalizeColor("4px"), null);
});

test("contrast of black on white is 21", () => {
  assert.equal(Math.round(contrastRatio("#000000", "#FFFFFF")), 21);
});

test("css: follows var() in each theme, and finds a wrong dark value", (t) => {
  const palette = { format: "css", files: ["a.css"], bindings: { ring: "color.focus.ring" } };
  const good = app(t, { "a.css": ":root { --os: #2563EB; }\n.dark { --os: #5B8DEF; }\n:root,\n.dark { --ring: var(--os); }" });
  assert.deepEqual(checkApp(config(palette), tokens, good).failures, []);
  const bad = app(t, { "a.css": ":root { --ring: #2563EB; }\n.dark { --ring: #000000; }" });
  assert.match(checkApp(config(palette), tokens, bad).failures[0], /^color ring: dark is #000000/);
});

test("kotlin: finds a missing field", (t) => {
  const kt = (name, v) => `val ${name} = OpenstyleColors(\n    ring = Color(${v}),\n)\n`;
  const root = app(t, { "C.kt": kt("MacLightColors", "0xFF2563EB") + kt("MacDarkColors", "0xFF5B8DEF") });
  const palette = { format: "kotlin", files: ["C.kt"], bindings: { ring: "color.focus.ring", live: "color.live.signal" } };
  const { failures } = checkApp(config(palette), tokens, root);
  assert.equal(failures.length, 1);
  assert.match(failures[0], /^color live: light is missing/);
});

test("swift: a color without a token fails until it has a reason", (t) => {
  const root = app(t, { "T.swift": "static let focus = hex(0x2563eb, 0x5b8def), odd = hex(0x111111, 0x222222)" });
  const palette = { format: "swift", files: ["T.swift"], bindings: { focus: "color.focus.ring" }, local: {} };
  assert.match(checkApp(config(palette), tokens, root).failures[0], /^color odd: no token/);
  assert.deepEqual(checkApp(config({ ...palette, local: { odd: "reason" } }), tokens, root).failures, []);
});

test("known drift does not fail, and is reported when it is fixed", (t) => {
  const palette = { format: "css", files: ["a.css"], bindings: { ring: "color.focus.ring" }, knownDrift: { ring: "reason" } };
  const drift = checkApp(config(palette), tokens, app(t, { "a.css": ":root { --ring: #000000; }" }));
  assert.deepEqual([drift.failures.length, drift.known.length], [0, 1]);
  const fixed = checkApp(config(palette), tokens, app(t, { "a.css": ":root { --ring: #2563EB; }\n.dark { --ring: #5B8DEF; }" }));
  assert.deepEqual([fixed.known.length, fixed.improved.length], [0, 1]);
});

test("rules: max, comments, exclude and near", (t) => {
  const root = app(t, { "s/a.ts": "bad\n// bad\n", "s/ui/b.ts": "bad\n", "s/c.ts": "anim(\n  Clear)\nanim(\n  Solid)\n" });
  const palette = { format: "css", files: [], bindings: {} };
  const rule = { id: "r", root: "s", extensions: [".ts"], pattern: "bad", exclude: ["ui/"], fix: "fix", max: 0 };
  assert.match(checkApp(config(palette, [rule]), tokens, root).failures[0], /^r: 1 found, 0 allowed/);
  assert.deepEqual(checkApp(config(palette, [{ ...rule, max: 1 }]), tokens, root).failures, []);
  const near = { ...rule, pattern: "anim", near: { pattern: "Clear", lines: 2 } };
  assert.match(checkApp(config(palette, [near]), tokens, root).failures[0], /1 found/);
});

test("a missing app folder fails", () => {
  assert.equal(checkApp(config({ format: "css", files: [], bindings: {} }), tokens, "/no/such/app").failures.length, 1);
});
