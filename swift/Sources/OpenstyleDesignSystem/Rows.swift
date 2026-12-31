import SwiftUI

/// Rows with a line between them, on one surface. `framed` false leaves out the surface, for settings that go directly on the canvas.
public struct OSList<Content: View>: View {
    @Environment(\.osTheme) private var theme
    let framed: Bool
    let content: Content

    public init(framed: Bool = true, @ViewBuilder content: () -> Content) { (self.framed, self.content) = (framed, content()) }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.card, style: .circular)
        let rows = VStack(spacing: 0) {
            Group(subviews: content) { subviews in
                ForEach(subviews) { row in
                    if row.id != subviews.first?.id { Rectangle().fill(OSColor.Neutral.border).frame(height: OSSize.hairline) }
                    row
                }
            }
        }
        if framed {
            rows.background(OSColor.Neutral.surface).clipShape(shape).overlay { shape.strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) }
        } else {
            rows
        }
    }
}

struct FocusInside: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension EnvironmentValues {
    /// The pointer or the keyboard is in the row.
    @Entry var osRowActive = true
}

/// Makes the actions of a row visible only while the pointer or the keyboard is in it.
struct ActiveRow: ViewModifier {
    @State private var hover = false
    @State private var focus = false

    func body(content: Content) -> some View {
        content
            .environment(\.osRowActive, hover || focus)
            .contentShape(.rect)
            .onHover { hover = $0 }
            .onPreferenceChange(FocusInside.self) { value in MainActor.assumeIsolated { focus = value } }
    }
}

/// Actions that show only while the pointer or the keyboard is in the row. VoiceOver always finds them.
public struct OSRowActions<Content: View>: View {
    @Environment(\.osRowActive) private var active
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        HStack(spacing: OSSpace.space05) { content }
            .opacity(active ? 1 : 0)
            // SwiftUI removes a view with opacity 0 from the accessibility tree.
            .accessibilityHidden(false)
            .animation(OSMotion.fast.animation(reduceMotion: reduceMotion), value: active)
    }
}

public enum OSRowStyle: Sendable {
    case text
    /// A term of the vocabulary or an id: mono.
    case term
}

/// One row of OSList: a title, a note, and what is at the right. `details` goes below the note: badges, a warning, a progress bar.
public struct OSRow<Details: View, Trailing: View>: View {
    let title: String
    let note: String?
    let symbol: OSSymbol?
    let app: OSAppIcon?
    let style: OSRowStyle
    let selected: Bool
    let details: Details
    let trailing: Trailing

    /// `app` is the icon of another app, in the place of the symbol.
    public init(_ title: String, note: String? = nil, symbol: OSSymbol? = nil, app: OSAppIcon? = nil, style: OSRowStyle = .text, selected: Bool = false, @ViewBuilder details: () -> Details = { EmptyView() }, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        (self.title, self.note, self.symbol, self.app, self.style, self.selected, self.details, self.trailing) = (title, note, symbol, app, style, selected, details(), trailing())
    }

    public var body: some View {
        HStack(spacing: OSSpace.space3) {
            if let app { app } else if let symbol { OSIcon(symbol).foregroundStyle(OSColor.Neutral.mutedForeground).frame(width: OSSize.iconLg) }
            VStack(alignment: .leading, spacing: OSSpace.space05) {
                HStack(spacing: OSSpace.space2) {
                    Text(title).osText(style == .term ? .monoLabel : .label, OSColor.Neutral.foreground).lineLimit(2)
                    if selected { OSIcon(.check).foregroundStyle(OSColor.Focus.ink) }
                }
                if let note { Text(note).osText(.caption, OSColor.Neutral.mutedForeground).lineLimit(2) }
                details.padding(.top, OSSpace.space1)
            }
            .layoutPriority(1)
            Spacer(minLength: OSSpace.space2)
            // Its own size, always: a long title must not make a button smaller.
            HStack(spacing: OSSpace.space2) { trailing }.fixedSize()
        }
        .padding(.horizontal, OSSpace.space4)
        .padding(.vertical, OSSpace.space3)
        .background(selected ? AnyShapeStyle(OSColor.Focus.wash) : AnyShapeStyle(.clear))
        .modifier(ActiveRow())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A row that opens something, with a chevron.
public struct OSLinkRow: View {
    @State private var hover = false
    let title: String
    let note: String?
    let symbol: OSSymbol?
    let action: () -> Void

    public init(_ title: String, note: String? = nil, symbol: OSSymbol? = nil, action: @escaping () -> Void) {
        (self.title, self.note, self.symbol, self.action) = (title, note, symbol, action)
    }

    public var body: some View {
        Button(action: action) {
            OSRow(title, note: note, symbol: symbol) { EmptyView() } trailing: { OSIcon(.chevronRight).foregroundStyle(OSColor.Neutral.mutedForeground) }
                .background(hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear))
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.md))
        .onHover { hover = $0 }
        .accessibilityRepresentation { Button([title, note].compactMap(\.self).joined(separator: ", "), action: action) }
    }
}

