import SwiftUI

/// Finds the words of a question in a text. Case and accents do not count.
enum Highlight {
    /// Words of one letter find too much.
    static func words(_ query: String) -> [String] {
        var seen: Set<String> = []
        return query.split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 1 && seen.insert($0.lowercased()).inserted }
    }

    static func ranges(of query: String, in text: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        for word in words(query) {
            var from = text.startIndex
            while from < text.endIndex, let range = text.range(of: word, options: [.caseInsensitive, .diacriticInsensitive], range: from ..< text.endIndex) {
                // Only the start of a word: "art" is not in "party".
                if range.lowerBound == text.startIndex || !text[text.index(before: range.lowerBound)].isLetter { found.append(range) }
                from = range.upperBound
            }
        }
        // Two words can find the same place.
        return found.sorted { $0.lowerBound < $1.lowerBound }.reduce(into: []) { all, range in
            if let last = all.last, range.lowerBound < last.upperBound { all[all.count - 1] = last.lowerBound ..< max(last.upperBound, range.upperBound) } else { all.append(range) }
        }
    }

    /// The part of a long text with the first word that was found, so that it is on the first line.
    static func excerpt(_ text: String, query: String) -> String {
        let flat = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard let first = ranges(of: query, in: flat).first, flat.distance(from: flat.startIndex, to: first.lowerBound) > Int(OSGeometry.excerptLead) else { return flat }
        let near = flat.index(first.lowerBound, offsetBy: -Int(OSGeometry.excerptLead))
        let start = flat[near ..< first.lowerBound].firstIndex(of: " ").map { flat.index(after: $0) } ?? near
        return "…" + flat[start...]
    }

    static func marked(_ text: String, query: String) -> AttributedString {
        var result = AttributedString(), from = text.startIndex
        for range in ranges(of: query, in: text) {
            result += AttributedString(text[from ..< range.lowerBound])
            var word = AttributedString(text[range])
            word.foregroundColor = OSColor.Neutral.foreground.color
            word.backgroundColor = OSColor.Focus.wash.color
            word.font = Font(OSTextStyle.label.nsFont)
            result += word
            from = range.upperBound
        }
        return result + AttributedString(text[from...])
    }
}

/// One result of a search: the meeting, where it is, and the words around the place that was found.
public struct OSSearchHit: View {
    @State private var hover = false
    let title, text, query: String
    let details: [String]
    let action: () -> Void

    /// - details: short facts in mono, for example the date and the time in the meeting.
    /// - text: the full text of the place. The row shows the part with the first word of `query`. A search by meaning can find a place without the words: then it shows the start.
    public init(_ title: String, details: [String], text: String, query: String, action: @escaping () -> Void) {
        (self.title, self.details, self.text, self.query, self.action) = (title, details, text, query, action)
    }

    public var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: OSSpace.space1) {
                HStack(alignment: .firstTextBaseline, spacing: OSSpace.space3) {
                    Text(title).osText(.label, OSColor.Neutral.foreground).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(details.joined(separator: " · ")).osText(.monoLabel, OSColor.Neutral.mutedForeground).lineLimit(1).fixedSize()
                }
                Text(Highlight.marked(Highlight.excerpt(text, query: query), query: query)).osText(.label, OSColor.Neutral.mutedForeground).lineLimit(2)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, OSSpace.space4)
            .padding(.vertical, OSSpace.space3)
            .background(hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.md))
        .onHover { hover = $0 }
    }
}
