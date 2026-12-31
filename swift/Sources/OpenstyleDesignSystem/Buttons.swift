import SwiftUI

/// The blue line of the control that has the keyboard focus. It replaces the focus ring of macOS.
struct FocusRing: ViewModifier {
    @FocusState private var focused: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .focusEffectDisabled()
            .focused($focused)
            .preference(key: FocusInside.self, value: focused)
            .overlay {
                if focused { RoundedRectangle(cornerRadius: radius, style: .circular).strokeBorder(OSColor.Focus.ring, lineWidth: OSSize.focusRing) }
            }
    }
}

public enum OSControlSize: Sendable {
    case xs, sm, md, lg

    var height: CGFloat {
        switch self {
        case .xs: OSSize.controlXs
        case .sm: OSSize.controlSm
        case .md: OSSize.controlMd
        case .lg: OSSize.controlLg
        }
    }
}

public enum OSButtonKind: Sendable {
    /// Dark ink. At most one in a group.
    case primary
    case outline, secondary, ghost
    /// Outline in the destructive ink. Never a red fill.
    case destructive

    var ink: OSColorToken {
        switch self {
        case .primary: OSColor.Neutral.primaryForeground
        case .outline, .secondary, .ghost: OSColor.Neutral.foreground
        case .destructive: OSColor.Feedback.destructive
        }
    }

    func fill(hover: Bool) -> AnyShapeStyle {
        switch self {
        case .primary: AnyShapeStyle(OSColor.Neutral.foreground.opacity(hover ? OSGeometry.hoverOpacity : 1))
        case .outline: AnyShapeStyle(hover ? OSColor.Neutral.secondary : OSColor.Neutral.surface)
        case .secondary: AnyShapeStyle(OSColor.Neutral.secondary.opacity(hover ? OSGeometry.hoverOpacity : 1))
        case .ghost: hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear)
        case .destructive: AnyShapeStyle(hover ? OSColor.Feedback.destructiveTint : OSColor.Neutral.surface)
        }
    }

    var line: OSColorToken? {
        switch self {
        case .outline: OSColor.Neutral.border
        case .destructive: OSColor.Feedback.destructive
        default: nil
        }
    }
}

struct PillStyle: ButtonStyle {
    @Environment(\.osTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hover = false
    let kind: OSButtonKind
    let size: OSControlSize
    let square: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.button, style: .circular)
        configuration.label
            .osText(size == .xs ? .caption : .label, kind.ink)
            .lineLimit(1)
            .padding(.horizontal, square ? 0 : size == .xs ? OSSpace.space2 : OSSpace.space3)
            .frame(width: square ? size.height : nil, height: size.height)
            .background(kind.fill(hover: hover && enabled), in: shape)
            .overlay { if let line = kind.line { shape.strokeBorder(line, lineWidth: OSSize.hairline) } }
            .contentShape(shape)
            .opacity(enabled ? configuration.isPressed ? OSGeometry.pressedOpacity : 1 : OSGeometry.disabledOpacity)
            .animation(OSMotion.fast.animation(reduceMotion: reduceMotion), value: hover)
            .onHover { hover = $0 }
    }
}

public struct OSButton: View {
    @Environment(\.osTheme) private var theme
    let title: String
    let symbol: OSSymbol?
    let kind: OSButtonKind
    let size: OSControlSize
    let loading: Bool
    let wide: Bool
    let action: () -> Void

    /// `wide` fills the width of a narrow panel, for example the tray panel. Not for a page.
    public init(_ title: String, symbol: OSSymbol? = nil, kind: OSButtonKind = .outline, size: OSControlSize = .md, loading: Bool = false, wide: Bool = false, action: @escaping () -> Void) {
        (self.title, self.symbol, self.kind, self.size, self.loading, self.wide, self.action) = (title, symbol, kind, size, loading, wide, action)
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OSGeometry.iconGap) {
                if loading { OSSpinner(ink: kind.ink) } else if let symbol { OSIcon(symbol) }
                Text(title)
            }
            .frame(maxWidth: wide ? .infinity : nil)
        }
        .buttonStyle(PillStyle(kind: kind, size: size, square: false))
        .modifier(FocusRing(radius: theme.button))
        .disabled(loading)
    }
}

/// Button with only an icon. The label is mandatory: VoiceOver reads it, and it is the help text.
public struct OSIconButton: View {
    @Environment(\.osTheme) private var theme
    let label: String
    let symbol: OSSymbol
    let kind: OSButtonKind
    let size: OSControlSize
    let action: () -> Void

    public init(_ label: String, symbol: OSSymbol, kind: OSButtonKind = .ghost, size: OSControlSize = .sm, action: @escaping () -> Void) {
        (self.label, self.symbol, self.kind, self.size, self.action) = (label, symbol, kind, size, action)
    }

    public var body: some View {
        Button(action: action) { OSIcon(symbol) }
            .buttonStyle(PillStyle(kind: kind, size: size, square: true))
            .modifier(FocusRing(radius: theme.button))
            .accessibilityLabel(label)
            .help(label)
    }
}

/// Stops a live recording: dark ink with a coral square. The only button with coral.
public struct OSStopButton: View {
    @Environment(\.osTheme) private var theme
    let title: String
    let action: () -> Void

    public init(_ title: String, action: @escaping () -> Void) { (self.title, self.action) = (title, action) }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OSGeometry.iconGap) {
                OSIcon(.stop).foregroundStyle(OSColor.Live.brandCoral)
                Text(title)
            }
        }
        .buttonStyle(PillStyle(kind: .primary, size: .md, square: false))
        .modifier(FocusRing(radius: theme.button))
    }
}

/// Button in a menu. SwiftUI draws the menu, so the item has no style of its own.
public struct OSMenuItem: View {
    let title: String
    let symbol: OSSymbol?
    let role: ButtonRole?
    let action: () -> Void

    public init(_ title: String, symbol: OSSymbol? = nil, role: ButtonRole? = nil, action: @escaping () -> Void) {
        (self.title, self.symbol, self.role, self.action) = (title, symbol, role, action)
    }

    public var body: some View {
        Button(role: role, action: action) {
            if let symbol { Label(title, systemImage: symbol.rawValue) } else { Text(title) }
        }
    }
}

/// The "more actions" button. Fill it with OSMenuItem.
public struct OSMenuButton<Items: View>: View {
    let label: String
    let symbol: OSSymbol
    let items: Items

    public init(_ label: String, symbol: OSSymbol = .more, @ViewBuilder items: () -> Items) {
        (self.label, self.symbol, self.items) = (label, symbol, items())
    }

    public var body: some View {
        Menu { items } label: { OSIcon(symbol) }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(PillStyle(kind: .ghost, size: .sm, square: true))
            .modifier(FocusRing(radius: OSRadius.full))
            .fixedSize()
            .accessibilityLabel(label)
            .help(label)
    }
}
