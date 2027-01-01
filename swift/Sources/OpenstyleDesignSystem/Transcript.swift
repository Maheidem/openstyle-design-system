import SwiftUI

/// Who speaks. The color helps to follow one voice. It is never alone: the name is next to it.
public enum OSSpeaker: Hashable, Sendable {
    /// The person of this Mac. Primary ink, because there is only one.
    case me
    /// The number that the diarization gives, from 1. After the fourth the colors start again.
    case voice(Int)
    /// Nobody knows who it is.
    case unknown

    /// For AppKit text in a long transcript. In a view, use OSSpeakerBadge.
    public var ink: OSColorToken {
        switch self {
        case .me: OSColor.Neutral.foreground
        case .unknown: OSColor.Neutral.mutedForeground
        case let .voice(number):
            switch (max(number, 1) - 1) % 4 {
            case 0: OSColor.Speaker.speaker1
            case 1: OSColor.Speaker.speaker2
            case 2: OSColor.Speaker.speaker3
            default: OSColor.Speaker.speaker4
            }
        }
    }
}

/// The name of a speaker with the dot of the voice. With an action it is a button, for example to correct the name.
public struct OSSpeakerBadge: View {
    @State private var hover = false
    let name: String
    let speaker: OSSpeaker
    let selected: Bool
    let actionLabel: String
    let action: (() -> Void)?

    public init(_ name: String, speaker: OSSpeaker) { (self.name, self.speaker, selected, actionLabel, action) = (name, speaker, false, "", nil) }

    /// - selected: its editor is open.
    /// - actionLabel: what a click does, with the name, for example "Correct the name of Speaker 2".
    public init(_ name: String, speaker: OSSpeaker, selected: Bool = false, actionLabel: String, action: @escaping () -> Void) {
        (self.name, self.speaker, self.selected, self.actionLabel, self.action) = (name, speaker, selected, actionLabel, action)
    }

    public var body: some View {
        if let action {
            Button(action: action) { chip }
                .buttonStyle(.plain)
                .modifier(FocusRing(radius: OSRadius.full))
                .onHover { hover = $0 }
                .help(actionLabel)
                .accessibilityLabel(actionLabel)
        } else {
            chip.help(name)
        }
    }

    private var chip: some View {
        HStack(spacing: OSSpace.space1) {
            if speaker != .unknown { Circle().fill(speaker.ink).frame(width: OSGeometry.dotSize, height: OSGeometry.dotSize) }
            Text(name).osText(.label, selected ? OSColor.Focus.ink : speaker.ink).lineLimit(1)
        }
        .padding(.horizontal, OSSpace.space2)
        .frame(height: OSSize.controlXs)
        .background(selected ? OSColor.Focus.wash : hover ? OSColor.Neutral.secondary : OSColor.Neutral.surface, in: .capsule(style: .circular))
        .overlay { Capsule(style: .circular).strokeBorder(selected ? OSColor.Focus.border : OSColor.Neutral.border, lineWidth: OSSize.hairline) }
        .contentShape(.capsule(style: .circular))
        .frame(maxWidth: OSTranscript.speakerColumn, alignment: .trailing)
        .accessibilityElement(children: .combine)
    }
}

/// The measures of a transcript, for OSTranscriptRow and for the table of AppKit that draws a long one. The colors are in OSTranscriptState.
/// Take the text from `OSTextStyle.prose.attributes(state.ink)`.
public enum OSTranscript {
    public nonisolated static let speakerColumn = OSGeometry.speakerColumn
    public nonisolated static let timeColumn = OSGeometry.timeColumn
    public nonisolated static let columnGap = OSSpace.space4
    public nonisolated static let rowGap = OSSpace.space5
    /// From the edge of the row to its text, at each side. The fill and the line of a state go around it.
    public nonisolated static let textInset = CGSize(width: OSSpace.space2, height: OSSpace.space1)
    /// From the top of the row to the speaker and to the time.
    public nonisolated static let sideInset = OSSpace.space1
    /// The corner of the fill and of the line.
    public nonisolated static let radius = OSRadius.md
    public nonisolated static let lineWidth = OSSize.hairline
    /// The dot in the badge of a speaker. An unknown speaker has none.
    public nonisolated static let dotSize = OSGeometry.dotSize
    /// The play and pause icon at the time.
    public nonisolated static let timeIconSize = OSGeometry.timeIconSize
}

public enum OSTranscriptState: Sendable {
    case normal
    /// Its audio plays.
    case playing
    /// A search opened it.
    case found
    /// Live words that can still change.
    case partial
    /// The person works on another row.
    case dimmed

    /// The text.
    public var ink: OSColorToken { self == .partial ? OSColor.Neutral.mutedForeground : OSColor.Neutral.foreground }
    /// Behind the text. In AppKit use `nsColor` while you draw and not as a `cgColor` that stays, so that it follows light and dark.
    public var fill: OSColorToken? { self == .playing || self == .found ? OSColor.Focus.wash : nil }
    /// Around the text, inside the edge.
    public var line: OSColorToken? { self == .playing || self == .found ? OSColor.Focus.border : nil }
    /// Of the full row, with the speaker and the time.
    public var opacity: Double { self == .dimmed ? OSGeometry.disabledOpacity : 1 }
}

/// One turn of a transcript: who, what and when. The text is open on the page, with no card around it.
/// For a transcript of hundreds of turns, use a table of AppKit in `HotPath/` with `OSTranscript` and OSSpeakerBadge.
/// Only one row at a time is playing or found.
public struct OSTranscriptRow<Speaker: View>: View {
    let speaker: Speaker
    let text: String
    let seconds: Int
    let state: OSTranscriptState
    let playLabel: String
    let onPlay: (() -> Void)?

