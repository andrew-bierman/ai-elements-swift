import Foundation
#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Minimal clipboard helper shared by the copy affordances in this library.
///
/// The library never reads the clipboard; it only writes plain text that the
/// user explicitly asked to copy. On platforms without a system pasteboard
/// (tvOS and watchOS), `copy(_:)` is a safe no-op and `isSupported` is `false`.
public enum AIPasteboard: Sendable {
    /// True on platforms that expose a writable system pasteboard (macOS, iOS, iPadOS, visionOS).
    public static var isSupported: Bool {
        #if (canImport(UIKit) && !os(tvOS) && !os(watchOS)) || canImport(AppKit)
        true
        #else
        false
        #endif
    }

    /// Writes `string` to the system clipboard when supported by the current platform.
    public static func copy(_ string: String) {
        #if canImport(UIKit) && !os(tvOS) && !os(watchOS)
        UIPasteboard.general.string = string
        #elseif canImport(AppKit)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
        #endif
    }
}
