import SwiftUI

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

/// The check of the Voice Pill, on a 16 grid. A path, because it is drawn from its start to its end.
struct CheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        let k = rect.width / 16
        return Path { path in
            path.move(to: CGPoint(x: 4.1 * k, y: 8.5 * k))
            path.addLine(to: CGPoint(x: 6.8 * k, y: 11.2 * k))
            path.addLine(to: CGPoint(x: 11.9 * k, y: 5.2 * k))
        }
    }
}
