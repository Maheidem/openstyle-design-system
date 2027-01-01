import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// One choice from a few that need an explanation, for example a tone or a model source. The selected card is blue.
public struct OSChoiceCard<Content: View>: View {
    @Environment(\.osTheme) private var theme
    let title: String
    let note: String?
    let selected: Bool
    let action: () -> Void
    let content: Content

    public init(_ title: String, note: String? = nil, selected: Bool, action: @escaping () -> Void, @ViewBuilder content: () -> Content = { EmptyView() }) {
        (self.title, self.note, self.selected, self.action, self.content) = (title, note, selected, action, content())
    }

    public var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: OSSpace.space1) {
                HStack(spacing: OSSpace.space2) {
                    Text(title).osText(.label, OSColor.Neutral.foreground)
                    Spacer(minLength: 0)
                    OSIcon(.check).foregroundStyle(OSColor.Focus.ink).opacity(selected ? 1 : 0)
                }
                if let note { Text(note).osText(.caption, OSColor.Neutral.mutedForeground) }
                content
            }
            .multilineTextAlignment(.leading)
            .osCard(selected: selected)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: theme.card))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Marks one item of several, for example rows to delete. For a setting that is on or off use OSToggle.
public struct OSCheckbox: View {
    let label: String
    let labelHidden: Bool
    @Binding var on: Bool

    public init(_ label: String, isOn: Binding<Bool>, labelHidden: Bool = false) { (self.label, _on, self.labelHidden) = (label, isOn, labelHidden) }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.xs, style: .circular)
        Button { on.toggle() } label: {
            HStack(spacing: OSSpace.space2) {
                shape.fill(on ? OSColor.Neutral.foreground : OSColor.Neutral.surface)
                    .overlay { if !on { shape.strokeBorder(OSColor.Neutral.mutedForeground, lineWidth: OSSize.hairline) } }
                    .overlay { if on { OSIcon(.check, size: OSGeometry.checkboxCheck).foregroundStyle(OSColor.Neutral.primaryForeground) } }
                    .frame(width: OSGeometry.checkboxSize, height: OSGeometry.checkboxSize)
                    .modifier(FocusRing(radius: OSRadius.xs))
                if !labelHidden { Text(label).osText(.label, OSColor.Neutral.foreground) }
            }
            .frame(minHeight: OSSize.controlXs)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(label, isOn: $on) }
    }
}

/// A list with a search field, for one choice or several from many, for example the languages. Put it in a popover or a modal.
public struct OSChoiceList<Value: Hashable>: View {
    @State private var query = ""
    @FocusState private var searches: Bool
    let search, clear, empty: String
    let wide: Bool
    let options: [(value: Value, title: String)]
    let selected: Set<Value>
    let choose: (Value) -> Void

    /// `choose` gets the option that the user clicks. The app adds it, removes it, or closes the list.
    /// - wide: for a modal. The list is as wide as the modal and gives way in a small window, and the search has the focus at once.
    public init(search: String, clear: String, empty: String, options: [(value: Value, title: String)], selected: Set<Value>, wide: Bool = false, choose: @escaping (Value) -> Void) {
        self.wide = wide
        (self.search, self.clear, self.empty, self.options, self.selected, self.choose) = (search, clear, empty, options, selected, choose)
    }

    nonisolated static func matches(_ options: [(value: Value, title: String)], _ query: String) -> [(value: Value, title: String)] {
        let words = query.trimmingCharacters(in: .whitespaces)
        return words.isEmpty ? options : options.filter { $0.title.localizedStandardContains(words) }
    }

    public var body: some View {
        let found = Self.matches(options, query), height = min(CGFloat(found.count) * OSSize.controlSm, OSGeometry.choiceListHeight)
        VStack(alignment: .leading, spacing: OSSpace.space2) {
            OSSearchField(search, text: $query, clearLabel: clear).focused($searches)
            if found.isEmpty { Text(empty).osText(.body, OSColor.Neutral.mutedForeground).padding(OSSpace.space3) }
            ScrollView {
                LazyVStack(spacing: 0) { ForEach(found, id: \.value) { row($0.value, $0.title) } }
            }
            .frame(minHeight: wide ? 0 : height, maxHeight: height)
        }
        .frame(width: wide ? nil : OSGeometry.choiceListWidth)
        .onAppear { if wide { searches = true } }
    }

