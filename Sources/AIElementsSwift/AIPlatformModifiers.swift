import SwiftUI

extension View {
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
        if #available(iOS 26.0, macOS 26.0, *) {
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

    /// Applies `.menuStyle(.button)` and optional `.menuIndicator(.hidden)`.
    @ViewBuilder
    func aiButtonMenuStyle(hidesIndicator: Bool = false) -> some View {
        if hidesIndicator {
            menuStyle(.button)
                .menuIndicator(.hidden)
        } else {
            menuStyle(.button)
        }
    }

    /// Presents a popover that pads its content.
    @ViewBuilder
    func aiPopover<Content: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        popover(isPresented: isPresented) { content().aiPopoverContent() }
    }

    /// The same, with a preferred edge for the arrow.
    @ViewBuilder
    func aiPopover<Content: View>(
        isPresented: Binding<Bool>,
        arrowEdge: Edge,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        popover(isPresented: isPresented, arrowEdge: arrowEdge) { content().aiPopoverContent() }
    }

    /// The same, anchored to the whole control.
    @ViewBuilder
    func aiRectBoundsPopover<Content: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        popover(isPresented: isPresented, attachmentAnchor: .rect(.bounds)) { content().aiPopoverContent() }
    }

    /// Arrow-key and Escape navigation.
    @ViewBuilder
    func aiNavigationKeyHandlers(
        onDown: @escaping () -> Void,
        onUp: @escaping () -> Void,
        onEscape: @escaping () -> Void
    ) -> some View {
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
            .controlSize(.small)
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
