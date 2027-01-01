import SwiftUI

/// Compile-time capability flags describing which interactive SwiftUI and system
/// affordances are natively available on the current Apple target platform.
public enum AIPlatformCapabilities: Sendable {
    /// Whether `AIPasteboard.copy(_:)` can write to a system clipboard on this platform.
    public static var supportsPasteboard: Bool { AIPasteboard.isSupported }

    /// Whether `.textSelection(.enabled)` is available on this platform.
    public static var supportsTextSelection: Bool {
        #if os(tvOS) || os(watchOS)
        false
        #else
        true
        #endif
    }

    /// Whether `.popover(...)` is available natively (tvOS and watchOS fall back to sheets).
    public static var supportsPopover: Bool {
        #if os(tvOS) || os(watchOS)
        false
        #else
        true
        #endif
    }

    /// Whether `.help(_:)` tooltips are supported on this platform.
    public static var supportsTooltip: Bool {
        #if os(tvOS) || os(watchOS)
        false
        #else
        true
        #endif
    }

    /// Whether pointer `.onHover` interactions are supported on this platform.
    public static var supportsHover: Bool {
        #if os(tvOS) || os(watchOS)
        false
        #else
        true
        #endif
    }

    /// Whether `ShareLink` is available on this platform.
    public static var supportsShareLink: Bool {
        #if os(tvOS)
        false
        #else
        true
        #endif
    }

    /// Whether SwiftUI 26 `.glassEffect` / `GlassEffectContainer` is compiled into this target.
    /// visionOS uses `.glassBackgroundEffect` / material fallbacks instead of `.glassEffect`.
    public static var supportsNativeLiquidGlass: Bool {
        #if compiler(>=6.2) && !os(visionOS)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *) {
            return true
        }
        return false
        #else
        return false
        #endif
    }
}

extension View {
    /// Enables text selection on macOS, iOS, iPadOS, and visionOS; no-op on tvOS and watchOS.
    @ViewBuilder
    func aiTextSelectionEnabled() -> some View {
        #if !os(tvOS) && !os(watchOS)
        textSelection(.enabled)
        #else
        self
        #endif
    }

    /// Attaches a tooltip on macOS, iOS, iPadOS, and visionOS; no-op on tvOS and watchOS.
    @ViewBuilder
    func aiTooltip(_ text: String) -> some View {
        #if !os(tvOS) && !os(watchOS)
        help(text)
        #else
        self
        #endif
    }

    /// Applies `.textFieldStyle(.plain)` where supported; falls back to the platform default on tvOS and watchOS.
    @ViewBuilder
    func aiPlainTextFieldStyle() -> some View {
        #if !os(tvOS) && !os(watchOS)
        textFieldStyle(.plain)
        #else
        self
        #endif
    }

    /// The platform's bordered text field; falls back to the default style on tvOS and watchOS.
    @ViewBuilder
    func aiTextFieldStyle() -> some View {
        #if !os(tvOS) && !os(watchOS)
        textFieldStyle(.roundedBorder)
        #else
        self
        #endif
    }

    /// A small capsule button for one choice in a row of filters. The selected one takes the theme's accent.
    func aiChoiceButtonStyle(isSelected: Bool) -> some View {
        modifier(AIChoiceButtonModifier(isSelected: isSelected))
    }

    /// A round icon button: filled with the theme's accent, or `tint`, for the main action; bordered for the others.
    func aiCircleButtonStyle(isProminent: Bool, tint: Color? = nil) -> some View {
        modifier(AICircleButtonModifier(isProminent: isProminent, tint: tint))
    }

    /// A control that floats above scrolling content: the system glass button where there is one.
    @ViewBuilder
    func aiFloatingButtonStyle() -> some View {
        #if compiler(>=6.2) && !os(visionOS)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
        #else
        buttonStyle(.bordered)
        #endif
    }

