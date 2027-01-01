import AppKit
import SwiftUI

public enum OSFieldState: Equatable, Sendable {
    case normal
    /// The text tells what is wrong or what was saved. Color alone is not enough.
    case success(String), error(String)

    var line: OSColorToken {
        switch self {
        case .normal: OSColor.Neutral.border
        case .success: OSColor.Feedback.success
        case .error: OSColor.Feedback.destructive
        }
    }

    /// The words below the field.
    @MainActor @ViewBuilder var note: some View {
        switch self {
        case .normal: EmptyView()
        case let .success(note): Text(note).osText(.caption, OSColor.Feedback.success)
        case let .error(note): Text(note).osText(.caption, OSColor.Feedback.destructive)
        }
    }
}

extension View {
    /// The person can type as soon as this comes. After the window changed its size, SwiftUI sometimes forgets the first wish, so it asks again until the field has the focus once.
    func takesFocus(_ focus: FocusState<Bool>.Binding, if wanted: Bool = true) -> some View {
        onAppear { if wanted { focus.wrappedValue = true } }
            .task {
                for _ in 0 ..< 5 {
                    guard wanted, (try? await Task.sleep(for: .milliseconds(80))) != nil, !focus.wrappedValue else { return }
                    focus.wrappedValue = true
                }
            }
    }
}

/// Changes the text view of AppKit when it gets the focus in this field, for what SwiftUI has no modifier for.
private struct FocusedEditor: NSViewRepresentable {
    let change: @MainActor (NSTextView) -> Void

    final class Probe: NSView {
        var change: (@MainActor (NSTextView) -> Void)?
        private var watch: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            watch = window?.observe(\.firstResponder, options: [.initial, .new]) { [weak self] _, _ in
                // SwiftUI sets its own values first.
                RunLoop.main.perform(inModes: [.common]) { MainActor.assumeIsolated { self?.apply() } }
            }
        }

        /// The editor is inside this field, and not in another one of the window.
        private func apply() {
            guard let editor = window?.firstResponder as? NSTextView, convert(bounds, to: nil).intersects(editor.convert(editor.visibleRect, to: nil)) else { return }
            change?(editor)
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) { view.change = change }
}

private struct FieldFrame: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool
    let radius: CGFloat
    let line: OSColorToken
    var editor: (@MainActor (NSTextView) -> Void)?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        content
            .focused($focused)
            // The cursor and the selection are the blue of the focus, and not the accent color of macOS.
            .tint(OSColor.Focus.ring.color)
            .background { if let editor { FocusedEditor(change: editor) } }
            .background(OSColor.Neutral.surface, in: shape)
            .overlay { shape.strokeBorder(focused ? OSColor.Focus.ring : line, lineWidth: focused ? OSSize.focusRing : OSSize.hairline) }
            .opacity(enabled ? 1 : OSGeometry.disabledOpacity)
    }
}

/// One line of text. `label` is for VoiceOver; put a visible label next to the field.
public struct OSTextField: View {
    @Environment(\.osTheme) private var theme
    let label, prompt: String
    @Binding var text: String
    let secure: Bool
    let state: OSFieldState

    public init(_ label: String, text: Binding<String>, prompt: String = "", secure: Bool = false, state: OSFieldState = .normal) {
        (self.label, _text, self.prompt, self.secure, self.state) = (label, text, prompt, secure, state)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space1) {
            Group {
                let hint = Text(prompt).foregroundStyle(OSColor.Neutral.mutedForeground)
                if secure { SecureField(label, text: $text, prompt: hint) } else { TextField(label, text: $text, prompt: hint) }
            }
            .textFieldStyle(.plain)
            .osText(.body, OSColor.Neutral.foreground)
            .padding(.horizontal, OSSpace.space3)
            .frame(height: OSSize.controlMd)
            .modifier(FieldFrame(radius: theme.field, line: state.line, editor: secure ? Self.blue : nil))
            .accessibilityLabel(label)
            state.note
        }
    }

    /// A secure field does not read the tint.
    @MainActor private static func blue(_ editor: NSTextView) {
        editor.insertionPointColor = OSColor.Focus.ring.nsColor
        editor.selectedTextAttributes = [.backgroundColor: OSColor.Focus.border.nsColor]
    }
}

public struct OSSearchField: View {
    let label: String
    let clearLabel: String
    @Binding var text: String

