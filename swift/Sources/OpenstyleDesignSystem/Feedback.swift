import SwiftUI

public enum OSTone: Sendable {
    case neutral, success, warning, destructive

    var ink: OSColorToken {
        switch self {
        case .neutral: OSColor.Neutral.foreground
        case .success: OSColor.Feedback.success
        case .warning: OSColor.Feedback.warning
        case .destructive: OSColor.Feedback.destructive
        }
    }

    var tint: OSColorToken {
        switch self {
        case .neutral: OSColor.Neutral.secondary
        case .success: OSColor.Feedback.successTint
        case .warning: OSColor.Feedback.warningTint
        case .destructive: OSColor.Feedback.destructiveTint
        }
    }

    var symbol: OSSymbol {
        switch self {
        case .neutral: .info
        case .success: .success
        case .warning, .destructive: .warning
        }
    }
}

extension Double {
    /// From 0 to 1. Zero parts of zero are NaN, and count as 0.
    nonisolated var inUnit: Double { isNaN ? 0 : min(max(self, 0), 1) }
}

struct BadgeShape: ViewModifier {
    @Environment(\.osTheme) private var theme
    let ink, fill: OSColorToken
    let line: OSColorToken?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.badge, style: .circular)
        content
            .textCase(.uppercase)
            .osText(.monoBadge, ink)
            .lineLimit(1)
            .padding(.horizontal, OSSpace.space2)
            .frame(height: OSGeometry.badgeHeight)
            .background(fill, in: shape)
            .overlay { if let line { shape.strokeBorder(line, lineWidth: OSSize.hairline) } }
    }
}

/// Short status. For a live recording use OSLiveBadge.
public struct OSBadge: View {
    let text: String
    let tone: OSTone

    public init(_ text: String, tone: OSTone = .neutral) { (self.text, self.tone) = (text, tone) }

    public var body: some View { Text(text).modifier(BadgeShape(ink: tone.ink, fill: tone.tint, line: nil)) }
}

/// The active item of a kind, for example the model in use. Blue: do not repeat it in each row.
public struct OSActiveBadge: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View { Text(text).modifier(BadgeShape(ink: OSColor.Focus.ink, fill: OSColor.Focus.wash, line: OSColor.Focus.border)) }
}

/// A job of the app that runs, for example a transcription. Blue with its percent, and neutral with a clock while it waits. Never coral: only a recording is live.
public struct OSJobBadge: View {
    let text: String
    let progress: Double?
    let waits: Bool

    /// `progress` is from 0 to 1. Leave it out when the end is not known.
    public init(_ text: String, progress: Double? = nil, waits: Bool = false) { (self.text, self.progress, self.waits) = (text, progress, waits) }

    private var percent: String? { waits ? nil : progress.map { $0.inUnit.formatted(.percent.precision(.fractionLength(0))) } }

    public var body: some View {
        HStack(spacing: OSSpace.space1) {
            if waits { OSIcon(.clock) } else { OSSpinner(ink: OSColor.Focus.ink) }
            Text(text)
            if let percent { Text(percent) }
        }
        .modifier(BadgeShape(ink: waits ? OSColor.Neutral.foreground : OSColor.Focus.ink, fill: waits ? OSColor.Neutral.secondary : OSColor.Focus.wash, line: waits ? nil : OSColor.Focus.border))
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// A recording is live now. Coral.
public struct OSLiveBadge: View {
    let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        HStack(spacing: OSSpace.space1) {
            Circle().fill(OSColor.Live.signal).frame(width: OSGeometry.dotSize, height: OSGeometry.dotSize)
            Text(text)
        }
        .modifier(BadgeShape(ink: OSColor.Live.signal, fill: OSColor.Live.tint, line: OSColor.Live.border))
        .accessibilityElement(children: .combine)
    }
}

/// Five coral bars: audio is recorded now. Paused is amber and still. With Reduce Motion the bars do not move.
public struct OSEqualizer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let paused: Bool

    public init(paused: Bool = false) { self.paused = paused }

    /// Full height, and the start of each bar in the cycle, in seconds.
    nonisolated static let bars: [(height: CGFloat, delay: Double)] = [(10, 0), (16, 0.16), (20, 0.32), (14, 0.12), (10, 0.26)]

    /// Part of the full height at a time: from the lowest scale to 1 and back in one cycle.
    nonisolated static func scale(at time: Double, delay: Double) -> CGFloat {
        OSGeometry.lowestScale + (1 - OSGeometry.lowestScale) * (1 - cos((time - delay) / OSDuration.liveCycle * 2 * .pi)) / 2
    }

