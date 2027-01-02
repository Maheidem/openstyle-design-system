import Foundation
import SwiftUI

/// The place that proves a sentence of an answer: a moment of a meeting, a summary or a note.
public struct OSCite: Identifiable, Hashable, Sendable {
    /// The mark in the text of the model, for example "S3".
    public let id: String
    let title, kind: String
    let time, snippet: String?
    let number: Int?
    let removed: Bool

    /// - title: the meeting.
    /// - kind: "Transcript" or "Summary", in the language of the app.
    /// - time: the place in the meeting, for example "12:34".
    /// - number: its place in the sources of this answer, from 1. The mark and the card show the same one, so give it when an answer can have more than one source. It stays the same while the answer arrives.
    /// - removed: the meeting is gone, so nothing opens.
    public init(id: String, title: String, kind: String, time: String? = nil, snippet: String? = nil, number: Int? = nil, removed: Bool = false) {
        (self.id, self.title, self.kind, self.time, self.snippet, self.number, self.removed) = (id.uppercased(), title, kind, time, snippet, number, removed)
    }

    /// The short text of the mark in a sentence: "1 · Decision" or "2 · 1:05".
    var mark: String { numbered(time ?? kind) }
    /// The badge of the card. The card shows the time beside it.
    var badge: String { numbered(kind) }
    /// Each card has the same button, so VoiceOver also says what it opens.
    func label(of button: String) -> String { "\(button): \(numbered([kind, time].compactMap { $0 }.joined(separator: " "))), \(title)" }

    private func numbered(_ text: String) -> String { number.map { "\($0) · \(text)" } ?? text }
}

/// Reads the Markdown of an answer into blocks. Pure, so that a test can prove what a model can and cannot do with the page.
enum AnswerMarkdown {
    enum Kind: Equatable { case heading(Int), paragraph, code, rule, table([[AttributedString]]) }

    struct Block: Equatable, Identifiable {
        let id: Int
        var kind: Kind
        var text: AttributedString
        /// "•" or "3.", only for the first paragraph of an item.
        var marker: String?
        var depth = 0
        var quoted = false
        /// The levels above the first list.
        var inner: Int { depth > 1 ? depth - 1 : 0 }
    }

    static let scheme = "openstyle-cite"

    /// `cites` are the marks that are real. A mark that the model invented goes away. While the text arrives, a half mark at its end stays hidden.
    static func blocks(_ source: String, cites: [OSCite], streaming: Bool = false) -> [Block] {
        var source = source
        if streaming, let half = source.range(of: #"\[[Ss]?\d*$"#, options: .regularExpression) { source.removeSubrange(half) }
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible)
        guard let parsed = try? AttributedString(markdown: source, options: options) else { return [Block(id: 0, kind: .paragraph, text: AttributedString(source))] }
        let known = Dictionary(cites.map { ($0.id, $0) }) { first, _ in first }

        var blocks: [Block] = [], leaf: Int?, items: Set<Int> = [], cell: (table: Int, row: Int, column: Int)?
        for run in parsed.runs {
            let parts = run.presentationIntent?.components ?? []
            var piece = AttributedString(parsed[run.range])
            piece.presentationIntent = nil
            piece.imageURL = nil
            if let link = piece.link, !isSafe(link) { piece.link = nil }

            if let place = tablePlace(parts) {
                piece = marked(piece, known)
                if case .table(var rows) = blocks.last?.kind, cell?.table == place.table {
                    if cell?.row != place.row { rows.append([]) }
                    if cell?.row == place.row, cell?.column == place.column, !rows[rows.count - 1].isEmpty { rows[rows.count - 1][rows[rows.count - 1].count - 1] += piece } else { rows[rows.count - 1].append(piece) }
                    blocks[blocks.count - 1].kind = .table(rows)
                } else {
                    blocks.append(Block(id: blocks.count, kind: .table([[piece]]), text: AttributedString()))
                }
                (cell, leaf) = (place, nil)
                continue
            }
            cell = nil
            let identity = parts.first?.identity
            if leaf != nil, leaf == identity, let last = blocks.indices.last {
                blocks[last].text += blocks[last].kind == .code ? piece : marked(piece, known)
                continue
            }
            leaf = identity
            var block = Block(id: blocks.count, kind: .paragraph, text: piece)
            var item: (identity: Int, ordinal: Int)?
            for part in parts {
                switch part.kind {
                case let .header(level): block.kind = .heading(level)
                case .codeBlock: block.kind = .code
                case .thematicBreak: block.kind = .rule
                case .blockQuote: block.quoted = true
                case let .listItem(ordinal): if item == nil { item = (part.identity, ordinal) }
                case .orderedList:
                    if block.depth == 0, let item, items.insert(item.identity).inserted { block.marker = "\(item.ordinal)." }
                    block.depth += 1
                case .unorderedList:
                    if block.depth == 0, let item, items.insert(item.identity).inserted { block.marker = "•" }
                    block.depth += 1
                default: break
                }
            }
            if block.kind != .code { block.text = marked(piece, known) }
            blocks.append(block)
        }
        // A code block ends with a line break that nobody wants to see.
        for i in blocks.indices where blocks[i].kind == .code {
            while blocks[i].text.characters.last == "\n" { blocks[i].text.characters.removeLast() }
        }
        return blocks
    }