    /// `label` is the text in the empty field and the VoiceOver label.
    public init(_ label: String, text: Binding<String>, clearLabel: String) { (self.label, _text, self.clearLabel) = (label, text, clearLabel) }

    public var body: some View {
        HStack(spacing: OSSpace.space2) {
            OSIcon(.search).foregroundStyle(OSColor.Neutral.mutedForeground)
            TextField(label, text: $text, prompt: Text(label).foregroundStyle(OSColor.Neutral.mutedForeground))
                .textFieldStyle(.plain)
                .osText(.body, OSColor.Neutral.foreground)
                .accessibilityLabel(label)
            if !text.isEmpty { OSIconButton(clearLabel, symbol: .close, size: .xs) { text = "" } }
        }
        .padding(.leading, OSSpace.space3)
        .padding(.trailing, OSSpace.space1)
        .frame(height: OSSize.controlMd)
        .modifier(FieldFrame(radius: OSRadius.full, line: OSColor.Neutral.border))
    }
}

/// Several lines of text. `code` is for JSON and similar text: mono, and macOS does not change the quotes and the dashes.
public struct OSTextArea: View {
    @Environment(\.osTheme) private var theme
    let label, prompt: String
    @Binding var text: String
    let code: Bool
    let state: OSFieldState

    public init(_ label: String, text: Binding<String>, prompt: String = "", code: Bool = false, state: OSFieldState = .normal) {
        (self.label, _text, self.prompt, self.code, self.state) = (label, text, prompt, code, state)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space1) {
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .osText(code ? .monoLabel : .body, OSColor.Neutral.foreground)
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(prompt).osText(code ? .monoLabel : .body, OSColor.Neutral.mutedForeground)
                            .padding(.leading, OSGeometry.textAreaInset)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .padding(OSSpace.space2)
                .modifier(FieldFrame(radius: theme.field, line: state.line, editor: code ? Self.plain : nil))
                .accessibilityLabel(label)
                .accessibilityHint(prompt)
            state.note
        }
    }

    @MainActor private static func plain(_ editor: NSTextView) {
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
    }
}

/// One choice from a list in a menu.
public struct OSSelect<Value: Hashable>: View {
    @Environment(\.osTheme) private var theme
    let label: String
    let groups: [(title: String, options: [(value: Value, title: String)])]
    @Binding var selection: Value

    public init(_ label: String, selection: Binding<Value>, options: [(value: Value, title: String)]) {
        self.init(label, selection: selection, groups: [("", options)])
    }

    /// Options below a title, for example the models of each source. A group with an empty title has none.
    public init(_ label: String, selection: Binding<Value>, groups: [(title: String, options: [(value: Value, title: String)])]) {
        (self.label, _selection, self.groups) = (label, selection, groups)
    }

    private var options: [(value: Value, title: String)] { groups.flatMap(\.options) }

    public var body: some View {
        Menu {
            ForEach(groups.indices, id: \.self) { i in
                Picker(groups[i].title, selection: $selection) {
                    ForEach(groups[i].options, id: \.value) { Text($0.title).tag($0.value) }
                }
                .pickerStyle(.inline)
                .labelsVisibility(groups[i].title.isEmpty ? .hidden : .visible)
            }
        } label: {
            HStack(spacing: OSSpace.space2) {
                Text(options.first { $0.value == selection }?.title ?? "")
                OSIcon(.choose).foregroundStyle(OSColor.Neutral.mutedForeground)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PillStyle(kind: .outline, size: .md, square: false))
        .modifier(FocusRing(radius: theme.button))
        .fixedSize()
        .accessibilityLabel(label)
        .accessibilityValue(options.first { $0.value == selection }?.title ?? "")
    }
}

/// One choice from two to five short options. The selected one is dark ink, not blue.
public struct OSSegments<Value: Hashable>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    public init(_ label: String, selection: Binding<Value>, options: [(value: Value, title: String)]) {
        (self.label, _selection, self.options) = (label, selection, options)
    }

