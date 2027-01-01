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
    /// `.groupBoxStyle(_:)`. Liquid Glass is for controls, so content never uses it.
    func aiContentGroup() -> some View {
        modifier(AIContentGroupModifier())
    }
}

private struct AIContentGroupModifier: ViewModifier {
    @Environment(\.aiIsInContentGroup) private var isNested

    func body(content: Content) -> some View {
        #if os(tvOS) || os(watchOS)
        content.frame(maxWidth: .infinity, alignment: .leading)
        #else
        if isNested {
            content.frame(maxWidth: .infinity, alignment: .leading)
        } else {
            GroupBox {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.aiIsInContentGroup, true)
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
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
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
