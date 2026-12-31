import AppKit
import SwiftUI

/// What the person asked: dark ink at the right.
public struct OSQuestion: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text)
            .osText(.body, OSColor.Neutral.primaryForeground)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, OSSpace.space4)
            .padding(.vertical, OSSpace.space2)
            .background(OSColor.Neutral.foreground, in: .rect(cornerRadius: OSRadius.lg, style: .circular))
            .frame(maxWidth: OSGeometry.questionWidth, alignment: .trailing)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// An answer, open on the page with no card. While the app works it says what it does.
public struct OSAnswer<Content: View, Actions: View>: View {
    let name: String
    let status: String?
    let details: [String]
    let content: Content
    let actions: Actions

    /// - name: who answers, for example "Openstyle".
    /// - status: what happens now, for example "Reading 4 meetings". Nil when the answer is complete.
    /// - details: short facts in mono, for example the model and the time.
    /// - content: OSAnswerText, then lists, OSProposalCard or OSSourceCard.
    /// - actions: copy, ask again, the sources. Leave them out while it works.
    public init(_ name: String, status: String? = nil, details: [String] = [], @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        (self.name, self.status, self.details, self.content, self.actions) = (name, status, details, content(), actions())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space3) {
            HStack(spacing: OSSpace.space2) {
                if status == nil { OSIcon(.sparkles).foregroundStyle(OSColor.Neutral.mutedForeground) } else { OSSpinner() }
                Text(name).osText(.label, OSColor.Neutral.foreground)
                if let status { Text(status).osText(.caption, OSColor.Neutral.mutedForeground).lineLimit(1) }
                Spacer(minLength: 0)
                if !details.isEmpty { Text(details.joined(separator: " · ")).osText(.monoLabel, OSColor.Neutral.mutedForeground).lineLimit(1) }
            }
            .accessibilityElement(children: .combine)
            content
            HStack(spacing: OSSpace.space1) { actions }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// Something that the answer wants to change, for example a tag. Nothing changes before the person agrees.
public struct OSProposalCard<Buttons: View>: View {
    let title, detail: String
    let symbol: OSSymbol
    let status: String?
    let problem: String?
    let buttons: Buttons

    /// - detail: exactly what changes, for example "Weekly plan → Q1 plan".
    /// - status: after the decision, for example "Done" or "Not done". Then leave out the buttons.
    /// - problem: why it did not work.
    public init(_ title: String, detail: String, symbol: OSSymbol, status: String? = nil, problem: String? = nil, @ViewBuilder buttons: () -> Buttons = { EmptyView() }) {
        (self.title, self.detail, self.symbol, self.status, self.problem, self.buttons) = (title, detail, symbol, status, problem, buttons())
    }

    public var body: some View {
        HStack(alignment: .top, spacing: OSSpace.space3) {
            OSIcon(symbol).foregroundStyle(OSColor.Neutral.mutedForeground).frame(width: OSSize.iconLg).padding(.top, OSSpace.space05)
            VStack(alignment: .leading, spacing: OSSpace.space1) {
                HStack(spacing: OSSpace.space2) {
                    Text(title).osText(.label, OSColor.Neutral.foreground)
                    if let status { OSBadge(status) }
                }
                Text(detail).osText(.body, OSColor.Neutral.mutedForeground).fixedSize(horizontal: false, vertical: true)
                if let problem { Text(problem).osText(.caption, OSColor.Feedback.destructive) }
                if Buttons.self != EmptyView.self { HStack(spacing: OSSpace.space2) { buttons }.padding(.top, OSSpace.space1) }
            }
            Spacer(minLength: 0)
        }
        .osCard()
        .accessibilityElement(children: .contain)
    }
}

/// The field for a question. Return sends, and Shift-Return makes a new line. It grows with the text, then it scrolls.
public struct OSComposer<Scope: View>: View {
    /// The words of the field, in the language of the app.
    public struct Texts: Sendable {
        let label, prompt, send, stop: String

        public init(label: String, prompt: String, send: String, stop: String) { (self.label, self.prompt, self.send, self.stop) = (label, prompt, send, stop) }
    }

    @Environment(\.osTheme) private var theme
    @FocusState private var focused: Bool
    @State private var height: CGFloat = 0
    @Binding var text: String
    let limit: Int
    let busy: Bool
    let texts: Texts
    let onSend: (String) -> Void
    let onStop: () -> Void
    let scope: Scope

    /// - limit: the most characters. Near it a count shows, and above it the question does not go.
    /// - busy: an answer is on its way. The person can write the next question, and stop this one.
    /// - onSend: gets the question without spaces around it. The app empties `text`.
    /// - scope: where to look, as an OSSelect.
    public init(text: Binding<String>, limit: Int, busy: Bool, texts: Texts, onSend: @escaping (String) -> Void, onStop: @escaping () -> Void, @ViewBuilder scope: () -> Scope = { EmptyView() }) {
        (_text, self.limit, self.busy, self.texts, self.onSend, self.onStop, self.scope) = (text, limit, busy, texts, onSend, onStop, scope())
    }

    nonisolated static func question(_ text: String, limit: Int) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || text.count > limit ? nil : text
    }

    private func send() { if !busy, let question = Self.question(text, limit: limit) { onSend(question) } }

    /// Return also ends a word in Japanese or Chinese. Then it must not send.
    /// The Ask Bubble has the keyboard while another app is active, so `NSApp.keyWindow` is not enough.
    private var composing: Bool { NSApp.windows.contains { $0.isKeyWindow && ($0.firstResponder as? NSTextView)?.hasMarkedText() == true } }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.card, style: .circular)
        let near = text.count * 5 > limit * 4
        VStack(alignment: .leading, spacing: OSSpace.space2) {
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .osText(.body, OSColor.Neutral.foreground)
                .focused($focused)
                .overlay(alignment: .topLeading) {
                    if text.isEmpty { Text(texts.prompt).osText(.body, OSColor.Neutral.mutedForeground).lineLimit(1).padding(.leading, OSGeometry.textAreaInset).allowsHitTesting(false).accessibilityHidden(true) }
                }
                .background(alignment: .topLeading) {
                    // The same text gives the height of the field.
                    Text(text + " ").osText(.body).padding(.horizontal, OSGeometry.textAreaInset).fixedSize(horizontal: false, vertical: true).hidden()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                }
                .frame(height: min(max(height, OSSize.controlLg), OSGeometry.composerHeight))
                .accessibilityLabel(texts.label)
                .onKeyPress(.return, phases: .down) { press in
                    if press.modifiers.contains(.shift) || composing { return .ignored }
                    send()
                    return .handled
                }
            HStack(spacing: OSSpace.space2) {
                scope
                Spacer(minLength: 0)
                if near { Text("\(text.count)/\(limit)").osText(.monoLabel, text.count > limit ? OSColor.Feedback.destructive : OSColor.Neutral.mutedForeground) }
                if busy {
                    OSButton(texts.stop, size: .sm, action: onStop)
                } else {
                    OSButton(texts.send, symbol: .send, kind: .primary, size: .sm, action: send).disabled(Self.question(text, limit: limit) == nil)
                }
            }
        }
        .padding(OSSpace.space3)
        .tint(OSColor.Focus.ring.color)
        .background(OSColor.Neutral.surface, in: shape)
        .overlay { shape.strokeBorder(focused ? OSColor.Focus.ring : OSColor.Neutral.border, lineWidth: focused ? OSSize.focusRing : OSSize.hairline) }
        .accessibilityElement(children: .contain)
        .onAppear { focused = true }
    }
}

