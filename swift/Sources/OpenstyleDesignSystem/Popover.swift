import AppKit
import SwiftUI

/// Where a floating panel goes: below its anchor, or above it when there is no room, and always inside the screen.
enum PanelPlace {
    static func frame(size: CGSize, anchor: CGRect, screen: CGRect, centered: Bool) -> CGRect {
        let below = anchor.minY - OSSpace.space1 - size.height
        let above = anchor.maxY + OSSpace.space1
        let y = below < screen.minY && above + size.height <= screen.maxY ? above : max(below, screen.minY)
        let x = centered ? anchor.midX - size.width / 2 : anchor.minX
        let edge = OSSpace.space2
        return CGRect(origin: CGPoint(x: max(screen.minX + edge, min(x, screen.maxX - edge - size.width)), y: y), size: size)
    }
}

private final class FloatingPanel: NSPanel {
    var takesKeyboard = false
    var onEscape: () -> Void = {}
    override var canBecomeKey: Bool { takesKeyboard }
    override func cancelOperation(_ sender: Any?) { onEscape() }
}

/// The first click does its action, also when another app is in front.
private final class PanelView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor final class PanelController {
    /// Room around the panel for its shadow.
    static let margin = OSSpace.space6

    // Unsafe only for deinit, which has no actor. All other code is on the main actor.
    private nonisolated(unsafe) var panel: FloatingPanel?
    private nonisolated(unsafe) var monitors: [Any] = []
    private nonisolated(unsafe) var focus: (any NSObjectProtocol)?
    private var host: PanelView?
    private var anchor: (() -> (rect: CGRect, screen: CGRect)?)?
    private var centered = false
    private var size = CGSize.zero
    private var onClose: (() -> Void)?

    deinit {
        monitors.forEach(NSEvent.removeMonitor)
        focus.map(NotificationCenter.default.removeObserver)
        // A window must go away on the main thread, also when the last reference goes away on another one.
        let panel = panel
        if Thread.isMainThread { MainActor.assumeIsolated { Self.remove(panel) } } else { DispatchQueue.main.async { Self.remove(panel) } }
    }

    private static func remove(_ panel: FloatingPanel?) {
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        panel.contentView = nil
        panel.onEscape = {}
    }

    var isOpen: Bool { panel != nil }

    func open(_ content: AnyView, takesKeyboard: Bool, centered: Bool, parent: NSWindow?, owner: NSWindow?, anchor: @escaping () -> (rect: CGRect, screen: CGRect)?, onClose: @escaping () -> Void) {
        close()
        (self.anchor, self.centered, self.onClose) = (anchor, centered, onClose)
        let panel = FloatingPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.takesKeyboard = takesKeyboard
        panel.onEscape = { [weak self] in self?.dismiss() }
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.hasShadow = false
        panel.backgroundColor = .clear
        panel.appearance = parent?.effectiveAppearance
        if parent == nil {
            panel.level = .popUpMenu
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        }
        let host = PanelView(rootView: framed(content))
        panel.contentView = host
        (self.panel, self.host) = (panel, host)
        size = host.fittingSize
        place()
        if let parent { parent.addChildWindow(panel, ordered: .above) }
        if takesKeyboard { panel.makeKeyAndOrderFront(nil) } else { panel.orderFrontRegardless() }

        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        let outside = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in MainActor.assumeIsolated { self?.dismiss() } }
        let inside = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self, weak owner] event in
            MainActor.assumeIsolated {
                // The control that opened the panel closes it by itself.
                guard let self, event.window !== self.panel, event.window !== owner || !self.isOnAnchor(event) else { return }
                self.dismiss()
            }
            return event
        }
        monitors = [outside, inside].compactMap(\.self)
        // A panel of its own that has the keyboard, for example the Ask Bubble, goes when another window gets the keyboard.
        if takesKeyboard, parent == nil {
            focus = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.dismiss() } }
        }
    }

    func update(_ content: AnyView) { host?.rootView = framed(content) }

    func close() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        focus.map(NotificationCenter.default.removeObserver)
        focus = nil
        Self.remove(panel)
        // The closures and the view hold the state of the screen.
        (panel, host, anchor, onClose) = (nil, nil, nil, nil)
    }

    private func dismiss() {
        guard isOpen else { return }
        let closed = onClose
        close()
        closed?()
    }

    private func isOnAnchor(_ event: NSEvent) -> Bool {
        guard let window = event.window, let rect = anchor?()?.rect else { return false }
        return rect.contains(window.convertPoint(toScreen: event.locationInWindow))
    }

    private func framed(_ content: AnyView) -> AnyView {
        // The content alone decides both sizes. A size that depends on the window changes the window, and the two then never come to rest.
        AnyView(content.fixedSize().padding(Self.margin).onGeometryChange(for: CGSize.self, of: \.size) { [weak self] size in
            guard let self, self.size != size else { return }
            self.size = size
            self.place()
        })
    }

    private func place() {
        guard let panel, let anchor = anchor?() else { return }
        let inner = CGRect(origin: .zero, size: size).insetBy(dx: Self.margin, dy: Self.margin)
        panel.setFrame(PanelPlace.frame(size: inner.size, anchor: anchor.rect, screen: anchor.screen, centered: centered).insetBy(dx: -Self.margin, dy: -Self.margin), display: true)
    }
}

