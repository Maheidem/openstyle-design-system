import SwiftUI

/// The thumb of the player while the person drags it. Pure, so that a test can prove each case.
struct Scrub: Equatable {
    /// The place of the thumb. Nil when nobody drags it: then it follows the sound.
    private(set) var place: Double?
    private var dragging = false

    /// Seconds that are safe to show: a sound that is not ready can give NaN or infinity.
    static func safe(_ seconds: Double, upTo limit: Double = .greatestFiniteMagnitude) -> Double { seconds.isFinite ? min(max(seconds, 0), limit) : 0 }

    /// The slider has a new value. The answer is the place to seek to now, or nil.
    mutating func move(to value: Double, duration: Double) -> Double? {
        let value = Self.safe(value, upTo: duration)
        // Without a drag it is a key or VoiceOver.
        guard dragging else { return duration > 0 ? value : nil }
        if duration > 0 { place = value }
        return nil
    }

    mutating func begin() { dragging = true }

    /// The drag ends. The answer is the place to seek to, or nil.
    mutating func end(duration: Double) -> Double? {
        defer { (place, dragging) = (nil, false) }
        return duration > 0 ? place.map { Self.safe($0, upTo: duration) } : nil
    }

    /// The sound is shorter, or is gone, while the person drags.
    mutating func resize(to duration: Double) { place = duration > 0 ? place.map { Self.safe($0, upTo: duration) } : nil }
}

/// Plays one recording: play, position, time and speed. The progress is blue, because nothing is live. The app has the sound: this view only shows it and asks.
public struct OSAudioPlayer: View {
    /// The words of the player, in the language of the app.
    public struct Texts: Sendable {
        let play, pause, position, speed: String

        public init(play: String, pause: String, position: String, speed: String) { (self.play, self.pause, self.position, self.speed) = (play, pause, position, speed) }
    }

    /// The speeds that the person can choose: 1, 1.25, 1.5 and 2.
    public nonisolated static let rates: [Double] = [0, 1, 2, 4].map { (step: Double) -> Double in 1 + step * Double(OSGeometry.rateStep) }

    @State private var scrub = Scrub()
    let playing, loading: Bool
    let position, duration: Double
    @Binding var rate: Double
    let texts: Texts
    let onToggle: () -> Void
    let onSeek: (Double) -> Void

    /// `position` and `duration` are seconds. NaN and infinity count as 0. `loading`: the sound is not ready.
    /// `onSeek` always gets a place from 0 to `duration`, and only when there is audio. A drag seeks one time, at its end.
    public init(playing: Bool, loading: Bool = false, position: Double, duration: Double, rate: Binding<Double>, texts: Texts, onToggle: @escaping () -> Void, onSeek: @escaping (Double) -> Void) {
        let duration = Scrub.safe(duration)
        (self.playing, self.loading, self.duration, self.position) = (playing, loading, duration, Scrub.safe(position, upTo: duration))
        (_rate, self.texts, self.onToggle, self.onSeek) = (rate, texts, onToggle, onSeek)
    }

    nonisolated static func title(_ rate: Double) -> String { rate.formatted(.number.precision(.fractionLength(0 ... 2))) + "×" }

    nonisolated static func spoken(_ seconds: Double) -> String { Duration.seconds(Int(seconds)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)) }

    public var body: some View {
        let place = min(scrub.place ?? position, duration)
        HStack(spacing: OSSpace.space3) {
            if loading {
                OSSpinner().frame(width: OSSize.controlMd, height: OSSize.controlMd)
            } else {
                OSIconButton(playing ? texts.pause : texts.play, symbol: playing ? .pause : .play, kind: .secondary, size: .md, action: onToggle)
            }
            // A range of nothing is an error of the slider.
            Slider(value: Binding { place } set: { if let place = scrub.move(to: $0, duration: duration) { onSeek(place) } }, in: 0 ... max(duration, 1), onEditingChanged: { now in
                if now { scrub.begin() } else if let place = scrub.end(duration: duration) { onSeek(place) }
            }) { Text(texts.position) }
                .labelsHidden()
                .tint(OSColor.Focus.ring.color)
                .accessibilityValue(Self.spoken(place))
            HStack(spacing: OSSpace.space1) {
                OSTimer(seconds: Int(place))
                Text("/").osText(.monoLabel, OSColor.Neutral.mutedForeground).accessibilityHidden(true)
                OSTimer(seconds: Int(duration), ink: OSColor.Neutral.mutedForeground)
            }
            OSSelect(texts.speed, selection: $rate, options: Self.rates.map { (value: $0, title: Self.title($0)) })
        }
        .disabled(loading || duration == 0)
        .onChange(of: duration) { _, new in scrub.resize(to: new) }
        .accessibilityElement(children: .contain)
    }
}
