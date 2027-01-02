import SwiftUI
import UniformTypeIdentifiers

/// Puts views next to each other and starts a new line when there is no more room: sources, languages, options.
public struct OSFlow: Layout {
    public init() {}

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        Self.arrange(subviews.map { $0.sizeThatFits(.unspecified) }, width: proposal.width ?? .infinity).size
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        for (view, frame) in zip(subviews, Self.arrange(sizes, width: bounds.width).frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    /// A view that is wider than the line gets the width of the line.
    static func arrange(_ sizes: [CGSize], width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        let gap = OSSpace.space2
        var frames: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, used: CGFloat = 0
        for size in sizes {
            let wide = min(size.width, width)
            if x > 0, x + wide > width { (x, y, line) = (0, y + line + gap, 0) }
            frames.append(CGRect(x: x, y: y, width: wide, height: size.height))
            (x, line, used) = (x + wide + gap, max(line, size.height), max(used, x + wide))
        }
        return (frames, CGSize(width: used, height: y + line))
    }
}

/// A part of a page: a small title with its actions, and what belongs to it.
public struct OSSection<Actions: View, Content: View>: View {
    let title: String
    let actions: Actions
    let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions = { EmptyView() }) { (self.title, self.content, self.actions) = (title, content(), actions()) }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space3) {
            HStack(spacing: OSSpace.space2) {
                OSEyebrow(title).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                actions
            }
            .frame(minHeight: OSSize.controlSm)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// Where a folder stands now, in a few sentences that a model wrote. The note says when, and if newer meetings are not in it.
public struct OSStanding: View {
    let points: [String]
    let note: String

    public init(_ points: [String], note: String) { (self.points, self.note) = (points, note) }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space2) {
            ForEach(points.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: OSSpace.space2) {
                    // One sentence alone is no list.
                    if points.count > 1 { Text("•").osText(.title, OSColor.Neutral.foreground).accessibilityHidden(true) }
                    Text(points[i]).osText(.body, OSColor.Neutral.foreground).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(note).osText(.caption, OSColor.Neutral.mutedForeground)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .osCard()
    }
}

/// A meeting that an item comes from.
public struct OSItemSource: Identifiable, Hashable, Sendable {
    public let id, title: String

    public init(id: String, title: String) { (self.id, self.title) = (id, title) }
}

/// A sentence that the app took from meetings, with the way back to them: a decision, a question, a fact about a person, or something to do.
public struct OSItemRow<Actions: View>: View {
    let text: String
    let details: [String]
    let sources: [OSItemSource]
    let done: Binding<Bool>?
    let busy: Bool
    let onOpen: (OSItemSource) -> Void
    let actions: Actions

    /// - details: for example the owner and the day.
    /// - done: only for something to do. It gives the row a checkbox.
    /// - busy: the app saves the change.
    /// - actions: OSIconButton of size `.xs`, for example edit and dismiss. They show on hover.
    public init(_ text: String, details: [String] = [], sources: [OSItemSource] = [], done: Binding<Bool>? = nil, busy: Bool = false, onOpen: @escaping (OSItemSource) -> Void = { _ in }, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        (self.text, self.details, self.sources, self.done, self.busy, self.onOpen, self.actions) = (text, details, sources, done, busy, onOpen, actions())
    }

    public var body: some View {
        let isDone = done?.wrappedValue == true
        HStack(alignment: .top, spacing: OSSpace.space2) {
            if let done { OSCheckbox(text, isOn: done, labelHidden: true).disabled(busy) }
            VStack(alignment: .leading, spacing: OSSpace.space1) {
                Text(text)
                    .osText(.body, isDone ? OSColor.Neutral.mutedForeground : OSColor.Neutral.foreground)
                    .strikethrough(isDone)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if !details.isEmpty { Text(details.joined(separator: " · ")).osText(.monoLabel, OSColor.Neutral.mutedForeground) }
                if !sources.isEmpty { OSFlow { ForEach(sources) { source in OSLink(source.title) { onOpen(source) }.lineLimit(1) } } }
            }
            .padding(.top, OSSpace.space05)
            Spacer(minLength: 0)
            if Actions.self != EmptyView.self { OSRowActions { actions }.disabled(busy) }
        }
        .padding(.horizontal, OSSpace.space4)
        .padding(.vertical, OSSpace.space3)
        .modifier(ActiveRow())
        .accessibilityElement(children: .contain)
    }
}

/// Which files a place takes.
enum DroppedFiles {
    /// The files with a good extension that are there. A folder is not a file, also when its name ends with one.
    /// A link counts as the file that it opens: a link to nothing, to a folder or to another kind of file is not good.
    static func accepted(_ urls: [URL], extensions: [String], several: Bool) -> [URL] {
        let wanted = Set(extensions.map { $0.lowercased().trimmingCharacters(in: ["."]) })
        let good = urls.filter { url in
            guard url.isFileURL else { return false }
            let file = url.resolvingSymlinksInPath()
            return wanted.contains(file.pathExtension.lowercased()) && (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
        }
        return several ? good : Array(good.prefix(1))
    }
}

public extension View {
    /// Files can fall on this view, for example the list of meetings. While they are over it, a blue line shows the place.
    /// `onDrop` gets only files with one of the extensions. `onRefuse` tells that nothing was good.
    func osFileDrop(extensions: [String], several: Bool = false, enabled: Bool = true, onDrop: @escaping ([URL]) -> Void, onRefuse: @escaping () -> Void = {}) -> some View {
        modifier(FileDrop(extensions: extensions, several: several, enabled: enabled, dashed: false, onDrop: onDrop, onRefuse: onRefuse))
    }
}

private struct FileDrop: ViewModifier {
    @Environment(\.osTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var over = false
    let extensions: [String]
    let several, enabled, dashed: Bool
    let onDrop: ([URL]) -> Void
    let onRefuse: () -> Void
    /// For the gallery.
    var shown = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.card, style: .circular)
        let on = (over || shown) && enabled
        content
            .background { if on { shape.fill(OSColor.Focus.wash) } }
            .overlay {
                Group {
                    if on {
                        shape.strokeBorder(OSColor.Focus.ring, style: StrokeStyle(lineWidth: OSSize.focusRing, dash: dashed ? [OSGeometry.dash] : []))
                    } else if dashed {
                        shape.strokeBorder(OSColor.Neutral.border, style: StrokeStyle(lineWidth: OSSize.hairline, dash: [OSGeometry.dash]))
                    }
                }
                .allowsHitTesting(false)
            }
            .animation(OSMotion.fast.animation(reduceMotion: reduceMotion), value: on)
            .contentShape(.rect)
            .dropDestination(for: URL.self) { urls, _ in
                let files = enabled ? DroppedFiles.accepted(urls, extensions: extensions, several: several) : []
                if files.isEmpty { if enabled { onRefuse() } } else { onDrop(files) }
                return !files.isEmpty
            } isTargeted: { over = $0 }
    }
}

/// The place where files fall: what it takes, and a button for the person who does not drag.
public struct OSDropZone<Action: View>: View {
    let title, note: String
    let symbol: OSSymbol
    let extensions: [String]
    let several, busy: Bool
    let problem: String?
    let onDrop: ([URL]) -> Void
    let onRefuse: () -> Void
    let action: Action
    var over = false

    /// - note: the kinds of files in words, for example "MP3, M4A or WAV, up to 2 GB".
    /// - busy: the app reads a file, so nothing can fall here.
    /// - problem: why the last file did not work.
    /// - action: the button that opens OSFilePanel. It is mandatory: not everybody can drag.
    public init(_ title: String, note: String, symbol: OSSymbol = .importFile, extensions: [String], several: Bool = false, busy: Bool = false, problem: String? = nil, onDrop: @escaping ([URL]) -> Void, onRefuse: @escaping () -> Void = {}, @ViewBuilder action: () -> Action) {
        (self.title, self.note, self.symbol, self.extensions, self.several, self.busy, self.problem) = (title, note, symbol, extensions, several, busy, problem)
        (self.onDrop, self.onRefuse, self.action) = (onDrop, onRefuse, action())
    }

    public var body: some View {
        VStack(spacing: OSSpace.space2) {
            if busy { OSSpinner() } else { OSIcon(symbol, size: OSSize.iconLg).foregroundStyle(over ? OSColor.Focus.ink : OSColor.Neutral.mutedForeground) }
            Text(title).osText(.sectionTitle, OSColor.Neutral.foreground)
            Text(note).osText(.body, OSColor.Neutral.mutedForeground)
            action.disabled(busy).padding(.top, OSSpace.space2)
            if let problem { Text(problem).osText(.label, OSColor.Feedback.destructive).padding(.top, OSSpace.space1) }
        }
        .multilineTextAlignment(.center)
        .padding(OSSpace.space8)
        .frame(maxWidth: .infinity)
        .modifier(FileDrop(extensions: extensions, several: several, enabled: !busy, dashed: true, onDrop: onDrop, onRefuse: onRefuse, shown: over))
        .accessibilityElement(children: .contain)
    }
}
