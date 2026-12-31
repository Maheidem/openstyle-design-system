import CoreGraphics
import Foundation

/// The motion of the Voice Pill as functions of the seconds since a phase began (specs/voice-pill-motion.md of Openstyle).
/// Pure, so that a test can prove each moment.
enum PillMotion {
    static let bars = Int(OSGeometry.pillBars)

    /// From 0 to 1 while `time` goes through a part that starts at `start` and lasts `length`.
    static func part(_ time: Double, from start: Double, length: Double) -> Double { min(max((time - start) / length, 0), 1) }

    static func easeOut(_ x: Double) -> Double { pow(x - 1, 3) + 1 }
    static func easeIn(_ x: Double) -> Double { x * x }

    /// Arrival: the bars come in from the right, the direction in which the samples go.
    static func barOpacity(_ bar: Int, arriving time: Double) -> Double {
        part(time, from: Double(bars - 1 - bar) * OSGeometry.pillBarStagger, length: OSGeometry.pillFade)
    }

    /// Handover: the last levels go to rest, then stillness.
    static func settle(_ level: Double, _ time: Double) -> Double { level * (1 - easeOut(part(time, from: 0, length: OSGeometry.pillSettle))) }

    /// Work: one soft bump that goes from left to right, then a pause. Nil before the handover ends.
    static func sweep(_ bar: Int, _ time: Double) -> Double? {
        // Double in each step: the compiler of macOS 15 does not mix it with CGFloat.
        let sweep = Double(OSGeometry.pillSweep), rest = Double(OSGeometry.pillSweepRest)
        let running = time - Double(OSGeometry.pillSettle) - Double(OSGeometry.pillStill)
        guard running >= 0 else { return nil }
        let pass = running.truncatingRemainder(dividingBy: sweep + rest) / sweep
        let distance = Double(bar) - (pass * Double(bars + 4) - 2)
        return Double(OSGeometry.pillSweepPeak) * exp(-distance * distance / 3)
    }

    /// Delivered: each bar closes in its place, in pairs, the outer pair first. The row never moves together.
    static func barScale(_ bar: Int, delivered time: Double) -> Double {
        let start = Double(min(bar, bars - 1 - bar)) * OSGeometry.pillCloseStep
        return 1 - easeIn(part(time, from: start, length: OSGeometry.pillClose))
    }

    /// Delivered: the part of the check that is drawn. It starts while the inner pair still closes.
    static func check(_ time: Double) -> Double { easeOut(part(time, from: OSGeometry.pillCheckAt, length: OSGeometry.pillCheckDraw)) }

    static var leaveAt: Double { OSGeometry.pillCheckAt + OSGeometry.pillCheckDraw + OSGeometry.pillCheckHold }

    /// How long a phase moves. An ending phase is over after it.
    static func length(_ phase: OSVoicePillPhase) -> Double {
        switch phase {
        case .listening: OSDuration.arrive
        case .transcribing: .infinity
        case .delivered: leaveAt + OSGeometry.pillClose
        case .cancelled, .quiet: OSDuration.leave
        case .failed: OSGeometry.pillCardDelay + OSDuration.arrive
        }
    }

    struct Body: Equatable {
        static let still = Body(opacity: 1, scale: 1, drop: 0)
        let opacity, scale, drop: Double
    }

    /// The capsule as one object: it arrives, stays and leaves. With Reduce Motion it only fades.
    static func body(_ phase: OSVoicePillPhase, _ time: Double, arrives: Bool, reduceMotion: Bool) -> Body {
        var body = Body.still
        switch phase {
        case .listening where arrives:
            let x = easeOut(part(time, from: 0, length: OSDuration.arrive))
            body = Body(opacity: part(time, from: 0, length: OSGeometry.pillFade), scale: OSGeometry.pillArriveScale + (1 - OSGeometry.pillArriveScale) * x, drop: OSGeometry.pillRise * (1 - x))
        case .listening, .transcribing: break
        case .delivered:
            let x = part(time, from: leaveAt, length: OSGeometry.pillClose)
            body = Body(opacity: 1 - x, scale: 1 - (1 - OSGeometry.pillLeaveScale) * x, drop: 0)
        case .cancelled, .quiet:
            let x = easeIn(part(time, from: 0, length: OSDuration.leave))
            body = Body(opacity: 1 - x, scale: 1 - (1 - OSGeometry.pillCancelScale) * x, drop: phase == .cancelled ? OSSpace.space1 * x : 0)
        case .failed:
            body = Body(opacity: 1 - part(time, from: 0, length: OSGeometry.pillStill), scale: 1, drop: 0)
        }
        return reduceMotion ? Body(opacity: body.opacity, scale: 1, drop: 0) : body
    }

    /// Failed: the card grows from the size of the capsule.
    static func card(_ time: Double, reduceMotion: Bool) -> (opacity: Double, scale: Double) {
        let opacity = part(time, from: OSGeometry.pillCardDelay, length: OSGeometry.pillFade)
        guard !reduceMotion else { return (opacity, 1) }
        let x = easeOut(part(time, from: OSGeometry.pillCardDelay, length: OSDuration.arrive))
        return (opacity, OSGeometry.pillCardScale + (1 - OSGeometry.pillCardScale) * x)
    }
}