/// One conversation in the list at the left. The menu shows on hover. To rename it, put OSNameField in its place.
public struct OSThreadRow<Items: View>: View {
    @State private var hover = false
    @State private var focus = false
    let title, more: String
    let selected: Bool
    let action: () -> Void
    let items: Items

    /// `more` names the menu and the conversation, for VoiceOver.
    public init(_ title: String, selected: Bool, more: String, action: @escaping () -> Void, @ViewBuilder items: () -> Items) {
        (self.title, self.selected, self.more, self.action, self.items) = (title, selected, more, action, items())
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.md, style: .circular)
        HStack(spacing: 0) {
            Button(action: action) {
                Text(title)
                    .osText(.label, selected ? OSColor.Focus.ink : OSColor.Neutral.foreground)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.leading, OSSpace.space3)
                    .padding(.vertical, OSSpace.space2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .modifier(FocusRing(radius: OSRadius.md))
            .accessibilityAddTraits(selected ? .isSelected : [])
            OSMenuButton(more) { items }.opacity(hover || focus ? 1 : 0).accessibilityHidden(false)
        }
        .background(selected ? AnyShapeStyle(OSColor.Focus.wash) : hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear), in: shape)
        .overlay { if selected { shape.strokeBorder(OSColor.Focus.border, lineWidth: OSSize.hairline) } }
        .contentShape(.rect)
        .onHover { hover = $0 }
        .onPreferenceChange(FocusInside.self) { value in MainActor.assumeIsolated { focus = value } }
        .accessibilityElement(children: .contain)
    }
}

