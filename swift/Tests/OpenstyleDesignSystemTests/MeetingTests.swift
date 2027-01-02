import AppKit
import OpenstyleDesignSystem
import SwiftUI
import Testing

/// A view in a window, and its elements as VoiceOver finds them.
@MainActor private final class Stage {
    let host: NSHostingView<AnyView>
    let window: NSWindow

    init(_ view: some View, width: CGFloat, height: CGFloat = 400) {
        NSApplication.shared.accessibilitySetValue(true, forAttribute: NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface"))
        host = NSHostingView(rootView: AnyView(view.frame(width: width, height: height, alignment: .topLeading)))
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        window = NSWindow(contentRect: host.frame, styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        settle()
    }

    func settle() { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3)) }

    private func all(_ element: AnyObject) -> [AnyObject] { [element] + ((element.accessibilityChildren?() ?? nil) ?? []).flatMap { all($0 as AnyObject) } }

    private func words(_ element: AnyObject) -> String {
        for name in ["accessibilityLabel", "accessibilityValue"] {
            guard element.responds(to: Selector((name))), let value = element.perform(Selector((name)))?.takeUnretainedValue() else { continue }
            if let text = (value as? NSAttributedString)?.string ?? value as? String, !text.isEmpty { return text }
        }
        return ""
    }

    var texts: [String] { all(host).map(words) }

    func press(_ label: String) throws {
        let element = all(host).first { words($0) == label && [.button, .checkBox].contains($0.accessibilityRole?() ?? .unknown) }
        #expect(try #require(element, "\(label) in \(texts)").accessibilityPerformPress?() == true)
        settle()
    }
}

// MARK: Tags

private let manyTags = ["budget", "client", "design", "launch", "march", "pricing", "roadmap"]

@MainActor private func line(_ tags: [String], width: CGFloat, action: @escaping () -> Void = {}) -> Stage {
    Stage(OSTagLine("Tags", tags: tags, edit: "Add a tag", all: { "Show \($0) more" }, action: action), width: width)
}

@MainActor @Test(arguments: [80, 140, 220, 300, 900] as [CGFloat]) func theTagLineShowsWhatFitsAndCountsTheRest(width: CGFloat) throws {
    var opened = 0
    let stage = line(manyTags, width: width) { opened += 1 }
    let shown = manyTags.filter(stage.texts.contains), hidden = manyTags.count - shown.count
    #expect(shown == Array(manyTags.prefix(shown.count)), "the first ones, in their order")
    #expect(stage.texts.contains("Show \(hidden) more") == (hidden > 0), "\(stage.texts)")
    #expect(width < 900 || hidden == 0)
    #expect(width > 300 || hidden > 0)
    try stage.press("Add a tag")
    if hidden > 0 { try stage.press("Show \(hidden) more") }
    #expect(opened == (hidden > 0 ? 2 : 1))
}

@MainActor @Test func aShortTagIsAsWideAsItsNameAndALongOneIsCut() {
    func width(_ tags: [String]) -> CGFloat { NSHostingView(rootView: OSTagLine("Tags", tags: tags, edit: "Add", all: { "\($0)" }, action: {}).fixedSize()).fittingSize.width }
    let none = width([]), short = width(["ab"]) - none, long = width([String(repeating: "long name ", count: 4)]) - none
    #expect(short > 15 && short < 50, "\(short)")
    // The tag and the gap next to it. The text stops at a full letter, so it can be a little less.
    #expect(long > 140 && long <= 160 + OSSpace.space1, "\(long)")
}

@MainActor @Observable private final class Tags {
    var tags = ["budget", "client"]
    var text = ""
    var log: [String] = []
}

private struct Editor: View {
    @Bindable var model: Tags
    var body: some View {
        OSTagEditor(tags: model.tags, text: $model.text, suggestions: ["design"], texts: .init(add: "Add a tag", suggestions: "Existing tags", remove: { "Remove \($0)" }), onAdd: { model.log.append("add \($0)") }, onRemove: { model.log.append("remove \($0)") })
    }
}

