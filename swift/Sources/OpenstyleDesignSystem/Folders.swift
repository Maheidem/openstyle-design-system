import SwiftUI

/// The five colors of a folder. They mean nothing: the name is always next to them.
///
/// The database of Openstyle has eight older names. `init(saved:)` only chooses the color to show, so two older names can show the same color.
/// It is not a way to read and write back: keep the name that the database has, and write `savedName` only when the person chooses a color.
public enum OSFolderColor: String, CaseIterable, Sendable {
    case slate, sage, ochre, plum, sand

    public var token: OSColorToken {
        switch self {
        case .slate: OSColor.Folder.slate
        case .sage: OSColor.Folder.sage
        case .ochre: OSColor.Folder.ochre
        case .plum: OSColor.Folder.plum
        case .sand: OSColor.Folder.sand
        }
    }

    /// A folder without a color is neutral.
    static func ink(_ color: OSFolderColor?) -> OSColorToken { color.map(\.token) ?? OSColor.Neutral.mutedForeground }

    /// The color to show for a name in the database: "green" and "teal" are both sage. Nil for a name that the database does not have.
    public init?(saved name: String) {
        switch name {
        case "blue": self = .slate
        case "green", "teal": self = .sage
        case "orange": self = .ochre
        case "red", "violet": self = .plum
        case "amber", "pink": self = .sand
        default: return nil
        }
    }

    /// The name to write after the person chose this color. An older app shows the same color.
    /// Never write it when only the name or the place of the folder changed: "teal" would become "green".
    public var savedName: String {
        switch self {
        case .slate: "blue"
        case .sage: "green"
        case .ochre: "orange"
        case .plum: "violet"
        case .sand: "amber"
        }
    }
}

/// The color of a folder next to its name, where the folder icon is too much, for example in a line of facts.
public struct OSFolderDot: View {
    let color: OSFolderColor?

    /// Without a color it is neutral.
    public init(_ color: OSFolderColor?) { self.color = color }

    public var body: some View {
        Circle().fill(OSFolderColor.ink(color)).frame(width: OSGeometry.folderDotSize, height: OSGeometry.folderDotSize).accessibilityHidden(true)
    }
}

/// The folders of the meetings: a title, a button for a new folder, and the rows.
public struct OSFolderTree<Rows: View>: View {
    let title, addLabel: String
    let onAdd: () -> Void
    let rows: Rows

