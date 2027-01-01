import AppKit
import SwiftUI

public struct OSTextStyle: Equatable, Sendable {
    public enum Family: Sendable {
        case display, body, mono

        /// PostScript name of the regular instance in the bundled variable font.
        var name: String {
            switch self {
            case .display: "SpaceGrotesk-Light_Regular"
            case .body: "Urbanist-Regular"
            case .mono: "JetBrainsMono-Regular"
            }
        }
    }

    public let family: Family
    public let weight: Int
    public let size, lineHeight, tracking: CGFloat

    /// The font for AppKit. Mono fonts have tabular digits.
    public var nsFont: NSFont { font(italic: false) }

    /// For text that AppKit draws, for example a long transcript in an NSTextView: the font, the line height and the ink together.
    public func attributes(_ ink: OSColorToken) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        (paragraph.minimumLineHeight, paragraph.maximumLineHeight) = (lineHeight, lineHeight)
        let font = nsFont
        // AppKit puts all the extra space of a line above the text. Half of it goes below, as in SwiftUI.
        let extra = lineHeight - (font.ascender - font.descender + font.leading)
        return [.font: font, .kern: tracking, .foregroundColor: ink.nsColor, .paragraphStyle: paragraph, .baselineOffset: extra / 2]
    }

    func font(italic: Bool) -> NSFont {
        OSFonts.register()
        let base = CTFontDescriptorCreateWithNameAndSize((italic && family == .body ? "Urbanist-Italic" : family.name) as CFString, size)
        let weightAxis = 0x7767_6874 // "wght"
        let weighted = CTFontDescriptorCreateCopyWithVariation(base, weightAxis as CFNumber, CGFloat(weight))
        let tabular = [kCTFontFeatureSettingsAttribute: [[kCTFontFeatureTypeIdentifierKey: kNumberSpacingType, kCTFontFeatureSelectorIdentifierKey: kMonospacedNumbersSelector]]]
        let descriptor = family == .mono ? CTFontDescriptorCreateCopyWithAttributes(weighted, tabular as CFDictionary) : weighted
        return CTFontCreateWithFontDescriptor(descriptor, size, nil) as NSFont
    }
}

public enum OSFonts {
    static let files = ["jetbrains_mono", "space_grotesk", "urbanist", "urbanist_italic"]

    private static let registered: Bool = files.reduce(true) { ok, name in
        guard let url = Bundle.module.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) && ok
    }

    /// Makes the bundled fonts available. Each text style calls it, so an app does not have to.
    @discardableResult public static func register() -> Bool { registered }
}

public extension View {
    /// The only way to set a font in a screen: family, weight, size, line height and tracking together.
    func osText(_ style: OSTextStyle, italic: Bool = false) -> some View {
        let font = style.font(italic: italic)
        return self.font(Font(font))
            .tracking(style.tracking)
            .lineSpacing(max(0, style.lineHeight - (font.ascender - font.descender + font.leading)))
    }

    /// Text style and ink together. The default ink is the primary one.
    func osText(_ style: OSTextStyle, _ ink: OSColorToken) -> some View {
        osText(style).foregroundStyle(ink)
    }
}
