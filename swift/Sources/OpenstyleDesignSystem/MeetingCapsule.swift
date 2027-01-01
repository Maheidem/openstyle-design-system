import SwiftUI

public enum OSMeetingPhase: Equatable, Sendable {
    /// The recording runs, also when the microphone went away and only the sound of the Mac is left. The only phase with coral.
    case recording
    /// The microphone is closed, and the meeting can go on.
    case paused
    /// The app saves the recording. The buttons do nothing.
    case stopping
    /// The capsule leaves, then calls `onEnd`.
    case ended
}

/// The Meeting Capsule, for a transparent panel that does not take the focus. It is dark in light and dark.
/// It shows no words: they go to the help text and VoiceOver.
public struct OSMeetingCapsule: View {
    /// The words of the capsule, in the language of the app.
    public struct Texts: Sendable {
        let recording, paused, stopping, pause, resume, stop: String

        public init(recording: String, paused: String, stopping: String, pause: String, resume: String, stop: String) {
            (self.recording, self.paused, self.stopping, self.pause, self.resume, self.stop) = (recording, paused, stopping, pause, resume, stop)
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var here = false
    let phase: OSMeetingPhase
    let seconds: Int
    let problem: String?
    let texts: Texts
    let onPause, onResume, onStop, onEnd: () -> Void

    /// - seconds: the time of the recording without its pauses.
    /// - problem: something went wrong and the recording goes on, for example "The microphone did not open again".
    /// - onEnd: the last motion is over. Hide the panel now, not before.
    public init(phase: OSMeetingPhase, seconds: Int, problem: String? = nil, texts: Texts, onPause: @escaping () -> Void, onResume: @escaping () -> Void, onStop: @escaping () -> Void, onEnd: @escaping () -> Void) {
        (self.phase, self.seconds, self.problem, self.texts) = (phase, seconds, problem, texts)
        (self.onPause, self.onResume, self.onStop, self.onEnd) = (onPause, onResume, onStop, onEnd)
    }

    private var words: String {
        switch phase {
        case .recording: texts.recording
        case .paused: texts.paused
        case .stopping, .ended: texts.stopping
        }
    }

    public var body: some View {
        let shown = here && phase != .ended
        OSCapsule {
            switch phase {
            case .recording: OSEqualizer()
            case .paused: OSEqualizer(paused: true)
            case .stopping, .ended: OSSpinner(ink: OSColor.Overlay.ink)
            }
            OSTimer(seconds: seconds, ink: OSColor.Overlay.ink).opacity(phase == .recording ? 1 : OSGeometry.overlayMuted)
            if let problem { OSIcon(.warning).foregroundStyle(OSColor.Feedback.warning).help(problem).accessibilityHidden(false).accessibilityLabel(problem) }
            HStack(spacing: 0) {
                if phase == .paused {
                    OSCapsuleButton(texts.resume, symbol: .play, action: onResume)
                } else {
                    OSCapsuleButton(texts.pause, symbol: .pause, action: onPause)
                }
                OSCapsuleButton(texts.stop, symbol: .stop, live: phase == .recording, action: onStop)
            }
            .disabled(phase == .stopping || phase == .ended)
            .opacity(phase == .stopping || phase == .ended ? OSGeometry.disabledOpacity : 1)
        }
        .fixedSize()
        .help(words)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(words)
        // With Reduce Motion it only fades.
        .scaleEffect(shown || reduceMotion ? 1 : OSGeometry.pillCancelScale)
        .opacity(shown ? 1 : 0)
        .animation((shown ? OSMotion.arrive : .leave).animation(reduceMotion: false), value: shown)
        .onAppear { here = true }
        .task(id: phase) {
            guard phase == .ended, (try? await Task.sleep(for: .seconds(OSDuration.leave))) != nil else { return }
            onEnd()
        }
    }
}

/// The last words of a live meeting, above the capsule. A line that is too long loses its start, because the end is new.
public struct OSCaptions: View {
    let final, partial: String?

    /// `partial` can still change, so it is dim.
    public init(final: String?, partial: String?) { (self.final, self.partial) = (final, partial) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let final { line(final) }
            if let partial { line(partial).opacity(OSGeometry.overlayMuted) }
        }
        .foregroundStyle(OSColor.Overlay.ink)
        .padding(.horizontal, OSSpace.space3)
        .padding(.vertical, OSSpace.space2)
        .frame(width: OSGeometry.captionsWidth, alignment: .leading)
        .background(OSColor.Overlay.capsule, in: .rect(cornerRadius: OSRadius.lg, style: .circular))
        .overlay { RoundedRectangle(cornerRadius: OSRadius.lg, style: .circular).strokeBorder(OSColor.Overlay.border, lineWidth: OSSize.hairline) }
        // VoiceOver would speak over the meeting. The transcript in the window has the same words.
        .accessibilityHidden(true)
    }

    private func line(_ text: String) -> some View { Text(text).osText(.caption).lineLimit(1).truncationMode(.head) }
}

/// The level of one source of audio, from 0 to 1. Blue. Show it only while the recording runs.
public struct OSLevelMeter: View {
    let label: String
    let symbol: OSSymbol
    let level: Double

    public init(_ label: String, symbol: OSSymbol, level: Double) { (self.label, self.symbol, self.level) = (label, symbol, level.inUnit) }

    public var body: some View {
        HStack(spacing: OSSpace.space2) {
            OSIcon(symbol).foregroundStyle(OSColor.Neutral.mutedForeground).frame(width: OSSize.iconLg)
            Text(label).osText(.caption, OSColor.Neutral.mutedForeground).frame(width: OSGeometry.meterLabelWidth, alignment: .leading)
            Capsule(style: .circular).fill(OSColor.Neutral.secondary)
                .overlay(alignment: .leading) {
                    GeometryReader { box in Capsule(style: .circular).fill(OSColor.Focus.ring).frame(width: box.size.width * level) }
                }
                .frame(height: OSGeometry.progressHeight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(level.formatted(.percent.precision(.fractionLength(0))))
    }
}
