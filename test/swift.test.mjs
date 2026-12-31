import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { test } from "node:test";
import { checkApp } from "../scripts/check.mjs";
import { readJson, repoRoot } from "../scripts/lib.mjs";
import { renderSymbols, renderTokens, swiftColor, swiftDrift } from "../scripts/swift.mjs";

const tokens = readJson("tokens/tokens.json");
const native = readJson("consumers/desktop-macos.json");

/** Rule id of each finding in one Swift screen. */
function findings(t, text, file = "Features/Screen.swift") {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "ds-"));
  t.after(() => fs.rmSync(root, { recursive: true }));
  const full = path.join(root, "app/Sources", file);
  fs.mkdirSync(path.dirname(full), { recursive: true });
  fs.writeFileSync(full, text);
  return checkApp(native, tokens, root).failures.map((f) => f.split(":")[0]);
}

const bad = {
  "raw-color": ["Color(red: 1, green: 0, blue: 0)", "Color(.sRGB, red: 1, green: 0, blue: 0)", "Text(a).foregroundStyle(.secondary)", "view.fill(.red)", "Color.white", "NSColor.labelColor", "NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)", 'Color("Brand")', "hexColor = Color(hex: 0xE4574D)"],
  "raw-font": ["Text(a).font(.title)", "Text(a).font(.system(size: 13))", 'Font.custom("Urbanist", size: 13)', "NSFont.systemFont(ofSize: 12)", "Text(a).osText(.body).fontWeight(.bold)"],
  "raw-radius": ["RoundedRectangle(cornerRadius: 12)", "layer.cornerRadius = 8", "view.cornerRadius(6)"],
  "raw-spacing": ["VStack(spacing: 7) {", "x.padding(12)", "x.padding(.horizontal, 10)", "x.padding([.top, .leading], 4)", "stack.spacing = 9", "EdgeInsets(top: 0, leading: 5, bottom: 0, trailing: 0)"],
  "raw-icon": ['Image(systemName: "mic")', 'Label("a", systemImage: "mic")', 'Image("logo")', "NSImage(systemSymbolName: a, accessibilityDescription: nil)"],
  "raw-control": ['Button("Ok") {', "Toggle(isOn: $a) {", 'TextField("a", text: $b)', "Menu {", "ProgressView()", "NSButton(title: a, target: nil, action: nil)", "List {"],
  "native-dialog": ["x.alert(isPresented: $a) {", "let a = NSAlert()"],
  "raw-effect": ["x.shadow(radius: 4)", "x.background(.regularMaterial)", "let v = NSVisualEffectView()", "layer.shadowOpacity = 1"],
  "raw-motion": ["withAnimation(.easeInOut(duration: 0.2)) {", "x.animation(.spring, value: a)", "x.animation(.linear(duration: 1).repeatForever(), value: a)"],
  "coral-outside-recording": ["Rectangle().fill(OSColor.Live.signal)"],
};

test("native: each rule finds each way to leave the system", (t) => {
  assert.deepEqual(Object.keys(bad).sort(), native.rules.map((r) => r.id).sort());
  for (const [id, lines] of Object.entries(bad)) {
    for (const line of lines) assert.ok(findings(t, line).includes(id), `${id} does not find: ${line}`);
  }
});

test("native: a screen made of the package passes", (t) => {
  const screen = `
struct Screen: View {
    @FocusState var focused: Bool
    let spacing: CGFloat = 0
    var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space3) {
            OSPageHeader("Biblioteca")
            HStack(spacing: 0) { OSButton("Gravar", symbol: .mic, kind: .primary) { start() } }
            OSToggle("Som", isOn: $on)
            Text("a").osText(.body, OSColor.Neutral.mutedForeground).padding(.top, 0)
            Rectangle().fill(OSColor.Neutral.border).frame(height: OSSize.hairline)
            OSStopButton("Parar") { stop() }
        }
        .padding(.horizontal, OSSpace.space5)
        .padding()
        .background(OSColor.Neutral.background)
        .clipShape(.rect(cornerRadius: OSRadius.md))
        .animation(OSMotion.arrive.animation(reduceMotion: reduceMotion), value: on)
    }
}
let font: NSFont = OSTextStyle.prose.nsFont
let ink: NSColor = OSColor.Neutral.foreground.nsColor
view.backgroundColor = NSColor.clear
let table = NSTableView()`;
  assert.deepEqual(findings(t, screen), []);
});

test("native: generated bindings are not checked", (t) => {
  assert.deepEqual(findings(t, "Color.red", "Generated/core.swift"), []);
});

test("swift: colors, tokens and symbols come from their sources", () => {
  assert.equal(swiftColor("#e4574d"), "RGBA(0xE4574D)");
  assert.equal(swiftColor("rgba(0, 0, 0, 0.50)"), "RGBA(0x000000, 0.5)");
  assert.throws(() => swiftColor("red"));
  const text = renderTokens(tokens);
  assert.match(text, /static let ring = OSColorToken\(light: RGBA\(0x2563EB\), dark: RGBA\(0x5B8DEF\)\)/);
  assert.match(text, /static let arrive = OSCurve\(0\.22, 1, 0\.36, 1\)/);
  const symbols = renderSymbols(readJson("icons/desktop-macos.json"));
  assert.match(symbols, /case copy = "square\.on\.square"/);
  assert.doesNotMatch(symbols, /OSMark/);
});

test("swift: the committed files agree with their sources", () => {
  assert.deepEqual(swiftDrift(), []);
});

test("native: each component and vector of the contract is public in the package", () => {
  const dir = path.join(repoRoot, "swift/Sources/OpenstyleDesignSystem");
  const code = fs.readdirSync(dir, { recursive: true }).filter((f) => f.endsWith(".swift")).map((f) => fs.readFileSync(path.join(dir, f), "utf8")).join("\n");
  const names = readJson(native.contract.components).components.flatMap((c) => c.swiftName.split(" / "));
  const vectors = readJson(native.contract.icons).categories.flatMap((c) => c.icons).flatMap((i) => i.vector ?? []);
  for (const name of [...names, ...vectors]) {
    const pattern = name.endsWith("()") ? `func ${name.slice(0, -2)}\\(` : `public (?:struct|enum) ${name}\\b`;
    assert.match(code, new RegExp(pattern), name);
  }
});
