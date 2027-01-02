import AppKit
@testable import OpenstyleDesignSystem
import SwiftUI
import Testing

// MARK: Hotkey

@Test(arguments: ["Control+Alt+Space", "Fn", "Command", "RightCommand", "MouseButton4", "Control+Shift+F5", "Shift+Right", "Command+MouseButton5"])
func hotkeyTextGoesInAndOut(_ text: String) {
    #expect(OSHotkey(accelerator: text)?.accelerator == text)
}

@Test func hotkeyReadsTheOldForms() {
    #expect(OSHotkey(accelerator: "CommandOrControl+Shift+D")?.accelerator == "Command+Shift+D")
    #expect(OSHotkey(accelerator: "Shift + Control + D")?.accelerator == "Control+Shift+D")
    #expect(OSHotkey(accelerator: "Control+Alt+Space")?.caps == ["⌃", "⌥", "Space"])
    #expect(OSHotkey(accelerator: "RightOption")?.caps == ["Right ⌥"])
    // A plain key would block typing, and an unknown modifier must not change the shortcut in silence.
    for bad in ["", "A", "Space", "Right", "Hyper+A"] { #expect(OSHotkey(accelerator: bad) == nil, "\(bad)") }
}

@MainActor private func key(_ type: NSEvent.EventType, _ code: UInt16, _ flags: NSEvent.ModifierFlags = []) -> NSEvent {
    NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil, characters: "x", charactersIgnoringModifiers: "x", isARepeat: false, keyCode: code)!
}

@MainActor private func record(taken: Bool = false, _ events: [NSEvent]) -> (saved: String?, capture: HotkeyCapture) {
    let capture = HotkeyCapture()
    var saved: String?
    capture.start(isTaken: { _ in taken }, save: { saved = $0.accelerator })
    events.forEach(capture.take)
    defer { capture.stop() }
    return (saved, capture)
}

@MainActor @Test func recorderSavesOnTheFirstRelease() {
    #expect(record([key(.flagsChanged, 59, .control), key(.keyDown, 49, .control), key(.keyUp, 49, .control)]).saved == "Control+Space")
    #expect(record([key(.flagsChanged, 63, .function), key(.flagsChanged, 63)]).saved == "Fn")
    // The right key alone is another shortcut than the left one, but not in a chord.
    #expect(record([key(.flagsChanged, 54, .command), key(.flagsChanged, 54)]).saved == "RightCommand")
    #expect(record([key(.flagsChanged, 55, .command), key(.flagsChanged, 55)]).saved == "Command")
    #expect(record([key(.flagsChanged, 54, .command), key(.flagsChanged, 56, [.command, .shift]), key(.flagsChanged, 56, .command)]).saved == "Command+Shift")
    // macOS sets the Fn flag for an arrow. The user did not press Fn.
    #expect(record([key(.flagsChanged, 56, .shift), key(.keyDown, 124, [.shift, .function]), key(.keyUp, 124, .shift)]).saved == "Shift+Right")
}

@MainActor @Test func recorderRefusesWithWords() {
    let plain = record([key(.keyDown, 0), key(.keyUp, 0)])
    #expect(plain.saved == nil && plain.capture.problem == .needsModifier && !plain.capture.recording)
    let taken = record(taken: true, [key(.flagsChanged, 59, .control), key(.flagsChanged, 59)])
    #expect(taken.saved == nil && taken.capture.problem == .taken)
    let escape = record([key(.flagsChanged, 59, .control), key(.keyDown, 53, .control)])
    #expect(escape.saved == nil && escape.capture.problem == nil && !escape.capture.recording)
}

/// Stands for the view model of a screen.
private final class Screen { var calls = 0 }

@MainActor @Test func recorderKeepsNothingAfterStop() {
    let capture = HotkeyCapture()
    weak var weakScreen: Screen?
    do {
        let screen = Screen()
        weakScreen = screen
        capture.start(isTaken: { _ in screen.calls += 1; return false }, save: { _ in screen.calls += 1 })
        #expect(weakScreen != nil)
    }
    #expect(weakScreen != nil, "the recorder holds it while it records")
    capture.stop()
    #expect(weakScreen == nil)
}

@MainActor @Test func recorderGoesAwayWhileItRecords() {
    weak var weakCapture: HotkeyCapture?
    weak var weakScreen: Screen?
    autoreleasepool {
        let screen = Screen(), capture = HotkeyCapture()
        (weakCapture, weakScreen) = (capture, screen)
        capture.start(isTaken: { _ in false }, save: { _ in screen.calls += 1 })
    }
    #expect(weakCapture == nil && weakScreen == nil)
}

// MARK: Panels

@MainActor private func openPanel(_ controller: PanelController, on window: NSWindow, holding screen: Screen) {
    let anchor = (rect: CGRect(x: -3000, y: -3000, width: 80, height: 32), screen: CGRect(x: -4000, y: -4000, width: 2000, height: 2000))
    let content = AnyView(Text("a").onTapGesture { screen.calls += 1 })
    controller.open(content, takesKeyboard: false, centered: false, parent: window, owner: window, anchor: { screen.calls += 1; return anchor }, onClose: { screen.calls += 1 })
}

@MainActor private func farWindow() -> NSWindow {
    let window = NSWindow(contentRect: CGRect(x: -3000, y: -3000, width: 100, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    return window
}

/// AppKit and SwiftUI let go of a view a moment later.
@MainActor private func waitUntil(_ done: () -> Bool) {
    for _ in 0 ..< 40 where !done() { autoreleasepool { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05)) } }
}

@MainActor @Test func panelKeepsNothingAfterClose() {
    let controller = PanelController(), window = farWindow()
    weak var weakScreen: Screen?
    autoreleasepool {
        let screen = Screen()
        weakScreen = screen
        openPanel(controller, on: window, holding: screen)
    }
    #expect(weakScreen != nil, "the panel holds it while it is open")
    autoreleasepool { controller.close() }
    waitUntil { weakScreen == nil }
    #expect(weakScreen == nil && !controller.isOpen)
}

@MainActor @Test func panelGoesAwayWithItsOwner() {
    let window = farWindow()
    weak var weakController: PanelController?
    weak var weakScreen: Screen?
    autoreleasepool {
        let controller = PanelController(), screen = Screen()
        (weakController, weakScreen) = (controller, screen)
        openPanel(controller, on: window, holding: screen)
        #expect(window.childWindows?.count == 1)
    }
    waitUntil { weakController == nil && weakScreen == nil }
    #expect(weakController == nil && weakScreen == nil)
    #expect(window.childWindows?.isEmpty != false)
}

@MainActor @Test func filePanelChoosesFilesOrFolders() throws {
    let folders = try OSFilePanel.openPanel(message: "", extensions: [], several: false, folders: true)
    #expect(folders.canChooseDirectories && !folders.canChooseFiles)
    let files = try OSFilePanel.openPanel(message: "", extensions: ["wav", "m4a"], several: true, folders: false)
    #expect(files.canChooseFiles && !files.canChooseDirectories && files.allowsMultipleSelection)
    #expect(files.allowedContentTypes.count == 2)
}

@MainActor @Test func filePanelRefusesInsteadOfAcceptingEachFile() {
    for bad in ["", ".wav", "a/b", "wav "] {
        #expect(throws: OSFilePanel.Refused.badExtension(bad)) { try OSFilePanel.openPanel(message: "", extensions: ["m4a", bad], several: false, folders: false) }
    }
    #expect(throws: OSFilePanel.Refused.extensionsWithFolders) { try OSFilePanel.openPanel(message: "", extensions: ["wav"], several: false, folders: true) }
}

@Test func panelStaysInTheScreen() {
    let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let size = CGSize(width: 320, height: 400)
    let tray = PanelPlace.frame(size: size, anchor: CGRect(x: 980, y: 800, width: 20, height: 24), screen: screen, centered: true)
    #expect(tray.maxX == 992 && tray.maxY == 796)
    let below = PanelPlace.frame(size: size, anchor: CGRect(x: 100, y: 600, width: 80, height: 32), screen: screen, centered: false)
    #expect(below.minX == 100 && below.maxY == 596)
    let above = PanelPlace.frame(size: size, anchor: CGRect(x: 100, y: 100, width: 80, height: 32), screen: screen, centered: false)
    #expect(above.minY == 136)
    let tall = PanelPlace.frame(size: CGSize(width: 320, height: 700), anchor: CGRect(x: 100, y: 300, width: 80, height: 32), screen: screen, centered: false)
    #expect(tall.minY == 0)
}