/// The Ask Bubble: a panel for one question from any app. It follows light and dark. It takes the keyboard and does not bring the app to the front, so the other app has the keyboard again when it closes.
/// Escape, a click outside or another window with the focus closes it.
@MainActor public final class OSAskBubble {
    private let controller = PanelController()
    private let content: () -> AnyView
    private let onVisible: (Bool) -> Void

    /// `content` is OSAskBubbleContent. `onVisible` tells when it opens and closes.
    public init(onVisible: @escaping (Bool) -> Void = { _ in }, @ViewBuilder content: @escaping () -> some View) {
        (self.onVisible, self.content) = (onVisible, { AnyView(content()) })
    }

    public var isOpen: Bool { controller.isOpen }

    /// The upper middle of the free part of a screen. The top stays when the answer makes the panel higher.
    static func anchor(in free: CGRect) -> CGRect { CGRect(x: free.midX, y: free.maxY - free.height * OSGeometry.bubbleTop, width: 0, height: 0) }

    /// Opens on the screen with the pointer. When it is open, it closes.
    public func toggle() {
        if isOpen { return close() }
        guard let free = (NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main)?.visibleFrame else { return }
        controller.open(content(), takesKeyboard: true, centered: true, parent: nil, owner: nil, anchor: { (Self.anchor(in: free), free) }, onClose: { [onVisible] in onVisible(false) })
        onVisible(true)
    }

    public func close() {
        guard isOpen else { return }
        controller.close()
        onVisible(false)
    }
}

/// The surface of the Ask Bubble. OSAskBubble shows it. Use it alone only for a preview or a test.
public struct OSAskBubbleContent<Field: View, Answer: View, Footer: View>: View {
    @State private var height: CGFloat = 0
    let scope, close: String
    let onClose: () -> Void
    let field: Field
    let answer: Answer
    let footer: Footer

    /// - scope: where it looks, for example "In Work".
    /// - close: the label of the close button.
    /// - field: OSComposer.
    /// - answer: OSQuestion and OSAnswer with a compact OSAnswerText. Empty before the first question.
    /// - footer: a hint and the button that opens the full page.
    public init(scope: String, close: String, onClose: @escaping () -> Void, @ViewBuilder field: () -> Field, @ViewBuilder answer: () -> Answer = { EmptyView() }, @ViewBuilder footer: () -> Footer = { EmptyView() }) {
        (self.scope, self.close, self.onClose, self.field, self.answer, self.footer) = (scope, close, onClose, field(), answer(), footer())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space3) {
            HStack(spacing: OSSpace.space2) {
                OSMark()
                Text(scope).osText(.label, OSColor.Neutral.foreground).lineLimit(1)
                Spacer(minLength: 0)
                OSIconButton(close, symbol: .close, action: onClose)
            }
            field
            if Answer.self != EmptyView.self {
                ScrollView {
                    VStack(alignment: .leading, spacing: OSSpace.space3) { answer }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                }
                .frame(height: min(height, OSGeometry.bubbleAnswerHeight))
            }
            if Footer.self != EmptyView.self { HStack(spacing: OSSpace.space2) { footer } }
        }
        .padding(OSSpace.space4)
        .frame(width: OSGeometry.bubbleWidth)
        .modifier(FloatingSurface(radius: OSRadius.lg))
        .onExitCommand(perform: onClose)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
