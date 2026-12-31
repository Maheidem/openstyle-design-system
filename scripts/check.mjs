#!/usr/bin/env node
/**
 * Conformance check of the apps against the canonical system.
 *
 *   node scripts/check.mjs                      all apps, at the paths in consumers/*.json
 *   node scripts/check.mjs turnstyle            one app
 *   node scripts/check.mjs desktop --path DIR   one app at another path, for example a worktree
 *
 * It only reads the apps. Exit 1: a new deviation, an app folder that is missing, or, for an app that
 * uses the Swift package, a generated Swift file that does not agree with the tokens.
 * A deviation in `knownDrift`, or below the `max` of a rule, is reported and does not fail.
 */
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { consumerIds, normalizeColor, readJson, repoRoot, tokenAt } from "./lib.mjs";
import { swiftDrift } from "./swift.mjs";

/** Each parser returns { light: {name: color}, dark: {name: color} }. */
const parsers = {
  css(text) {
    const vars = { light: {}, dark: {} };
    for (const [, selector, body] of text.replace(/\/\*[\s\S]*?\*\//g, "").matchAll(/([^{};]+)\{([^{}]*)\}/g)) {
      const names = selector.split(",").map((s) => s.trim());
      for (const [, name, value] of body.matchAll(/--([\w-]+)\s*:\s*([^;]+)/g)) {
        if (names.includes(":root")) vars.light[name] = value.trim();
        if (names.includes(".dark")) vars.dark[name] = value.trim();
      }
    }
    const resolve = (mode, value, depth = 0) => {
      const ref = /^var\(--([\w-]+)\)$/.exec(value ?? "")?.[1];
      if (!ref || depth > 10) return value;
      return resolve(mode, (mode === "dark" ? vars.dark[ref] : undefined) ?? vars.light[ref], depth + 1);
    };
    const out = { light: {}, dark: {} };
    for (const name of new Set([...Object.keys(vars.light), ...Object.keys(vars.dark)])) {
      out.light[name] = resolve("light", vars.light[name]);
      out.dark[name] = resolve("dark", vars.dark[name] ?? vars.light[name]);
    }
    return out;
  },
  kotlin(text) {
    const block = (palette) => {
      const body = new RegExp(`val\\s+${palette}\\s*=\\s*OpenstyleColors\\(([\\s\\S]*?)\\n\\)`).exec(text)?.[1] ?? "";
      return Object.fromEntries([...body.matchAll(/(\w+)\s*=\s*Color\((0x[0-9A-Fa-f]{8})\)/g)].map((m) => [m[1], m[2]]));
    };
    return { light: block("MacLightColors"), dark: block("MacDarkColors") };
  },
  swift(text) {
    const out = { light: {}, dark: {} };
    for (const [, name, light, dark] of text.matchAll(/(\w+)\s*=\s*hex\(0x([0-9a-fA-F]{6}),\s*0x([0-9a-fA-F]{6})\)/g)) {
      out.light[name] = `#${light}`;
      out.dark[name] = `#${dark}`;
    }
    return out;
  },
};

function walk(dir, extensions) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const full = path.join(dir, e.name);
    if (e.isDirectory()) return ["node_modules", "vendor", "locales", "assets"].includes(e.name) ? [] : walk(full, extensions);
    return extensions.some((x) => e.name.endsWith(x)) && !e.name.includes(".test.") ? [full] : [];
  });
}

