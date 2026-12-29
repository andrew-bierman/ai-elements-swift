import Foundation
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Minimal clipboard helper shared by the copy affordances in this library.
///
/// The library never reads the clipboard; it only writes plain text that the
/// user explicitly asked to copy.
public enum AIPasteboard {
    /// Writes `string` to the system clipboard.
    public static func copy(_ string: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = string
        #elseif canImport(AppKit)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
        #endif
    }
}
