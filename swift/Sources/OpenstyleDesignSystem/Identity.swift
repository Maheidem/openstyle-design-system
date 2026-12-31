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

/// Five bars with the coral peak, on an ink tile. In dark the tile is a surface with a hairline.
public struct OSMark: View {
    @Environment(\.colorScheme) private var scheme
    let size: CGFloat

    public init(size: CGFloat = 24) { self.size = size }

    /// The geometry of the canonical mark, on a 512 grid. The bars are 40 wide.
    private static let bars: [(x: CGFloat, y: CGFloat, height: CGFloat)] = [(124, 210, 92), (182, 168, 176), (240, 150, 218), (298, 168, 176), (356, 210, 92)]

    public var body: some View {
        let dark = scheme == .dark
        let tile = RoundedRectangle(cornerRadius: max(OSRadius.sm, size * 0.25), style: .circular)
        Canvas { context, canvas in
            // The bars fill 72% of the tile, so that the coral peak is visible at 24pt.
            let k = canvas.width / 512 * 1.35
            context.translateBy(x: canvas.width / 2 - 260 * k, y: canvas.height / 2 - 247 * k)
            for bar in Self.bars {
                let rect = CGRect(x: bar.x * k, y: bar.y * k, width: 40 * k, height: bar.height * k)
                context.fill(Path(roundedRect: rect, cornerRadius: 20 * k), with: .style(dark ? OSColor.Neutral.foreground : OSColor.Neutral.primaryForeground))
            }
            context.fill(Path(ellipseIn: CGRect(x: 240 * k, y: 126 * k, width: 40 * k, height: 40 * k)), with: .style(OSColor.Live.brandCoral))
        }
        .frame(width: size, height: size)
        .background(dark ? OSColor.Neutral.surface : OSColor.Neutral.foreground, in: tile)
        .overlay { if dark { tile.strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) } }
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