@MainActor @Test func panelOpensUpdatesAndCloses() {
    let controller = PanelController()
    var closed = 0
    let anchor = (rect: CGRect(x: -3000, y: -3000, width: 80, height: 32), screen: CGRect(x: -4000, y: -4000, width: 2000, height: 2000))
    let window = NSWindow(contentRect: CGRect(x: -3000, y: -3000, width: 100, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    controller.open(AnyView(Text("a").frame(width: 200, height: 40)), takesKeyboard: false, centered: false, parent: window, owner: window, anchor: { anchor }, onClose: { closed += 1 })
    #expect(controller.isOpen && window.childWindows?.count == 1)
    #expect(window.childWindows?.first?.canBecomeKey == false)
    controller.update(AnyView(Text("b").frame(width: 200, height: 120)))
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
    #expect(window.childWindows?.first?.frame.height == 120 + PanelController.margin * 2)
    window.childWindows?.first?.cancelOperation(nil)
    #expect(!controller.isOpen && closed == 1 && window.childWindows?.isEmpty != false)
}

/// The sizes that a panel takes. After 30 it gets no place, so a panel that never comes to rest fails the test and does not block it.
@MainActor private func panelSizes(_ contents: [AnyView]) -> (places: Int, sizes: [CGSize]) {
    let controller = PanelController(), window = farWindow()
    let anchor = (rect: CGRect(x: -3000, y: -3000, width: 80, height: 32), screen: CGRect(x: -4000, y: -4000, width: 2000, height: 2000))
    var places = 0, sizes: [CGSize] = []
    for (index, content) in contents.enumerated() {
        if index == 0 {
            controller.open(content, takesKeyboard: false, centered: false, parent: window, owner: window, anchor: { places += 1; return places > 30 ? nil : anchor }, onClose: {})
        } else { controller.update(content) }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
        let frame = window.childWindows?.first?.frame.size ?? .zero
        sizes.append(CGSize(width: frame.width - PanelController.margin * 2, height: frame.height - PanelController.margin * 2))
    }
    controller.close()
    return (places, sizes)
}

@MainActor @Test func popoverFollowsTheWidthOfItsContent() {
    func rows(_ name: String) -> AnyView { AnyView(OSPopoverContent { VStack(spacing: 0) { Text(name).fixedSize().frame(maxWidth: .infinity); Color.clear.frame(height: 20) } }) }
    let (places, sizes) = panelSizes([rows("a"), rows(String(repeating: "wide ", count: 12)), rows("a")])
    #expect(places < 15 && sizes[0].width == OSGeometry.popoverMinWidth && sizes[1].width > sizes[0].width && sizes[2] == sizes[0], "\(places) places, \(sizes)")
}

@MainActor private final class Counter { var count = 0 }

/// The loop came only through `.osPopover`, not through the controller alone.
/// It shows a panel that takes the keyboard for a moment, so it runs only in CI.
@MainActor @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] != nil)) func tagEditorInAPopoverComesToRest() {
    final class Model: ObservableObject { @Published var shown = false }
    struct Host: View {
        @ObservedObject var model: Model
        var body: some View { Text("a").frame(width: 80, height: 32).osPopover(isPresented: $model.shown) { tagEditor } }
        var tagEditor: some View { OSTagEditor(tags: ["a"], text: .constant(""), suggestions: ["budget", "hiring"], texts: .init(add: "Add a tag", suggestions: "Existing tags", remove: { "Remove \($0)" }), onAdd: { _ in }, onRemove: { _ in }) }
    }
    let model = Model()
    let window = NSWindow(contentRect: CGRect(x: 200, y: 400, width: 100, height: 50), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: Host(model: model))
    window.orderFrontRegardless()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    // After 30 changes of its size the popover closes, so an endless loop fails the test and does not block it.
    let changes = Counter()
    let observer = NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: nil, queue: nil) { [weak window] note in
        nonisolated(unsafe) let object = note.object
        MainActor.assumeIsolated {
            guard let panel = object as? NSWindow, let window, panel.parent === window else { return }
            changes.count += 1
            if changes.count == 30 { panel.cancelOperation(nil) }
        }
    }
    defer { NotificationCenter.default.removeObserver(observer) }
    model.shown = true
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
    #expect(changes.count < 3)
    #expect(window.childWindows?.first?.frame.width == OSGeometry.tagEditorWidth + (OSSpace.space2 + PanelController.margin) * 2)
    model.shown = false
    waitUntil { window.childWindows?.isEmpty != false }
    window.orderOut(nil)
}

/// It shows a panel that takes the keyboard for a moment, so it runs only in CI.
@MainActor @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] != nil)) func popoverFollowsItsBinding() {
    final class Model: ObservableObject { @Published var shown = false }
    struct Host: View {
        @ObservedObject var model: Model
        var body: some View { Text("a").frame(width: 80, height: 32).osPopover(isPresented: $model.shown) { Text("b") } }
    }
    let model = Model()
    let window = NSWindow(contentRect: CGRect(x: 200, y: 400, width: 100, height: 50), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: Host(model: model))
    window.orderFrontRegardless()
    let wait = { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3)) }
    wait()
    #expect(window.childWindows?.isEmpty != false)
    model.shown = true
    wait()
    #expect(window.childWindows?.count == 1)
    window.childWindows?.first?.cancelOperation(nil)
    #expect(!model.shown)
    wait()
    #expect(window.childWindows?.isEmpty != false)
    window.orderOut(nil)
}

/// It shows a panel that takes the keyboard for a moment, so it runs only in CI.
@MainActor @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] != nil)) func popoverOpensWithItsScreen() {
    final class Model: ObservableObject { @Published var onScreen = true }
    struct Host: View {
        @ObservedObject var model: Model
        var body: some View {
            ZStack(alignment: .topLeading) {
                Color.clear
                if model.onScreen { Text("a").frame(width: 80, height: 32).osPopover(isPresented: .constant(true)) { Text("b") } }
            }
        }
    }
    let model = Model()
    let window = NSWindow(contentRect: CGRect(x: 200, y: 400, width: 100, height: 50), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: Host(model: model))
    window.orderFrontRegardless()
    waitUntil { window.childWindows?.isEmpty == false }
    let panel = window.childWindows?.first?.frame.insetBy(dx: PanelController.margin, dy: PanelController.margin)
    #expect(panel?.minX == window.frame.minX && panel?.maxY == window.frame.maxY - 32 - OSSpace.space1, "it is below its control")
    model.onScreen = false
    waitUntil { window.childWindows?.isEmpty != false }
    #expect(window.childWindows?.isEmpty != false, "it goes away with its control")
    window.orderOut(nil)
}

@MainActor @Test func aJobCardIsAsWideAsItsPageInEachState() {
    let cards = [OSJobCard("Transcribing", progress: 0.4, cancel: "Cancel") {}, OSJobCard("Waits", waits: true, cancel: "Cancel") {}, OSJobCard("Cancelling", cancel: "Cancel", canCancel: false) {}]
    #expect(cards.map { NSHostingController(rootView: $0).sizeThatFits(in: CGSize(width: 600, height: 200)).width } == [600, 600, 600])
}

// MARK: Voice Pill

@Test func deliveredClosesFromTheOutsideThenDrawsTheCheck() {
    #expect((0 ..< 10).allSatisfy { PillMotion.barScale($0, delivered: 0) == 1 })
    #expect(PillMotion.barScale(0, delivered: 0.06) < PillMotion.barScale(4, delivered: 0.06))
    #expect(PillMotion.barScale(0, delivered: 0.06) == PillMotion.barScale(9, delivered: 0.06))
    #expect((0 ..< 10).allSatisfy { PillMotion.barScale($0, delivered: 0.183) == 0 })
    #expect(PillMotion.check(0.09) == 0 && PillMotion.check(0.241) == 1)
    // The check stays 320 ms, and only then the capsule leaves.
    #expect(PillMotion.body(.delivered, 0.55, arrives: false, reduceMotion: false) == .still)
    #expect(PillMotion.body(.delivered, 0.67, arrives: false, reduceMotion: false).opacity < 0.001)
    #expect(abs(PillMotion.length(.delivered) - 0.67) < 0.001)
}