    /// The text of a model can hold any address. Only a web page or an email opens, and never a file or another app.
    static func isSafe(_ url: URL) -> Bool { ["https", "http", "mailto"].contains(url.scheme?.lowercased() ?? "") }

    static func cite(_ url: URL, in cites: [OSCite]) -> OSCite? {
        guard url.scheme == scheme else { return nil }
        let id = url.absoluteString.dropFirst(scheme.count + 1)
        return cites.first { $0.id == id }
    }

    private static func tablePlace(_ parts: [PresentationIntent.IntentType]) -> (table: Int, row: Int, column: Int)? {
        var table: Int?, row: Int?, column: Int?
        for part in parts {
            switch part.kind {
            case .table: table = part.identity
            case .tableHeaderRow, .tableRow: row = part.identity
            case let .tableCell(index): column = index
            default: break
            }
        }
        guard let table, let row, let column else { return nil }
        return (table, row, column)
    }

    /// Changes each "[S3]" into a mark that opens its place.
    private static func marked(_ text: AttributedString, _ known: [String: OSCite]) -> AttributedString {
        guard text.inlinePresentationIntent?.contains(.code) != true else { return text }
        let plain = String(text.characters)
        guard let pattern = try? NSRegularExpression(pattern: #"\s?\[([Ss]\d+)\]"#) else { return text }
        var result = AttributedString(), from = plain.startIndex
        func part(_ range: Range<String.Index>) -> AttributedString {
            let start = plain.distance(from: plain.startIndex, to: range.lowerBound), length = plain.distance(from: range.lowerBound, to: range.upperBound)
            let lower = text.characters.index(text.startIndex, offsetBy: start)
            return AttributedString(text[lower ..< text.characters.index(lower, offsetBy: length)])
        }
        for match in pattern.matches(in: plain, range: NSRange(plain.startIndex..., in: plain)) {
            guard let all = Range(match.range, in: plain), let name = Range(match.range(at: 1), in: plain) else { continue }
            result += part(from ..< all.lowerBound)
            from = all.upperBound
            guard let cite = known[plain[name].uppercased()] else { continue }
            // The spaces do not break, so that the mark stays in one piece.
            var mark = AttributedString("\u{00A0}" + cite.mark.replacingOccurrences(of: " ", with: "\u{00A0}") + "\u{00A0}")
            mark.link = cite.removed ? nil : URL(string: "\(scheme):\(cite.id)")
            mark.inlinePresentationIntent = .code
            result += AttributedString("\u{2009}") + mark
        }
        return result + part(from ..< plain.endIndex)
    }
}

/// The text of an answer, open on the page: Markdown with the marks of its sources. A click on a mark opens the place.
/// Give it the full text again each time that a part arrives.
public struct OSAnswerText: View {
    let source: String
    let cites: [OSCite]
    let streaming, compact: Bool
    let onCite: (OSCite) -> Void

    /// - streaming: the text still arrives.
    /// - compact: the text size of a panel, for the Ask Bubble. A page uses the size of a document.
    public init(_ source: String, cites: [OSCite], streaming: Bool = false, compact: Bool = false, onCite: @escaping (OSCite) -> Void) {
        (self.source, self.cites, self.streaming, self.compact, self.onCite) = (source, cites, streaming, compact, onCite)
    }