    private func row(_ value: Value, _ title: String) -> some View {
        PanelRow(selected: selected.contains(value), action: { choose(value) }) {
            Text(title).lineLimit(1)
            Spacer(minLength: OSSpace.space2)
            if selected.contains(value) { OSIcon(.check).foregroundStyle(OSColor.Focus.ink) }
        }
    }
}

/// Row of a panel, 28 high, with a neutral fill under the pointer.
struct PanelRow<Content: View>: View {
    @State private var hover = false
    let selected: Bool
    let action: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        Button(action: action) {
            HStack(spacing: OSSpace.space2) { content }
                .osText(.label, OSColor.Neutral.foreground)
                .padding(.horizontal, OSSpace.space2)
                .frame(maxWidth: .infinity, minHeight: OSSize.controlSm, alignment: .leading)
                .background(hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: OSRadius.sm, style: .circular))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.sm))
        .onHover { hover = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// An item that the user chose and can remove, for example a language.
public struct OSToken: View {
    let title, removeLabel: String
    let remove: () -> Void

    /// `removeLabel` names the item too, for example "Remove English".
    public init(_ title: String, removeLabel: String, remove: @escaping () -> Void) { (self.title, self.removeLabel, self.remove) = (title, removeLabel, remove) }

    public var body: some View {
        HStack(spacing: OSSpace.space05) {
            Text(title).osText(.label, OSColor.Neutral.foreground).lineLimit(1)
            OSIconButton(removeLabel, symbol: .close, size: .xs, action: remove)
        }
        .padding(.leading, OSSpace.space3)
        .frame(height: OSSize.controlSm)
        .background(OSColor.Neutral.secondary, in: .capsule(style: .circular))
    }
}

/// A secret, for example an API key, with a button that shows it.
public struct OSSecretField: View {
    @State private var visible = false
    let label, prompt, show, hide: String
    @Binding var text: String
    let state: OSFieldState

    public init(_ label: String, text: Binding<String>, prompt: String = "", show: String, hide: String, state: OSFieldState = .normal) {
        (self.label, _text, self.prompt, self.show, self.hide, self.state) = (label, text, prompt, show, hide, state)
    }

    public var body: some View {
        HStack(alignment: .top, spacing: OSSpace.space1) {
            OSTextField(label, text: $text, prompt: prompt, secure: !visible, state: state)
            OSIconButton(visible ? hide : show, symbol: visible ? .hide : .show, size: .md) { visible.toggle() }
        }
    }
}

/// One month, to choose a day. A dot marks a day that has content. The selected day is dark ink, and today has a line.
public struct OSCalendar: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var month: Date
    let previous, next: String
    let marked: (Date) -> Bool
    let last: Date
    @Binding var selection: Date?

    /// `previous` and `next` name the two month buttons. `last` is the last day that the user can choose.
    public init(selection: Binding<Date?>, last: Date = .now, previous: String, next: String, marked: @escaping (Date) -> Bool = { _ in false }) {
        (_selection, self.last, self.previous, self.next, self.marked) = (selection, last, previous, next, marked)
        _month = State(initialValue: selection.wrappedValue ?? last)
    }

    /// The days of the month in rows of seven. Nil is a cell before the first day.
    nonisolated static func days(of month: Date, _ calendar: Calendar) -> [Date?] {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start, let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let empty = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: empty) + (0 ..< count).map { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    public var body: some View {
        // The words come from the language of the view, and the first day of the week from the calendar.
        var words = calendar
        let _ = words.locale = locale
        let symbols = words.veryShortStandaloneWeekdaySymbols
        let columns = Array(repeating: GridItem(.fixed(OSSize.controlSm), spacing: OSSpace.space05), count: 7)
        VStack(spacing: OSSpace.space2) {
            HStack {
                OSIconButton(previous, symbol: .chevronLeft, size: .xs) { move(-1) }
                Text(month.formatted(.dateTime.month(.wide).year().locale(locale))).osText(.label, OSColor.Neutral.foreground).frame(maxWidth: .infinity)
                OSIconButton(next, symbol: .chevronRight, size: .xs) { move(1) }
                    .disabled(calendar.isDate(month, equalTo: last, toGranularity: .month))
            }
            LazyVGrid(columns: columns, spacing: OSSpace.space05) {
                ForEach(symbols.indices, id: \.self) { i in
                    Text(symbols[(i + calendar.firstWeekday - 1) % symbols.count]).osText(.caption, OSColor.Neutral.mutedForeground)
                }
                ForEach(Array(Self.days(of: month, calendar).enumerated()), id: \.offset) { _, day in
                    if let day { cell(day) } else { Color.clear.frame(height: OSSize.controlSm) }
                }
            }
        }
        .fixedSize()
    }

    private func move(_ by: Int) { month = calendar.date(byAdding: .month, value: by, to: month) ?? month }

    private func cell(_ day: Date) -> some View {
        let on = selection.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        return Button { selection = day } label: {
            Text(day.formatted(.dateTime.day().locale(locale)))
                .osText(.monoLabel, on ? OSColor.Neutral.primaryForeground : OSColor.Neutral.foreground)
                .frame(width: OSSize.controlSm, height: OSSize.controlSm)
                .background(on ? AnyShapeStyle(OSColor.Neutral.foreground) : AnyShapeStyle(.clear), in: .circle)
                .overlay { if calendar.isDateInToday(day), !on { Circle().strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) } }
                .overlay(alignment: .bottom) {
                    if marked(day), !on { Circle().fill(OSColor.Neutral.mutedForeground).frame(width: OSGeometry.markedDay, height: OSGeometry.markedDay).padding(.bottom, OSSpace.space05) }
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.full))
        .disabled(calendar.compare(day, to: last, toGranularity: .day) == .orderedDescending)
        .accessibilityLabel(day.formatted(.dateTime.day().month(.wide).year().locale(locale)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The file panels of macOS. The system draws them, so they have no style of the design system.
@MainActor public enum OSFilePanel {
    /// A mistake in the call. The panel does not open, because without a filter it would accept each file.
    public enum Refused: Error, Equatable {
        /// Not the name of an extension. Write "wav", not ".wav".
        case badExtension(String)
        case extensionsWithFolders
    }

    /// The files or the folders that the user chose. Empty after a cancel. An empty `extensions` accepts each file.
    public static func open(message: String, extensions: [String] = [], several: Bool = false, folders: Bool = false) async throws -> [URL] {
        let panel = try openPanel(message: message, extensions: extensions, several: several, folders: folders)
        return await panel.begin() == .OK ? panel.urls : []
    }

    /// The place that the user chose. Nil after a cancel.
    public static func save(message: String, name: String) async -> URL? {
        let panel = NSSavePanel()
        panel.message = message
        panel.nameFieldStringValue = name
        return await panel.begin() == .OK ? panel.url : nil
    }

    static func types(_ extensions: [String]) throws -> [UTType] {
        try extensions.map { name in
            guard !name.isEmpty, name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }), let type = UTType(filenameExtension: name) else { throw Refused.badExtension(name) }
            return type
        }
    }

    static func openPanel(message: String, extensions: [String], several: Bool, folders: Bool) throws -> NSOpenPanel {
        guard !folders || extensions.isEmpty else { throw Refused.extensionsWithFolders }
        let types = try types(extensions)
        let panel = NSOpenPanel()
        panel.message = message
        panel.allowsMultipleSelection = several
        if !types.isEmpty { panel.allowedContentTypes = types }
        // After the types: on macOS 27 a change of the types sets these two back.
        panel.canChooseFiles = !folders
        panel.canChooseDirectories = folders
        return panel
    }
}