@Test func handoverHasStillnessBeforeTheSweep() {
    #expect(PillMotion.settle(1, 0) == 1 && PillMotion.settle(1, 0.18) == 0)
    #expect(PillMotion.sweep(3, 0.29) == nil && PillMotion.sweep(3, 0.31) != nil)
    let passes = (0 ..< 200).compactMap { PillMotion.sweep(5, 0.3 + Double($0) / 100) }
    #expect(passes.max()! > 0.7 && passes.max()! <= 0.72 && passes.min()! < 0.01)
}

@Test func leavingIsFasterThanArriving() {
    #expect(PillMotion.length(.cancelled) < PillMotion.length(.listening))
    #expect(PillMotion.body(.listening, 0, arrives: true, reduceMotion: false).scale == 0.88)
    #expect(PillMotion.body(.listening, 0.26, arrives: true, reduceMotion: false) == .still)
    #expect(PillMotion.barOpacity(9, arriving: 0.05) > PillMotion.barOpacity(0, arriving: 0.05))
}

@Test func reduceMotionOnlyFades() {
    for phase in [OSVoicePillPhase.listening, .delivered, .cancelled, .quiet, .failed(title: "", message: "")] {
        for step in 0 ... 20 {
            let body = PillMotion.body(phase, Double(step) / 20, arrives: true, reduceMotion: true)
            #expect(body.scale == 1 && body.drop == 0)
            #expect(PillMotion.card(Double(step) / 20, reduceMotion: true).scale == 1)
        }
    }
}

@MainActor @Test func thePillEndsOnceAndNotBeforeTheCheck() async throws {
    let texts = OSVoicePill.Texts(listening: "", silent: "", transcribing: "", delivered: "", cancel: "", dismiss: "", retry: "")
    let start = Date.now
    var ends: [Double] = []
    let host = NSHostingView(rootView: OSVoicePill(phase: .delivered, texts: texts, onCancel: {}, onEnd: { ends.append(Date.now.timeIntervalSince(start)) }))
    let window = NSWindow(contentRect: CGRect(x: -3000, y: -3000, width: 300, height: 100), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.orderFrontRegardless()
    // Other tests use the main thread too, so on a slow machine the end comes late. Then wait more, to find a second end.
    for _ in 0 ..< 150 where ends.isEmpty { try await Task.sleep(for: .seconds(0.1)) }
    try await Task.sleep(for: .seconds(1))
    window.orderOut(nil)
    #expect(ends.count == 1 && ends[0] >= 0.56, "\(ends)")
}

// MARK: Lists

@Test func choiceListSearchIgnoresAccents() {
    let options = [(value: "pt", title: "Português"), (value: "en", title: "English"), (value: "fr", title: "Français")]
    #expect(OSChoiceList.matches(options, "portugues").map(\.value) == ["pt"])
    #expect(OSChoiceList.matches(options, "  ").count == 3)
    #expect(OSChoiceList.matches(options, "zz").isEmpty)
}

@Test func calendarStartsOnTheRightDay() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Sao_Paulo"))
    let month = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31)))
    calendar.firstWeekday = 1 // 1 December 2026 is a Tuesday.
    #expect(OSCalendar.days(of: month, calendar).prefix { $0 == nil }.count == 2)
    calendar.firstWeekday = 2
    #expect(OSCalendar.days(of: month, calendar).prefix { $0 == nil }.count == 1)
    #expect(OSCalendar.days(of: month, calendar).compactMap(\.self).count == 31)
}

@Test func heatmapLevels() {
    #expect([0, 1, 25, 26, 100].map { OSHeatmap.level($0, max: 100) } == [0, 1, 1, 2, 4])
    #expect(OSHeatmap.level(0, max: 0) == 0)
}

// MARK: Menu bar

@MainActor private func pixels(_ state: OSMark.MenuBarState, scale: Int = 1) throws -> NSBitmapImageRep {
    let side = 18 * scale
    let bitmap = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    bitmap.size = NSSize(width: 18, height: 18)
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    OSMark.menuBarImage(state).draw(in: NSRect(x: 0, y: 0, width: 18, height: 18))
    return bitmap
}

@MainActor @Test(arguments: OSMark.MenuBarState.allCases) func menuBarImageIsATemplateExceptWhenItRecords(_ state: OSMark.MenuBarState) throws {
    let image = OSMark.menuBarImage(state)
    #expect(image.size == NSSize(width: 18, height: 18))
    #expect(image.isTemplate == (state != .recording))
    // The center bar is solid in each state. Only the live state has a color.
    let ink = try #require(pixels(state, scale: 2).colorAt(x: 18, y: 18))
    #expect(ink.alphaComponent > 0.9)
    #expect((ink.redComponent - ink.blueComponent > 0.3) == (state == .recording))
}

@MainActor @Test func menuBarMarkIsFiveSharpBarsWithTheHighestInTheCenter() throws {
    #expect(OSMark.menuBarImage().isTemplate)
    let bitmap = try pixels(.idle)
    // On a 1x display the middle row is only full or empty pixels.
    let row = (0 ..< 18).map { bitmap.colorAt(x: $0, y: 9)?.alphaComponent ?? 0 }
    #expect(row.map { $0 > 0.99 ? "#" : $0 < 0.01 ? "." : "?" }.joined() == "..##.##.##.##.##..")
    let heights = [2, 5, 8, 11, 14].map { x in (0 ..< 18).filter { (bitmap.colorAt(x: x, y: $0)?.alphaComponent ?? 0) > 0.3 }.count }
    #expect(heights == [6, 10, 14, 10, 6])
}

@MainActor @Test func menuBarStatesHaveDifferentShapes() throws {
    let shapes = try [OSMark.MenuBarState.idle, .busy, .update].map { state in
        let bitmap = try pixels(state)
        return (0 ..< 324).map { (bitmap.colorAt(x: $0 % 18, y: $0 / 18)?.alphaComponent ?? 0) > 0.5 }
    }
    #expect(Set(shapes).count == 3)
}

// MARK: VoiceOver

/// The names of the buttons that VoiceOver finds in a view, without the pointer.
@MainActor private func voiceOverButtons(_ view: some View) -> [String] { voiceOverNames(view) { $0 == .button } }

/// The names of all elements that VoiceOver finds.
@MainActor private func voiceOverElements(_ view: some View) -> [String] { voiceOverNames(view) { _ in true }.filter { !$0.isEmpty } }

@MainActor private func voiceOverNames(_ view: some View, _ wanted: (NSAccessibility.Role?) -> Bool) -> [String] {
    // SwiftUI makes its elements only for an app that VoiceOver looks at.
    NSApplication.shared.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    let host = NSHostingView(rootView: view.frame(width: 400))
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    // The elements of SwiftUI have the methods, but they do not declare the protocol.
    func names(_ element: AnyObject) -> [String] {
        // A menu has its name in the title.
        let texts = ["accessibilityLabel", "accessibilityTitle"].map { name -> String in
            let name = Selector((name))
            let text = element.responds(to: name) ? element.perform(name)?.takeUnretainedValue() : nil
            return (text as? NSAttributedString)?.string ?? text as? String ?? ""
        }
        let own = wanted(element.accessibilityRole?() ?? nil) ? [texts.first { !$0.isEmpty } ?? ""] : []
        return own + ((element.accessibilityChildren?() ?? nil) ?? []).flatMap { names($0 as AnyObject) }
    }
    return names(host)
}

@MainActor @Test func voiceOverFindsTheActionsOfARowWithoutThePointer() {
    #expect(voiceOverButtons(OSRow("Termo") { EmptyView() } trailing: { OSRowActions { OSIconButton("Editar", symbol: .edit) {}; OSIconButton("Excluir", symbol: .trash) {} } }) == ["Editar", "Excluir"])
    #expect(voiceOverButtons(OSEntryCard(time: "10:24", text: "Texto", actions: { OSCopyButton("Copiar", done: "Copiado") {} })) == ["Copiar"])
}

@MainActor @Test func voiceOverFindsTheCancelOfThePillOnlyWhileItCanCancel() {
    let texts = OSVoicePill.Texts(listening: "Gravando", silent: "", transcribing: "Transcrevendo", delivered: "Pronto", cancel: "Cancelar", dismiss: "", retry: "")
    for (phase, found) in [(OSVoicePillPhase.listening, ["Cancelar"]), (.transcribing, ["Cancelar"]), (.delivered, [])] {
        #expect(voiceOverButtons(OSVoicePill(phase: phase, texts: texts, onCancel: {}, onEnd: {})) == found, "\(phase)")
    }
}