    /// - speaker: an OSSpeakerBadge.
    /// - playLabel: what a click on the time does now, for example "Play from 1:05" or "Stop".
    /// - onPlay: leave it out when there is no audio.
    public init(_ text: String, seconds: Int, state: OSTranscriptState = .normal, playLabel: String = "", onPlay: (() -> Void)? = nil, @ViewBuilder speaker: () -> Speaker) {
        (self.text, self.seconds, self.state, self.playLabel, self.onPlay, self.speaker) = (text, seconds, state, playLabel, onPlay, speaker())
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: OSTranscript.radius, style: .circular)
        HStack(alignment: .top, spacing: OSTranscript.columnGap) {
            speaker.frame(width: OSTranscript.speakerColumn, alignment: .trailing).padding(.top, OSTranscript.sideInset)
            Text(text)
                .osText(.prose, state.ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, OSTranscript.textInset.width)
                .padding(.vertical, OSTranscript.textInset.height)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { if let fill = state.fill { shape.fill(fill) } }
                .overlay { if let line = state.line { shape.strokeBorder(line, lineWidth: OSTranscript.lineWidth) } }
            OSTimeButton(seconds: seconds, label: playLabel, on: state == .playing, action: onPlay)
                .frame(width: OSTranscript.timeColumn, alignment: .trailing)
                .padding(.top, OSTranscript.sideInset)
        }
        .opacity(state.opacity)
        .accessibilityElement(children: .contain)
    }
}

/// The time of a turn. With an action it plays from there.
public struct OSTimeButton: View {
    @State private var hover = false
    let seconds: Int
    let label: String
    let on: Bool
    let action: (() -> Void)?

    /// `on`: it plays now, and a click stops it.
    public init(seconds: Int, label: String, on: Bool = false, action: (() -> Void)?) { (self.seconds, self.label, self.on, self.action) = (seconds, label, on, action) }

    public var body: some View {
        if let action {
            Button(action: action) {
                HStack(spacing: OSSpace.space1) {
                    // Blue and not coral: this is playback.
                    OSIcon(on ? .pause : .play, size: OSGeometry.timeIconSize).foregroundStyle(on ? OSColor.Focus.ink : OSColor.Neutral.mutedForeground)
                    OSTimer(seconds: seconds, ink: on ? OSColor.Focus.ink : hover ? OSColor.Neutral.foreground : OSColor.Neutral.mutedForeground)
                }
                .frame(height: OSSize.controlXs)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .modifier(FocusRing(radius: OSRadius.xs))
            .onHover { hover = $0 }
            .help(label)
            .accessibilityLabel(label)
        } else {
            OSTimer(seconds: seconds, ink: OSColor.Neutral.mutedForeground).frame(height: OSSize.controlXs)
        }
    }
}

/// The head of a meeting: the title, its actions, and one calm line of facts.
public struct OSMeetingHeader<Facts: View, Actions: View>: View {
    let title: String
    let details: [String]
    let facts: Facts
    let actions: Actions

    /// - details: short facts in mono, for example the date and the duration.
    /// - facts: the folder, the language and the state, as OSFolderDot with a text, OSBadge or OSJobBadge.
    /// - actions: at most one primary button, then OSMenuButton and icon buttons.
    public init(_ title: String, details: [String], @ViewBuilder facts: () -> Facts = { EmptyView() }, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        (self.title, self.details, self.facts, self.actions) = (title, details, facts(), actions())
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space2) {
            HStack(alignment: .top, spacing: OSSpace.space3) {
                Text(title).osText(.documentTitle, OSColor.Neutral.foreground).lineLimit(2).textSelection(.enabled).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                HStack(spacing: OSSpace.space2) { actions }.fixedSize()
            }
            HStack(spacing: OSSpace.space3) {
                if !details.isEmpty { Text(details.joined(separator: " · ")).osText(.monoLabel, OSColor.Neutral.mutedForeground).lineLimit(1) }
                facts
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// A job of the app that runs on this page, for example a transcription: what it does now, how far it is, and a way out.
public struct OSJobCard: View {
    let text: String
    let progress: Double?
    let waits, canCancel: Bool
    let cancel: String
    let onCancel: () -> Void

    /// - text: what happens now, with its progress in words, for example "Transcribing · 3/7".
    /// - waits: it stands in line and has not started.
    /// - canCancel: false after the person cancelled, while the last part ends.
    public init(_ text: String, progress: Double? = nil, waits: Bool = false, cancel: String, canCancel: Bool = true, onCancel: @escaping () -> Void) {
        (self.text, self.progress, self.waits, self.cancel, self.canCancel, self.onCancel) = (text, progress, waits, cancel, canCancel, onCancel)
    }

    public var body: some View {
        HStack(spacing: OSSpace.space3) {
            if waits { OSIcon(.clock).foregroundStyle(OSColor.Neutral.mutedForeground) } else { OSSpinner(ink: OSColor.Focus.ink) }
            VStack(alignment: .leading, spacing: OSSpace.space2) {
                Text(text).osText(.label, OSColor.Neutral.foreground).lineLimit(1)
                if let progress, !waits { OSProgress(text, value: progress) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            OSButton(cancel, kind: .ghost, size: .sm, action: onCancel).disabled(!canCancel).fixedSize()
        }
        .osCard()
        .accessibilityElement(children: .contain)
    }
}
