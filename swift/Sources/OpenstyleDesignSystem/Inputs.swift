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
}

private struct FieldFrame: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool
    let radius: CGFloat
    let line: OSColorToken

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        content
            .focused($focused)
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
            .modifier(FieldFrame(radius: theme.field, line: state.line))
            .accessibilityLabel(label)
            switch state {
            case .normal: EmptyView()
            case let .success(note): Text(note).osText(.caption, OSColor.Feedback.success)
            case let .error(note): Text(note).osText(.caption, OSColor.Feedback.destructive)
            }
        }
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

/// Several lines of text.
public struct OSTextArea: View {
    @Environment(\.osTheme) private var theme
    let label: String
    @Binding var text: String

    public init(_ label: String, text: Binding<String>) { (self.label, _text) = (label, text) }

    public var body: some View {
        TextEditor(text: $text)
            .scrollContentBackground(.hidden)
            .osText(.body, OSColor.Neutral.foreground)
            .padding(OSSpace.space2)
            .modifier(FieldFrame(radius: theme.field, line: OSColor.Neutral.border))
            .accessibilityLabel(label)
    }
}

/// One choice from a list in a menu.
public struct OSSelect<Value: Hashable>: View {
    @Environment(\.osTheme) private var theme
    let label: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    public init(_ label: String, selection: Binding<Value>, options: [(value: Value, title: String)]) {
        (self.label, _selection, self.options) = (label, selection, options)
    }

    public var body: some View {
        Menu {
            Picker(label, selection: $selection) {
                ForEach(options, id: \.value) { Text($0.title).tag($0.value) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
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

/// One choice from two to four short options. The selected one is dark ink, not blue.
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

/// On or off, at once. On is dark ink. The label is visible, at the left.
public struct OSToggle: View {
    let label: String
    let note: String?
    @Binding var on: Bool

    public init(_ label: String, note: String? = nil, isOn: Binding<Bool>) { (self.label, self.note, _on) = (label, note, isOn) }

    public var body: some View {
        Toggle(isOn: $on) {
            VStack(alignment: .leading, spacing: OSSpace.space05) {
                Text(label).osText(.label, OSColor.Neutral.foreground)
                if let note { Text(note).osText(.caption, OSColor.Neutral.mutedForeground) }
            }
        }
        .toggleStyle(SwitchStyle())
    }
}

private struct SwitchStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let offThumb = scheme == .dark ? OSColor.Neutral.foreground : OSColor.Neutral.surface
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: OSSpace.space3) {
                configuration.label
                Spacer(minLength: 0)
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
    @Binding var value: Double

    public init(_ label: String, value: Binding<Double>, in range: ClosedRange<Double>) { (self.label, _value, self.range) = (label, value, range) }

    public var body: some View {
        Slider(value: $value, in: range) { Text(label) }
            .labelsHidden()
            .tint(OSColor.Focus.ring.color)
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