// MARK: Page below a modal

final class KeyWindow: NSWindow { override var canBecomeKey: Bool { true } }

@MainActor private func views<V: NSView>(_ type: V.Type, in view: NSView) -> [V] { ((view as? V).map { [$0] } ?? []) + view.subviews.flatMap { views(type, in: $0) } }

@MainActor @Test func aModalBlocksThePageButKeepsItsScrollBar() throws {
    var width: CGFloat = 0, pressed = 0
    func page(_ shown: Bool) -> some View {
        OSPage {
            VStack {
                OSTextField("Below", text: .constant("below"))
                OSButton("Below") { pressed += 1 }.keyboardShortcut("j")
                Color.clear.frame(height: 3000)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .osModal(isPresented: .constant(shown)) { OSTextField("Above", text: .constant("above")) }
        .frame(width: 600, height: 400)
    }
    let host = NSHostingView(rootView: page(false))
    let window = KeyWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: .titled, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.makeKeyAndOrderFront(nil)
    defer { window.orderOut(nil) }
    let key = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: "j", charactersIgnoringModifiers: "j", isARepeat: false, keyCode: 38))
    func settle() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.8)) }

    settle()
    let scroll = try #require(views(NSScrollView.self, in: host).first)
    #expect(scroll.hasVerticalScroller)
    let before = width
    _ = window.performKeyEquivalent(with: key)
    #expect(pressed == 1)

    host.rootView = page(true)
    settle()
    #expect(scroll.hasVerticalScroller)
    #expect(width == before)
    _ = window.performKeyEquivalent(with: key)
    #expect(pressed == 1, "the page below is blocked")
    let fields = views(NSTextField.self, in: host)
    #expect(fields.first { $0.stringValue == "below" }?.isEnabled == false)
    #expect(fields.first { $0.stringValue == "above" }?.isEnabled == true)
}

// MARK: Fields

private struct FocusedField<Field: View>: View {
    @FocusState private var focused: Bool
    let field: Field
    var body: some View { field.focused($focused).onAppear { focused = true }.frame(width: 300, height: 100) }
}

/// The text view of AppKit that has the focus in a field.
@MainActor private func editor(of field: some View, in window: KeyWindow) throws -> NSTextView {
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: FocusedField(field: field))
    window.makeKeyAndOrderFront(nil)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
    return try #require(window.firstResponder as? NSTextView)
}

@MainActor @Test(arguments: ["text", "secure", "search", "area", "code"]) func theCursorAndTheSelectionAreBlue(_ kind: String) throws {
    let text = Binding.constant("abc")
    let field: AnyView = switch kind {
    case "text": AnyView(OSTextField("a", text: text))
    case "secure": AnyView(OSTextField("a", text: text, secure: true))
    case "search": AnyView(OSSearchField("a", text: text, clearLabel: "b"))
    default: AnyView(OSTextArea("a", text: text, code: kind == "code"))
    }
    let window = KeyWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 100), styleMask: .titled, backing: .buffered, defer: false)
    defer { window.orderOut(nil) }
    let editor = try editor(of: field, in: window)
    for name in [NSAppearance.Name.aqua, .darkAqua] {
        var cursor: NSColor?, selection: NSColor?
        NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
            cursor = editor.insertionPointColor.usingColorSpace(.sRGB)
            selection = (editor.selectedTextAttributes[.backgroundColor] as? NSColor)?.usingColorSpace(.sRGB)
        }
        for color in [cursor, selection] {
            let color = try #require(color)
            #expect(color.blueComponent > color.redComponent + 0.1, "\(kind) \(name.rawValue) \(color)")
        }
    }
    if kind == "code" { #expect(!editor.isAutomaticQuoteSubstitutionEnabled && !editor.isAutomaticDashSubstitutionEnabled) }
}

@Test func aSliderWithStepsGivesOnlyWholeSteps() {
    #expect(OSSlider.snap(7.4, in: 0 ... 61, step: 1) == 7)
    #expect(OSSlider.snap(7.6, in: 0 ... 61, step: 1) == 8)
    #expect(OSSlider.snap(9.9, in: 0 ... 10, step: 4) == 8)
    #expect(OSSlider.snap(10, in: 1 ... 10, step: 4) == 9)
    #expect(OSSlider.snap(7.4, in: 0 ... 61, step: nil) == 7.4)
}

/// The menu of macOS opens on the screen for a moment, so this runs only where nobody works.
@MainActor @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] != nil)) func aSelectShowsTheTitlesOfItsGroups() throws {
    let select = OSSelect("Model", selection: .constant("b"), groups: [("On this Mac", [("a", "Alpha"), ("b", "Beta")]), ("Cloud", [("c", "Gamma")])])
    let host = NSHostingView(rootView: select.frame(width: 300, height: 60))
    let window = KeyWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 60), styleMask: .titled, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.makeKeyAndOrderFront(nil)
    defer { window.orderOut(nil) }
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    var titles: [String] = [], on: [String] = []
    let token = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { note in
        nonisolated(unsafe) let menu = note.object as? NSMenu
        MainActor.assumeIsolated {
            titles = menu?.items.map(\.title) ?? []
            on = menu?.items.filter { $0.state == .on }.map(\.title) ?? []
        }
    }
    defer { NotificationCenter.default.removeObserver(token) }
    nonisolated(unsafe) var opened: NSMenu?
    let keep = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { opened = $0.object as? NSMenu }
    defer { NotificationCenter.default.removeObserver(keep) }
    // A menu holds the main thread until it closes, so a timer of its own mode closes it.
    let close = Timer(timeInterval: 0.2, repeats: true) { _ in MainActor.assumeIsolated { opened?.cancelTrackingWithoutAnimation() } }
    RunLoop.main.add(close, forMode: .common)
    RunLoop.main.add(close, forMode: .eventTracking)
    defer { close.invalidate() }
    let center = host.convert(NSPoint(x: 150, y: 30), to: nil)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = try #require(NSEvent.mouseEvent(with: type, location: center, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        window.sendEvent(event)
    }
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
    #expect(titles.filter { !$0.isEmpty } == ["On this Mac", "Alpha", "Beta", "Cloud", "Gamma"])
    #expect(on == ["Beta"])
}

// MARK: Meetings

private let capsuleTexts = OSMeetingCapsule.Texts(recording: "Recording", paused: "Paused", stopping: "Saving", pause: "Pause", resume: "Resume", stop: "Stop")

/// How many pixels of a view are coral, and how many are solid. It waits until the view is on the screen: a view that nobody sees has no coral too.
@MainActor private func coral(_ view: some View) async throws -> (coral: Int, solid: Int) {
    let host = NSHostingView(rootView: view)
    let size = host.fittingSize
    let window = NSWindow(contentRect: CGRect(x: -3000, y: -3000, width: size.width, height: size.height), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.orderFrontRegardless()
    defer { window.orderOut(nil) }
    var found = (coral: 0, solid: 0)
    for _ in 0 ..< 60 {
        // Not a run loop: it would hold the main queue, and SwiftUI can need it to show the view.
        try await Task.sleep(for: .seconds(0.25))
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        found = (0, 0)
        for x in 0 ..< image.pixelsWide { for y in 0 ..< image.pixelsHigh {
            guard let c = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.9 else { continue }
            found.solid += 1
            // Coral has almost the same green and blue. Amber has much less blue than green.
            if c.redComponent > 0.75, c.greenComponent < 0.62, abs(c.greenComponent - c.blueComponent) < 0.12 { found.coral += 1 }
        } }
        if found.solid * 2 > image.pixelsWide * image.pixelsHigh { break }
    }
    return found
}

@MainActor @Test func theMeetingCapsuleIsCoralOnlyWhileItRecords() async throws {
    func capsule(_ phase: OSMeetingPhase) -> some View { OSMeetingCapsule(phase: phase, seconds: 65, texts: capsuleTexts, onPause: {}, onResume: {}, onStop: {}, onEnd: {}) }
    for (phase, live) in [(OSMeetingPhase.recording, true), (.paused, false), (.stopping, false)] {
        let found = try await coral(capsule(phase))
        #expect(found.solid > 1000, "\(phase) is on the screen: \(found)")
        #expect(live ? found.coral > 20 : found.coral == 0, "\(phase): \(found)")
    }
}

@MainActor @Test func theMeetingCapsuleOffersWhatItCanDo() {
    func capsule(_ phase: OSMeetingPhase) -> some View { OSMeetingCapsule(phase: phase, seconds: 65, texts: capsuleTexts, onPause: {}, onResume: {}, onStop: {}, onEnd: {}) }
    #expect(voiceOverButtons(capsule(.recording)) == ["Pause", "Stop"])
    #expect(voiceOverButtons(capsule(.paused)) == ["Resume", "Stop"])
}

@MainActor @Test func theMeetingCapsuleEndsOnce() async throws {
    var ends = 0
    let host = NSHostingView(rootView: OSMeetingCapsule(phase: .ended, seconds: 65, texts: capsuleTexts, onPause: {}, onResume: {}, onStop: {}, onEnd: { ends += 1 }))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 40), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    for _ in 0 ..< 150 where ends == 0 { try await Task.sleep(for: .seconds(0.1)) }
    try await Task.sleep(for: .seconds(0.5))
    #expect(ends == 1)
}

