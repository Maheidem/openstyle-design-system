#!/usr/bin/env node
/**
 * Deterministic Design System Validator (cross-agent / zero dependencies):
 *  1. Validates W3C DTCG 2025.10 schema ($type, $value, $description) on tokens/tokens.json
 *  2. Computes WCAG 2.1 contrast ratios for all canonical Light & Dark pairs
 *  3. Validates integrity of components/mobile.json and icons/mobile.json
 */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, "..");

const errors = [];
const warnings = [];

function fail(code, msg, fix) {
  errors.push(`[${code}] ${msg}${fix ? `\n    Fix: ${fix}` : ""}`);
}

const tokensPath = path.join(repoRoot, "tokens/tokens.json");
const componentsPath = path.join(repoRoot, "components/mobile.json");
const desktopComponentsPath = path.join(repoRoot, "components/desktop.json");
const iconsPath = path.join(repoRoot, "icons/mobile.json");
const desktopIconsPath = path.join(repoRoot, "icons/desktop.json");

const tokens = JSON.parse(fs.readFileSync(tokensPath, "utf8"));
const components = JSON.parse(fs.readFileSync(componentsPath, "utf8"));
const desktopComponents = fs.existsSync(desktopComponentsPath)
  ? JSON.parse(fs.readFileSync(desktopComponentsPath, "utf8"))
  : null;
const icons = JSON.parse(fs.readFileSync(iconsPath, "utf8"));
const desktopIcons = fs.existsSync(desktopIconsPath)
  ? JSON.parse(fs.readFileSync(desktopIconsPath, "utf8"))
  : null;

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
function hexToRgb(hex) {
  const m = /^#([0-9A-Fa-f]{6})$/.exec(hex);
  if (!m) return null;
  const n = parseInt(m[1], 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}
function relLuminance([r, g, b]) {
  const toLinear = (c) => {
    const s = c / 255;
    return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
  };
  return 0.2126 * toLinear(r) + 0.7152 * toLinear(g) + 0.0722 * toLinear(b);
}
function contrastRatio(hex1, hex2) {
  const rgb1 = hexToRgb(hex1);
  const rgb2 = hexToRgb(hex2);
  if (!rgb1 || !rgb2) return null;
  const l1 = relLuminance(rgb1);
  const l2 = relLuminance(rgb2);
  const lighter = Math.max(l1, l2);
  const darker = Math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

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

// 3. Component & Icon manifest integrity
const compIds = new Set();
for (const comp of components.components || []) {
  if (!comp.id || !comp.name || !comp.composeName || !Array.isArray(comp.constraints) || comp.constraints.length === 0) {
    fail("COMP-001", `Component '${comp.id || comp.name}' is missing required fields (id, name, composeName, constraints).`);
  }
  if (compIds.has(comp.id)) {
    fail("COMP-002", `Duplicate component id '${comp.id}' in components/mobile.json.`);
  }
  compIds.add(comp.id);
}
if (compIds.size < 6) {
  fail("COMP-003", `Expected >= 6 components in components/mobile.json, found ${compIds.size}.`);
}

const iconIds = new Set();
for (const cat of icons.categories || []) {
  for (const ic of cat.icons || []) {
    if (!ic.id || !ic.compose || !ic.size) {
      fail("ICON-001", `Icon entry in '${cat.name}' is missing id, compose, or size.`);
    }
    if (iconIds.has(ic.id)) {
      fail("ICON-002", `Duplicate icon id '${ic.id}' in icons/mobile.json.`);
    }
    iconIds.add(ic.id);
  }
}

const desktopCompIds = new Set();
if (desktopComponents) {
  for (const comp of desktopComponents.components || []) {
    if (!comp.id || !comp.name || !comp.reactName || !Array.isArray(comp.constraints) || comp.constraints.length === 0) {
      fail("DCOMP-001", `Desktop component '${comp.id || comp.name}' is missing required fields (id, name, reactName, constraints).`);
    }
    if (desktopCompIds.has(comp.id)) {
      fail("DCOMP-002", `Duplicate desktop component id '${comp.id}' in components/desktop.json.`);
    }
    desktopCompIds.add(comp.id);
  }
}

const desktopIconIds = new Set();
if (desktopIcons) {
  for (const cat of desktopIcons.categories || []) {
    for (const ic of cat.icons || []) {
      if (!ic.id || !ic.lucide || !ic.size) {
        fail("DICON-001", `Desktop icon entry in '${cat.name}' is missing id, lucide, or size.`);
      }
      if (desktopIconIds.has(ic.id)) {
        fail("DICON-002", `Duplicate desktop icon id '${ic.id}' in icons/desktop.json.`);
      }
      desktopIconIds.add(ic.id);
    }
  }
}

if (errors.length > 0) {
  console.error(`Design System validation FAILED (${errors.length} error(s)):\n`);
  for (const e of errors) console.error(`  ✗ ${e}\n`);
  process.exit(1);
}

console.log(
  `✓ Openstyle Design System valid: ${leafCount} DTCG tokens, ${contrastChecks.length * 2} WCAG Light/Dark contrast checks passed, ${compIds.size} mobile + ${desktopCompIds.size} desktop components, ${iconIds.size} mobile + ${desktopIconIds.size} desktop icons.`,
);
if (warnings.length > 0) {
  for (const w of warnings) console.warn(`  ! ${w}`);
}