    public var body: some View {
        let still = paused || reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { timeline in
            HStack(spacing: OSGeometry.equalizerGap) {
                ForEach(Self.bars.indices, id: \.self) { i in
                    let bar = Self.bars[i]
                    let scale = paused ? OSGeometry.pausedScale : reduceMotion ? 1 : Self.scale(at: timeline.date.timeIntervalSinceReferenceDate, delay: bar.delay)
                    Capsule(style: .circular).fill(paused ? OSColor.Feedback.warning : OSColor.Live.brandCoral).frame(width: OSGeometry.barWidth, height: bar.height * scale)
                }
            }
        }
        .frame(height: OSGeometry.equalizerHeight)
        .accessibilityHidden(true)
    }
}

/// Elapsed time with tabular digits, so that the text does not move each second.
public struct OSTimer: View {
    let seconds: Int
    let style: OSTextStyle
    let ink: OSColorToken

    /// `style` is `.liveTimer` in the recording screen and `.monoLabel` in all other places.
    public init(seconds: Int, style: OSTextStyle = .monoLabel, ink: OSColorToken = OSColor.Neutral.foreground) {
        (self.seconds, self.style, self.ink) = (seconds, style, ink)
    }

    public nonisolated static func text(_ seconds: Int) -> String {
        let (h, m, s) = (seconds / 3600, seconds / 60 % 60, seconds % 60)
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    public var body: some View {
        Text(Self.text(seconds))
            .osText(style.family == .mono ? style : .monoLabel, ink)
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel(Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)))
    }
}

/// Known progress, from 0 to 1. Blue, and green when it is complete. Never coral.
public struct OSProgress: View {
    let label: String
    let value: Double

    public init(_ label: String, value: Double) { (self.label, self.value) = (label, value.inUnit) }

    public var body: some View {
        Capsule(style: .circular).fill(OSColor.Neutral.secondary)
            .overlay(alignment: .leading) {
                GeometryReader { box in
                    Capsule(style: .circular).fill(value >= 1 ? OSColor.Feedback.success : OSColor.Focus.ring).frame(width: box.size.width * value)
                }
            }
            .frame(height: OSGeometry.progressHeight)
            .accessibilityRepresentation { ProgressView(label, value: value) }
    }
}

/// Work with no known end. Neutral. With Reduce Motion it does not turn, so put words next to it.
public struct OSSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let ink: OSColorToken

    public init(ink: OSColorToken = OSColor.Neutral.mutedForeground) { self.ink = ink }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            Circle().trim(from: 0, to: 0.72)
                .stroke(ink, style: StrokeStyle(lineWidth: OSGeometry.spinnerLine, lineCap: .round))
                .rotationEffect(.degrees(reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9 * 360))
        }
        .padding(OSGeometry.spinnerInset)
        .frame(width: OSSize.iconMd, height: OSSize.iconMd)
        .accessibilityHidden(true)
    }
}

/// A message in the page, with an icon, words and buttons.
public struct OSNotice<Actions: View>: View {
    @Environment(\.osTheme) private var theme
    let text: String
    let tone: OSTone
    let actions: Actions

    public init(_ text: String, tone: OSTone, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        (self.text, self.tone, self.actions) = (text, tone, actions())
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.card, style: .circular)
        HStack(spacing: OSSpace.space2) {
            OSIcon(tone.symbol)
            Text(text).osText(.label).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            actions
        }
        .foregroundStyle(tone.ink)
        .padding(.horizontal, OSSpace.space3)
        .padding(.vertical, OSSpace.space2)
        .background(tone == .neutral ? OSColor.Neutral.surface : tone.tint, in: shape)
        .overlay {
            if tone == .neutral { shape.strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) } else { shape.strokeBorder(tone.ink.opacity(OSGeometry.noticeLineOpacity), lineWidth: OSSize.hairline) }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Keys of a shortcut.
public struct OSKeys: View {
    let keys: [String]

    public init(_ keys: [String]) { self.keys = keys }

    public var body: some View {
        HStack(spacing: OSSpace.space1) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .osText(.monoLabel, OSColor.Neutral.mutedForeground)
                    .padding(.horizontal, OSSpace.space1)
                    .frame(minWidth: OSGeometry.badgeHeight, minHeight: OSGeometry.badgeHeight)
                    .background(OSColor.Neutral.background, in: .rect(cornerRadius: OSRadius.xs, style: .circular))
                    .overlay { RoundedRectangle(cornerRadius: OSRadius.xs, style: .circular).strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