/// The panel below the icon of the menu bar. It never takes the keyboard, so the app that the user dictates into keeps it.
/// For that reason Escape does not reach it: the app calls `close()` from its global key listener.
@MainActor public final class OSTrayPanel {
    private let controller = PanelController()
    private let content: () -> AnyView
    private let onVisible: (Bool) -> Void

    /// `onVisible` tells when the panel opens and closes, for example to start and stop a refresh.
    public init(onVisible: @escaping (Bool) -> Void = { _ in }, @ViewBuilder content: @escaping () -> some View) {
        self.onVisible = onVisible
        self.content = { AnyView(OSTrayContent(content: content)) }
    }

    public var isOpen: Bool { controller.isOpen }

    /// Call it from the action of the status item.
    public func toggle(from button: NSStatusBarButton) {
        if isOpen { return close() }
        controller.open(content(), takesKeyboard: false, centered: true, parent: nil, owner: button.window, anchor: { [weak button] in
            guard let button, let window = button.window, let screen = window.screen ?? NSScreen.main else { return nil }
            return (window.convertToScreen(button.convert(button.bounds, to: nil)), screen.visibleFrame)
        }, onClose: { [onVisible] in onVisible(false) })
        onVisible(true)
    }

    public func close() {
        guard isOpen else { return }
        controller.close()
        onVisible(false)
    }
}

/// The surface of the tray panel, 320 wide. OSTrayPanel draws it. Use it alone only for a preview or a test.
public struct OSTrayContent<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space3) { content }
            .padding(OSSpace.space3)
            .frame(width: OSGeometry.trayWidth)
            .modifier(FloatingSurface(radius: OSRadius.lg))
            .accessibilityElement(children: .contain)
    }
}

public extension View {
    /// A panel below this control. Escape or a click outside closes it. It replaces the popover of the system.
    /// It is as wide as its content and does not wrap a text by itself: give a long text a width.
    func osPopover(isPresented: Binding<Bool>, @ViewBuilder content: () -> some View) -> some View {
        background(PopoverAnchor(shown: isPresented, content: AnyView(OSPopoverContent(content: content))))
    }
}

/// The surface of a popover. `.osPopover` draws it. Use it alone only for a preview or a test.
public struct OSPopoverContent<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content
            .padding(OSSpace.space2)
            .frame(minWidth: OSGeometry.popoverMinWidth, alignment: .leading)
            .osFloating()
            .accessibilityElement(children: .contain)
    }
}

private struct PopoverAnchor: NSViewRepresentable {
    @Binding var shown: Bool
    let content: AnyView

    /// SwiftUI can ask for the popover before the control is in a window. Then it opens a moment later, when the control has its place.
    final class Anchor: NSView {
        var onWindow: (@MainActor () -> Void)?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil, let open = onWindow else { return }
            onWindow = nil
            RunLoop.main.perform(inModes: [.common]) { MainActor.assumeIsolated { open() } }
        }
    }

    func makeNSView(context: Context) -> Anchor { Anchor() }
    func makeCoordinator() -> PanelController { PanelController() }

    func updateNSView(_ view: Anchor, context: Context) {
        let controller = context.coordinator
        view.onWindow = nil
        switch (shown, controller.isOpen) {
        case (true, true): controller.update(content)
        case (false, true): controller.close()
        case (false, false): break
        case (true, false):
            if view.window != nil { return open(controller, at: view) }
            view.onWindow = { [weak view, weak controller] in
                guard let view, let controller, view.window != nil, shown, !controller.isOpen else { return }
                open(controller, at: view)
            }
        }
    }

    private func open(_ controller: PanelController, at view: NSView) {
        guard let window = view.window else { return }
        controller.open(content, takesKeyboard: true, centered: false, parent: window, owner: window, anchor: { [weak view] in
            guard let view, let window = view.window, let screen = window.screen ?? NSScreen.main else { return nil }
            return (window.convertToScreen(view.convert(view.bounds, to: nil)), screen.visibleFrame)
        }, onClose: { shown = false })
    }

    static func dismantleNSView(_ view: Anchor, coordinator: PanelController) { coordinator.close() }
}
