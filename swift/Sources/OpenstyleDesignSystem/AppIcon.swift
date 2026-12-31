import AppKit
import SwiftUI

/// The icon of another app on this Mac, for example in the list of the apps of a tone. macOS gives the picture, so this system ships no brand of another company.
/// Without an app, for example for a web site, it shows a symbol. It is hidden from VoiceOver: put the name next to it.
public struct OSAppIcon: View {
    let app: URL?
    let fallback: OSSymbol

    /// `app` is the bundle on the disk, from `NSRunningApplication.bundleURL` or `NSWorkspace.urlForApplication`.
    public init(_ app: URL?, fallback: OSSymbol = .appWindow) { (self.app, self.fallback) = (app, fallback) }

    public var body: some View {
        Group {
            if let app {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable()
            } else {
                OSIcon(fallback).foregroundStyle(OSColor.Neutral.mutedForeground)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(OSColor.Neutral.secondary, in: .rect(cornerRadius: OSRadius.sm, style: .circular))
            }
        }
        .frame(width: OSGeometry.appIconSize, height: OSGeometry.appIconSize)
        .accessibilityHidden(true)
    }
}