/** Check one app. Returns { failures, known, improved }: lists of text. */
export function checkApp(config, tokens, appRoot) {
  const failures = [];
  const known = [];
  const improved = [];
  if (!fs.existsSync(appRoot)) return { failures: [`App folder not found: ${appRoot}`], known, improved };

  const { format, files, bindings, knownDrift, local } = config.palette;
  const present = files.map((f) => path.join(appRoot, f)).filter((f) => fs.existsSync(f));
  const palette = parsers[format](present.map((f) => fs.readFileSync(f, "utf8")).join("\n"));
  for (const [name, ref] of Object.entries(bindings)) {
    const token = tokenAt(tokens, ref);
    const wrong = [];
    for (const [mode, expected] of [["light", token.$value], ["dark", token.$extensions.openstyle.dark]]) {
      const actual = palette[mode][name];
      if (actual === undefined || normalizeColor(actual) !== normalizeColor(expected)) {
        wrong.push(`${mode} is ${actual ?? "missing"}, ${ref} is ${expected}`);
      }
    }
    if (wrong.length === 0) {
      if (name in knownDrift) improved.push(`${name} now agrees with ${ref}: remove it from knownDrift`);
    } else if (name in knownDrift) known.push(`color ${name}: ${wrong.join("; ")}`);
    else failures.push(`color ${name}: ${wrong.join("; ")}`);
  }

  if (local) {
    for (const name of Object.keys(palette.light)) {
      if (!(name in bindings) && !(name in local)) failures.push(`color ${name}: no token. Bind it, or give a reason in palette.local`);
    }
  }

  for (const rule of config.rules) {
    const root = path.join(appRoot, rule.root);
    if (!fs.existsSync(root)) {
      failures.push(`${rule.id}: folder not found: ${rule.root}`);
      continue;
    }
    const pattern = new RegExp(rule.pattern);
    const near = rule.near && new RegExp(rule.near.pattern);
    const hits = [];
    for (const file of walk(root, rule.extensions)) {
      const rel = path.relative(root, file).replaceAll(path.sep, "/");
      if (rule.exclude?.some((x) => rel.startsWith(x))) continue;
      const lines = fs.readFileSync(file, "utf8").split("\n");
      lines.forEach((line, i) => {
        if (/^\s*(\/\/|\*|\/\*)/.test(line) || !pattern.test(line)) return;
        if (near && !near.test(lines.slice(i, i + rule.near.lines).join("\n"))) return;
        hits.push(`${rule.root}/${rel}:${i + 1}`);
      });
    }
    const text = `${rule.id}: ${hits.length} found, ${rule.max} allowed`;
    if (hits.length > rule.max) {
      failures.push([`${text}. ${rule.fix}`, ...hits.slice(0, 8), ...(hits.length > 8 ? [`and ${hits.length - 8} more`] : [])].join("\n      "));
    } else if (hits.length > 0) known.push(text);
    if (hits.length < rule.max) improved.push(`${rule.id}: lower max to ${hits.length}`);
  }
  return { failures, known, improved };
}

function main(args) {
  const at = args.indexOf("--path");
  const override = at >= 0 ? args.splice(at, 2)[1] : undefined;
  const unknown = args.filter((a) => !consumerIds().includes(a));
  if (unknown.length || (at >= 0 && (!override || args.length !== 1))) {
    console.error(`Usage: check.mjs [${consumerIds().join("|")}] [--path DIR, with one app]`);
    return 2;
  }
  const tokens = readJson("tokens/tokens.json");
  let failed = false;
  for (const id of args.length ? args : consumerIds()) {
    const config = readJson(`consumers/${id}.json`);
    const appRoot = override ? path.resolve(override) : path.resolve(repoRoot, config.path);
    const { failures, known, improved } = checkApp(config, tokens, appRoot);
    if (config.package) failures.push(...swiftDrift().map((file) => `${file} does not agree with its source. Run npm run build here`));
    failed ||= failures.length > 0;
    console.log(`${failures.length ? "✗" : "✓"} ${config.app}: ${failures.length} new deviations, ${known.length} known (${appRoot})`);
    for (const f of failures) console.log(`    ✗ ${f}`);
    for (const k of known) console.log(`    ~ ${k}`);
    for (const i of improved) console.log(`    ↓ ${i}`);
  }
  return failed ? 1 : 0;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) process.exitCode = main(process.argv.slice(2));