    public var body: some View {
        HStack(spacing: OSSpace.space05) {
            ForEach(options, id: \.value) { option in
                let on = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title)
                        .osText(.label, on ? OSColor.Neutral.primaryForeground : OSColor.Neutral.mutedForeground)
                        .padding(.horizontal, OSSpace.space3)
                        .frame(height: OSSize.controlXs)
                        .background(on ? AnyShapeStyle(OSColor.Neutral.foreground) : AnyShapeStyle(.clear), in: .capsule(style: .circular))
                        .contentShape(.capsule(style: .circular))
                }
                .buttonStyle(.plain)
                .modifier(FocusRing(radius: OSRadius.full))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(OSGeometry.trackInset)
        .background(OSColor.Neutral.secondary, in: .capsule(style: .circular))
        .overlay { Capsule(style: .circular).strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) }
        .animation(OSMotion.standard.animation(reduceMotion: reduceMotion), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// On or off, at once. On is dark ink. The label is visible, at the left. In OSSettingRow use `labelHidden`: the row has the words, and all controls of the page start at the same place.
public struct OSToggle: View {
    let label: String
    let note: String?
    let labelHidden: Bool
    @Binding var on: Bool

    public init(_ label: String, note: String? = nil, isOn: Binding<Bool>, labelHidden: Bool = false) { (self.label, self.note, _on, self.labelHidden) = (label, note, isOn, labelHidden) }

    public var body: some View {
        Toggle(isOn: $on) {
            VStack(alignment: .leading, spacing: OSSpace.space05) {
                Text(label).osText(.label, OSColor.Neutral.foreground)
                if let note { Text(note).osText(.caption, OSColor.Neutral.mutedForeground) }
            }
        }
        .toggleStyle(SwitchStyle(labelHidden: labelHidden))
    }
}

private struct SwitchStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme
    let labelHidden: Bool

    func makeBody(configuration: Configuration) -> some View {
        let offThumb = scheme == .dark ? OSColor.Neutral.foreground : OSColor.Neutral.surface
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: OSSpace.space3) {
                if !labelHidden {
                    configuration.label
                    Spacer(minLength: 0)
                }
                Capsule(style: .circular)
                    .fill(configuration.isOn ? OSColor.Neutral.foreground : OSColor.Neutral.border)
                    .frame(width: OSGeometry.switchWidth, height: OSGeometry.switchHeight)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(configuration.isOn ? OSColor.Neutral.primaryForeground : offThumb).padding(OSSpace.space05)
                    }
                    .modifier(FocusRing(radius: OSRadius.full))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : OSGeometry.disabledOpacity)
        .animation(OSMotion.standard.animation(reduceMotion: reduceMotion), value: configuration.isOn)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// A value in a range. The active part is blue.
public struct OSSlider: View {
    let label: String
    let range: ClosedRange<Double>
    let step: Double?
    @Binding var value: Double

    /// `step` gives only whole steps, for example minutes. The slider shows no marks for them.
    public init(_ label: String, value: Binding<Double>, in range: ClosedRange<Double>, step: Double? = nil) {
        (self.label, _value, self.range, self.step) = (label, value, range, step)
    }

    nonisolated static func snap(_ value: Double, in range: ClosedRange<Double>, step: Double?) -> Double {
        guard let step, step > 0 else { return value }
        return min(range.lowerBound + ((value - range.lowerBound) / step).rounded() * step, range.upperBound)
    }

    public var body: some View {
        Slider(value: Binding { value } set: { value = Self.snap($0, in: range, step: step) }, in: range) { Text(label) }
            .labelsHidden()
            .tint(OSColor.Focus.ring.color)
            .accessibilityRepresentation {
                if let step { Slider(value: $value, in: range, step: step) { Text(label) } } else { Slider(value: $value, in: range) { Text(label) } }
            }
    }
}

/// Filter of a collection. Blue only when it is on.
public struct OSChip: View {
    let title: String
    let on: Bool
    let action: () -> Void

    public init(_ title: String, on: Bool, action: @escaping () -> Void) { (self.title, self.on, self.action) = (title, on, action) }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .osText(.label, on ? OSColor.Focus.ink : OSColor.Neutral.foreground)
                .padding(.horizontal, OSSpace.space3)
                .frame(height: OSSize.controlSm)
                .background(on ? OSColor.Focus.wash : OSColor.Neutral.surface, in: .capsule(style: .circular))
                .overlay { Capsule(style: .circular).strokeBorder(on ? OSColor.Focus.border : OSColor.Neutral.border, lineWidth: OSSize.hairline) }
                .contentShape(.capsule(style: .circular))
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.full))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