    private var style: OSTextStyle { compact ? .body : .prose }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? OSSpace.space2 : OSSpace.space3) {
            ForEach(AnswerMarkdown.blocks(source, cites: cites, streaming: streaming)) { block in
                HStack(alignment: .firstTextBaseline, spacing: OSSpace.space2) {
                    if block.depth > 0 {
                        Text(block.marker ?? "").osText(style, OSColor.Neutral.foreground).monospacedDigit().frame(minWidth: OSSpace.space4, alignment: .trailing)
                    }
                    content(block)
                }
                .padding(.leading, OSSpace.space5 * CGFloat(block.inner))
                .modifier(Quoted(on: block.quoted))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tint(OSColor.Focus.ink.color)
        .environment(\.openURL, OpenURLAction { url in
            if let cite = AnswerMarkdown.cite(url, in: cites) { onCite(cite); return .handled }
            return AnswerMarkdown.isSafe(url) ? .systemAction : .discarded
        })
    }

    @ViewBuilder private func content(_ block: AnswerMarkdown.Block) -> some View {
        switch block.kind {
        case let .heading(level):
            text(block.text, level == 1 ? .sectionTitle : .title).accessibilityAddTraits(.isHeader)
        case .paragraph:
            text(block.text, style)
        case .code:
            OSCodeBlock("", text: String(block.text.characters))
        case .rule:
            Rectangle().fill(OSColor.Neutral.border).frame(height: OSSize.hairline)
        case let .table(rows):
            table(rows)
        }
    }

    private func text(_ text: AttributedString, _ style: OSTextStyle) -> some View {
        Text(Self.styled(text, style)).osText(style, OSColor.Neutral.foreground).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
    }

    private func table(_ rows: [[AttributedString]]) -> some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.sm, style: .circular)
        return ScrollView(.horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: OSSpace.space4, verticalSpacing: OSSpace.space2) {
                ForEach(rows.indices, id: \.self) { row in
                    GridRow {
                        ForEach(rows[row].indices, id: \.self) { column in
                            Text(Self.styled(rows[row][column], .body)).osText(row == 0 ? .label : .body, row == 0 ? OSColor.Neutral.mutedForeground : OSColor.Neutral.foreground).textSelection(.enabled)
                        }
                    }
                    if row == 0 { Rectangle().fill(OSColor.Neutral.border).frame(height: OSSize.hairline).gridCellUnsizedAxes(.horizontal) }
                }
            }
            .padding(OSSpace.space3)
        }
        .overlay { shape.strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) }
    }

    /// Bold, italic and code in the fonts of the system. A mark of a source is code with a link.
    static func styled(_ text: AttributedString, _ style: OSTextStyle) -> AttributedString {
        var text = text
        for run in text.runs {
            let intent = run.inlinePresentationIntent ?? []
            if intent.contains(.code) {
                text[run.range].font = Font(OSTextStyle.monoLabel.nsFont)
                text[run.range].backgroundColor = run.link?.scheme == AnswerMarkdown.scheme ? OSColor.Focus.wash.color : OSColor.Neutral.secondary.color
            } else if intent.contains(.stronglyEmphasized) || intent.contains(.emphasized) {
                let weight = intent.contains(.stronglyEmphasized) ? OSTextStyle.title.weight : style.weight
                let strong = OSTextStyle(family: style.family, weight: weight, size: style.size, lineHeight: style.lineHeight, tracking: style.tracking)
                text[run.range].font = Font(strong.font(italic: intent.contains(.emphasized)))
            }
            if let link = run.link, link.scheme != AnswerMarkdown.scheme { text[run.range].underlineStyle = .single }
            text[run.range].inlinePresentationIntent = intent.contains(.strikethrough) ? .strikethrough : nil
        }
        return text
    }
}

private struct Quoted: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on {
            content.padding(.leading, OSSpace.space3).overlay(alignment: .leading) { Rectangle().fill(OSColor.Neutral.border).frame(width: OSGeometry.quoteLine) }
        } else {
            content
        }
    }
}

/// Words that somebody said or wrote, exactly.
public struct OSQuote: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text)
            .osText(.body, OSColor.Neutral.foreground)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(Quoted(on: true))
    }
}

/// One source below an answer: the meeting, the place, the exact words, and the way to it.
public struct OSSourceCard: View {
    let cite: OSCite
    let open, removed: String
    let onOpen: (OSCite) -> Void

    /// - open: for example "Open in the meeting".
    /// - removed: for example "This meeting was deleted".
    public init(_ cite: OSCite, open: String, removed: String, onOpen: @escaping (OSCite) -> Void) { (self.cite, self.open, self.removed, self.onOpen) = (cite, open, removed, onOpen) }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space2) {
            HStack(spacing: OSSpace.space2) {
                OSBadge(cite.badge).fixedSize()
                Text(cite.title).osText(.label, OSColor.Neutral.foreground).lineLimit(1)
                if let time = cite.time { Text(time).osText(.monoLabel, OSColor.Neutral.mutedForeground) }
                Spacer(minLength: 0)
                if cite.removed { Text(removed).osText(.caption, OSColor.Neutral.mutedForeground) } else { OSButton(open, kind: .ghost, size: .xs) { onOpen(cite) }.fixedSize().accessibilityLabel(cite.label(of: open)) }
            }
            if let snippet = cite.snippet { OSQuote(snippet) }
        }
        .osCard()
        .accessibilityElement(children: .contain)
    }
}
