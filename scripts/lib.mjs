/** Shared helpers of validate.mjs and check.mjs. No dependencies. */
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
export const readJson = (rel) => JSON.parse(fs.readFileSync(path.join(repoRoot, rel), "utf8"));

/** Ids of the apps that consume the system: the file names in consumers/. */
export const consumerIds = () =>
  fs.readdirSync(path.join(repoRoot, "consumers")).filter((f) => f.endsWith(".json")).map((f) => f.slice(0, -5)).sort();

export const tokenAt = (tokens, ref) => ref.split(".").reduce((node, key) => node?.[key], tokens);

/** Light and dark value of a color token. "<ref>#tint" is its tint. Null when there is no such color. */
export function colorsAt(tokens, ref) {
  const [name, part] = ref.split("#");
  const token = tokenAt(tokens, name);
  const ext = token?.$extensions?.openstyle;
  if (token?.$type !== "color" || (part && part !== "tint")) return null;
  const pair = part ? { light: ext.tintLight, dark: ext.tintDark } : { light: token.$value, dark: ext.dark };
  return pair.light && pair.dark ? pair : null;
}

/** Any color syntax of the three platforms -> "r,g,b,a" with a in 0..255. Null when it is not a color. */
export function normalizeColor(value) {
  const v = String(value).trim();
  let m = /^#([0-9a-f]{6})$/i.exec(v);
  if (m) return [...Buffer.from(m[1], "hex"), 255].join();
  m = /^0x([0-9a-f]{2})([0-9a-f]{6})$/i.exec(v); // Compose: 0xAARRGGBB
  if (m) return [...Buffer.from(m[2], "hex"), parseInt(m[1], 16)].join();
  m = /^rgba\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*([\d.]+)\s*\)$/i.exec(v);
  if (m) return [+m[1], +m[2], +m[3], Math.round(+m[4] * 255)].join();
  return null;
}

/** WCAG 2.1 contrast of two #RRGGBB colors. Null when one of them is not opaque hex. */
export function contrastRatio(a, b) {
  const lum = (hex) => {
    if (!/^#[0-9a-f]{6}$/i.test(hex)) return null;
    const [r, g, bl] = [...Buffer.from(hex.slice(1), "hex")].map((c) => {
      const s = c / 255;
      return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
    });
    return 0.2126 * r + 0.7152 * g + 0.0722 * bl;
  };
  const [x, y] = [lum(a), lum(b)];
  return x === null || y === null ? null : (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
}
