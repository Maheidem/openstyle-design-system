import AppKit
import SwiftUI

/// The types of the values in Generated/Tokens.swift.
public struct RGBA: Equatable, Sendable {
    public let red, green, blue, alpha: Double

    init(_ hex: UInt32, _ alpha: Double = 1) {
        red = Double(hex >> 16 & 255) / 255
        green = Double(hex >> 8 & 255) / 255
        blue = Double(hex & 255) / 255
        self.alpha = alpha
    }

    public var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha) }
    public var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha) }
}

/// A color with its light and dark value. Use it as a SwiftUI style, or take `nsColor` in AppKit drawing.
public struct OSColorToken: ShapeStyle, Equatable, Sendable {
    public let light, dark: RGBA

    public func resolve(in environment: EnvironmentValues) -> Color {
        (environment.colorScheme == .dark ? dark : light).color
    }

    /// Follows the appearance of the view that draws it.
    public var nsColor: NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark.nsColor : light.nsColor }
    }

    public var color: Color { Color(nsColor: nsColor) }
}

public struct OSShadow: Sendable {
    public struct Layer: Sendable {
        let color: RGBA
        let x, y, blur: CGFloat
    }

    let light, dark: Layer
}

public struct OSCurve: Sendable {
    let x1, y1, x2, y2: Double

    init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) { (self.x1, self.y1, self.x2, self.y2) = (x1, y1, x2, y2) }

    public func animation(_ seconds: Double) -> Animation { .timingCurve(x1, y1, x2, y2, duration: seconds) }
    public var timingFunction: CAMediaTimingFunction { CAMediaTimingFunction(controlPoints: Float(x1), Float(y1), Float(x2), Float(y2)) }
}

/// The four motions. With Reduce Motion a change has no movement: pass the value of `accessibilityReduceMotion`.
public enum OSMotion: Sendable {
    case fast, standard, arrive, leave

    public var seconds: Double {
        switch self {
        case .fast: OSDuration.fast
        case .standard: OSDuration.standard
        case .arrive: OSDuration.arrive
        case .leave: OSDuration.leave
        }
    }

    public func animation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : (self == .leave ? OSCurve.leave : .arrive).animation(seconds)
    }
}

public extension View {
    /// The one transition of the system: a fade. It has no movement, so it is also right with Reduce Motion.
    func osTransition() -> some View { transition(.opacity) }
}

/// The shape of a product. The colors and the type are the same in the family. Turnstyle gets a value here when it adopts the package.
public struct OSTheme: Sendable {
    public let button, field, card, badge: CGFloat

    public static let openstyle = OSTheme(button: OSRadius.full, field: OSRadius.md, card: OSRadius.md, badge: OSRadius.xs)
}

public extension EnvironmentValues {
    @Entry var osTheme = OSTheme.openstyle
}