@Test func theOlderFolderColorsAreOnlyForTheScreen() {
    // A color that the person chooses comes back.
    for color in OSFolderColor.allCases { #expect(OSFolderColor(saved: color.savedName) == color) }
    let shown: [String: OSFolderColor] = ["red": .plum, "orange": .ochre, "amber": .sand, "green": .sage, "teal": .sage, "blue": .slate, "violet": .plum, "pink": .sand]
    for (name, color) in shown { #expect(OSFolderColor(saved: name) == color, "\(name)") }
    // Three older names do not come back. For that reason a rename must not write savedName.
    #expect(shown.filter { $0.value.savedName != $0.key }.keys.sorted() == ["pink", "red", "teal"])
    #expect(OSFolderColor(saved: "coral") == nil)
}

@MainActor @Test func voiceOverFindsTheMenuOfAFolderWithoutThePointer() {
    let texts = OSFolderRow<OSMenuItem>.Texts(open: "Open Work", close: "Close Work", more: "Actions of Work")
    let row = OSFolderRow("Work", color: .slate, count: 4, selected: false, isOpen: .constant(false), texts: texts, action: {}) { OSMenuItem("Rename") {} }
    let found = voiceOverElements(row)
    for name in ["Open Work", "Actions of Work"] { #expect(found.contains(name), "\(found)") }
    #expect(found.contains { $0.contains("Work") && $0.contains("4") }, "\(found)")
}

@Test func aNameHasNoSpacesAroundItAndIsNeverEmpty() {
    #expect(OSNameField.clean("  Work \n") == "Work")
    #expect(OSNameField.clean(" \n ") == nil)
}

@Test func theColorsOfTheSpeakersStartAgain() {
    #expect(OSSpeaker.voice(1).ink == OSColor.Speaker.speaker1)
    #expect(OSSpeaker.voice(4).ink == OSColor.Speaker.speaker4)
    #expect(OSSpeaker.voice(5).ink == OSColor.Speaker.speaker1)
    #expect(OSSpeaker.voice(0).ink == OSColor.Speaker.speaker1)
}

@Test func thePlayerShowsItsSpeeds() {
    #expect(OSAudioPlayer.rates == [1, 1.25, 1.5, 2])
    let point = Locale.current.decimalSeparator ?? "."
    #expect(OSAudioPlayer.rates.map(OSAudioPlayer.title) == ["1×", "1\(point)25×", "1\(point)5×", "2×"])
}

@MainActor @Test func thePlayerSurvivesNoAudioAndBadTimes() {
    let texts = OSAudioPlayer.Texts(play: "Play", pause: "Pause", position: "Position", speed: "Speed")
    let bad = [Double.nan, .infinity, -.infinity, -1]
    for value in bad { #expect(player(value, 60).position == 0 && player(5, value).duration == 0 && player(5, value).position == 0, "\(value)") }
    // It draws them: before, Int(NaN) stopped the app.
    for value in bad { #expect(voiceOverButtons(player(value, value)).contains("Play"), "\(value)") }
    func player(_ position: Double, _ duration: Double) -> OSAudioPlayer { OSAudioPlayer(playing: false, position: position, duration: duration, rate: .constant(1), texts: texts, onToggle: {}, onSeek: { _ in }) }
    #expect(player(90, 60).position == 60)
    #expect(player(-1, 60).position == 0)
    #expect(player(5, -1).duration == 0)
    #expect(voiceOverButtons(player(0, 0)).contains("Play"))
}

@Test func proseForAppKitHasTheSameLineHeight() throws {
    let attributes = OSTextStyle.prose.attributes(OSColor.Neutral.foreground)
    let paragraph = try #require(attributes[.paragraphStyle] as? NSParagraphStyle)
    #expect(paragraph.minimumLineHeight == 26 && paragraph.maximumLineHeight == 26)
    #expect((attributes[.font] as? NSFont)?.pointSize == 16.5)
}

@Test func aDragSeeksOnceAtItsEnd() {
    var scrub = Scrub()
    scrub.begin()
    #expect(scrub.move(to: 10, duration: 60) == nil && scrub.move(to: 20, duration: 60) == nil)
    #expect(scrub.place == 20)
    #expect(scrub.end(duration: 60) == 20)
    #expect(scrub == Scrub())
    // A click that moves nothing.
    scrub.begin()
    #expect(scrub.end(duration: 60) == nil)
    // A key or VoiceOver has no drag.
    #expect(scrub.move(to: 30, duration: 60) == 30)
}

@Test func aSeekIsAlwaysInsideTheAudio() {
    // The audio becomes shorter during the drag.
    var scrub = Scrub()
    scrub.begin()
    _ = scrub.move(to: 50, duration: 60)
    scrub.resize(to: 30)
    #expect(scrub.place == 30)
    #expect(scrub.end(duration: 30) == 30)
    // It becomes shorter, and the person ends the drag before the view knows it.
    scrub.begin()
    _ = scrub.move(to: 50, duration: 60)
    #expect(scrub.end(duration: 30) == 30)
    // It is gone.
    scrub.begin()
    _ = scrub.move(to: 50, duration: 60)
    scrub.resize(to: 0)
    #expect(scrub.place == nil && scrub.end(duration: 0) == nil)
    #expect(scrub.move(to: 5, duration: 0) == nil)
    for value in [Double.nan, .infinity, -.infinity, -1] { #expect(scrub.move(to: value, duration: 60) == 0, "\(value)") }
}

@Test func aPartOfNothingIsZero() {
    #expect(Double.nan.inUnit == 0 && Double.infinity.inUnit == 1 && (-Double.infinity).inUnit == 0 && 0.4.inUnit == 0.4)
}

// MARK: Ask

private let cites = [OSCite(id: "S1", title: "Weekly plan", kind: "Transcript", time: "12:34"), OSCite(id: "s2", title: "Review", kind: "Summary"), OSCite(id: "S3", title: "Old", kind: "Transcript", time: "01:00", removed: true)]

/// Two sources of one kind are not the same mark, and the card has the number of its mark.
@Test func aSourceHasItsNumber() {
    let one = OSCite(id: "S4", title: "Weekly plan", kind: "Decision", number: 1), two = OSCite(id: "S7", title: "Review", kind: "Transcript", time: "1:05", number: 2)
    #expect([one.mark, two.mark] == ["1 · Decision", "2 · 1:05"])
    #expect([one.badge, two.badge] == ["1 · Decision", "2 · Transcript"])
    #expect([one, two].map { $0.label(of: "Open") } == ["Open: 1 · Decision, Weekly plan", "Open: 2 · Transcript 1:05, Review"])
    let text = String(AnswerMarkdown.blocks("On Friday [S4][S7].", cites: [one, two])[0].text.characters).replacingOccurrences(of: "\u{00A0}", with: " ")
    #expect(text.contains("1 · Decision") && text.contains("2 · 1:05"))
    let none = OSCite(id: "S1", title: "Weekly plan", kind: "Decision")
    #expect([none.mark, none.badge] == ["Decision", "Decision"])
}
private func plain(_ block: AnswerMarkdown.Block) -> String { String(block.text.characters).replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{2009}", with: "") }
private func links(_ block: AnswerMarkdown.Block) -> [String] { block.text.runs.compactMap { $0.link?.absoluteString } }

@Test func anAnswerHasItsBlocks() {
    let source = "# Plan\nFirst **bold** text.\n\n- one\n- two\n  - inside\n\n3. third\n4. fourth\n\n> said so\n\n```json\n{ \"a\": 1 }\n```\n\n---\n\n| A | B |\n|---|---|\n| 1 | **2** x |\n| 3 | 4 |"
    let blocks = AnswerMarkdown.blocks(source, cites: [])
    #expect(blocks.map(\.id) == Array(0 ..< blocks.count))
    #expect(blocks[0].kind == .heading(1) && plain(blocks[0]) == "Plan")
    #expect(plain(blocks[1]) == "First bold text.")
    #expect(blocks[2 ... 6].map(plain) == ["one", "two", "inside", "third", "fourth"])
    #expect(blocks[2 ... 6].map(\.marker) == ["•", "•", "•", "3.", "4."])
    #expect(blocks[2 ... 6].map(\.depth) == [1, 1, 2, 1, 1])
    #expect(blocks[7].quoted && plain(blocks[7]) == "said so")
    #expect(blocks[8].kind == .code && plain(blocks[8]) == "{ \"a\": 1 }")
    #expect(blocks[9].kind == .rule)
    guard case let .table(rows) = blocks[10].kind else { Issue.record("no table"); return }
    #expect(rows.map { $0.map { String($0.characters) } } == [["A", "B"], ["1", "2 x"], ["3", "4"]])
}

@Test func aMarkOpensItsSourceAndAnInventedOneGoesAway() {
    let block = AnswerMarkdown.blocks("It moves to Friday [S1], as agreed [s2]. Maybe [S9]. Gone [S3].", cites: cites)[0]
    #expect(plain(block) == "It moves to Friday 12:34 , as agreed Summary . Maybe. Gone 01:00 .")
    #expect(links(block) == ["openstyle-cite:S1", "openstyle-cite:S2"])
    #expect(AnswerMarkdown.cite(URL(string: "openstyle-cite:S1")!, in: cites)?.title == "Weekly plan")
    #expect(AnswerMarkdown.cite(URL(string: "openstyle-cite:S9")!, in: cites) == nil)
    // Code shows what is there.
    #expect(plain(AnswerMarkdown.blocks("Use `a[S1]` here", cites: cites)[0]) == "Use a[S1] here")
    #expect(plain(AnswerMarkdown.blocks("```\na[S1]\n```", cites: cites)[0]) == "a[S1]")
}

@Test func theTextOfAModelOpensOnlyThePagesOfTheWeb() {
    for bad in ["file:///etc/passwd", "javascript:alert(1)", "openstyle-cite:S1", "x-apple.systempreferences:a", "smb://host/a"] {
        #expect(links(AnswerMarkdown.blocks("[click](\(bad))", cites: cites)[0]).isEmpty, "\(bad)")
    }
    #expect(links(AnswerMarkdown.blocks("[click](https://example.com)", cites: [])[0]) == ["https://example.com"])
    // No picture is loaded, because its address could carry text out of this Mac.
    let picture = AnswerMarkdown.blocks("a ![b](https://example.com/x.png?q=secret) c", cites: [])
    #expect(picture.allSatisfy { $0.text.runs.allSatisfy { $0.imageURL == nil } })
}

@Test func anAnswerThatArrivesHidesAHalfMark() {
    for (half, seen) in [("Friday [", "Friday"), ("Friday [S", "Friday"), ("Friday [S1", "Friday"), ("Friday [S1]", "Friday 12:34 "), ("Friday [a", "Friday [a")] {
        #expect(plain(AnswerMarkdown.blocks(half, cites: cites, streaming: true)[0]).trimmingCharacters(in: .whitespaces) == seen.trimmingCharacters(in: .whitespaces), "\(half)")
    }
    #expect(AnswerMarkdown.blocks("", cites: []).isEmpty)
    // Each beginning of an answer is a valid page.
    let full = "# T\n**b** [S1]\n\n| a | b |\n|--|--|\n| 1 | 2 |\n\n```\ncode\n```\n- x"
    for end in full.indices { _ = AnswerMarkdown.blocks(String(full[..<end]), cites: cites, streaming: true) }
}

@Test func aQuestionIsNeverEmptyOrCut() {
    #expect(OSComposer<EmptyView>.question("  why?\n", limit: 10) == "why?")
    #expect(OSComposer<EmptyView>.question(" \n ", limit: 10) == nil)
    #expect(OSComposer<EmptyView>.question("12345678901", limit: 10) == nil)
}

@MainActor @Test func returnSendsAndShiftReturnDoesNot() async throws {
    var sent: [String] = []
    let texts = OSComposer<EmptyView>.Texts(label: "Question", prompt: "Ask", send: "Send", stop: "Stop")
    let window = KeyWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 160), styleMask: .titled, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: OSComposer(text: .constant("why?"), limit: 100, busy: false, texts: texts, onSend: { sent.append($0) }, onStop: {}).frame(width: 400, height: 160))
    window.makeKeyAndOrderFront(nil)
    defer { window.orderOut(nil) }
    try await Task.sleep(for: .seconds(0.6))
    #expect(window.firstResponder is NSTextView, "it takes the focus")
    func press(_ flags: NSEvent.ModifierFlags) throws {
        let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
        window.sendEvent(event)
    }
    try press(.shift)
    #expect(sent.isEmpty)
    try press([])
    #expect(sent == ["why?"])
}

@MainActor @Test func theAskBubbleKeepsItsTop() {
    let free = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let anchor = OSAskBubble.anchor(in: free)
    let small = PanelPlace.frame(size: CGSize(width: 560, height: 120), anchor: anchor, screen: free, centered: true)
    let large = PanelPlace.frame(size: CGSize(width: 560, height: 500), anchor: anchor, screen: free, centered: true)
    #expect(small.maxY == large.maxY && small.midX == 500)
    #expect(abs(small.maxY - 668) < 0.01)
}

// MARK: Search

@Test func aSearchMarksTheStartOfWordsWithoutCaseAndAccents() {
    func found(_ query: String, _ text: String) -> [String] { Highlight.ranges(of: query, in: text).map { String(text[$0]) } }
    #expect(found("reuniao março", "A Reunião de MARÇO e a reunião") == ["Reunião", "MARÇO", "reunião"])
    #expect(found("art", "party art artist") == ["art", "art"])
    #expect(found("plan planning", "planning") == ["planning"])
    #expect(found("a ?", "a b") == [])
    #expect(found("(.*", "(.*") == [])
    #expect(String(Highlight.marked("One two", query: "two").characters) == "One two")
}

@Test func anExcerptStartsNearTheFirstWord() {
    let text = String(repeating: "lorem ipsum ", count: 30) + "the budget is ready"
    let excerpt = Highlight.excerpt(text, query: "budget")
    #expect(excerpt.hasPrefix("…") && excerpt.hasSuffix("the budget is ready") && excerpt.count < 70)
    #expect(Highlight.excerpt("the  budget\nis ready", query: "budget") == "the budget is ready")
    #expect(Highlight.excerpt(text, query: "zebra") == text)
}

// MARK: People and overview

@Test func initialsOfAName() {
    #expect(["Ana Maria Souza", "søren", "", " x "].map(OSAvatar.initials) == ["AS", "SØ", "?", "X"])
}

@Test func aMergeNeedsAChoiceAndTwoPeople() {
    let a = OSPerson(id: "a", name: "Ana"), b = OSPerson(id: "b", name: "Anna")
    typealias Form = OSMergeForm<EmptyView>
    #expect(Form.pair(a, b, keep: nil) == nil && Form.pair(a, b, keep: "c") == nil && Form.pair(a, a, keep: "a") == nil)
    #expect(Form.pair(a, b, keep: "b")?.keep == b && Form.pair(a, b, keep: "b")?.gone == a)
}

@Test func aFlowStartsANewLine() {
    let box = CGSize(width: 40, height: 10)
    let three = OSFlow.arrange([box, box, box], width: 100)
    #expect(three.frames.map(\.origin) == [CGPoint(x: 0, y: 0), CGPoint(x: 48, y: 0), CGPoint(x: 0, y: 18)])
    #expect(three.size == CGSize(width: 88, height: 28))
    #expect(OSFlow.arrange([CGSize(width: 300, height: 10)], width: 100).frames[0].width == 100)
    #expect(OSFlow.arrange([], width: 100).size == .zero)
}

@Test func aDropTakesOnlyTheRightFiles() throws {
    let files = FileManager.default, dir = files.temporaryDirectory.appending(path: "openstyle-drop-\(UUID().uuidString)")
    try files.createDirectory(at: dir.appending(path: "folder.mp3"), withIntermediateDirectories: true)
    defer { try? files.removeItem(at: dir) }
    for name in ["one.MP3", "two.txt", "three.wav"] { try Data([1]).write(to: dir.appending(path: name)) }
    for (link, target) in [("good.mp3", "one.MP3"), ("broken.mp3", "gone.mp3"), ("to-folder.mp3", "folder.mp3"), ("to-text.mp3", "two.txt"), ("loop.mp3", "loop.mp3")] {
        try files.createSymbolicLink(at: dir.appending(path: link), withDestinationURL: dir.appending(path: target))
    }
    func names(_ dropped: [String], several: Bool = true, _ kinds: [String] = ["mp3", ".wav"]) -> [String] {
        DroppedFiles.accepted(dropped.map { URL(fileURLWithPath: dir.appending(path: $0).path) }, extensions: kinds, several: several).map(\.lastPathComponent)
    }
    #expect(names(["one.MP3", "two.txt", "three.wav"]) == ["one.MP3", "three.wav"])
    #expect(names(["two.txt", "one.MP3", "three.wav"], several: false) == ["one.MP3"])
    #expect(names(["one.MP3"], []) == [])
    #expect(names(["folder.mp3", "missing.mp3"]) == [])
    #expect(names(["good.mp3"]) == ["good.mp3"])
    #expect(names(["broken.mp3", "to-folder.mp3", "to-text.mp3", "loop.mp3"]) == [])
    #expect(DroppedFiles.accepted([URL(string: "https://example.com/x.mp3")!], extensions: ["mp3"], several: true).isEmpty)
}

// MARK: What VoiceOver does

@MainActor @Observable private final class Model {
    var open = false
    var on = false
    var minutes = 5.0
    var presses = 0
}

private struct Controls: View {
    @Bindable var model: Model
    var body: some View {
        VStack {
            OSDisclosure("Cleanup", note: "Gemma", isOpen: $model.open) { OSBadge("Automatic") } content: { Text("Inside") }
            OSToggle("Sounds", isOn: $model.on)
            OSLinkRow("Models") { model.presses += 1 }
            OSSlider("Minutes", value: $model.minutes, in: 0 ... 60, step: 1)
        }
        .frame(width: 400)
    }
}

/// A control can look right in the accessibility tree and refuse the press. So this presses the real elements.
@MainActor @Test func voiceOverCanUseTheControlsThatHaveAnotherForm() throws {
    NSApplication.shared.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    let model = Model()
    let host = NSHostingView(rootView: Controls(model: model))
    host.frame = NSRect(origin: .zero, size: host.fittingSize)
    let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    func settle() { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3)) }
    func text(_ element: AnyObject, _ name: String) -> String {
        let name = Selector((name))
        guard element.responds(to: name), let value = element.perform(name)?.takeUnretainedValue() else { return "" }
        return (value as? NSAttributedString)?.string ?? String(describing: value)
    }
    func all(_ element: AnyObject) -> [AnyObject] { [element] + ((element.accessibilityChildren?() ?? nil) ?? []).flatMap { all($0 as AnyObject) } }
    func find(_ role: NSAccessibility.Role, _ label: String) throws -> AnyObject {
        settle()
        return try #require(all(host).first { ($0.accessibilityRole?() ?? nil) == role && text($0, "accessibilityLabel").contains(label) }, "\(label)")
    }

    let row = try find(.disclosureTriangle, "Cleanup")
    for part in ["Gemma", "Automatic"] { #expect(text(row, "accessibilityLabel").contains(part), "\(text(row, "accessibilityLabel"))") }
    #expect(text(row, "accessibilityValue") == "0")
    #expect(row.accessibilityPerformPress?() == true)
    #expect(model.open)
    let opened = try find(.disclosureTriangle, "Cleanup")
    #expect(text(opened, "accessibilityValue") == "1")
    #expect(opened.accessibilityPerformPress?() == true)
    #expect(!model.open)
    #expect(try text(find(.disclosureTriangle, "Cleanup"), "accessibilityValue") == "0")

    #expect(try find(.checkBox, "Sounds").accessibilityPerformPress?() == true && model.on)
    #expect(try find(.button, "Models").accessibilityPerformPress?() == true && model.presses == 1)
    #expect(try find(.slider, "Minutes").accessibilityPerformIncrement?() == true && model.minutes == 6)
}

// MARK: Size of a modal

/// The heights of the rows and of the full panel, in a window.
@MainActor private func modalHeights(rows: Int, window size: CGSize) -> (rows: CGFloat, panel: CGFloat) {
    var found = (rows: CGFloat(0), panel: CGFloat(0))
    let view = Color.clear.frame(width: size.width, height: size.height).osModal(isPresented: .constant(true), size: .wide) {
        VStack {
            OSSearchField("Search", text: .constant(""), clearLabel: "Clear")
            OSModalScroll { OSList { ForEach(0 ..< rows, id: \.self) { OSRow("Model \($0)", note: "1 GB") } } }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { found.rows = $0 }
            OSButton("Close") {}
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { found.panel = $0 }
    }
    let host = NSHostingView(rootView: view)
    host.frame = NSRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
    return found
}

@MainActor @Test func aModalIsNeverHigherThanItsRowsOrTheWindow() {
    let large = CGSize(width: 1080, height: 900), smallest = CGSize(width: 760, height: 480)
    let few = modalHeights(rows: 2, window: large)
    #expect(few.rows > 80 && few.rows < 160, "as high as two rows: \(few)")
    #expect(modalHeights(rows: 30, window: large).rows == 400)
    let small = modalHeights(rows: 30, window: smallest)
    // 32 around the panel and 24 in it, above and below.
    #expect(small.panel <= 480 - 112 && small.rows > 100, "\(small)")
}

// MARK: Two recorders

private let controlSpace: [(NSEvent.EventType, UInt16, NSEvent.ModifierFlags)] = [(.flagsChanged, 59, .control), (.keyDown, 49, .control), (.keyUp, 49, .control)]

@MainActor @Test func onlyOneRecorderHasTheKeys() {
    let a = HotkeyCapture(), b = HotkeyCapture()
    var log: [String] = []
    func start(_ capture: HotkeyCapture, _ name: String) {
        capture.start(isTaken: { _ in log.append("\(name) asked"); return false }, onRecording: { log.append("\(name) \($0)") }, save: { log.append("\(name) saved \($0.accelerator)") })
    }
    start(a, "a")
    start(b, "b")
    #expect(!a.recording && b.recording)
    #expect(log == ["a true", "a false", "b true"])
    // A stops again, for example because its view goes away. B goes on.
    a.stop()
    #expect(b.recording && log.count == 3)
    // The keyboard of the app, and not one of the recorders.
    for (type, code, flags) in controlSpace { NSApplication.shared.sendEvent(key(type, code, flags)) }
    #expect(log == ["a true", "a false", "b true", "b asked", "b saved Control+Space", "b false"])
    #expect(!a.recording && !b.recording)
    // The first one can record again, also two times in a row.
    start(a, "a")
    start(a, "a")
    #expect(a.recording && Array(log.suffix(3)) == ["a true", "a false", "a true"])
    a.stop()
    #expect(log.last == "a false")
}

@MainActor @Test func aRecorderThatIsGoneDoesNotHoldTheKeys() {
    let b = HotkeyCapture()
    var saved: String?
    do {
        let a = HotkeyCapture()
        a.start(isTaken: { _ in false }, save: { _ in Issue.record("it is gone") })
    }
    b.start(isTaken: { _ in false }, save: { saved = $0.accelerator })
    for (type, code, flags) in controlSpace { NSApplication.shared.sendEvent(key(type, code, flags)) }
    #expect(saved == "Control+Space")
}

/// A save can start the next recorder, for example in a guided flow. The end of the first one must not stop it.
@MainActor @Test func aSaveCanStartTheNextRecorder() {
    let a = HotkeyCapture(), b = HotkeyCapture()
    var log: [String] = []
    a.start(isTaken: { _ in false }, onRecording: { log.append("a \($0)") }, save: { _ in
        b.start(isTaken: { _ in false }, onRecording: { log.append("b \($0)") }, save: { _ in log.append("b saved") })
    })
    for (type, code, flags) in controlSpace { NSApplication.shared.sendEvent(key(type, code, flags)) }
    #expect(b.recording && !a.recording)
    #expect(log == ["a true", "a false", "b true"])
    b.stop()
}

@MainActor @Observable private final class Shortcuts {
    var top: OSHotkey?
    var bottom: OSHotkey?
    var shown = true
    var log: [String] = []
}

private struct TwoRecorders: View {
    @Bindable var model: Shortcuts
    static let texts = OSHotkeyRecorder.Texts(change: "Change", clear: "Clear", cancel: "Cancel", press: "Press", release: "Release", needsModifier: "Modifier", taken: "Taken")
    var body: some View {
        VStack {
            if model.shown {
                OSHotkeyRecorder("Top", hotkey: $model.top, texts: Self.texts, onRecording: { model.log.append("top \($0)") })
                OSHotkeyRecorder("Bottom", hotkey: $model.bottom, texts: Self.texts, onRecording: { model.log.append("bottom \($0)") })
            }
        }
        .frame(width: 400, height: 120)
    }
}

/// The views on a page: the person starts the lower one, then the upper one, and then leaves the page.
@MainActor @Test func twoRecordersOnAPageTakeTurns() throws {
    NSApplication.shared.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
    let model = Shortcuts(), host = NSHostingView(rootView: TwoRecorders(model: model))
    host.frame = NSRect(x: 0, y: 0, width: 400, height: 120)
    let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    func settle() { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3)) }
    func all(_ element: AnyObject) -> [AnyObject] { [element] + ((element.accessibilityChildren?() ?? nil) ?? []).flatMap { all($0 as AnyObject) } }
    func press(_ label: String) throws {
        settle()
        let name = Selector(("accessibilityLabel"))
        let button = all(host).first { element in
            let text = element.responds(to: name) ? element.perform(name)?.takeUnretainedValue() : nil
            return element.accessibilityRole?() == .button && ((text as? NSAttributedString)?.string ?? text as? String) == label
        }
        #expect(try #require(button, "\(label)").accessibilityPerformPress?() == true)
        settle()
    }
    try press("Bottom")
    try press("Top")
    #expect(model.log == ["bottom true", "bottom false", "top true"])
    for (type, code, flags) in controlSpace { NSApplication.shared.sendEvent(key(type, code, flags)) }
    settle()
    #expect(model.top?.accelerator == "Control+Space" && model.bottom == nil)
    #expect(model.log.last == "top false")
    try press("Bottom")
    model.shown = false
    settle()
    #expect(model.log.suffix(2) == ["bottom true", "bottom false"], "the page is gone, so the shortcuts of the app work again")
}

/// One after the other: each opens a window whose search takes the focus, and two such windows take it from each other.
@Suite(.serialized) struct FieldsInAWindow {
    /// In a modal the list takes its width, and the person can type at once. In a popover it keeps its own width.
    @MainActor @Test func aWideChoiceListFillsTheModalAndTakesTheFocus() async throws {
        let options = [(value: "a", title: "House and Garden"), (value: "b", title: "Studies")]
        func list(wide: Bool) -> some View { OSChoiceList(search: "Search folders", clear: "Clear", empty: "None", options: options, selected: [], wide: wide) { _ in } }
        #expect(NSHostingView(rootView: list(wide: false)).fittingSize.width == OSGeometry.choiceListWidth)

        let window = KeyWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 480), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.orderOut(nil) }
        for wide in [false, true] {
            window.contentView = NSHostingView(rootView: Color.clear.frame(width: 760, height: 480).osModal(isPresented: .constant(true)) { list(wide: wide) })
            window.makeKeyAndOrderFront(nil)
            try await Task.sleep(for: .seconds(0.8))
            let content = try #require(window.contentView)
            let field = try #require(views(NSTextField.self, in: content).first { $0.isEditable })
            #expect((window.firstResponder is NSTextView) == wide)
            #expect((field.frame.width > OSGeometry.choiceListWidth) == wide, "\(field.frame.width)")
        }
    }

    /// With many folders and a title of two lines, the list gives way: the panel keeps its distance from the edge.
    @MainActor @Test func aLongChoiceListStaysInTheWindow() async throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 480), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.orderOut(nil) }
        var heights: [CGFloat] = []
        for (title, count) in [("Move “Weekly plan” to", 3), ("Move “Product review with the design and the research team, second part” to", 30)] {
            var place = CGRect.zero
            window.contentView = NSHostingView(rootView: MoveModal(title: title, count: count) { place = $0 })
            window.orderFrontRegardless()
            try await Task.sleep(for: .seconds(0.8))
            let edge = OSSpace.space8 + OSSpace.space6
            #expect(place.minY >= edge - 1 && place.maxY <= 480 - edge + 1, "\(place)")
            heights.append(place.height)
        }
        // A short list is as high as its rows.
        #expect(heights[0] < 250 && heights[1] > 340, "\(heights)")
    }
}

