import SwiftUI

/// The dark capsule of the Voice Pill and the Meeting Capsule. It is the same in light and dark, and it has no shadow.
/// Its content gets the dark values of the tokens.
public struct OSCapsule<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        HStack(spacing: OSSpace.space2) { content }
            .padding(.horizontal, OSSpace.space3)
            .frame(height: OSSize.capsuleHeight)
            .foregroundStyle(OSColor.Overlay.ink)
            .background(OSColor.Overlay.capsule, in: .capsule(style: .circular))
            .overlay { Capsule(style: .circular).strokeBorder(OSColor.Overlay.border, lineWidth: OSSize.hairline) }
            .environment(\.colorScheme, .dark)
    }
}

/// Button in OSCapsule: a small icon in the capsule ink. Stop is coral while the microphone is open, and never when `live` is false.
public struct OSCapsuleButton: View {
    @State private var hover = false
    let label: String
    let symbol: OSSymbol
    let live: Bool
    let action: () -> Void

    public init(_ label: String, symbol: OSSymbol, live: Bool = true, action: @escaping () -> Void) { (self.label, self.symbol, self.live, self.action) = (label, symbol, live, action) }

    public var body: some View {
        Button(action: action) {
            OSIcon(symbol, size: OSSize.iconSm)
                .foregroundStyle(symbol == .stop && live ? OSColor.Live.brandCoral : OSColor.Overlay.ink)
                .frame(width: OSSize.controlXs, height: OSSize.controlXs)
                .background(hover ? AnyShapeStyle(OSColor.Overlay.border) : AnyShapeStyle(.clear), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.full))
        .onHover { hover = $0 }
        .accessibilityLabel(label)
        .help(label)
    }
}

/// The ten bars of the Voice Pill. `levels` is real audio from 0 to 1: never draw a false wave.
public struct OSVoiceBars: View {
    let levels: [Double]

    public init(levels: [Double]) { self.levels = levels }

    public var body: some View {
        HStack(spacing: OSGeometry.voiceBarGap) {
            ForEach(0 ..< 10, id: \.self) { i in
                let level = levels.indices.contains(i) ? min(max(levels[i], 0), 1) : 0
                Capsule(style: .circular).fill(OSColor.Overlay.ink).frame(width: OSGeometry.barWidth, height: OSGeometry.barWidth + (OSGeometry.voiceBarsHeight - OSGeometry.barWidth) * level)
            }
        }
        .frame(height: OSGeometry.voiceBarsHeight)
        .accessibilityHidden(true)
    }
}