    /// The rows are OSFolderRow, OSMeetingRow and OSNameField. The app leaves out the rows of a closed folder.
    public init(_ title: String, addLabel: String, onAdd: @escaping () -> Void, @ViewBuilder rows: () -> Rows) {
        (self.title, self.addLabel, self.onAdd, self.rows) = (title, addLabel, onAdd, rows())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space05) {
            HStack {
                OSEyebrow(title)
                Spacer(minLength: 0)
                OSIconButton(addLabel, symbol: .folderAdd, size: .xs, action: onAdd)
            }
            .padding(.leading, OSSpace.space2)
            rows
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// One folder of OSFolderTree. A click selects it. The arrow opens it, and the menu shows on hover.
public struct OSFolderRow<Items: View>: View {
    /// The words of the row, in the language of the app. Each one names the folder too, for example "Open Work".
    public struct Texts: Sendable {
        let open, close, more: String

        public init(open: String, close: String, more: String) { (self.open, self.close, self.more) = (open, close, more) }
    }

    @State private var hover = false
    @State private var focus = false
    let name: String
    let color: OSFolderColor?
    let symbol: OSSymbol
    let count: Int
    let level: Int
    let selected, target: Bool
    let isOpen: Binding<Bool>?
    let texts: Texts
    let action: () -> Void
    let items: Items

    /// - symbol: `.inbox` for the meetings without a folder.
    /// - level: 0 at the top, 1 for a folder in a folder.
    /// - target: something is dragged over it. The app has the drop, the row shows the place.
    /// - isOpen: leave it out for a folder that never opens.
    /// - items: OSMenuItem for rename, move and delete. Without items there is no menu.
    public init(_ name: String, color: OSFolderColor?, symbol: OSSymbol = .folder, count: Int, level: Int = 0, selected: Bool, target: Bool = false, isOpen: Binding<Bool>? = nil, texts: Texts, action: @escaping () -> Void, @ViewBuilder items: () -> Items = { EmptyView() }) {
        (self.name, self.color, self.symbol, self.count, self.level, self.selected, self.target) = (name, color, symbol, count, max(level, 0), selected, target)
        (self.isOpen, self.texts, self.action, self.items) = (isOpen, texts, action, items())
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.md, style: .circular)
        HStack(spacing: 0) {
            if let isOpen {
                OSIconButton(isOpen.wrappedValue ? texts.close : texts.open, symbol: isOpen.wrappedValue ? .chevronDown : .chevronRight, size: .xs) { isOpen.wrappedValue.toggle() }
            } else {
                Color.clear.frame(width: OSSize.controlXs, height: OSSize.controlXs)
            }
            Button(action: action) {
                HStack(spacing: OSSpace.space2) {
                    OSIcon(symbol).foregroundStyle(OSFolderColor.ink(color)).frame(width: OSSize.iconLg)
                    Text(name).osText(.label, selected ? OSColor.Focus.ink : OSColor.Neutral.foreground).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(count, format: .number).osText(.monoLabel, selected ? OSColor.Focus.ink : OSColor.Neutral.mutedForeground)
                }
                .padding(.horizontal, OSSpace.space1)
                .frame(height: OSSize.controlSm)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .modifier(FocusRing(radius: OSRadius.sm))
            .accessibilityAddTraits(selected ? .isSelected : [])
            if Items.self != EmptyView.self {
                OSMenuButton(texts.more) { items }
                    .opacity(hover || focus ? 1 : 0)
                    .accessibilityHidden(false)
            } else {
                // The counts stay below each other.
                Color.clear.frame(width: OSSize.controlSm, height: OSSize.controlSm)
            }
        }
        .padding(.leading, OSSpace.space4 * CGFloat(level))
        .background(selected ? AnyShapeStyle(OSColor.Focus.wash) : hover || target ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear), in: shape)
        .overlay {
            if target { shape.strokeBorder(OSColor.Focus.ring, lineWidth: OSSize.focusRing) } else if selected { shape.strokeBorder(OSColor.Focus.border, lineWidth: OSSize.hairline) }
        }
        .contentShape(.rect)
        .onHover { hover = $0 }
        .onPreferenceChange(FocusInside.self) { value in MainActor.assumeIsolated { focus = value } }
        .accessibilityElement(children: .contain)
    }
}

/// The mark of a row, to choose several rows for one action.
public struct OSRowCheck {
    let label: String
    let on: Bool
    let change: (Bool) -> Void

    /// - label: names the row too, for example "Select Product review".
    /// - change: the user clicked the mark. It gets true when Shift is down: then the app marks all rows from the last click to this one.
    public init(_ label: String, on: Bool, change: @escaping (_ range: Bool) -> Void) { (self.label, self.on, self.change) = (label, on, change) }
}

/// One meeting in a list: the title, its facts in mono, and its state.
public struct OSMeetingRow<Badges: View>: View {
    @State private var hover = false
    let title: String
    let details: [String]
    let level: Int
    let selected: Bool
    let check: OSRowCheck?
    let action: () -> Void
    let badges: Badges

    /// `details` are short facts, for example the date and the duration. `badges` is OSBadge, OSJobBadge or OSLiveBadge.
    /// `check` is there only while the user chooses several meetings. `selected` stays the one meeting that is open.
    public init(_ title: String, details: [String], level: Int = 0, selected: Bool, check: OSRowCheck? = nil, action: @escaping () -> Void, @ViewBuilder badges: () -> Badges = { EmptyView() }) {
        (self.title, self.details, self.level, self.selected, self.check, self.action, self.badges) = (title, details, max(level, 0), selected, check, action, badges())
    }