    /// Marks the selected row of a custom list that cannot be a `List`, such as one inside a chat message.
    func aiSelectionBackground(_ isSelected: Bool) -> some View {
        background(isSelected ? AnyShapeStyle(.tint.opacity(0.15)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
    }

    /// Caps a bar of icons and short labels at the first accessibility size, as system bars do, so it still fits
    /// across a phone. Use it on the bar only; text people read follows the full size.
    func aiControlBarTextSize() -> some View {
        dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Buttons that settle a request are large on iPhone and iPad, where the regular size is under 44 pt.
    @ViewBuilder
    func aiDecisionControlSize() -> some View {
        #if os(iOS)
        controlSize(.large)
        #else
        self
        #endif
    }

    /// Applies `.controlSize(.small)` on macOS, iOS, watchOS, and visionOS; no-op on tvOS.
    @ViewBuilder
    func aiSmallControlSize() -> some View {
        #if !os(tvOS)
        controlSize(.small)
        #else
        self
        #endif
    }

    /// Applies `.controlSize(.regular)` where supported; no-op on tvOS.
    @ViewBuilder
    func aiRegularControlSize() -> some View {
        #if !os(tvOS)
        controlSize(.regular)
        #else
        self
        #endif
    }

    /// Attaches pointer hover tracking on macOS, iOS, iPadOS, and visionOS; no-op on tvOS and watchOS.
    @ViewBuilder
    func aiOnHover(_ action: @escaping (Bool) -> Void) -> some View {
        #if !os(tvOS) && !os(watchOS)
        onHover(perform: action)
        #else
        self
        #endif
    }

    /// Applies `.menuStyle(.borderlessButton)` on macOS, iOS, and visionOS; falls back on tvOS and watchOS.
    @ViewBuilder
    func aiBorderlessMenuStyle() -> some View {
        #if !os(tvOS) && !os(watchOS)
        menuStyle(.borderlessButton)
        #else
        self
        #endif
    }

    /// Applies `.pickerStyle(.segmented)` where supported; falls back to the platform default on watchOS.
    @ViewBuilder
    func aiSegmentedPickerStyle() -> some View {
        #if !os(watchOS)
        pickerStyle(.segmented)
        #else
        self
        #endif
    }

    /// Applies `.menuStyle(.button)` and optional `.menuIndicator(.hidden)` on platforms that support menu styles.
    @ViewBuilder
    func aiButtonMenuStyle(hidesIndicator: Bool = false) -> some View {
        #if !os(watchOS)
        if hidesIndicator {
            menuStyle(.button)
                .menuIndicator(.hidden)
        } else {
            menuStyle(.button)
        }
        #else
        self
        #endif
    }

    /// Presents a popover on macOS, iOS, iPadOS, and visionOS, degrading cleanly to a sheet on tvOS and watchOS.
    @ViewBuilder
    func aiPopover<Content: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if !os(tvOS) && !os(watchOS)
        popover(isPresented: isPresented) { content().aiPopoverContent() }
        #else
        sheet(isPresented: isPresented) { content().aiPopoverContent() }
        #endif
    }

    /// Presents an edge-anchored popover where supported, degrading cleanly to a sheet on tvOS and watchOS.
    @ViewBuilder
    func aiPopover<Content: View>(
        isPresented: Binding<Bool>,
        arrowEdge: Edge,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if !os(tvOS) && !os(watchOS)
        popover(isPresented: isPresented, arrowEdge: arrowEdge) { content().aiPopoverContent() }
        #else
        sheet(isPresented: isPresented) { content().aiPopoverContent() }
        #endif
    }

    /// Presents a bounds-anchored popover where supported, degrading cleanly to a sheet on tvOS and watchOS.
    @ViewBuilder
    func aiRectBoundsPopover<Content: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if !os(tvOS) && !os(watchOS)
        popover(isPresented: isPresented, attachmentAnchor: .rect(.bounds)) { content().aiPopoverContent() }
        #else
        sheet(isPresented: isPresented) { content().aiPopoverContent() }
        #endif
    }

    /// Attaches arrow-key and escape navigation on platforms that support `.onKeyPress` (all except watchOS).
    @ViewBuilder
    func aiNavigationKeyHandlers(
        onDown: @escaping () -> Void,
        onUp: @escaping () -> Void,
        onEscape: @escaping () -> Void
    ) -> some View {
        #if !os(watchOS)
        onKeyPress(.downArrow) {
            onDown()
            return .handled
        }
        .onKeyPress(.upArrow) {
            onUp()
            return .handled
        }
        .onKeyPress(.escape) {
            onEscape()
            return .handled
        }
        #else
        self
        #endif
    }
}

private struct AIChoiceButtonModifier: ViewModifier {
    let isSelected: Bool
    @Environment(\.aiElementsTheme) private var theme

    func body(content: Content) -> some View {
        content
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(isSelected ? theme.accent : theme.muted)
            .aiSmallControlSize()
    }
}

private struct AICircleButtonModifier: ViewModifier {
    let isProminent: Bool
    let tint: Color?
    @Environment(\.aiElementsTheme) private var theme

    func body(content: Content) -> some View {
        Group {
            if isProminent {
                content.buttonStyle(.borderedProminent).tint(tint ?? theme.accent)
            } else {
                content.buttonStyle(.bordered)
            }
        }
        .buttonBorderShape(.circle)
        #if os(iOS)
        // The regular size is smaller than a fingertip.
        .controlSize(.large)
        #endif
    }
}
