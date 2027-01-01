import SwiftUI

/// The arrow beside anything that opens in place: it points right when closed and down when open.
struct AIChevron: View {
    let isExpanded: Bool
    @Environment(\.aiElementsTheme) private var theme

    var body: some View {
        Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(theme.muted)
            .rotationEffect(.degrees(isExpanded ? 90 : 0))
            .accessibilityHidden(true)
    }
}

/// Grows a small control's touch area to the recommended size without adding empty space around it.
struct AIHitTarget: Shape {
    var minimum = AIHIG.minimumInteractiveSize

    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: min(0, (rect.width - minimum) / 2), dy: min(0, (rect.height - minimum) / 2)))
    }
}

#if !os(tvOS) && !os(watchOS)
/// The disclosure the components use: the whole title opens it on every platform, the title keeps its own
/// colour instead of the app's tint, and the arrow is quiet. Use it on your own groups to match:
/// `.disclosureGroupStyle(.aiElements)`.
public struct AIDisclosureStyle: DisclosureGroupStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil) {
                    configuration.isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                    AIChevron(isExpanded: configuration.isExpanded)
                }
                .contentShape(AIHitTarget())
            }
            .buttonStyle(.plain)
            .accessibilityValue(configuration.isExpanded ? "Expanded" : "Collapsed")
            if configuration.isExpanded {
                configuration.content
            }
        }
    }
}

public extension DisclosureGroupStyle where Self == AIDisclosureStyle {
    static var aiElements: AIDisclosureStyle { AIDisclosureStyle() }
}
#endif

extension View {
    @ViewBuilder
    func aiDisclosureStyle() -> some View {
        #if !os(tvOS) && !os(watchOS)
        disclosureGroupStyle(AIDisclosureStyle())
        #else
        self
        #endif
    }
}

/// Content that may be wider than its box. It scrolls sideways, and the far edge fades to show there is more.
struct AISidewaysScroll<Content: View>: View {
    var showsIndicators = true
    @ViewBuilder let content: Content
    private let fade: CGFloat = 24

    var body: some View {
        ScrollView(.horizontal, showsIndicators: showsIndicators) {
            // The same space at the end lets the last words scroll clear of the fade.
            content.padding(.trailing, fade)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .scrollIndicatorsFlash(onAppear: showsIndicators)
        .mask {
            HStack(spacing: 0) {
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fade)
                    .flipsForRightToLeftLayoutDirection(true)
            }
        }
    }
}
