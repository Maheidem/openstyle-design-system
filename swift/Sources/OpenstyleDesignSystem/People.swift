import SwiftUI

/// A person as the lists show them.
public struct OSPerson: Identifiable, Hashable, Sendable {
    public let id, name: String
    let details: [String]

    /// `details` are short facts, for example "12 meetings" and "3h 20m".
    public init(id: String, name: String, details: [String] = []) { (self.id, self.name, self.details) = (id, name, details) }
}

/// How well the app knows a voice. It is a shape and not a color, so that everybody can read it.
public enum OSVoiceStrength: Int, CaseIterable, Sendable { case weak = 1, good, strong }

/// The first letters of a name. Neutral, because the colors of the speakers belong to one meeting.
public struct OSAvatar: View {
    let name: String
    let large: Bool

    public init(_ name: String, large: Bool = false) { (self.name, self.large) = (name, large) }

    nonisolated static func initials(_ name: String) -> String {
        let words = name.split(whereSeparator: \.isWhitespace)
        guard let first = words.first else { return "?" }
        let letters = words.count > 1 ? [first.prefix(1), words[words.count - 1].prefix(1)] : [first.prefix(2)]
        return letters.joined().uppercased()
    }

    public var body: some View {
        let size = large ? OSGeometry.avatarLarge : OSSize.controlMd
        Text(Self.initials(name))
            .osText(large ? .title : .label, OSColor.Neutral.foreground)
            .lineLimit(1)
            .frame(width: size, height: size)
            .background(OSColor.Neutral.secondary, in: .circle)
            .overlay { Circle().strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) }
            .accessibilityHidden(true)
    }
}

/// Three bars that say how well the app knows a voice.
public struct OSVoiceStrengthMark: View {
    let strength: OSVoiceStrength
    let label: String

    /// `label` says it in words, for example "Strong voice profile".
    public init(_ strength: OSVoiceStrength, label: String) { (self.strength, self.label) = (strength, label) }

    public var body: some View {
        HStack(alignment: .bottom, spacing: OSSpace.space05) {
            ForEach(OSVoiceStrength.allCases, id: \.self) { step in
                Capsule(style: .circular)
                    .fill(step.rawValue <= strength.rawValue ? OSColor.Neutral.foreground : OSColor.Neutral.border)
                    .frame(width: OSGeometry.barWidth, height: OSSpace.space1 * CGFloat(step.rawValue))
            }
        }
        .help(label)
        .accessibilityElement()
        .accessibilityLabel(label)
    }
}

/// One person in the list at the left.
public struct OSPersonRow<Marks: View>: View {
    @State private var hover = false
    let person: OSPerson
    let selected: Bool
    let action: () -> Void
    let marks: Marks

    /// `marks` is an OSBadge for the person of this Mac, and OSVoiceStrengthMark.
    public init(_ person: OSPerson, selected: Bool, action: @escaping () -> Void, @ViewBuilder marks: () -> Marks = { EmptyView() }) {
        (self.person, self.selected, self.action, self.marks) = (person, selected, action, marks())
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.md, style: .circular)
        Button(action: action) {
            HStack(spacing: OSSpace.space3) {
                OSAvatar(person.name)
                VStack(alignment: .leading, spacing: OSSpace.space05) {
                    Text(person.name).osText(.label, selected ? OSColor.Focus.ink : OSColor.Neutral.foreground).lineLimit(1)
                    Text(person.details.joined(separator: " · ")).osText(.caption, OSColor.Neutral.mutedForeground).lineLimit(1)
                }
                Spacer(minLength: 0)
                marks
            }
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

/// The head of the profile of a person. To rename the person, put OSNameField in its place.
public struct OSPersonHeader<Marks: View, Actions: View>: View {
    let person: OSPerson
    let marks: Marks
    let actions: Actions

    public init(_ person: OSPerson, @ViewBuilder marks: () -> Marks = { EmptyView() }, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        (self.person, self.marks, self.actions) = (person, marks(), actions())
    }

    public var body: some View {
        HStack(spacing: OSSpace.space4) {
            OSAvatar(person.name, large: true)
            VStack(alignment: .leading, spacing: OSSpace.space1) {
                HStack(spacing: OSSpace.space2) {
                    Text(person.name).osText(.documentTitle, OSColor.Neutral.foreground).lineLimit(1).accessibilityAddTraits(.isHeader)
                    marks
                }
                if !person.details.isEmpty { Text(person.details.joined(separator: " · ")).osText(.monoLabel, OSColor.Neutral.mutedForeground).lineLimit(1) }
            }
            Spacer(minLength: 0)
            HStack(spacing: OSSpace.space2) { actions }.fixedSize()
        }
        .accessibilityElement(children: .contain)
    }
}

/// Makes one person from two. The person chooses which name stays, and the words say what happens. Put it in `.osModal`.
public struct OSMergeForm<Voice: View>: View {
    /// The words of the form, in the language of the app.
    public struct Texts: Sendable {
        let title, note, merge, cancel: String

        /// `note` says what goes together, and that it cannot be undone.
        public init(title: String, note: String, merge: String, cancel: String) { (self.title, self.note, self.merge, self.cancel) = (title, note, merge, cancel) }
    }

    let first, second: OSPerson
    @Binding var keep: String?
    let busy: Bool
    let texts: Texts
    let onMerge: (_ keep: OSPerson, _ gone: OSPerson) -> Void
    let onCancel: () -> Void
    let voice: (OSPerson) -> Voice

    /// - keep: the id of the person whose name stays. Nil at the start: then the merge button waits for a choice.
    /// - voice: a button that plays the voice of a person, to compare the two.
    public init(_ first: OSPerson, _ second: OSPerson, keep: Binding<String?>, busy: Bool = false, texts: Texts, onMerge: @escaping (_ keep: OSPerson, _ gone: OSPerson) -> Void, onCancel: @escaping () -> Void, @ViewBuilder voice: @escaping (OSPerson) -> Voice = { _ in EmptyView() }) {
        (self.first, self.second, _keep, self.busy, self.texts, self.onMerge, self.onCancel, self.voice) = (first, second, keep, busy, texts, onMerge, onCancel, voice)
    }

    /// Who stays and who goes, or nil when there is no valid choice.
    nonisolated static func pair(_ first: OSPerson, _ second: OSPerson, keep: String?) -> (keep: OSPerson, gone: OSPerson)? {
        guard first.id != second.id else { return nil }
        return keep == first.id ? (first, second) : keep == second.id ? (second, first) : nil
    }

    public var body: some View {
        let pair = Self.pair(first, second, keep: keep)
        VStack(alignment: .leading, spacing: OSSpace.space4) {
            Text(texts.title).osText(.sectionTitle, OSColor.Neutral.foreground).accessibilityAddTraits(.isHeader)
            Text(texts.note).osText(.body, OSColor.Neutral.mutedForeground).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: OSSpace.space2) {
                ForEach([first, second]) { person in
                    HStack(spacing: OSSpace.space2) {
                        OSChoiceCard(person.name, note: person.details.joined(separator: " · "), selected: keep == person.id) { keep = person.id }
                        voice(person)
                    }
                }
            }
            .disabled(busy)
            HStack(spacing: OSSpace.space2) {
                Spacer(minLength: 0)
                OSButton(texts.cancel, action: onCancel).keyboardShortcut(.cancelAction)
                // Return does not do it: it cannot be undone.
                OSButton(texts.merge, kind: .primary, loading: busy) { if let pair { onMerge(pair.keep, pair.gone) } }.disabled(pair == nil)
            }
        }
    }
}
