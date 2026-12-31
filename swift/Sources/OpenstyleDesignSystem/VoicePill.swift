import SwiftUI

public enum OSVoicePillPhase: Equatable, Sendable {
    /// The microphone is open, or opens. The bars stay at rest until there is real audio.
    case listening
    case transcribing
    /// The text is in the document. The bars close and a check appears.
    case delivered
    case cancelled
    /// The recording ended with nothing to say.
    case quiet
    /// The capsule becomes a card with words and buttons.
    case failed(title: String, message: String)

    var ends: Bool { self == .delivered || self == .cancelled || self == .quiet }
}

/// The mark at the right end of the pill. Its words are for the help text and VoiceOver.
public enum OSVoicePillStatus: Equatable, Sendable {
    case working(String)
    case problem(String)
    /// More recordings that wait.
    case waiting(Int, String)
}

/// The Voice Pill of a dictation, for a transparent panel that does not take the focus. It is dark in light and dark.
/// The app gives the phase and the audio levels, and hides the panel in `onEnd`.
public struct OSVoicePill: View {
    /// The words of the pill, in the language of the app.
    public struct Texts: Sendable {
        let listening, silent, transcribing, delivered, cancel, dismiss, retry: String

        public init(listening: String, silent: String, transcribing: String, delivered: String, cancel: String, dismiss: String, retry: String) {
            (self.listening, self.silent, self.transcribing, self.delivered, self.cancel, self.dismiss, self.retry) = (listening, silent, transcribing, delivered, cancel, dismiss, retry)
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began = Date.now
    @State private var moving = true
    @State private var hover = false
    @State private var lastLevels: [Double] = []
    @State private var arrives = true
    let phase: OSVoicePillPhase
    let levels: [Double]
    let silent: Bool
    let seconds: Int
    let language: String?
    let status: OSVoicePillStatus?
    let texts: Texts
    let onCancel: () -> Void
    let onRetry: (() -> Void)?
    let onEnd: () -> Void
    /// For the gallery and the tests: a fixed time in the phase.
    var frozen: Double?

    /// - levels: ten values of real audio from 0 to 1, the newest last.
    /// - silent: there was no audio for a time, so the row says it: dim dots and a line.
    /// - seconds: the length of the recording. The pill shows it after one minute.
    /// - onCancel: the user cancelled, or dismissed the failure. The app then gives the phase `.cancelled`.
    /// - onEnd: the last motion is over. Hide the panel now, not before.
    public init(phase: OSVoicePillPhase, levels: [Double] = [], silent: Bool = false, seconds: Int = 0, language: String? = nil, status: OSVoicePillStatus? = nil, texts: Texts, onCancel: @escaping () -> Void, onRetry: (() -> Void)? = nil, onEnd: @escaping () -> Void) {
        (self.phase, self.levels, self.silent, self.seconds, self.language, self.status, self.texts) = (phase, levels, silent, seconds, language, status, texts)
        (self.onCancel, self.onRetry, self.onEnd) = (onCancel, onRetry, onEnd)
    }

    public var body: some View {
        TimelineView(.animation(paused: frozen != nil || !moving)) { timeline in
            let time = frozen ?? (moving ? max(0, timeline.date.timeIntervalSince(began)) : PillMotion.length(phase))
            ZStack(alignment: .bottom) {
                let look = PillMotion.body(phase, time, arrives: arrives, reduceMotion: reduceMotion)
                capsule(time)
                    .scaleEffect(look.scale)
                    .offset(y: look.drop)
                    .opacity(look.opacity)
                if case let .failed(title, message) = phase {
                    let look = PillMotion.card(time, reduceMotion: reduceMotion)
                    card(title, message).scaleEffect(look.scale, anchor: .bottom).opacity(look.opacity)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .onHover { hover = $0 }
        .onChange(of: phase) { old, _ in
            // After a failure, Retry brings the capsule back.
            if case .failed = old { arrives = true } else { arrives = false }
            (began, moving) = (.now, true)
        }
        .onChange(of: levels, initial: true) { _, new in if phase == .listening { lastLevels = new } }
        .task(id: phase) {
            let length = PillMotion.length(phase)
            guard frozen == nil, length.isFinite, (try? await Task.sleep(for: .seconds(length))) != nil else { return }
            moving = false
            if phase.ends { onEnd() }
        }
    }

    private var words: String {
        switch status {
        case let .working(text), let .problem(text), let .waiting(_, text): text
        case nil:
            switch phase {
            case .listening: silent ? texts.silent : texts.listening
            case .transcribing: texts.transcribing
            case .delivered: texts.delivered
            case .cancelled, .quiet: ""
            case let .failed(title, _): title
            }
        }
    }

    private var canCancel: Bool { phase == .listening || phase == .transcribing }

    private func capsule(_ time: Double) -> some View {
        let showsCancel = hover && canCancel
        return HStack(spacing: 0) {
            HStack(spacing: 0) {
                Button(action: onCancel) { OSIcon(.close, size: OSSize.iconSm).frame(width: OSGeometry.pillCancelSlot, height: OSSize.capsuleHeight).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(texts.cancel)
                    .help(texts.cancel)
                    .opacity(showsCancel ? OSGeometry.overlayMuted : 0)
                    // SwiftUI removes a view with opacity 0 from the accessibility tree. VoiceOver has no pointer.
                    .accessibilityHidden(!canCancel)
                    .frame(width: showsCancel ? OSGeometry.pillCancelSlot : 0, alignment: .leading)
                    .disabled(!canCancel)
                if let language, canCancel { Text(language).osText(.monoBadge).padding(.trailing, OSSpace.space1) }
                row(time)
                    .frame(width: showsCancel ? OSGeometry.pillRowNarrow : OSGeometry.pillRow, alignment: .trailing)
                    .clipped()
            }
            .frame(width: OSGeometry.pillCore)
            .overlay { if phase == .delivered { check(PillMotion.check(time)) } }
            mark
        }
        .frame(height: OSSize.capsuleHeight)
        .foregroundStyle(OSColor.Overlay.ink)
        .background(OSColor.Overlay.capsule, in: .capsule(style: .circular))
        .overlay { Capsule(style: .circular).strokeBorder(OSColor.Overlay.border, lineWidth: OSSize.hairline) }
        .animation(OSMotion.arrive.animation(reduceMotion: reduceMotion), value: showsCancel)
        .animation(OSMotion.arrive.animation(reduceMotion: reduceMotion), value: hasMark)
        .help(words)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(words)
    }

    /// The ten bars. Coral only while audio is recorded.
    private func row(_ time: Double) -> some View {
        let live = phase == .listening && !silent
        return HStack(spacing: OSGeometry.voiceBarGap) {
            ForEach(0 ..< PillMotion.bars, id: \.self) { bar in
                Capsule(style: .circular)
                    .fill(live ? OSColor.Live.brandCoral : OSColor.Overlay.ink)
                    .frame(width: OSGeometry.barWidth, height: OSGeometry.barWidth + (OSGeometry.voiceBarsHeight - OSGeometry.barWidth) * level(bar, time))
                    .scaleEffect(y: phase == .delivered ? (reduceMotion ? 0 : PillMotion.barScale(bar, delivered: time)) : 1)
                    .opacity(opacity(bar, time))
            }
        }
        .frame(height: OSGeometry.voiceBarsHeight)
        .overlay {
            if silent, phase == .listening { Rectangle().fill(OSColor.Overlay.ink).frame(height: OSSize.hairline).opacity(OSGeometry.pillSilent) }
        }
        .fixedSize()
        .accessibilityHidden(true)
    }

    private func level(_ bar: Int, _ time: Double) -> Double {
        let last = lastLevels.indices.contains(bar) ? min(max(lastLevels[bar], 0), 1) : 0
        switch phase {
        case .listening:
            let level = levels.indices.contains(bar) ? min(max(levels[bar], 0), 1) : 0
            return silent ? 0 : level
        case .transcribing: return reduceMotion ? 0 : PillMotion.sweep(bar, time) ?? PillMotion.settle(last, time)
        default: return 0
        }
    }

    private func opacity(_ bar: Int, _ time: Double) -> Double {
        switch phase {
        case .listening where silent: OSGeometry.pillSilent
        case .listening where arrives && !reduceMotion: PillMotion.barOpacity(bar, arriving: time)
        // With Reduce Motion the bars do not move: the sweep is a change of light.
        case .transcribing where reduceMotion: OSGeometry.pillSilent + (PillMotion.sweep(bar, time) ?? 0) * (1 - OSGeometry.pillSilent)
        default: 1
        }
    }

    private func check(_ part: Double) -> some View {
        CheckShape().trim(from: 0, to: reduceMotion ? 1 : part)
            .stroke(OSColor.Overlay.ink, style: StrokeStyle(lineWidth: OSGeometry.pillCheckLine, lineCap: .round, lineJoin: .round))
            .frame(width: OSGeometry.pillMark, height: OSGeometry.pillMark)
            .accessibilityHidden(true)
    }

    private var showsTime: Bool { phase == .listening && seconds >= 60 }
    private var hasMark: Bool { canCancel && (status != nil || showsTime) }

    /// The capsule grows to the right by one mark, and nothing else moves.
    @ViewBuilder private var mark: some View {
        if hasMark {
            Group {
                switch status {
                case .working: OSSpinner(ink: OSColor.Overlay.ink)
                case .problem: OSIcon(.warning, size: OSSize.iconSm).foregroundStyle(OSColor.Feedback.destructive)
                case let .waiting(count, _): Text("+\(count)").osText(.monoBadge)
                case nil: Text(OSTimer.text(seconds)).osText(.monoBadge)
                }
            }
            .fixedSize()
            .padding(.trailing, OSSpace.space2)
            .osTransition()
            .accessibilityHidden(true)
        }
    }

    private func card(_ title: String, _ message: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.lg, style: .circular)
        return VStack(alignment: .leading, spacing: OSSpace.space3) {
            HStack(alignment: .top, spacing: OSSpace.space2) {
                OSIcon(.warning).foregroundStyle(OSColor.Feedback.destructive).frame(height: OSTextStyle.label.lineHeight)
                VStack(alignment: .leading, spacing: OSSpace.space05) {
                    Text(title).osText(.label)
                    Text(message).osText(.caption).opacity(OSGeometry.overlayMuted).lineLimit(2)
                }
            }
            HStack(spacing: OSSpace.space1) {
                Spacer(minLength: 0)
                OverlayButton(title: texts.dismiss, primary: false, action: onCancel)
                if let onRetry { OverlayButton(title: texts.retry, primary: true, action: onRetry) }
            }
        }
        .padding(OSSpace.space3)
        .frame(width: OSGeometry.pillCardWidth)
        .foregroundStyle(OSColor.Overlay.ink)
        .background(OSColor.Overlay.capsule, in: shape)
        .overlay { shape.strokeBorder(OSColor.Overlay.border, lineWidth: OSSize.hairline) }
        .accessibilityElement(children: .contain)
    }
}

/// Button on the dark overlay. The primary one has the ink of the overlay as its fill.
private struct OverlayButton: View {
    @State private var hover = false
    let title: String
    let primary: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .osText(.label, primary ? OSColor.Overlay.capsule : OSColor.Overlay.ink)
                .padding(.horizontal, OSSpace.space3)
                .frame(height: OSSize.controlXs)
                .background(primary ? OSColor.Overlay.ink : OSColor.Overlay.border, in: .capsule(style: .circular))
                .opacity(hover ? OSGeometry.hoverOpacity : 1)
                .contentShape(.capsule(style: .circular))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