    private var facts: some View { Text(details.joined(separator: " · ")).osText(.monoLabel, OSColor.Neutral.mutedForeground).lineLimit(1) }

    public var body: some View {
        HStack(spacing: OSSpace.space2) {
            if let check { OSCheckbox(check.label, isOn: Binding { check.on } set: { _ in check.change(NSEvent.modifierFlags.contains(.shift)) }, labelHidden: true) }
            row
        }
        .padding(.leading, OSSpace.space4 * CGFloat(level))
    }

    private var row: some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.md, style: .circular)
        return Button(action: action) {
            VStack(alignment: .leading, spacing: OSSpace.space1) {
                Text(title).osText(.label, selected ? OSColor.Focus.ink : OSColor.Neutral.foreground).lineLimit(1)
                // In a narrow list the state goes to its own line, so that the duration is never cut.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: OSSpace.space2) { facts; Spacer(minLength: 0); badges }
                    VStack(alignment: .leading, spacing: OSSpace.space1) { facts; badges }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, OSSpace.space3)
            .padding(.vertical, OSSpace.space2)
            .background(selected ? AnyShapeStyle(OSColor.Focus.wash) : hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear), in: shape)
            .overlay { if selected { shape.strokeBorder(OSColor.Focus.border, lineWidth: OSSize.hairline) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.md))
        .onHover { hover = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A name that the user writes in its place: a new folder, a folder or a meeting to rename. It takes the focus. Return saves and Escape cancels.
public struct OSNameField: View {
    @FocusState private var focused: Bool
    @State private var name: String
    let label, save, cancel: String
    let state: OSFieldState
    let onSave: (String) -> Void
    let onCancel: () -> Void

    /// `onSave` gets the name without spaces around it, and never an empty one. If the app refuses the name, it says why in `state`.
    public init(_ label: String, name: String = "", save: String, cancel: String, state: OSFieldState = .normal, onSave: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        _name = State(initialValue: name)
        (self.label, self.save, self.cancel, self.state, self.onSave, self.onCancel) = (label, save, cancel, state, onSave, onCancel)
    }

    nonisolated static func clean(_ name: String) -> String? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    private func done() { if let name = Self.clean(name) { onSave(name) } }

    public var body: some View {
        HStack(alignment: .top, spacing: OSSpace.space05) {
            OSTextField(label, text: $name, prompt: label, state: state)
                .focused($focused)
                .onSubmit(done)
            OSIconButton(save, symbol: .check, size: .md, action: done).disabled(Self.clean(name) == nil)
            OSIconButton(cancel, symbol: .close, size: .md, action: onCancel)
        }
        .onExitCommand(perform: onCancel)
        .onAppear { focused = true }
    }
}

/// The color of a folder: none, or one of the five.
public struct OSFolderColorPicker: View {
    let label, none: String
    let names: (OSFolderColor) -> String
    @Binding var selection: OSFolderColor?

    /// `names` gives the word of a color for the help text and VoiceOver.
    public init(_ label: String, selection: Binding<OSFolderColor?>, none: String, names: @escaping (OSFolderColor) -> String) {
        (self.label, _selection, self.none, self.names) = (label, selection, none, names)
    }

    public var body: some View {
        HStack(spacing: OSSpace.space1) {
            ForEach([nil] + OSFolderColor.allCases.map(Optional.some), id: \.self) { color in
                let on = selection == color
                let name = color.map(names) ?? none
                Button { selection = color } label: {
                    OSIcon(.folder)
                        .foregroundStyle(OSFolderColor.ink(color))
                        .frame(width: OSSize.controlSm, height: OSSize.controlSm)
                        .background(on ? AnyShapeStyle(OSColor.Focus.wash) : AnyShapeStyle(.clear), in: .circle)
                        .overlay { if on { Circle().strokeBorder(OSColor.Focus.ring, lineWidth: OSSize.focusRing) } }
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .modifier(FocusRing(radius: OSRadius.full))
                .help(name)
                .accessibilityLabel(name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}
