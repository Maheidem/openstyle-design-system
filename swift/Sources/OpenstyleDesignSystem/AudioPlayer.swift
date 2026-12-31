import SwiftUI

/// Plays one recording: play, position, time and speed. The progress is blue, because nothing is live. The app has the sound: this view only shows it and asks.
public struct OSAudioPlayer: View {
    /// The words of the player, in the language of the app.
    public struct Texts: Sendable {
        let play, pause, position, speed: String

        public init(play: String, pause: String, position: String, speed: String) { (self.play, self.pause, self.position, self.speed) = (play, pause, position, speed) }
    }

    /// The speeds that the person can choose: 1, 1.25, 1.5 and 2.
    public nonisolated static let rates: [Double] = [0, 1, 2, 4].map { 1 + $0 * OSGeometry.rateStep }

    /// The place of the thumb while the person drags it. The sound goes there when the drag ends.
    @State private var drag: Double?
    @State private var dragging = false
    let playing, loading: Bool
    let position, duration: Double
    @Binding var rate: Double
    let texts: Texts
    let onToggle: () -> Void
    let onSeek: (Double) -> Void

    /// `position` and `duration` are seconds. `loading`: the sound is not ready.
    public init(playing: Bool, loading: Bool = false, position: Double, duration: Double, rate: Binding<Double>, texts: Texts, onToggle: @escaping () -> Void, onSeek: @escaping (Double) -> Void) {
        (self.playing, self.loading, self.duration) = (playing, loading, max(duration, 0))
        self.position = min(max(position, 0), max(duration, 0))
        (_rate, self.texts, self.onToggle, self.onSeek) = (rate, texts, onToggle, onSeek)
    }

    nonisolated static func title(_ rate: Double) -> String { rate.formatted(.number.precision(.fractionLength(0 ... 2))) + "×" }

    nonisolated static func spoken(_ seconds: Double) -> String { Duration.seconds(Int(seconds)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)) }

    private func set(_ value: Double) {
        if dragging { drag = value } else { onSeek(value) }
    }

    private func edit(_ now: Bool) {
        dragging = now
        guard !now, let place = drag else { return }
        drag = nil
        onSeek(place)
    }

    public var body: some View {
        let place = drag ?? position
        HStack(spacing: OSSpace.space3) {
            if loading {
                OSSpinner().frame(width: OSSize.controlMd, height: OSSize.controlMd)
            } else {
                OSIconButton(playing ? texts.pause : texts.play, symbol: playing ? .pause : .play, kind: .secondary, size: .md, action: onToggle)
            }
            // A range of nothing is an error of the slider.
            Slider(value: Binding { place } set: { set($0) }, in: 0 ... max(duration, 1), onEditingChanged: edit) { Text(texts.position) }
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
        .accessibilityElement(children: .contain)
    }
}
