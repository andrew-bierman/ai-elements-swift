import SwiftUI

/// What the assistant is doing right now. Supplied by the host.
public enum AIStreamingPhase: String, Sendable, Equatable, CaseIterable {
    case thinking, streaming, usingTool, completed

    public var label: String {
        switch self {
        case .thinking: "Thinking"
        case .streaming: "Responding"
        case .usingTool: "Using tools"
        case .completed: "Done"
        }
    }

    public var icon: AIIconName {
        switch self {
        case .thinking: .brain
        case .streaming: .ellipsis
        case .usingTool: .wrench
        case .completed: .circleCheckBig
        }
    }

    public var isActive: Bool { self != .completed }
}

/// Pure elapsed-time helpers.
public enum AIStreamingElapsed {
    /// Whether a live 1 Hz timer should run (active phase with no fixed `finishedAt`).
    public static func requiresLiveTimer(phase: AIStreamingPhase, finishedAt: Date?) -> Bool {
        phase.isActive && finishedAt == nil
    }

    /// Seconds between start and `end` (or `now` while active), never negative.
    public static func seconds(startedAt: Date, finishedAt: Date?, now: Date) -> TimeInterval {
        max(0, (finishedAt ?? now).timeIntervalSince(startedAt))
    }

    /// "0:07", "1:05", "1:02:03".
    public static func clock(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(min(seconds.rounded(.down), 31_536_000))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0
            ? "\(h):\(m < 10 ? "0" : "")\(m):\(s < 10 ? "0" : "")\(s)"
            : "\(m):\(s < 10 ? "0" : "")\(s)"
    }

    /// VoiceOver-friendly: "1 minute 5 seconds".
    public static func spoken(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0 seconds" }
        let total = Int(min(seconds.rounded(.down), 31_536_000))
        let m = total / 60, s = total % 60
        let sec = "\(s) \(s == 1 ? "second" : "seconds")"
        return m == 0 ? sec : "\(m) \(m == 1 ? "minute" : "minutes") \(sec)"
    }
}

/// An adaptive status capsule with a live elapsed timer. Uses Liquid Glass on
/// iOS/macOS 26 and a material fallback elsewhere or under Reduce
/// Transparency. Ticks at 1 Hz only while active; the clock freezes once
/// `finishedAt` is set or the phase is `.completed`.
public struct AIStreamingIndicator: View {
    private let phase: AIStreamingPhase
    private let startedAt: Date
    private let finishedAt: Date?
    private let detail: String?
    private let settledDate: Date
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .footnote) private var hPadding: CGFloat = 12
    @ScaledMetric(relativeTo: .footnote) private var vPadding: CGFloat = 8

    public init(phase: AIStreamingPhase, startedAt: Date, finishedAt: Date? = nil, detail: String? = nil) {
        self.phase = phase
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.detail = detail
        self.settledDate = finishedAt ?? Date()
    }

    private var needsLiveTimer: Bool {
        AIStreamingElapsed.requiresLiveTimer(phase: phase, finishedAt: finishedAt)
    }

    public var body: some View {
        Group {
            if needsLiveTimer {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    pill(now: context.date)
                }
            } else {
                pill(now: settledDate)
            }
        }
        .sensoryFeedback(.success, trigger: phase == .completed)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: phase)
    }

    private func pill(now: Date) -> some View {
        let end = phase.isActive ? finishedAt : (finishedAt ?? now)
        let elapsed = AIStreamingElapsed.seconds(startedAt: startedAt, finishedAt: end, now: now)
        return HStack(spacing: 8) {
            AIIcon(phase.icon, size: iconSize)
                .foregroundStyle(phase.isActive ? theme.accent : theme.muted)
                .opacity(phase.isActive && !reduceMotion ? 0.9 : 1)
                .accessibilityHidden(true)
            Group {
                if phase.isActive && !reduceMotion { AIShimmer(title) } else { Text(title) }
            }.font(.footnote.weight(.medium))
            Text(AIStreamingElapsed.clock(elapsed))
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, hPadding)
        .padding(.vertical, vPadding)
        .liquidGlassSurface(cornerRadius: 999)
        .overlay(Capsule().stroke(theme.border, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(AIStreamingElapsed.spoken(elapsed))
    }

    private var title: String {
        guard let detail, !detail.isEmpty else { return phase.label }
        return "\(phase.label) · \(detail)"
    }
}

#if DEBUG
#Preview("Streaming indicator") {
    VStack(alignment: .leading, spacing: 14) {
        AIStreamingIndicator(phase: .thinking, startedAt: Date().addingTimeInterval(-7))
        AIStreamingIndicator(phase: .usingTool, startedAt: Date().addingTimeInterval(-65), detail: "Search meetings")
        AIStreamingIndicator(phase: .streaming, startedAt: Date().addingTimeInterval(-20))
        AIStreamingIndicator(phase: .completed, startedAt: Date().addingTimeInterval(-42), finishedAt: Date().addingTimeInterval(-2))
    }.padding(24)
}
#endif
