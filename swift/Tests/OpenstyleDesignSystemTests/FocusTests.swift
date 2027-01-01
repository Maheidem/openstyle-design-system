import AppKit
import SwiftUI
import Testing
@testable import OpenstyleDesignSystem

/// Each control of the package that takes the focus when it comes.
private enum Field: CaseIterable { case name, tags, composer, list }

@MainActor @Observable private final class Page {
    var first = false
    var second: Field?
}

/// Two columns in a large window, and one in a small window.
private struct Columns: View {
    @Bindable var page: Page

    var body: some View {
        GeometryReader { box in
            if box.size.width >= 800 { HStack(spacing: 0) { Text("List").frame(width: 300); Text("Detail").frame(maxWidth: .infinity, maxHeight: .infinity) } } else { Text("List") }
        }
        .osModal(isPresented: $page.first) { list }
        .osModal(isPresented: Binding { page.second != nil } set: { if !$0 { page.second = nil } }) {
            switch page.second {
            case .name: OSNameField("Name", save: "Save", cancel: "Cancel", onSave: { _ in }, onCancel: {})
            case .tags: OSTagEditor(tags: [], text: .constant(""), suggestions: [], texts: .init(add: "Add", suggestions: "Tags") { $0 }, onAdd: { _ in }, onRemove: { _ in })
            case .composer: OSComposer(text: .constant(""), limit: 100, busy: false, texts: .init(label: "Ask", prompt: "Ask", send: "Send", stop: "Stop"), onSend: { _ in }, onStop: {})
            case .list: list
            case nil: EmptyView()
            }
        }
    }

    private var list: some View { OSChoiceList(search: "Search", clear: "Clear", empty: "None", options: [("a", "A")], selected: [], wide: true) { _ in } }
}

/// In the suite of the other windows with a field: two at the same time take the focus from each other.
extension FieldsInAWindow {
    /// The window went small and large again while a modal was open. The next field still has the cursor.
    /// The fault that this guards against came in about 1 of 30 openings in the app, and never in this small page. So a pass here is no proof against it.
    @MainActor @Test func theNextFieldHasTheCursor() async throws {
        let page = Page()
        let window = KeyWindow(contentRect: NSRect(x: 0, y: 0, width: 1_080, height: 720), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Columns(page: page))
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        func typing(_ wanted: Bool) async -> Bool {
            for _ in 0 ..< 120 {
                if (window.firstResponder is NSTextView) == wanted { return true }
                try? await Task.sleep(for: .milliseconds(25))
            }
            return false
        }
        // On macOS 15 a field that comes in the same moment as its window never gets the cursor, also with the second try. Here the window is there first, as in the app.
        try await Task.sleep(for: .milliseconds(300))
        for field in Field.allCases {
            page.first = true
            #expect(await typing(true), "the first modal before \(field)")
            window.setContentSize(NSSize(width: 760, height: 480))
            try await Task.sleep(for: .milliseconds(200))
            window.setContentSize(NSSize(width: 1_080, height: 720))
            try await Task.sleep(for: .milliseconds(100))
            page.first = false
            #expect(await typing(false), "the end of the first modal before \(field)")
            try await Task.sleep(for: .milliseconds(300))
            page.second = field
            #expect(await typing(true), "\(field)")
            page.second = nil
            #expect(await typing(false), "the end of \(field)")
            try await Task.sleep(for: .milliseconds(300))
        }
    }

    /// It asks again only until the field had the focus once. A person who goes on stays there.
    @MainActor @Test func itDoesNotTakeTheFocusBack() async throws {
        let window = KeyWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: OSNameField("Name", save: "Save", cancel: "Cancel", onSave: { _ in }, onCancel: {}).frame(width: 400, height: 200))
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        for _ in 0 ..< 120 where !(window.firstResponder is NSTextView) { try await Task.sleep(for: .milliseconds(25)) }
        #expect(window.firstResponder is NSTextView)
        try await Task.sleep(for: .milliseconds(120))
        window.makeFirstResponder(nil)
        try await Task.sleep(for: .milliseconds(600))
        #expect(!(window.firstResponder is NSTextView))
    }
}
