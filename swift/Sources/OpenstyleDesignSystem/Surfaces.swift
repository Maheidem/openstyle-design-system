import AppKit
import SwiftUI

private struct CardSurface: ViewModifier {
    @Environment(\.osTheme) private var theme
    let selected: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.card, style: .circular)
        content
            .padding(OSSpace.space4)
            .background { shape.fill(OSColor.Neutral.surface).overlay { if selected { shape.fill(OSColor.Focus.wash) } } }
            .overlay { shape.strokeBorder(selected ? OSColor.Focus.border : OSColor.Neutral.border, lineWidth: OSSize.hairline) }
    }
}

struct FloatingSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        let shadow = scheme == .dark ? OSShadow.floating.dark : OSShadow.floating.light
        content
            .background {
                // The blur of a CSS shadow is two times the radius of SwiftUI.
                shape.fill(OSColor.Neutral.surfaceRaised).shadow(color: shadow.color.color, radius: shadow.blur / 2, x: shadow.x, y: shadow.y)
            }
            .overlay { shape.strokeBorder(OSColor.Neutral.border, lineWidth: OSSize.hairline) }
    }
}

public extension View {
    /// Flat card of a collection screen: no shadow at rest. Not for transcript text, which goes directly on the canvas.
    func osCard(selected: Bool = false) -> some View { modifier(CardSurface(selected: selected)) }

    /// Popover, menu panel or Ask Bubble: the raised surface with the one shadow of the system.
    func osFloating() -> some View { modifier(FloatingSurface(radius: OSRadius.md)) }

    /// Question over the window. `destructive` uses the outline style, never a red fill.
    func osDialog(_ title: String, isPresented: Binding<Bool>, message: String, confirm: String, cancel: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        osModal(isPresented: isPresented) {
            Question(shown: isPresented, title: title, message: message, confirm: confirm, cancel: cancel, destructive: destructive, action: action)
        }
    }

    /// Content over the window, for example a form. It replaces the sheet of the system. Give it a button that closes it.
    func osModal(isPresented: Binding<Bool>, size: OSModalSize = .regular, @ViewBuilder panel: @escaping () -> some View) -> some View {
        modifier(Modal(shown: isPresented, width: size == .wide ? OSGeometry.modalWideWidth : OSGeometry.dialogWidth, panel: panel))
    }
}

public enum OSModalSize: Sendable {
    /// A question or a short form.
    case regular
    /// A list to choose from, for example the models. Put its rows in OSModalScroll.
    case wide
}

/// The rows of a modal that can be many. It is as high as its rows, up to a limit, and it gives way in a small window, so that the title and the buttons are always visible.
public struct OSModalScroll<Content: View>: View {
    @State private var height = OSGeometry.modalScrollHeight
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        ScrollView { content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 } }
            .frame(maxHeight: min(height, OSGeometry.modalScrollHeight))
    }
}

private struct Modal<Panel: View>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var shown: Bool
    let width: CGFloat
    let panel: () -> Panel

    func body(content: Content) -> some View {
        content
            .disabled(shown)
            .accessibilityHidden(shown)
            .overlay {
                if shown {
                    ZStack {
                        Rectangle().fill(OSColor.Material.scrim).ignoresSafeArea()
                        panel()
                            .padding(OSSpace.space6)
                            .frame(width: width)
                            .modifier(FloatingSurface(radius: OSRadius.lg))
                            .accessibilityElement(children: .contain)
                            .accessibilityAddTraits(.isModal)
                            // A long list in the panel scrolls: the panel never touches the edge of the window.
                            .padding(OSSpace.space8)
                    }
                    .onExitCommand { shown = false }
                    .osTransition()
                }
            }
            .animation((shown ? OSMotion.arrive : .leave).animation(reduceMotion: reduceMotion), value: shown)
    }
}

private struct Question: View {
    @Binding var shown: Bool
    let title, message, confirm, cancel: String
    let destructive: Bool
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space3) {
            Text(title).osText(.sectionTitle, OSColor.Neutral.foreground).accessibilityAddTraits(.isHeader)
            Text(message).osText(.body, OSColor.Neutral.mutedForeground).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: OSSpace.space2) {
                Spacer(minLength: 0)
                OSButton(cancel) { shown = false }.keyboardShortcut(.cancelAction)
                // Return does not delete: a destructive answer needs a click.
                OSButton(confirm, kind: destructive ? .destructive : .primary) { shown = false; action() }
                    .keyboardShortcut(destructive ? nil : .defaultAction)
            }
            .padding(.top, OSSpace.space2)
        }
    }
}