@MainActor @Test func theTagEditorAddsAndRemoves() throws {
    let model = Tags(), stage = Stage(Editor(model: model), width: 320)
    stage.window.makeKey()
    stage.settle()
    let editor = try #require(stage.window.firstResponder as? NSTextView, "the field has the focus")
    func type(_ text: String) { editor.insertText(text, replacementRange: editor.selectedRange()); stage.settle(); editor.doCommand(by: #selector(NSResponder.insertNewline(_:))); stage.settle() }
    type("   ")
    #expect(model.log.isEmpty, "no empty tag")
    type("new  tag ")
    #expect(model.log == ["add new  tag"])
    #expect(!model.text.isEmpty, "the app empties it after it is saved")
    try stage.press("design")
    try stage.press("Remove client")
    #expect(model.log == ["add new  tag", "add design", "remove client"])
}

// MARK: Rows to choose

@MainActor @Test func theMarkOfAMeetingDoesNotOpenIt() throws {
    var log: [String] = []
    let plain = Stage(OSMeetingRow("Review", details: ["42:10"], selected: false, action: { log.append("open") }), width: 320)
    #expect(!plain.texts.contains("Select Review"))
    let stage = Stage(OSMeetingRow("Review", details: ["42:10"], selected: false, check: OSRowCheck("Select Review", on: false) { log.append("mark \($0)") }, action: { log.append("open") }), width: 320)
    try stage.press("Select Review")
    #expect(log == ["mark false"])
}

// MARK: A long transcript in AppKit

/// One row as the app draws it in HotPath, only with what the package makes public.
final class TableRow: NSView {
    let text: NSAttributedString
    let state: OSTranscriptState

    init(_ text: String, _ state: OSTranscriptState, frame: NSRect) {
        (self.text, self.state) = (NSAttributedString(string: text, attributes: OSTextStyle.prose.attributes(state.ink)), state)
        super.init(frame: frame)
        alphaValue = state.opacity
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let column = bounds.insetBy(dx: OSTranscript.speakerColumn + OSTranscript.columnGap, dy: 0)
        let box = NSRect(x: column.minX, y: 0, width: bounds.maxX - OSTranscript.timeColumn - OSTranscript.columnGap - column.minX, height: bounds.height)
        let edge = OSTranscript.lineWidth / 2
        if let fill = state.fill { fill.nsColor.set(); NSBezierPath(roundedRect: box, xRadius: OSTranscript.radius, yRadius: OSTranscript.radius).fill() }
        if let line = state.line {
            line.nsColor.set()
            let path = NSBezierPath(roundedRect: box.insetBy(dx: edge, dy: edge), xRadius: OSTranscript.radius - edge, yRadius: OSTranscript.radius - edge)
            path.lineWidth = OSTranscript.lineWidth
            path.stroke()
        }
        text.draw(with: box.insetBy(dx: OSTranscript.textInset.width, dy: OSTranscript.textInset.height), options: .usesLineFragmentOrigin)
    }
}

/// The ink of a word in a line of AppKit: as much room above the letter as below it.
@MainActor @Test func aLineOfAppKitHasItsTextInTheMiddle() throws {
    let style = OSTextStyle.prose, height = Int(style.lineHeight), scale = 4
    let text = NSAttributedString(string: "x", attributes: style.attributes(OSColor.Neutral.foreground))
    let size = text.boundingRect(with: CGSize(width: 200, height: 200), options: .usesLineFragmentOrigin)
    #expect(abs(size.height - style.lineHeight) < 0.5, "the line keeps its height: \(size.height)")
    let image = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 40 * scale, pixelsHigh: height * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    image.size = NSSize(width: 40, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    text.draw(with: NSRect(x: 0, y: 0, width: 40, height: height), options: .usesLineFragmentOrigin)
    NSGraphicsContext.restoreGraphicsState()
    let rows = (0 ..< image.pixelsHigh).filter { y in (0 ..< image.pixelsWide).contains { (image.colorAt(x: $0, y: y)?.alphaComponent ?? 0) > 0.5 } }
    let above = CGFloat(try #require(rows.first)) / CGFloat(scale), below = style.lineHeight - CGFloat(try #require(rows.last) + 1) / CGFloat(scale)
    // A small letter sits a little low by nature, because tall letters need the room above.
    #expect(above - below > -1 && above - below < 4, "above \(above), below \(below)")
}

@MainActor @Test func onlyOneKindOfRowIsBlue() {
    for state in [OSTranscriptState.normal, .partial, .dimmed] { #expect(state.fill == nil && state.line == nil) }
    for state in [OSTranscriptState.playing, .found] { #expect(state.fill == OSColor.Focus.wash && state.line == OSColor.Focus.border) }
    #expect(OSTranscriptState.partial.ink == OSColor.Neutral.mutedForeground && OSTranscriptState.dimmed.opacity < 1)
}

/// Without details, the facts start below the title, and not after an empty text and its space.
@MainActor @Test func aHeaderWithoutDetailsKeepsNoPlaceForThem() {
    func width(_ details: [String]) -> CGFloat {
        NSHostingView(rootView: OSMeetingHeader("A", details: details) { Color.clear.frame(width: 300, height: 10) }.fixedSize()).fittingSize.width
    }
    #expect(width([]) == 300)
    #expect(width(["42:10"]) > 300 + OSSpace.space3)
}

/// One sentence is no list, so it has no mark and no space for one.
@MainActor @Test func oneSentenceAloneHasNoMark() {
    func width(_ points: [String]) -> CGFloat {
        NSHostingView(rootView: OSStanding(points, note: "Today").fixedSize()).fittingSize.width
    }
    let sentence = "Leads the work with the printer for the launch."
    #expect(width([sentence]) + OSSpace.space2 < width([sentence, sentence]))
}
