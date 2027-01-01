import AppKit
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

public extension OSMark {
    /// What the icon of the menu bar tells. When more than one is true, the first in this order wins: recording, busy, update.
    enum MenuBarState: CaseIterable, Sendable {
        /// Nothing runs, or the recording is paused: the microphone is closed.
        case idle
        /// A dictation or a meeting is recorded now. The only state with a color.
        case recording
        /// A job runs, for example a transcription or a download.
        case busy
        /// An update waits for a restart.
        case update
    }

    /// The mark for `NSStatusItem.button.image`: five bars without the tile, 18 x 18.
    /// It is a template, so macOS gives it the ink of the menu bar. Only `.recording` is not, because it is coral.
    /// The image has no words: give the button a tooltip and an accessibility label for each state.
    static func menuBarImage(_ state: MenuBarState = .idle) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            // macOS reads only the shape of a template, not its color.
            (state == .recording ? OSColor.Live.brandCoral : OSColor.Neutral.foreground).nsColor.set()
            switch state {
            case .idle, .recording:
                MenuBarMark.bars(width: 2, gap: 1, heights: [6, 10, 14, 10, 6])
            case .busy:
                MenuBarMark.bars(width: 1, gap: 1, heights: [3, 6, 8, 6, 3])
                let ring = NSBezierPath(ovalIn: NSRect(x: 0.75, y: 0.75, width: 16.5, height: 16.5))
                ring.lineWidth = 1.5
                ring.stroke()
            case .update:
                // The dot has a gap of 1 around it, so that it does not melt into the bars.
                NSGraphicsContext.saveGraphicsState()
                let clip = NSBezierPath(rect: NSRect(x: 0, y: 0, width: 18, height: 18))
                clip.appendOval(in: NSRect(x: 11, y: -1, width: 8, height: 8))
                clip.windingRule = .evenOdd
                clip.addClip()
                MenuBarMark.bars(width: 2, gap: 1, heights: [6, 10, 14, 10, 6])
                NSGraphicsContext.restoreGraphicsState()
                NSBezierPath(ovalIn: NSRect(x: 12, y: 0, width: 6, height: 6)).fill()
            }
            return true
        }
        image.isTemplate = state != .recording
        return image
    }
}

/// The bars of the mark at the size of the menu bar. They are on whole points, so that they are sharp on a 1x display.
private enum MenuBarMark {
    static func bars(width: CGFloat, gap: CGFloat, heights: [CGFloat]) {
        let count = CGFloat(heights.count)
        var x = (18 - count * width - (count - 1) * gap) / 2
        for height in heights {
            NSBezierPath(roundedRect: NSRect(x: x, y: (18 - height) / 2, width: width, height: height), xRadius: width / 2, yRadius: width / 2).fill()
            x += width + gap
        }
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