/// Empty collection: what goes here, and the one action that fills it.
public struct OSEmptyState<Action: View>: View {
    @Environment(\.osTheme) private var theme
    let symbol: OSSymbol
    let title, note: String
    let action: Action

    public init(_ title: String, note: String, symbol: OSSymbol = .inbox, @ViewBuilder action: () -> Action = { EmptyView() }) {
        (self.title, self.note, self.symbol, self.action) = (title, note, symbol, action())
    }

    public var body: some View {
        VStack(spacing: OSSpace.space2) {
            OSIcon(symbol, size: OSSize.iconLg).foregroundStyle(OSColor.Neutral.mutedForeground)
            Text(title).osText(.sectionTitle, OSColor.Neutral.foreground)
            Text(note).osText(.body, OSColor.Neutral.mutedForeground)
            action.padding(.top, OSSpace.space2)
        }
        .multilineTextAlignment(.center)
        .padding(OSSpace.space8)
        .frame(maxWidth: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: theme.card, style: .circular)
                .strokeBorder(OSColor.Neutral.border, style: StrokeStyle(lineWidth: OSSize.hairline, dash: [OSGeometry.dash]))
        }
    }
}

public enum OSPane: Sendable {
    case window, sidebar, topbar

    func tint(reduceTransparency: Bool) -> OSColorToken {
        switch (self, reduceTransparency) {
        case (.window, false): OSColor.Material.window
        case (.sidebar, false): OSColor.Material.sidebar
        case (.topbar, false): OSColor.Material.topbar
        case (.sidebar, true): OSColor.Material.sidebarSolid
        case (.window, true), (.topbar, true): OSColor.Neutral.background
        }
    }
}

/// Background of a pane of the main window: system blur with a tint, or opaque with Reduce Transparency.
public struct OSPaneBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let pane: OSPane

    public init(_ pane: OSPane) { self.pane = pane }

    public var body: some View {
        ZStack {
            if !reduceTransparency, pane != .topbar { WindowBlur() }
            Rectangle().fill(pane.tint(reduceTransparency: reduceTransparency))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private struct WindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// Item of the sidebar. The selected one is blue: it is the selection of the window.
public struct OSNavItem: View {
    @State private var hover = false
    let title: String
    let symbol: OSSymbol
    let selected: Bool
    let shortcut: String?
    let warnings: Int
    let warningsLabel: String
    let action: () -> Void

    /// `shortcut` is only shown, for example "⌘1". `warnings` counts what needs the user, and `warningsLabel` says it in words.
    public init(_ title: String, symbol: OSSymbol, selected: Bool, shortcut: String? = nil, warnings: Int = 0, warningsLabel: String = "", action: @escaping () -> Void) {
        (self.title, self.symbol, self.selected, self.action) = (title, symbol, selected, action)
        (self.shortcut, self.warnings, self.warningsLabel) = (shortcut, warnings, warningsLabel)
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: OSRadius.md, style: .circular)
        Button(action: action) {
            HStack(spacing: OSSpace.space2) {
                OSIcon(symbol).frame(width: OSSize.iconLg)
                Text(title).lineLimit(1)
                Spacer(minLength: 0)
                if warnings > 0 { OSBadge("\(warnings)", tone: .warning).help(warningsLabel).accessibilityLabel(warningsLabel) }
                if let shortcut { Text(shortcut).osText(.monoBadge).foregroundStyle(selected ? OSColor.Focus.ink : OSColor.Neutral.mutedForeground).accessibilityHidden(true) }
            }
            .osText(.label, selected ? OSColor.Focus.ink : OSColor.Neutral.foreground)
            .padding(.horizontal, OSSpace.space2)
            .frame(height: OSSize.controlSm)
            .background(selected ? AnyShapeStyle(OSColor.Focus.wash) : hover ? AnyShapeStyle(OSColor.Neutral.secondary) : AnyShapeStyle(.clear), in: shape)
            .overlay { if selected { shape.strokeBorder(OSColor.Focus.border, lineWidth: OSSize.hairline) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .modifier(FocusRing(radius: OSRadius.md))
        .onHover { hover = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The sidebar of the main window: 220 wide, with its blur and its line at the right.
public struct OSSidebar<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space05) { content }
            .padding(OSSpace.space3)
            .frame(width: OSSize.sidebarWidth)
            .frame(maxHeight: .infinity, alignment: .top)
            .background { OSPaneBackground(.sidebar) }
            .overlay(alignment: .trailing) { Rectangle().fill(OSColor.Material.border).frame(width: OSSize.hairline).ignoresSafeArea() }
    }
}
