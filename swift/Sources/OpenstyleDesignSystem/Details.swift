import SwiftUI

/// An action in a sentence or below a card. Neutral ink with an underline, because blue is for the focus.
public struct OSLink: View {
    @State private var hover = false
    let title: String
    let external: Bool
    let action: () -> Void

    /// `external` adds the symbol of a page that opens in the browser.
    public init(_ title: String, external: Bool = false, action: @escaping () -> Void) { (self.title, self.external, self.action) = (title, external, action) }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OSSpace.space1) {
                Text(title).underline()
                if external { OSIcon(.externalLink) }
            }
            .osText(.label, hover ? OSColor.Neutral.foreground : OSColor.Neutral.mutedForeground)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.xs))
        .onHover { hover = $0 }
        .accessibilityAddTraits(.isLink)
        .accessibilityRemoveTraits(.isButton)
    }
}

/// A state in words with its icon, for example a permission that macOS gave.
public struct OSStatus: View {
    let text: String
    let tone: OSTone

    public init(_ text: String, tone: OSTone) { (self.text, self.tone) = (text, tone) }

    public var body: some View {
        HStack(spacing: OSSpace.space1) {
            OSIcon(tone.symbol)
            Text(text)
        }
        .osText(.label, tone == .neutral ? OSColor.Neutral.mutedForeground : tone.ink)
        .accessibilityElement(children: .combine)
    }
}

/// The step of a guided flow: one bar for each step, and the words.
public struct OSSteps: View {
    let step, of: Int
    let text: String

    /// `text` says the step too, for example "Step 2 of 5 · Language".
    public init(step: Int, of: Int, text: String) { (self.step, self.of, self.text) = (step, of, text) }

    public var body: some View {
        HStack(spacing: OSGeometry.iconGap) {
            ForEach(0 ..< of, id: \.self) { i in
                Capsule(style: .circular).fill(i < step ? OSColor.Neutral.foreground : OSColor.Neutral.border).frame(width: OSGeometry.stepWidth, height: OSGeometry.stepHeight)
            }
            Text(text).textCase(.uppercase).osText(.monoBadge, OSColor.Neutral.mutedForeground).padding(.leading, OSSpace.space1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// One number with its name.
public struct OSStat: View {
    let value, label: String
    let note: String?

    public init(_ value: String, label: String, note: String? = nil) { (self.value, self.label, self.note) = (value, label, note) }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space1) {
            Text(value).osText(.documentTitle, OSColor.Neutral.foreground).lineLimit(1)
            Text(label).osText(.caption, OSColor.Neutral.mutedForeground)
            if let note { Text(note).osText(.caption, OSColor.Neutral.mutedForeground) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .osCard()
        .accessibilityElement(children: .combine)
    }
}

/// Activity by day: one column for each week, in the ink of the text. More ink is more activity.
public struct OSHeatmap: View {
    let label: String
    let days: [Double]
    let help: (Int) -> String

    /// `days` starts on the first day of a week and ends today. `help` gives the words of one day, by its index.
    public init(_ label: String, days: [Double], help: @escaping (Int) -> String) { (self.label, self.days, self.help) = (label, days, help) }

    /// From 0 to 4. A day with a little activity is never 0.
    nonisolated static func level(_ value: Double, max: Double) -> Int { value <= 0 || max <= 0 ? 0 : min(4, Int((value / max * 4).rounded(.up))) }

    public var body: some View {
        let most = days.max() ?? 0
        let shape = RoundedRectangle(cornerRadius: OSSpace.space05, style: .circular)
        HStack(alignment: .top, spacing: OSSpace.space05) {
            ForEach(Array(stride(from: 0, to: days.count, by: 7)), id: \.self) { week in
                VStack(spacing: OSSpace.space05) {
                    ForEach(week ..< min(week + 7, days.count), id: \.self) { day in
                        let level = Self.level(days[day], max: most)
                        shape.fill(level == 0 ? OSColor.Neutral.secondary : OSColor.Neutral.foreground)
                            .opacity(level == 0 ? 1 : OSGeometry.heatmapFirst + (1 - OSGeometry.heatmapFirst) * Double(level - 1) / 3)
                            .frame(width: OSGeometry.heatmapCell, height: OSGeometry.heatmapCell)
                            .help(help(day))
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}
