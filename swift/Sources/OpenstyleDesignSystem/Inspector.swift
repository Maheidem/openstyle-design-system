import SwiftUI

/// One run, step or attempt of a model in the inspector. A click opens it.
public struct OSRunRow: View {
    @State private var hover = false
    let title, status: String
    let tone: OSTone
    let details: [String]
    let problem: String?
    let selected: Bool
    let action: () -> Void

    /// - status: the state in words. `tone` is `.destructive` only for a failure.
    /// - details: short facts in mono, for example the time, the calls and the duration.
    /// - problem: why it failed, in words for a person.
    public init(_ title: String, status: String, tone: OSTone = .neutral, details: [String] = [], problem: String? = nil, selected: Bool = false, action: @escaping () -> Void) {
        (self.title, self.status, self.tone, self.details, self.problem, self.selected, self.action) = (title, status, tone, details, problem, selected, action)
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OSSpace.space3) {
                VStack(alignment: .leading, spacing: OSSpace.space05) {
                    Text(title).osText(.label, selected ? OSColor.Focus.ink : OSColor.Neutral.foreground).lineLimit(1)
                    if !details.isEmpty { Text(details.joined(separator: " · ")).osText(.monoLabel, OSColor.Neutral.mutedForeground).lineLimit(1) }
                    if let problem { Text(problem).osText(.caption, OSColor.Feedback.destructive).lineLimit(2) }
                }
                Spacer(minLength: 0)
                OSBadge(status, tone: tone).fixedSize()
                OSIcon(.chevronRight).foregroundStyle(OSColor.Neutral.mutedForeground)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, OSSpace.space4)
            .padding(.vertical, OSSpace.space3)
            .background(selected ? AnyShapeStyle(OSColor.Focus.wash) : hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.md))
        .onHover { hover = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Names and values below each other, for example the model and the tokens of a call.
public struct OSFacts: View {
    let facts: [(name: String, value: String)]

    /// A value that is not known is "–", and not an empty text.
    public init(_ facts: [(name: String, value: String)]) { self.facts = facts }

    public var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: OSSpace.space4, verticalSpacing: OSSpace.space1) {
            ForEach(facts.indices, id: \.self) { i in
                GridRow {
                    Text(facts[i].name).osText(.caption, OSColor.Neutral.mutedForeground)
                    Text(facts[i].value).osText(.monoLabel, OSColor.Neutral.foreground).textSelection(.enabled)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Text that a machine wrote or reads: a prompt, an answer, JSON. The person can select and copy it, and not change it. To change it, use OSTextArea with `code`.
public struct OSCodeBlock: View {
    @State private var height: CGFloat = 0
    let label, text: String

    /// `label` says what it is to VoiceOver.
    public init(_ label: String, text: String) { (self.label, self.text) = (label, text) }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.sm, style: .circular)
        ScrollView {
            Text(text)
                .osText(.monoLabel, OSColor.Neutral.foreground)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(OSSpace.space3)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        // As high as its text, up to a limit. Then it scrolls.
        .frame(height: min(max(height, OSSize.controlLg), OSGeometry.codeBlockHeight))
        .background(OSColor.Neutral.secondary, in: shape)
        .overlay { shape.strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}