private struct AppKitIcon: NSViewRepresentable {
    let image: NSImage
    func makeNSView(context: Context) -> NSImageView { let view = NSImageView(image: image); view.imageScaling = .scaleNone; return view }
    func updateNSView(_ view: NSImageView, context: Context) {}
}

/// The ink and the shape of an icon, drawn over a color in one appearance.
@MainActor private func pixels(_ view: some View, _ name: NSAppearance.Name) throws -> NSBitmapImageRep {
    let host = NSHostingView(rootView: view.frame(width: 32, height: 32).background(OSColor.Neutral.background))
    host.appearance = NSAppearance(named: name)
    host.frame = NSRect(x: 0, y: 0, width: 32, height: 32)
    host.layoutSubtreeIfNeeded()
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    return bitmap
}

/// One image follows light and dark, and has the size and the amount of ink of OSIcon. Its place can differ by half a point.
/// The size is that of the ink: the empty frame around it is not the same in AppKit and SwiftUI, and changes with macOS.
@MainActor @Test func anIconForAppKitIsTheSameIcon() throws {
    /// How much of the square has ink, the strongest ink in it, as distances from the corner, and the size of the inked part in points.
    func ink(_ bitmap: NSBitmapImageRep) throws -> (sum: CGFloat, color: NSColor, size: CGSize) {
        let corner = try #require(bitmap.colorAt(x: 0, y: 0))
        var sum: CGFloat = 0, most: CGFloat = 0, color = corner, box = CGRect.null
        for x in 0 ..< bitmap.pixelsWide {
            for y in 0 ..< bitmap.pixelsHigh {
                let pixel = try #require(bitmap.colorAt(x: x, y: y)), far = distance(pixel, corner)
                sum += far
                if far > 0.3 { box = box.union(CGRect(x: x, y: y, width: 1, height: 1)) }
                if far > most { (most, color) = (far, pixel) }
            }
        }
        let scale = CGFloat(bitmap.pixelsWide) / 32
        return (sum, color, CGSize(width: box.width / scale, height: box.height / scale))
    }
    func distance(_ a: NSColor, _ b: NSColor) -> CGFloat { abs(a.redComponent - b.redComponent) + abs(a.greenComponent - b.greenComponent) + abs(a.blueComponent - b.blueComponent) }
    for symbol in [OSSymbol.play, .pause, .mic, .folderAdd, .warning] {
        let image = symbol.nsImage(ink: OSColor.Focus.ink)
        #expect(symbol.nsImage(size: OSTranscript.timeIconSize, ink: OSColor.Focus.ink).size.height < image.size.height)
        for name in [NSAppearance.Name.aqua, .darkAqua, .aqua] {
            let ours = try ink(pixels(AppKitIcon(image: image), name)), theirs = try ink(pixels(OSIcon(symbol).foregroundStyle(OSColor.Focus.ink), name))
            #expect(theirs.sum > 0 && abs(ours.sum / theirs.sum - 1) < 0.05, "\(symbol) \(name.rawValue): \(ours.sum) and \(theirs.sum)")
            #expect(abs(ours.size.width - theirs.size.width) <= 1 && abs(ours.size.height - theirs.size.height) <= 1, "\(symbol) \(name.rawValue): \(ours.size) and \(theirs.size)")
            // The pure ink, also where a thin line of OSIcon is between two pixels.
            if symbol == .play || symbol == .pause { #expect(distance(ours.color, theirs.color) < 0.05, "\(symbol) \(name.rawValue)") }
        }
    }
}
