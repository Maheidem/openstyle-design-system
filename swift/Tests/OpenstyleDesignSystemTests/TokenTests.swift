import AppKit
@testable import OpenstyleDesignSystem
import SwiftUI
import Testing

@Test func fontsAreInThePackageWithTheirWeights() throws {
    #expect(OSFonts.register())
    let styles: [(OSTextStyle, String)] = [(.pageTitle, "Space Grotesk"), (.title, "Urbanist"), (.liveTimer, "JetBrains Mono")]
    for (style, family) in styles {
        let font = style.nsFont
        #expect(font.familyName == family)
        #expect(font.pointSize == style.size)
        let axes = CTFontCopyVariation(font) as? [Int: Double] ?? [:]
        // Core Text leaves out an axis that has its default value.
        #expect(axes[0x7767_6874].map { Int($0) } == style.weight, "\(family) \(axes)")
    }
    #expect(OSTextStyle.body.font(italic: true).fontDescriptor.symbolicTraits.contains(.italic))
}

@Test func timerDigitsHaveOneWidth() {
    let widths = Set("0123456789".map { NSAttributedString(string: String($0), attributes: [.font: OSTextStyle.liveTimer.nsFont]).size().width })
    #expect(widths.count == 1)
    #expect(OSTimer.text(65) == "01:05")
    #expect(OSTimer.text(3725) == "1:02:05")
}

@Test func colorsFollowTheScheme() {
    var environment = EnvironmentValues()
    environment.colorScheme = .light
    #expect(OSColor.Focus.ring.resolve(in: environment) == RGBA(0x2563EB).color)
    environment.colorScheme = .dark
    #expect(OSColor.Focus.ring.resolve(in: environment) == RGBA(0x5B8DEF).color)
    var drawn: NSColor?
    NSAppearance(named: .darkAqua)!.performAsCurrentDrawingAppearance { drawn = OSColor.Neutral.surfaceRaised.nsColor.usingColorSpace(.sRGB) }
    #expect(drawn == RGBA(0x24272D).nsColor)
}

@Test func theCapsuleIsTheSameInLightAndDark() {
    for token in [OSColor.Overlay.capsule, OSColor.Overlay.ink, OSColor.Overlay.border] { #expect(token.light == token.dark) }
    #expect(OSColor.Overlay.capsule.light == RGBA(0x19181A))
    #expect(OSColor.Overlay.ink.light == RGBA(0xF5F1E4))
}

@Test func openstyleShape() {
    #expect(OSTheme.openstyle.button == 999)
    #expect(OSTheme.openstyle.card == 10)
    #expect(OSSize.sidebarWidth == 220)
}

@Test func reducedMotionAndTransparency() {
    for motion in [OSMotion.fast, .standard, .arrive, .leave] {
        #expect(motion.animation(reduceMotion: true) == nil)
        #expect(motion.animation(reduceMotion: false) != nil)
    }
    #expect(OSMotion.leave.seconds < OSMotion.arrive.seconds)
    for pane in [OSPane.window, .sidebar, .topbar] {
        let tint = pane.tint(reduceTransparency: true)
        #expect(tint.light.alpha == 1 && tint.dark.alpha == 1)
    }
}

@Test func equalizerStaysInItsRange() {
    for step in 0 ..< 100 {
        let scale = OSEqualizer.scale(at: Double(step) / 50, delay: 0.16)
        #expect(scale >= 0.319 && scale <= 1.001)
    }
}

@Test func eachSymbolExistsInThisMacOS() {
    for symbol in OSSymbol.allCases {
        #expect(NSImage(systemSymbolName: symbol.rawValue, accessibilityDescription: nil) != nil, "\(symbol.rawValue)")
    }
}
