#!/usr/bin/env node
/**
 * Deterministic Design System Validator (cross-agent / zero dependencies):
 *  1. Validates W3C DTCG 2025.10 schema ($type, $value, $description) on tokens/tokens.json
 *  2. Computes WCAG 2.1 contrast ratios for all canonical Light & Dark pairs
 *  3. Validates the component and icon contract of each app in consumers/
 *  4. Validates that each color binding in consumers/ points to a color token
 *  5. Validates that the generated part of the Swift package agrees with its sources
 */
import { colorsAt, consumerIds, contrastRatio, readJson } from "./lib.mjs";
import { swiftDrift } from "./swift.mjs";

const errors = [];

function fail(code, msg, fix) {
  errors.push(`[${code}] ${msg}${fix ? `\n    Fix: ${fix}` : ""}`);
}

const tokens = readJson("tokens/tokens.json");

const shadowLayer = (v) => /^(#|rgba\()/.test(v?.color) && ["offsetX", "offsetY", "blur", "spread"].every((k) => /^-?[\d.]+px$/.test(v[k]));
/** Shape of the value of each type. Colors have their own check. */
const validValue = {
  dimension: (v) => /^[\d.]+(dp|px)$/.test(v),
  duration: (v) => /^\d+ms$/.test(v),
  cubicBezier: (v) => Array.isArray(v) && v.length === 4 && v.every(Number.isFinite),
  typography: (v) => v.fontFamily && v.fontWeight && ["fontSize", "lineHeight", "letterSpacing"].every((k) => /^-?[\d.]+(sp|px)$/.test(v[k])),
  shadow: (v, tok) => shadowLayer(v) && shadowLayer(tok.$extensions?.openstyle?.dark),
};

// 1. Recursive W3C DTCG leaf validator
let leafCount = 0;
function walkTokens(node, trail = []) {
  if (!node || typeof node !== "object") return;
  if ("$value" in node) {
    leafCount++;
    const keyPath = trail.join(".");
    if (!node.$type || typeof node.$type !== "string") {
      fail("DTCG-001", `Token '${keyPath}' is missing '$type'.`, "Add a valid W3C DTCG '$type' (color, dimension, fontFamily, typography).");
    }
    if (!node.$description || typeof node.$description !== "string" || node.$description.trim().length < 8) {
      fail("DTCG-002", `Token '${keyPath}' has missing or too-short '$description'.`, "Provide a clear semantic '$description' so AI agents know when (and when not) to use this token.");
    }
    if (validValue[node.$type]?.(node.$value, node) === false) {
      fail("DTCG-006", `Token '${keyPath}' has an invalid ${node.$type} value: ${JSON.stringify(node.$value)}.`, "Copy the form of another token of that type. A shadow also needs a dark value.");
    }
    if (node.$type === "color") {
      const val = String(node.$value);
      const validColor = /^#[0-9A-Fa-f]{6}$/.test(val) || /^rgba\(\s*\d+,\s*\d+,\s*\d+,\s*0?\.\d+\s*\)$/.test(val);
      if (!validColor) {
        fail("DTCG-003", `Color token '${keyPath}' has invalid value '${val}'.`, "Use 6-digit #RRGGBB hex or rgba(r, g, b, a).");
      }
      const dark = node.$extensions?.openstyle?.dark;
      if (!dark) {
        fail("DTCG-004", `Color token '${keyPath}' is missing '$extensions.openstyle.dark'.`, "Define explicit Dark Mode counterpart in $extensions.openstyle.dark.");
      }
    }
    return;
  }
  for (const [k, v] of Object.entries(node)) {
    if (k.startsWith("$") || k === "meta") continue;
    if (v && typeof v === "object") walkTokens(v, [...trail, k]);
  }
}
walkTokens(tokens);

if (leafCount < 20) {
  fail("DTCG-005", `Expected >= 20 DTCG tokens, found ${leafCount}.`, "Verify tokens/tokens.json was not truncated.");
}

// 2. WCAG 2.1 Contrast Ratio verification (Light & Dark)
const c = tokens.color;
const getMode = (tok, mode) => (mode === "light" ? tok.$value : tok.$extensions.openstyle.dark);

const contrastChecks = [
  { name: "foreground on background", fg: c.neutral.foreground, bg: c.neutral.background, min: 7.0 },
  { name: "foreground on surface", fg: c.neutral.foreground, bg: c.neutral.surface, min: 7.0 },
  { name: "mutedForeground on background", fg: c.neutral.mutedForeground, bg: c.neutral.background, min: 4.5 },
  { name: "mutedForeground on surface", fg: c.neutral.mutedForeground, bg: c.neutral.surface, min: 4.5 },
  { name: "primaryForeground on primary", fg: c.neutral.primaryForeground, bg: c.neutral.foreground, min: 7.0 },
  { name: "darkCapsuleInk on darkCapsuleBg", fg: c.neutral.darkCapsuleInk, bg: c.neutral.darkCapsuleBg, min: 7.0 },
  { name: "focus.ink on surface", fg: c.focus.ink, bg: c.neutral.surface, min: 4.5 },
  { name: "focus.ink on background", fg: c.focus.ink, bg: c.neutral.background, min: 4.5 },
  { name: "live.signal on surface", fg: c.live.signal, bg: c.neutral.surface, min: 4.5 },
  { name: "feedback.destructive on surface", fg: c.feedback.destructive, bg: c.neutral.surface, min: 4.5 },
  { name: "feedback.success on surface", fg: c.feedback.success, bg: c.neutral.surface, min: 4.5 },
  { name: "feedback.warning on surface", fg: c.feedback.warning, bg: c.neutral.surface, min: 4.5 },
  ...Object.entries(c.speaker).map(([name, fg]) => ({ name: `${name} on surface`, fg, bg: c.neutral.surface, min: 4.5 })),
  { name: "foreground on surfaceRaised", fg: c.neutral.foreground, bg: c.neutral.surfaceRaised, min: 7.0 },
  { name: "mutedForeground on surfaceRaised", fg: c.neutral.mutedForeground, bg: c.neutral.surfaceRaised, min: 4.5 },
  { name: "mutedForeground on sidebarSolid", fg: c.neutral.mutedForeground, bg: c.material.sidebarSolid, min: 4.5 },
  { name: "overlay.ink on overlay.capsule", fg: c.overlay.ink, bg: c.overlay.capsule, min: 7.0 },
  // A folder accent is an icon, not text: WCAG 1.4.11 asks for 3:1.
  ...Object.entries(c.folder).map(([name, fg]) => ({ name: `folder ${name} on sidebarSolid`, fg, bg: c.material.sidebarSolid, min: 3.0 })),
];

for (const mode of ["light", "dark"]) {
  for (const chk of contrastChecks) {
    const fgHex = getMode(chk.fg, mode);
    const bgHex = getMode(chk.bg, mode);
    const ratio = contrastRatio(fgHex, bgHex);
    if (ratio === null) {
      fail("WCAG-000", `Cannot compute contrast for '${chk.name}' (${mode}): ${fgHex} vs ${bgHex}.`);
    } else if (ratio < chk.min) {
      fail(
        "WCAG-001",
        `Contrast too low for '${chk.name}' (${mode}): ${ratio.toFixed(2)}:1 < ${chk.min}:1 (${fgHex} on ${bgHex}).`,
        "Adjust token luminance in tokens/tokens.json to satisfy WCAG AA/AAA.",
      );
    }
  }
}

// 3. Component and icon contracts, and 4. color bindings, of each app
const nativeField = {
  "electron-web": { component: "reactName", icon: "lucide" },
  "android-compose": { component: "composeName", icon: "compose" },
  "macos-swiftui": { component: "swiftName", icon: "sfSymbol" },
};
const counts = [];
for (const id of consumerIds()) {
  const consumer = readJson(`consumers/${id}.json`);
  const native = nativeField[consumer.platform];
  if (!native) {
    fail("APP-001", `consumers/${id}.json has the unknown platform '${consumer.platform}'.`, `Use one of: ${Object.keys(nativeField).join(", ")}.`);
    continue;
  }
  const seen = new Set();
  const once = (kind, file, key) => {
    if (seen.has(`${kind}:${key}`)) fail("APP-003", `Duplicate ${kind} id '${key}' in ${file}.`);
    seen.add(`${kind}:${key}`);
  };
  const { components } = readJson(consumer.contract.components);
  for (const comp of components) {
    if (!comp.id || !comp.name || !comp.description || !comp[native.component] || !comp.constraints?.length) {
      fail("COMP-001", `Component '${comp.id || comp.name}' in ${consumer.contract.components} needs id, name, description, ${native.component} and constraints.`);
    }
    for (const [name, g] of Object.entries(comp.geometry ?? {})) {
      if (!Number.isFinite(g.value) || !(g.use?.length >= 8)) fail("COMP-002", `Geometry '${name}' of '${comp.id}' in ${consumer.contract.components} needs a number and its use, in 8 letters or more.`);
      once("geometry", consumer.contract.components, name);
    }
    once("component", consumer.contract.components, comp.id);
  }
  const icons = readJson(consumer.contract.icons).categories.flatMap((cat) => cat.icons);
  for (const ic of icons) {
    if (!ic.id || !(ic[native.icon] || ic.vector) || !ic.size || !ic.usage) {
      fail("ICON-001", `Icon '${ic.id}' in ${consumer.contract.icons} needs id, ${native.icon} or vector, size and usage.`);
    }
    if (ic.vector && (ic[native.icon] || !(ic.reason?.length >= 20))) {
      fail("ICON-002", `The custom vector '${ic.id}' in ${consumer.contract.icons} needs a reason, and no ${native.icon}.`, "Use the icon pack of the platform. A vector is only for the brand, or for a meaning that the pack does not have.");
    }
    once("icon", consumer.contract.icons, ic.id);
  }
  for (const [name, ref] of Object.entries(consumer.palette.bindings)) {
    if (!colorsAt(tokens, ref)) {
      fail("BIND-001", `consumers/${id}.json binds '${name}' to '${ref}', which is not a color token.`);
    }
  }
  counts.push(`${id} ${components.length} components + ${icons.length} icons`);
}

// 5. Generated part of the Swift package
for (const file of swiftDrift()) fail("SWIFT-001", `${file} does not agree with its source.`, "Run npm run build and commit the result.");

if (errors.length > 0) {
  console.error(`Design System validation FAILED (${errors.length} error(s)):\n`);
  for (const e of errors) console.error(`  ✗ ${e}\n`);
  process.exit(1);
}

console.log(
  `✓ Openstyle Design System valid: ${leafCount} DTCG tokens, ${contrastChecks.length * 2} WCAG Light/Dark contrast checks passed, ${counts.join(", ")}.`,
);