/// A row of OSList that opens to show more, for example the values of one task. `trailing` shows its state: text or badges, and no control.
public struct OSDisclosure<Trailing: View, Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hover = false
    let title: String
    let note: String?
    @Binding var open: Bool
    let trailing: Trailing
    let content: Content

    public init(_ title: String, note: String? = nil, isOpen: Binding<Bool>, @ViewBuilder trailing: () -> Trailing = { EmptyView() }, @ViewBuilder content: () -> Content) {
        (self.title, self.note, _open, self.trailing, self.content) = (title, note, isOpen, trailing(), content())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { open.toggle() } label: {
                OSRow(title, note: note) { EmptyView() } trailing: {
                    trailing
                    OSIcon(open ? .chevronDown : .chevronRight).foregroundStyle(OSColor.Neutral.mutedForeground)
                }
                .background(hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear))
            }
            .buttonStyle(.plain)
            .modifier(FocusRing(radius: OSRadius.md))
            .onHover { hover = $0 }
            // macOS says if it is open, in the language of the person.
            .accessibilityRepresentation {
                DisclosureGroup(isExpanded: $open) {} label: {
                    // Inside a representation, the group of SwiftUI refuses the press of VoiceOver. The button takes it, and the group says if it is open.
                    Button { open.toggle() } label: {
                        Text(title)
                        if let note { Text(note) }
                        trailing
                    }
                }
            }
            if open {
                Rectangle().fill(OSColor.Neutral.border).frame(height: OSSize.hairline)
                content
                    .padding(OSSpace.space4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(OSColor.Neutral.background)
            }
        }
        .animation(OSMotion.fast.animation(reduceMotion: reduceMotion), value: open)
    }
}

/// One setting: its name and note at the left, its control at the right. `stacked` puts a wide control below.
public struct OSSettingRow<Control: View>: View {
    let title: String
    let note: String?
    let stacked: Bool
    let control: Control

    public init(_ title: String, note: String? = nil, stacked: Bool = false, @ViewBuilder control: () -> Control) {
        (self.title, self.note, self.stacked, self.control) = (title, note, stacked, control())
    }

    public var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: OSSpace.space3)) : AnyLayout(HStackLayout(alignment: .top, spacing: OSSpace.space8))
        layout {
            VStack(alignment: .leading, spacing: OSSpace.space05) {
                Text(title).osText(.label, OSColor.Neutral.foreground)
                if let note { Text(note).osText(.caption, OSColor.Neutral.mutedForeground).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(width: stacked ? nil : OSGeometry.settingLabelWidth, alignment: .leading)
            .frame(minHeight: stacked ? nil : OSSize.controlMd)
            control.frame(maxWidth: .infinity, minHeight: OSSize.controlMd, alignment: .leading)
        }
        .padding(.vertical, OSSpace.space5)
        .accessibilityElement(children: .contain)
    }
}

/// One dictation of the history: time and metadata in mono, the text in prose, and actions that show on hover.
public struct OSEntryCard<Badges: View, Actions: View>: View {
    let time: String
    let details: [String]
    let text: String
    let badges: Badges
    let actions: Actions

    /// `details` are short facts, for example the model and the duration.
    public init(time: String, details: [String] = [], text: String, @ViewBuilder badges: () -> Badges = { EmptyView() }, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        (self.time, self.details, self.text, self.badges, self.actions) = (time, details, text, badges(), actions())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space2) {
            HStack(spacing: OSSpace.space2) {
                Text(time).osText(.monoLabel, OSColor.Neutral.foreground)
                ForEach(details, id: \.self) { Text($0).osText(.monoLabel, OSColor.Neutral.mutedForeground).lineLimit(1) }
                badges
                Spacer(minLength: 0)
                OSRowActions { actions }
            }
            .frame(minHeight: OSSize.controlXs)
            Text(text).osText(.prose, OSColor.Neutral.foreground).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }
        .osCard()
        .modifier(ActiveRow())
        .accessibilityElement(children: .contain)
    }
}

/// Copies, then shows a check for a moment and says it to VoiceOver. The app writes the clipboard in `action`.
public struct OSCopyButton: View {
    @State private var copies = 0
    @State private var copied = false
    let label, done: String
    let action: () -> Void

    public init(_ label: String, done: String, action: @escaping () -> Void) { (self.label, self.done, self.action) = (label, done, action) }

    public var body: some View {
        OSIconButton(copied ? done : label, symbol: copied ? .check : .copy, size: .xs) {
            action()
            (copied, copies) = (true, copies + 1)
            AccessibilityNotification.Announcement(done).post()
        }
        .task(id: copies) {
            guard copied, (try? await Task.sleep(for: .seconds(OSGeometry.copiedSeconds))) != nil else { return }
            copied = false
        }
    }
}
