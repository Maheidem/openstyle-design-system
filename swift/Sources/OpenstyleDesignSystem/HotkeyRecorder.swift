import AppKit
import SwiftUI

/// Shows a shortcut and records a new one. The first release of a key saves it, and Escape cancels.
/// The app registers the shortcut. It must release its own global shortcuts while `onRecording` is true.
/// Only one recorder of the app records at a time. The one that starts stops the other first, so `onRecording` gives false for the old one and then true for the new one.
/// It also gives false when the recorder leaves the screen.
public struct OSHotkeyRecorder: View {
    /// The words of the control, in the language of the app.
    public struct Texts: Sendable {
        let change, clear, cancel, press, release, needsModifier, taken: String

        /// `press`: before the first key. `release`: when the shortcut is good. `taken`: when `isTaken` refuses it.
        public init(change: String, clear: String, cancel: String, press: String, release: String, needsModifier: String, taken: String) {
            (self.change, self.clear, self.cancel, self.press, self.release, self.needsModifier, self.taken) = (change, clear, cancel, press, release, needsModifier, taken)
        }
    }

    @State private var capture = HotkeyCapture()
    let label: String
    @Binding var hotkey: OSHotkey?
    let texts: Texts
    let canClear: Bool
    let isTaken: (OSHotkey) -> Bool
    let onRecording: (Bool) -> Void

    public init(_ label: String, hotkey: Binding<OSHotkey?>, texts: Texts, canClear: Bool = false, isTaken: @escaping (OSHotkey) -> Bool = { _ in false }, onRecording: @escaping (Bool) -> Void = { _ in }) {
        (self.label, _hotkey, self.texts, self.canClear, self.isTaken, self.onRecording) = (label, hotkey, texts, canClear, isTaken, onRecording)
    }

