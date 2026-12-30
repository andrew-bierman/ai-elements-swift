import SwiftUI

/// Visual and semantic severity for `AISystemBanner`.
public enum AISystemBannerSeverity: String, CaseIterable, Equatable, Hashable, Sendable {
    case info
    case success
    case warning
    case rateLimited
    case error

    public var label: String {
        switch self {
        case .info: "Notice"
        case .success: "Ready"
        case .warning: "Warning"
        case .rateLimited: "Rate limit"
        case .error: "Error"
        }
    }

    public var systemImage: String {
        switch self {
        case .info: "info.circle.fill"
        case .success: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .rateLimited: "hourglass"
        case .error: "xmark.octagon.fill"
        }
    }

    public var tint: Color {
        switch self {
        case .info: .blue
        case .success: .green
        case .warning: .orange
        case .rateLimited: .purple
        case .error: .red
        }
    }
}

/// Optional primary/secondary action button displayed inside `AISystemBanner`.
public struct AISystemBannerAction: Equatable, Sendable {
    public let title: String
    public let icon: AIIconName?
    public let isProminent: Bool

    public init(title: String, icon: AIIconName? = nil, isProminent: Bool = true) {
        self.title = title
        self.icon = icon
        self.isProminent = isProminent
    }
}

/// Pure, unit-testable countdown and retry formatting helpers for `AISystemBanner`.
public enum AIRateLimitFormatter {
    /// Remaining whole seconds until `resetDate`, clamped to `>= 0`.
    public static func remainingSeconds(until resetDate: Date, from now: Date) -> TimeInterval {
        max(0, resetDate.timeIntervalSince(now))
    }

    /// True only while a future countdown still has time remaining.
    public static func requiresLiveCountdown(until resetDate: Date?, from now: Date) -> Bool {
        guard let resetDate else { return false }
        return resetDate.timeIntervalSince(now) > 0
    }

    /// Compact countdown copy (`"Ready now"`, `"Resets in 45s"`, `"Resets in 4m 12s"`, `"Resets in 2h 15m"`).
    public static func countdownLabel(until resetDate: Date, from now: Date) -> String {
        let remaining = remainingSeconds(until: resetDate, from: now)
        let whole = Int(remaining.rounded(.up))
        if whole <= 0 { return "Ready now" }
        if whole < 60 { return "Resets in \(whole)s" }
        if whole < 3_600 {
            let mins = whole / 60
            let secs = whole % 60
            return secs == 0 ? "Resets in \(mins)m" : "Resets in \(mins)m \(secs)s"
        }
        let hours = whole / 3_600
        let mins = (whole % 3_600) / 60
        return mins == 0 ? "Resets in \(hours)h" : "Resets in \(hours)h \(mins)m"
    }
}

/// Liquid Glass inline banner for rate-limit countdowns, quota notices, offline states,
/// and provider/guardrail alerts. Mounts a 1 Hz timer only while a future `resetDate` is active.
public struct AISystemBanner: View {
    private let severity: AISystemBannerSeverity
    private let title: String
    private let message: String?
    private let resetDate: Date?
    private let primaryAction: AISystemBannerAction?
    private let onPrimaryAction: (() -> Void)?
    private let onDismiss: (() -> Void)?

    @State private var actionTrigger = 0
    @State private var dismissTrigger = 0

    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 15

    public init(
        severity: AISystemBannerSeverity,
        title: String,
        message: String? = nil,
        resetDate: Date? = nil,
        primaryAction: AISystemBannerAction? = nil,
        onPrimaryAction: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.severity = severity
        self.title = title
        self.message = message
        self.resetDate = resetDate
        self.primaryAction = primaryAction
        self.onPrimaryAction = onPrimaryAction
        self.onDismiss = onDismiss
    }

    public var body: some View {
        AILiquidGlassContainer(spacing: 0) {
            Group {
                if let resetDate, AIRateLimitFormatter.requiresLiveCountdown(until: resetDate, from: Date()) {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        bannerContent(now: context.date)
                    }
                } else {
                    bannerContent(now: Date())
                }
            }
            .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                    .stroke(severity.tint.opacity(0.45), lineWidth: 1)
            )
        }
        .sensoryFeedback(.selection, trigger: actionTrigger)
        .sensoryFeedback(.selection, trigger: dismissTrigger)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(severity.label): \(title)")
    }

    private func bannerContent(now: Date) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: severity.systemImage)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(severity.tint)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let resetDate {
                        Text(AIRateLimitFormatter.countdownLabel(until: resetDate, from: now))
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(severity.tint)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(severity.tint.opacity(0.14), in: Capsule())
                    }
                }

                if let message, !message.isEmpty {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let primaryAction, let onPrimaryAction {
                    Button {
                        actionTrigger += 1
                        onPrimaryAction()
                    } label: {
                        HStack(spacing: 5) {
                            if let icon = primaryAction.icon {
                                AIIcon(icon, size: 12)
                            }
                            Text(primaryAction.title)
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: theme.minimumInteractiveSize)
                        .foregroundStyle(primaryAction.isProminent ? severity.tint : .primary)
                        .background(
                            primaryAction.isProminent ? severity.tint.opacity(0.14) : theme.surface,
                            in: Capsule()
                        )
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
            }

            Spacer(minLength: 4)

            if let onDismiss {
                Button {
                    dismissTrigger += 1
                    onDismiss()
                } label: {
                    AIIcon(.x, size: 12)
                        .foregroundStyle(theme.muted)
                        .frame(
                            minWidth: theme.minimumInteractiveSize,
                            minHeight: theme.minimumInteractiveSize
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss \(title)")
            }
        }
        .padding(padding)
    }
}

#if DEBUG
#Preview("System banners") {
    VStack(spacing: 12) {
        AISystemBanner(
            severity: .rateLimited,
            title: "Model quota reached",
            message: "Switch to a lighter model or retry automatically once the window resets.",
            resetDate: Date().addingTimeInterval(265),
            primaryAction: AISystemBannerAction(title: "Switch model", icon: .slidersHorizontal),
            onPrimaryAction: {},
            onDismiss: {}
        )
        AISystemBanner(
            severity: .warning,
            title: "Offline mode",
            message: "Local prompts will queue until network connectivity returns.",
            primaryAction: AISystemBannerAction(title: "Retry", icon: .rotateCcw),
            onPrimaryAction: {}
        )
        AISystemBanner(
            severity: .error,
            title: "Provider authentication failed",
            message: "API key was rejected with HTTP 401.",
            onDismiss: {}
        )
    }
    .padding(24)
    .frame(width: 440)
}
#endif
