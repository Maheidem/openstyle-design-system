import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { test } from "node:test";
import { checkApp } from "../scripts/check.mjs";
import { colorsAt, readJson, repoRoot } from "../scripts/lib.mjs";
import { renderGeometry, renderSymbols, renderTokens, swiftColor, swiftDrift } from "../scripts/swift.mjs";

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
  "raw-color": [
    "Color(red: 1, green: 0, blue: 0)", "Color(.sRGB, red: 1, green: 0, blue: 0)", 'Color("Brand")', "Color(hex: 0xE4574D)", "Color.white", "SwiftUI.Color.red", "Color.init(white: 1)",
    "NSColor.labelColor", "NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)", 'NSColor(name: "coral") { _ in NSColor.clear }', "CGColor(gray: 1, alpha: 1)",
    "Text(a).foregroundStyle(.secondary)", 'Text("x").foregroundStyle(.link)', "view.fill(.red)", "Text(a).foregroundStyle(\n    .red)", "x.tint(on ? .blue : OSColor.Focus.ring)", "x.tint(on ? OSColor.Focus.ring : .blue)",
    "let ink: Color = .red", "LinearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom)", "typealias Ink = Color",
    "x.fill(AnyShapeStyle(.red))", "final class MyColor: NSColor {}", "CGColor(red: 1, green: 0, blue: 0, alpha: 1)", "CIColor(red: 1, green: 0, blue: 0)", "AnyShapeStyle(on ? .red : .clear)", "let c: NSColor = .init(white: 1, alpha: 1)", "var ink: Color { .red }", "let all: [Color] = [.red]",
  ],
  "raw-font": ["Text(a).font(.title)", "Text(a).font(.system(size: 13))", 'Font.custom("Urbanist", size: 13)', "NSFont.systemFont(ofSize: 12)", "Text(a).osText(.body).fontWeight(.bold)", "x.environment(\\.font, f)", "Font(ct)", "let f: Font = .title", "final class MyFont: NSFont {}"],
  "raw-radius": ["RoundedRectangle(cornerRadius: 12)", "layer.cornerRadius = 8", "view.cornerRadius(6)", "let r = 12; RoundedRectangle(cornerRadius: r)", "RoundedRectangle(cornerRadius: OSRadius.md + 2)", "RoundedRectangle(cornerRadius:\n    r)", "layer.cornerRadius = r", "RoundedRectangle(cornerSize: s)"],
  "raw-spacing": [
    "VStack(spacing: 7) {", "x.padding(12)", "x.padding(.horizontal, 10)", "x.padding([.top, .leading], 4)", "stack.spacing = 9", "EdgeInsets(top: 0, leading: 5, bottom: 0, trailing: 0)",
    "let s = 12; VStack(spacing: s) {}", "VStack(spacing: OSSpace.space1 + 2) {", "x.padding(s)", "x.padding(.top, s)", "x.padding(\n    12)", "x.padding(.top, OSSpace.space1 * 3)", "let i = EdgeInsets.init(top: a, leading: a, bottom: a, trailing: a)", "x.safeAreaPadding(9)", "let i: EdgeInsets = .init(top: a, leading: a, bottom: a, trailing: a)",
  ],
  "raw-icon": ['Image(systemName: "mic")', 'Label("a", systemImage: "mic")', 'Image("logo")', 'Image(decorative: "logo")', "Image(nsImage: a)", "Image(.logo)", 'SwiftUI.Image("logo")', 'Label("a", image: "logo")', "NSImage(systemSymbolName: a, accessibilityDescription: nil)", "NSImage(named: a)", 'let icon: Image = .init("logo")', "let icon: NSImage? = .init(named: a)", "final class MyImage: NSImage {}", 'make(imageLiteralResourceName: "logo")'],
  "raw-control": [
    'Button("Ok") {', "Toggle(isOn: $a) {", 'TextField("a", text: $b)', "Menu {", "ProgressView()", "List {", 'SwiftUI.Button("Ok") {}', "Button.init(action: a) {", "Button<Text>(action: a) {", "Button\n{", "typealias B = SwiftUI.Button",
    "NSButton(title: a, target: nil, action: nil)", "AppKit.NSButton()", "final class B: NSButton {", "NSControl(frame: .zero)", "let p = NSPopover()", "let b: Button = .init(action: a) { c }",
  ],
  "appkit-hot-path": ["let table = NSTableView()", "final class T: NSTextView {"],
  "appkit-menu": ["let m = NSMenu()", "NSMenuItem(title: a, action: nil, keyEquivalent: b)"],
  "native-dialog": ["x.alert(isPresented: $a) {", "let a = NSAlert()", "let p = NSOpenPanel()", "x.sheet(isPresented: $a) {", "x.sheet(item: $a) {", "x.popover(isPresented: $a) {"],
  "raw-effect": ["x.shadow(radius: 4)", "x.background(.regularMaterial)", "let v = NSVisualEffectView()", "layer.shadowOpacity = 1"],
  "raw-motion": ["withAnimation(.easeInOut(duration: 0.2)) {", "withAnimation {", "x.animation(.spring, value: a)", "x.animation(.default, value: a)", "x.animation(.linear(duration: 1).repeatForever(), value: a)", "x.transition(.opacity)", "x.transition(.move(edge: .top))"],
  "coral-outside-recording": ["Rectangle().fill(OSColor.Live.signal)", 'NSColor(name: "coral") { _ in NSColor.clear }', "let c = OSColor.Live.self", "typealias C = OSColor"],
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
        .foregroundStyle(on ? OSColor.Focus.ink : OSColor.Neutral.foreground)
        .overlay(alignment: .top) { Rectangle().fill(.clear).frame(width: 300) }
        .osTransition()
        .osModal(isPresented: $open) { OSTextField("Nome", text: $name) }
        .animation(OSMotion.arrive.animation(reduceMotion: reduceMotion), value: on)
    }
}
let font: NSFont = OSTextStyle.prose.nsFont
let ink: NSColor = OSColor.Neutral.foreground.nsColor
view.backgroundColor = NSColor.clear
app.setActivationPolicy(testing ? .accessory : .regular)`;
  assert.deepEqual(findings(t, screen), []);
});

test("native: the AppKit text views are only for HotPath/, and the other rules apply there", (t) => {
  assert.deepEqual(findings(t, "let table = NSTableView()", "HotPath/Transcript.swift"), []);
  assert.deepEqual(findings(t, "let table = NSTableView()", "Features/HotPath/Transcript.swift"), ["appkit-hot-path"]);
  assert.deepEqual(findings(t, "let table = NSTableView(); let ink = NSColor.red", "HotPath/Transcript.swift"), ["raw-color"]);
});

/** A copy of the package with one text replaced -> the failures of the native app. */
function changedPackage(t, file, from, to) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "ds-"));
  t.after(() => fs.rmSync(root, { recursive: true }));
  const rel = "swift/Sources/OpenstyleDesignSystem";
  fs.cpSync(path.join(repoRoot, rel), path.join(root, rel), { recursive: true });
  const text = fs.readFileSync(path.join(root, rel, file), "utf8");
  assert.ok(text.includes(from), from);
  fs.writeFileSync(path.join(root, rel, file), text.replace(from, to));
  fs.mkdirSync(path.join(root, "app/Sources"), { recursive: true });
  return checkApp(native, tokens, root, root).failures;
}

test("native: the menu bar of macOS is only for App/", (t) => {
  assert.deepEqual(findings(t, "let m = NSMenu()", "App/AppDelegate.swift"), []);
  assert.deepEqual(findings(t, "let p = NSPopover()", "App/AppDelegate.swift"), ["raw-control"]);
});

test("native: the contract binds each color of the package to its token", (t) => {
  assert.deepEqual(changedPackage(t, "Values.swift", "import AppKit", "import AppKit"), []);
  const count = Object.values(tokens.color).flatMap(Object.values).reduce((n, tok) => n + (tok.$extensions.openstyle.tintLight ? 2 : 1), 0);
  assert.equal(Object.keys(native.palette.bindings).length, count);
  assert.deepEqual(colorsAt(tokens, "color.feedback.success#tint"), { light: "#DCFCE7", dark: "rgba(74, 222, 128, 0.16)" });
  assert.equal(colorsAt(tokens, "color.focus.ring#tint"), null);
  const tokensFile = "Generated/Tokens.swift";
  assert.match(changedPackage(t, tokensFile, "RGBA(0x2563EB)", "RGBA(0x2563EC)")[0], /^color Focus\.ring: light is #2563EC/);
  assert.match(changedPackage(t, tokensFile, "RGBA(0x4ADE80, 0.16)", "RGBA(0x4ADE80, 0.5)")[0], /^color Feedback\.successTint: dark/);
  assert.match(changedPackage(t, tokensFile, "public static let ring =", "public static let extra = OSColorToken(light: RGBA(0x111111), dark: RGBA(0x222222))\n        public static let ring =")[0], /^color Focus\.extra: no token/);
});

test("package: a number or a color in the code fails", (t) => {
  for (const [from, to, id] of [
    ["spacing: OSGeometry.iconGap", "spacing: OSSpace.space1 + 2", "package-literal"],
    ["OSGeometry.pressedOpacity", "0.7", "package-literal"],
    [".padding(.horizontal, square", ".padding(.vertical, 3).padding(.horizontal, square", "package-literal"],
    ["AnyShapeStyle(.clear)", "AnyShapeStyle(Color.red)", "package-color"],
    ["AnyShapeStyle(.clear)", "AnyShapeStyle(.red)", "package-color"],
    ["import SwiftUI", "import SwiftUI\nfinal class MyColor: NSColor {}", "package-color"],
    ...[
      "let gap: CGFloat = 2; VStack(spacing: gap) {}",
      "let radius: CGFloat = 12; RoundedRectangle(cornerRadius: radius)",
      "let opacity: Double = 0.7; Rectangle().opacity(opacity)",
      "let w: CGFloat = 32; Capsule().frame(width: w)",
      "let w = 32; Capsule().frame(width: CGFloat(w))",
      "let w = on ? 0.5 : a",
      "let line: CGFloat = 1",
      "var gap: CGFloat { 2 }",
      "func gap() -> CGFloat {\n    return 2\n}",
      "init(gap: CGFloat = 2) {}",
      "HStack(spacing: 1) {}",
    ].map((line) => ["import SwiftUI", `import SwiftUI\n${line}`, "package-literal"]),
  ]) assert.deepEqual(changedPackage(t, "Buttons.swift", from, to).map((f) => f.split(":")[0]), [id], to);
  assert.match(renderGeometry(readJson(native.contract.components)), /static let switchWidth: CGFloat = 32/);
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
  for (const name of names) {
    const pattern = name.endsWith("()") ? `func ${name.slice(0, -2)}\\(` : `public (?:final class|struct|enum) ${name}\\b`;
    assert.match(code, new RegExp(pattern), name);
  }
  // A vector can be a part of one component. Then it is not public.
  for (const name of vectors) assert.match(code, new RegExp(`struct ${name}\\b`), name);
});