    /// For the gallery: the control while the keys of a draft are down.
    init(_ label: String, hotkey: Binding<OSHotkey?>, texts: Texts, draft: HotkeyDraft) {
        self.init(label, hotkey: hotkey, texts: texts)
        _capture = State(initialValue: HotkeyCapture(draft: draft))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OSSpace.space1) {
            HStack(spacing: OSSpace.space2) {
                if capture.recording { recorder } else { idle }
            }
            if let problem = capture.problem {
                HStack(spacing: OSSpace.space1) {
                    OSIcon(.warning, size: OSSize.iconSm)
                    Text(problem == .taken ? texts.taken : texts.needsModifier)
                }
                .osText(.caption, OSColor.Feedback.warning)
            }
        }
        .onDisappear { capture.stop() }
    }

    private var idle: some View {
        Group {
            Button { capture.start(isTaken: isTaken, onRecording: onRecording) { hotkey = $0 } } label: {
                HStack(spacing: OSSpace.space2) {
                    OSIcon(.keyboard).foregroundStyle(OSColor.Neutral.mutedForeground)
                    if let hotkey { OSKeys(hotkey.caps) }
                    Text(texts.change).foregroundStyle(OSColor.Neutral.mutedForeground)
                }
            }
            .buttonStyle(PillStyle(kind: .outline, size: .md, square: false))
            .modifier(FocusRing(radius: OSRadius.full))
            .accessibilityLabel(label)
            .accessibilityValue(hotkey?.caps.joined(separator: " ") ?? "")
            .accessibilityHint(texts.change)
            if canClear, hotkey != nil { OSButton(texts.clear, kind: .ghost, size: .sm) { hotkey = nil } }
        }
    }

    /// The recorder has the one focus of the window, so its line is blue.
    private var recorder: some View {
        HStack(spacing: OSSpace.space2) {
            OSIcon(.keyboard).foregroundStyle(OSColor.Focus.ink)
            if !capture.draft.isEmpty { OSKeys(capture.draft.caps) }
            Text(capture.draft.isEmpty ? texts.press : capture.draft.hotkey == nil ? texts.needsModifier : texts.release)
                .osText(.label, OSColor.Neutral.mutedForeground)
            OSButton(texts.cancel, kind: .ghost, size: .xs) { capture.stop() }
        }
        .padding(.leading, OSSpace.space3)
        .padding(.trailing, OSSpace.space1)
        .frame(height: OSSize.controlMd)
        .background(OSColor.Neutral.surface, in: .capsule(style: .circular))
        .overlay { Capsule(style: .circular).strokeBorder(OSColor.Focus.ring, lineWidth: OSSize.focusRing) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

@MainActor @Observable final class HotkeyCapture {
    enum Problem { case needsModifier, taken }

    private(set) var recording = false
    private(set) var draft = HotkeyDraft()
    private(set) var problem: Problem?
    // Unsafe only for deinit, which has no actor. All other code is on the main actor.
    @ObservationIgnored private nonisolated(unsafe) var monitor: Any?
    @ObservationIgnored private nonisolated(unsafe) var resign: (any NSObjectProtocol)?
    @ObservationIgnored private var isTaken: ((OSHotkey) -> Bool)?
    @ObservationIgnored private var save: ((OSHotkey) -> Void)?
    @ObservationIgnored private var onRecording: ((Bool) -> Void)?
    /// The recorder that has the keys. All of them hear the same keyboard, so there can be only one.
    private static weak var current: HotkeyCapture?

    init() {}
    init(draft: HotkeyDraft) { (self.draft, recording) = (draft, true) }
    deinit { removeMonitors() }

    func start(isTaken: @escaping (OSHotkey) -> Bool, onRecording: @escaping (Bool) -> Void = { _ in }, save: @escaping (OSHotkey) -> Void) {
        Self.current?.stop()
        stop()
        Self.current = self
        (self.isTaken, self.save, self.onRecording, problem, recording) = (isTaken, save, onRecording, nil, true)
        // The events do not go on to the window: a shortcut must not also do its normal action.
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged, .otherMouseDown, .otherMouseUp]) { [weak self] event in
            MainActor.assumeIsolated { self?.take(event) }
            return nil
        }
        resign = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        onRecording(true)
    }

    /// Ends only its own recording: a recorder that was stopped before does not touch the one that has the keys now.
    func stop() {
        removeMonitors()
        if Self.current === self { Self.current = nil }
        // Not from the view: SwiftUI can tell the changes of two recorders in any order, and tells nothing when the view goes away.
        let ended = recording ? onRecording : nil
        // The closures hold the state of the screen.
        (monitor, resign, isTaken, save, onRecording) = (nil, nil, nil, nil, nil)
        (draft, recording) = (HotkeyDraft(), false)
        ended?(false)
    }

    private nonisolated func removeMonitors() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let resign { NotificationCenter.default.removeObserver(resign) }
    }

    func take(_ event: NSEvent) {
        switch event.type {
        case .keyDown where event.keyCode == KeyNames.escape: stop()
        case .keyDown where !event.isARepeat:
            guard let key = KeyNames.keys[event.keyCode] ?? event.charactersIgnoringModifiers?.uppercased(), !key.isEmpty else { return }
            draft.press(key: key, with: KeyNames.held(event.modifierFlags))
        case .flagsChanged:
            guard let known = KeyNames.modifiers[event.keyCode] else { return }
            if event.modifierFlags.contains(known.flag) { draft.press(known.modifier, right: known.right) } else { finish() }
        case .otherMouseDown:
            // Buttons 3 and 4 of AppKit are the side buttons, which the settings call 4 and 5.
            if [3, 4].contains(event.buttonNumber) { draft.press(key: "MouseButton\(event.buttonNumber + 1)", with: KeyNames.held(event.modifierFlags)) }
        case .keyUp where event.keyCode == KeyNames.escape: break
        case .keyUp, .otherMouseUp: finish()
        default: break
        }
    }

    private func finish() {
        switch draft.release() {
        case .nothing: return
        case .needsModifier: problem = .needsModifier
        case let .saved(hotkey): if isTaken?(hotkey) == true { problem = .taken } else { save?(hotkey) }
        }
        stop()
    }
}
