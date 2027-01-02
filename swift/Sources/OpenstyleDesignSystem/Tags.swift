import SwiftUI

/// The tags of a meeting on one line: as many names as fit, "+3" for the others, and a button that opens the editor.
/// Use it only in the head of a meeting, and for the other names of a person. Without other names, use an OSButton with words, because the symbol shows a tag.
/// A tag is the name alone, without "#", and it has no color of its own.
/// For a state use OSBadge, and for a filter OSChip.
public struct OSTagLine: View {
    let label: String
    let tags: [String]
    let edit: String
    let all: (Int) -> String
    let action: () -> Void

    /// - label: what the line is, for VoiceOver, for example "Tags".
    /// - edit: what the button does, for example "Add a tag".
    /// - all: what "+3" does, with the number of hidden tags, for example "Show 3 more tags".
    /// - action: opens OSTagEditor in `.osPopover`.
    public init(_ label: String, tags: [String], edit: String, all: @escaping (Int) -> String, action: @escaping () -> Void) {
        (self.label, self.tags, self.edit, self.all, self.action) = (label, tags, edit, all, action)
    }

    public var body: some View {
        // The first line that has room, from all tags to none.
        ViewThatFits(in: .horizontal) {
            ForEach((0 ... tags.count).reversed(), id: \.self) { line(shown: $0) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func line(shown: Int) -> some View {
        let hidden = tags.count - shown
        return HStack(spacing: OSSpace.space1) {
            ForEach(tags.prefix(shown), id: \.self) { TagName(name: $0) }
            if hidden > 0 {
                OSButton("+\(hidden)", kind: .ghost, size: .xs, action: action)
                    .help(tags.suffix(hidden).joined(separator: ", "))
                    .accessibilityLabel(all(hidden))
            }
            OSIconButton(edit, symbol: tags.isEmpty ? .tag : .add, size: .xs, action: action)
        }
    }
}

private struct TagName: View {
    let name: String

    var body: some View {
        Text(name)
            .osText(.label, OSColor.Neutral.foreground)
            .lineLimit(1)
            .padding(.horizontal, OSSpace.space2)
            .frame(height: OSSize.controlXs)
            .background(OSColor.Neutral.secondary, in: .rect(cornerRadius: OSRadius.xs, style: .circular))
            .modifier(WidthLimit(width: OSGeometry.tagWidth))
            .help(name)
    }
}

/// The width of the content up to a limit. A frame with `maxWidth` takes the limit also for a short name.
private struct WidthLimit: ViewModifier {
    let width: CGFloat

    private struct Limit: Layout {
        let width: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let view = subviews.first else { return .zero }
            return view.sizeThatFits(ProposedViewSize(width: min(view.sizeThatFits(.unspecified).width, width), height: proposal.height))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }

    func body(content: Content) -> some View { Limit(width: width) { content } }
}

/// Adds and removes the tags of a meeting: a field, tags that exist already, and the tags of the meeting. Put it in `.osPopover`.
/// The app keeps the rules: it refuses a name that is too long and says why in `state`, and it empties `text` after a tag is saved.
public struct OSTagEditor: View {
    /// The words of the editor, in the language of the app.
    public struct Texts {
        let add, suggestions: String
        let remove: (String) -> String

        /// - add: the label of the field, for example "Add a tag".
        /// - suggestions: the title of the tags that exist, for example "Existing tags".
        /// - remove: names the tag too, for example "Remove the tag budget".
        public init(add: String, suggestions: String, remove: @escaping (String) -> String) { (self.add, self.suggestions, self.remove) = (add, suggestions, remove) }
    }

    @FocusState private var focused: Bool
    let tags, suggestions: [String]
    @Binding var text: String
    let texts: Texts
    let state: OSFieldState
    let onAdd, onRemove: (String) -> Void

    /// - suggestions: a few tags of other meetings that fit `text`. The app chooses them.
    /// - onAdd: gets the text without spaces around it, and never an empty one. Return and a click on a suggestion call it.
    public init(tags: [String], text: Binding<String>, suggestions: [String], texts: Texts, state: OSFieldState = .normal, onAdd: @escaping (String) -> Void, onRemove: @escaping (String) -> Void) {
        (self.tags, _text, self.suggestions, self.texts, self.state, self.onAdd, self.onRemove) = (tags, text, suggestions, texts, state, onAdd, onRemove)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space3) {
            OSTextField(texts.add, text: $text, prompt: texts.add, state: state)
                .focused($focused)
                .onSubmit {
                    if let name = OSNameField.clean(text) { onAdd(name) }
                    focused = true // for the next tag
                }
            if !tags.isEmpty {
                OSFlow { ForEach(tags, id: \.self) { tag in 
                    OSToken(tag, removeLabel: texts.remove(tag)) { onRemove(tag) }
                        // In dark the fill of a token is the surface of the popover.
                        .overlay { Capsule(style: .circular).strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline).allowsHitTesting(false) }
                } }
            }
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: OSSpace.space1) {
                    OSEyebrow(texts.suggestions)
                    VStack(spacing: 0) {
                        ForEach(suggestions, id: \.self) { tag in PanelRow(selected: false, action: { onAdd(tag) }) { Text(tag).lineLimit(1) } }
                    }
                }
            }
        }
        .padding(OSSpace.space2)
        .frame(width: OSGeometry.tagEditorWidth)
        .takesFocus($focused)
    }
}
