import SwiftUI

/// An icon of the catalogue. Decorative: give the meaning in the label of the control or in the text next to it.
public struct OSIcon: View {
    let symbol: OSSymbol
    let size: CGFloat?

    /// `size` is for the few places that need another OSSize.icon value.
    public init(_ symbol: OSSymbol, size: CGFloat? = nil) { (self.symbol, self.size) = (symbol, size) }

    public var body: some View {
        Image(systemName: symbol.rawValue)
            .font(.system(size: size ?? symbol.size, weight: .medium))
            .accessibilityHidden(true)
    }
}

/// Uppercase label over a section.
public struct OSEyebrow: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        Text(text).textCase(.uppercase).osText(.monoEyebrow, OSColor.Neutral.mutedForeground)
    }
}

/// Title and subtitle of a page. One on each page.
public struct OSPageHeader: View {
    let title: String
    let subtitle: String?

    public init(_ title: String, subtitle: String? = nil) { (self.title, self.subtitle) = (title, subtitle) }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space1) {
            Text(title).osText(.pageTitle, OSColor.Neutral.foreground).accessibilityAddTraits(.isHeader)
            if let subtitle { Text(subtitle).osText(.body, OSColor.Neutral.mutedForeground) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
