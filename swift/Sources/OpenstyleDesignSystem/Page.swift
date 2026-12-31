import SwiftUI

public enum OSPageWidth: Sendable {
    case regular
    /// One column to read and answer, for example a step of the onboarding.
    case narrow
}

/// The scrolling page at the right of the sidebar: its margins, its largest width and the pane behind it.
/// While a modal is open, the content is blocked but the scroll bar stays. SwiftUI removes the bar of a disabled ScrollView, and then the page jumps.
public struct OSPage<Content: View>: View {
    @Environment(\.isEnabled) private var enabled
    let width: OSPageWidth
    let content: Content

    public init(width: OSPageWidth = .regular, @ViewBuilder content: () -> Content) { (self.width, self.content) = (width, content()) }

    public var body: some View {
        ScrollView {
            content
                .padding(OSSpace.space8)
                .frame(maxWidth: width == .narrow ? OSGeometry.pageNarrowWidth : OSGeometry.pageWidth, alignment: .topLeading)
                .frame(maxWidth: .infinity)
                .disabled(!enabled)
        }
        .environment(\.isEnabled, true)
        .background { OSPaneBackground(.window) }
    }
}
