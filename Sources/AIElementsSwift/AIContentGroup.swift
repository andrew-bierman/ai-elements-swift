import SwiftUI

private struct AIIsInContentGroupKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside a content group, where a nested group stays flat instead of drawing a second box.
    var aiIsInContentGroup: Bool {
        get { self[AIIsInContentGroupKey.self] }
        set { self[AIIsInContentGroupKey.self] = newValue }
    }
}

extension View {
    /// Groups related content in the system `GroupBox`. Restyle every component at once with
    /// `.groupBoxStyle(_:)`. Liquid Glass is for controls, so content never uses it. Chips and menus pass
    /// `fillsWidth: false` to stay as wide as what they hold.
    func aiContentGroup(fillsWidth: Bool = true) -> some View {
        modifier(AIContentGroupModifier(maxWidth: fillsWidth ? .infinity : nil))
    }

    /// For a popover: its content is already in a box, so a group inside it stays flat.
    func aiPopoverContent() -> some View {
        environment(\.aiIsInContentGroup, true)
    }
}

private struct AIContentGroupModifier: ViewModifier {
    let maxWidth: CGFloat?
    @Environment(\.aiIsInContentGroup) private var isNested

    func body(content: Content) -> some View {
        #if os(tvOS) || os(watchOS)
        content.frame(maxWidth: maxWidth, alignment: .leading)
        #else
        if isNested {
            content.frame(maxWidth: maxWidth, alignment: .leading)
        } else {
            GroupBox {
                content
                    .frame(maxWidth: maxWidth, alignment: .leading)
                    .environment(\.aiIsInContentGroup, true)
                    #if os(macOS)
                    // The Mac's group box is made for form controls and leaves only a hairline around text.
                    .padding(6)
                    #endif
            }
        }
        #endif
    }
}

/// A leading title with trailing details. At accessibility text sizes the details move below the title, so
/// neither is squeezed or cut off.
struct AIAdaptiveRow<Title: View, Details: View>: View {
    @ViewBuilder let title: Title
    @ViewBuilder let details: Details
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            title.frame(maxWidth: .infinity, alignment: .leading)
            details
        }
    }
}

/// Copies text and confirms with a checkmark for two seconds.
struct AICopyButton: View {
    let label: String
    let text: () -> String
    @State private var copyCount = 0
    @State private var isCopied = false
    @Environment(\.aiElementsTheme) private var theme

    var body: some View {
        Button {
            AIPasteboard.copy(text())
            isCopied = true
            copyCount += 1
        } label: {
            Label(isCopied ? "Copied" : label, systemImage: isCopied ? "checkmark" : "doc.on.doc")
                .labelStyle(.iconOnly)
                .contentTransition(.symbolEffect(.replace))
                .contentShape(AIHitTarget(minimum: theme.minimumInteractiveSize))
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.success, trigger: copyCount)
        .aiTooltip(label)
        .task(id: copyCount) {
            guard copyCount > 0 else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { isCopied = false }
        }
    }
}

/// An ellipsis that opens a menu, for the actions that do not need to stay in reach.
struct AIMoreMenu<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 20

    var body: some View {
        #if os(watchOS)
        // There are no menus on the watch, so the actions sit in the row.
        content.labelStyle(.iconOnly).buttonStyle(.borderless)
        #else
        menu
        #endif
    }

    #if !os(watchOS)
    private var menu: some View {
        Menu {
            content
        } label: {
            Label(label, systemImage: "ellipsis")
                .labelStyle(.iconOnly)
                #if !os(macOS)
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
                #endif
        }
        .aiBorderlessMenuStyle()
        .fixedSize()
        #if os(macOS)
        .menuIndicator(.hidden)
        #else
        // A menu ignores a larger content shape, so give back the space its touch area adds.
        .padding(-max(0, (theme.minimumInteractiveSize - iconSize) / 2))
        #endif
        .aiTooltip(label)
    }
    #endif
}
