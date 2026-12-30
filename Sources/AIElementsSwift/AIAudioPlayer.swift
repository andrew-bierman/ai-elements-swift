import Foundation
import SwiftUI

/// Playback rates offered by `AIAudioPlayer`'s speed selector.
public enum AIPlaybackSpeed: Double, CaseIterable, Sendable, Equatable, Identifiable {
    case x1 = 1.0
    case x1_25 = 1.25
    case x1_5 = 1.5
    case x2 = 2.0

    public var id: Double { rawValue }

    /// The playback rate the host should apply to its player.
    public var rate: Double { rawValue }

    /// Compact selector label: `1x`, `1.25x`, `1.5x`, `2x`.
    public var label: String {
        switch self {
        case .x1: "1x"
        case .x1_25: "1.25x"
        case .x1_5: "1.5x"
        case .x2: "2x"
        }
    }

    /// Spoken form for VoiceOver.
    public var accessibilityLabel: String {
        switch self {
        case .x1: "Normal speed"
        case .x1_25: "1.25 times speed"
        case .x1_5: "1.5 times speed"
        case .x2: "2 times speed"
        }
    }

    /// The next speed in display order, wrapping back to `1x`.
    public var next: Self {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self) else { return .x1 }
        return all[(index + 1) % all.count]
    }

    /// The offered speed closest to an arbitrary host rate. Non-finite rates
    /// fall back to `1x`.
    public static func nearest(to rate: Double) -> Self {
        guard rate.isFinite else { return .x1 }
        return allCases.min { abs($0.rawValue - rate) < abs($1.rawValue - rate) } ?? .x1
    }
}

/// Pure time, progress, and waveform helpers behind `AIAudioPlayer`.
///
/// Every function tolerates NaN, infinite, and negative input so a host can
/// pass raw player values (e.g. an `AVPlayer` duration that is still
/// indefinite) without pre-validating them.
public enum AIAudioPlayback {
    /// Upper bound used when converting seconds to integers (~100 days),
    /// so absurd host values never trap on `Int` conversion.
    static let maximumFormattableSeconds: TimeInterval = 8_640_000

    /// Finite, non-negative seconds; anything else becomes zero.
    public static func sanitized(_ seconds: TimeInterval) -> TimeInterval {
        seconds.isFinite ? min(max(0, seconds), maximumFormattableSeconds) : 0
    }

    /// Clamps a fraction to `0...1`; non-finite fractions become zero.
    public static func clampFraction(_ fraction: Double) -> Double {
        fraction.isFinite ? min(1, max(0, fraction)) : 0
    }

    /// Elapsed time clamped to the duration. When the duration is unknown
    /// (zero) the elapsed time is only clamped to be non-negative.
    public static func clampedElapsed(_ elapsed: TimeInterval, duration: TimeInterval) -> TimeInterval {
        let total = sanitized(duration)
        let value = sanitized(elapsed)
        return total > 0 ? min(value, total) : value
    }

    /// Playback progress in `0...1`; zero when the duration is unknown.
    public static func progress(elapsed: TimeInterval, duration: TimeInterval) -> Double {
        let total = sanitized(duration)
        guard total > 0 else { return 0 }
        return clampFraction(sanitized(elapsed) / total)
    }

    /// The time a scrubber fraction maps to.
    public static func time(forProgress progress: Double, duration: TimeInterval) -> TimeInterval {
        sanitized(duration) * clampFraction(progress)
    }

    /// The fraction of the track a horizontal touch location represents.
    public static func fraction(forLocation x: CGFloat, width: CGFloat) -> Double {
        guard width > 0, width.isFinite, x.isFinite else { return 0 }
        return clampFraction(Double(x / width))
    }

    /// The target of a relative skip (e.g. ±15 s), clamped to the track.
    public static func skip(from elapsed: TimeInterval, by interval: TimeInterval, duration: TimeInterval) -> TimeInterval {
        let target = sanitized(elapsed) + (interval.isFinite ? interval : 0)
        let total = sanitized(duration)
        return total > 0 ? min(max(0, target), total) : max(0, target)
    }

    /// Clock-style time: `0:05`, `1:05`, `1:02:05`. Invalid input is `0:00`.
    public static func formatTime(_ seconds: TimeInterval) -> String {
        let total = Int(sanitized(seconds).rounded(.down))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let secs = total % 60
        if hours > 0 {
            return "\(hours):\(AINumberFormat.twoDigits(minutes)):\(AINumberFormat.twoDigits(secs))"
        }
        return "\(minutes):\(AINumberFormat.twoDigits(secs))"
    }

    /// Remaining time with a leading minus: `-1:00`.
    public static func formatRemaining(elapsed: TimeInterval, duration: TimeInterval) -> String {
        let remaining = max(0, sanitized(duration) - clampedElapsed(elapsed, duration: duration))
        return "-" + formatTime(remaining)
    }

    /// Spoken time for VoiceOver: `1 minute 5 seconds`, `2 hours`, `0 seconds`.
    public static func spokenTime(_ seconds: TimeInterval) -> String {
        let total = Int(sanitized(seconds).rounded(.down))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let secs = total % 60
        func unit(_ value: Int, _ singular: String) -> String {
            "\(value) \(singular)\(value == 1 ? "" : "s")"
        }
        var parts: [String] = []
        if hours > 0 { parts.append(unit(hours, "hour")) }
        if minutes > 0 { parts.append(unit(minutes, "minute")) }
        if secs > 0 || parts.isEmpty { parts.append(unit(secs, "second")) }
        return parts.joined(separator: " ")
    }

    /// Scrubber value for VoiceOver: `1 minute 5 seconds of 3 minutes`.
    public static func accessibilityValue(elapsed: TimeInterval, duration: TimeInterval) -> String {
        let total = sanitized(duration)
        let current = spokenTime(clampedElapsed(elapsed, duration: duration))
        return total > 0 ? "\(current) of \(spokenTime(total))" : current
    }

    /// Resamples raw amplitude samples into `barCount` peaks normalized to
    /// `0...1`. Negative samples count by magnitude; non-finite samples are
    /// silent. Short inputs are stretched, long inputs keep each bucket's peak.
    public static func normalizedWaveform(_ samples: [Double], barCount: Int) -> [Double] {
        guard barCount > 0, !samples.isEmpty else { return [] }
        let magnitudes = samples.map { $0.isFinite ? abs($0) : 0 }
        let count = magnitudes.count
        var buckets: [Double] = []
        buckets.reserveCapacity(barCount)
        for index in 0..<barCount {
            let start = index * count / barCount
            let end = min(count, max(start + 1, (index + 1) * count / barCount))
            buckets.append(magnitudes[start..<end].max() ?? 0)
        }
        let peak = buckets.max() ?? 0
        guard peak > 0 else { return Array(repeating: 0, count: barCount) }
        return buckets.map { $0 / peak }
    }

    /// How many leading waveform bars render as already played.
    public static func playedBarCount(progress: Double, barCount: Int) -> Int {
        guard barCount > 0 else { return 0 }
        return min(barCount, Int((clampFraction(progress) * Double(barCount)).rounded(.down)))
    }
}

/// Host-driven Liquid Glass audio playback bar.
///
/// The view owns no audio session, `AVPlayer`, or network work: the host
/// reports `isPlaying`, `elapsed`, and `duration`, and reacts to the
/// play/pause, seek, and speed callbacks. Pass amplitude `waveform` samples
/// to render bars; otherwise a plain scrubber track is shown. The scrubber
/// is a VoiceOver adjustable element that skips by `skipInterval`.
public struct AIAudioPlayer: View {
    private let title: String?
    private let isPlaying: Bool
    private let isLoading: Bool
    private let elapsed: TimeInterval
    private let duration: TimeInterval
    private let waveform: [Double]
    private let barCount: Int
    private let speed: AIPlaybackSpeed
    private let skipInterval: TimeInterval
    private let onPlayPause: () -> Void
    private let onSeek: ((TimeInterval) -> Void)?
    private let onSpeedChange: ((AIPlaybackSpeed) -> Void)?

    @State private var scrubFraction: Double?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var playButtonSize: CGFloat = 36
    @ScaledMetric(relativeTo: .body) private var playIconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .body) private var trackHeight: CGFloat = 28
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 10

    public init(
        title: String? = nil,
        isPlaying: Bool,
        isLoading: Bool = false,
        elapsed: TimeInterval,
        duration: TimeInterval,
        waveform: [Double] = [],
        barCount: Int = 40,
        speed: AIPlaybackSpeed = .x1,
        skipInterval: TimeInterval = 15,
        onPlayPause: @escaping () -> Void,
        onSeek: ((TimeInterval) -> Void)? = nil,
        onSpeedChange: ((AIPlaybackSpeed) -> Void)? = nil
    ) {
        self.title = title
        self.isPlaying = isPlaying
        self.isLoading = isLoading
        self.elapsed = elapsed
        self.duration = duration
        self.waveform = waveform
        self.barCount = max(1, barCount)
        self.speed = speed
        self.skipInterval = skipInterval.isFinite && skipInterval > 0
            ? min(skipInterval, AIAudioPlayback.maximumFormattableSeconds)
            : 15
        self.onPlayPause = onPlayPause
        self.onSeek = onSeek
        self.onSpeedChange = onSpeedChange
    }

    /// Trimmed player title, or `nil` when empty or whitespace-only.
    nonisolated public static func normalizedTitle(_ title: String?) -> String? {
        guard let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private var animate: Bool { AIHIG.shouldAnimate(reduceMotion: reduceMotion) }
    private var hitTarget: CGFloat { theme.minimumInteractiveSize }
    private var displayTitle: String? { Self.normalizedTitle(title) }
    private var hasDuration: Bool { AIAudioPlayback.sanitized(duration) > 0 }
    private var canSeek: Bool { onSeek != nil && hasDuration && !isLoading }

    private var displayProgress: Double {
        scrubFraction ?? AIAudioPlayback.progress(elapsed: elapsed, duration: duration)
    }

    private var displayElapsed: TimeInterval {
        if let scrubFraction {
            return AIAudioPlayback.time(forProgress: scrubFraction, duration: duration)
        }
        return AIAudioPlayback.clampedElapsed(elapsed, duration: duration)
    }

    public var body: some View {
        HStack(spacing: 12) {
            playButton
            VStack(alignment: .leading, spacing: 4) {
                if let displayTitle {
                    Text(displayTitle)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                }
                scrubber
                HStack {
                    Text(AIAudioPlayback.formatTime(displayElapsed))
                    Spacer(minLength: 8)
                    Text(hasDuration ? AIAudioPlayback.formatTime(duration) : "--:--")
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
            }
            if onSpeedChange != nil {
                speedSelector
            }
        }
        .padding(padding)
        .liquidGlassSurface(cornerRadius: theme.glassCornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(theme.border, lineWidth: 1)
        )
        .animation(animate ? .easeInOut(duration: 0.16) : nil, value: isPlaying)
        .animation(animate ? .easeInOut(duration: 0.16) : nil, value: isLoading)
        .sensoryFeedback(.selection, trigger: isPlaying)
        .sensoryFeedback(.selection, trigger: speed)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(displayTitle ?? "Audio player")
        .aiAudioMagicTap { if !isLoading { onPlayPause() } }
    }

    // MARK: - Play / pause

    private var playButton: some View {
        Button(action: onPlayPause) {
            ZStack {
                Circle().fill(theme.accent)
                if isLoading {
                    ProgressView()
                        .aiSmallControlSize()
                        .tint(.white)
                } else {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: playIconSize, height: playIconSize)
                        .foregroundStyle(.white)
                        .offset(x: isPlaying ? 0 : playIconSize * 0.08)
                }
            }
            .frame(width: playButtonSize, height: playButtonSize)
            .frame(
                minWidth: AIHIG.hitTargetSize(for: playButtonSize, minimum: hitTarget),
                minHeight: AIHIG.hitTargetSize(for: playButtonSize, minimum: hitTarget)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "Loading audio" : (isPlaying ? "Pause" : "Play"))
        .accessibilityHint(isLoading ? "Audio is loading" : (isPlaying ? "Pauses playback" : "Starts playback"))
    }

    // MARK: - Scrubber

    private var scrubber: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            track(progress: displayProgress, width: width)
                .frame(width: width, height: proxy.size.height)
                .contentShape(Rectangle())
                .gesture(seekGesture(width: width), including: canSeek ? .all : .none)
        }
        .frame(height: trackHeight)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue(AIAudioPlayback.accessibilityValue(elapsed: displayElapsed, duration: duration))
        .accessibilityHint(canSeek ? "Adjust to skip \(AIAudioPlayback.spokenTime(skipInterval))" : "")
        .accessibilityAdjustableAction { direction in
            guard canSeek, let onSeek else { return }
            switch direction {
            case .increment:
                onSeek(AIAudioPlayback.skip(from: elapsed, by: skipInterval, duration: duration))
            case .decrement:
                onSeek(AIAudioPlayback.skip(from: elapsed, by: -skipInterval, duration: duration))
            @unknown default:
                break
            }
        }
    }

    private func seekGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                scrubFraction = AIAudioPlayback.fraction(forLocation: value.location.x, width: width)
            }
            .onEnded { value in
                let fraction = AIAudioPlayback.fraction(forLocation: value.location.x, width: width)
                scrubFraction = nil
                onSeek?(AIAudioPlayback.time(forProgress: fraction, duration: duration))
            }
    }

    @ViewBuilder
    private func track(progress: Double, width: CGFloat) -> some View {
        let bars = AIAudioPlayback.normalizedWaveform(waveform, barCount: barCount)
        if bars.isEmpty {
            let filled = max(0, width * CGFloat(progress))
            let thumb: CGFloat = 10
            ZStack(alignment: .leading) {
                Capsule().fill(theme.border).frame(height: 4)
                Capsule().fill(theme.accent).frame(width: filled, height: 4)
                Circle()
                    .fill(theme.accent)
                    .frame(width: thumb, height: thumb)
                    .offset(x: min(max(0, filled - thumb / 2), max(0, width - thumb)))
            }
            .frame(maxHeight: .infinity)
        } else {
            let played = AIAudioPlayback.playedBarCount(progress: progress, barCount: bars.count)
            HStack(alignment: .center, spacing: 2) {
                ForEach(bars.indices, id: \.self) { index in
                    Capsule()
                        .fill(index < played ? theme.accent : theme.muted.opacity(0.35))
                        .frame(maxWidth: .infinity)
                        .frame(height: max(3, trackHeight * CGFloat(bars[index])))
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Speed

    private var speedSelector: some View {
        Menu {
            ForEach(AIPlaybackSpeed.allCases) { option in
                Button {
                    onSpeedChange?(option)
                } label: {
                    if option == speed {
                        Label(option.label, systemImage: AIIconName.check.systemName)
                    } else {
                        Text(option.label)
                    }
                }
            }
        } label: {
            Text(speed.label)
                .font(.caption.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(theme.surface, in: Capsule())
                .overlay(Capsule().stroke(theme.border, lineWidth: 1))
                .frame(minWidth: hitTarget, minHeight: hitTarget)
                .contentShape(Rectangle())
        }
        .aiButtonMenuStyle(hidesIndicator: true)
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("Playback speed")
        .accessibilityValue(speed.accessibilityLabel)
        .accessibilityHint("Choose a playback speed")
    }
}

private extension View {
    @ViewBuilder
    func aiAudioMagicTap(_ action: @escaping () -> Void) -> some View {
        #if os(macOS)
        self
        #else
        accessibilityAction(.magicTap, action)
        #endif
    }
}

#if DEBUG
#Preview("Audio player") {
    VStack(alignment: .leading, spacing: 16) {
        AIAudioPlayer(
            title: "Voice reply",
            isPlaying: true,
            elapsed: 42,
            duration: 128,
            waveform: (0..<120).map { abs(sin(Double($0) / 6)) * Double(($0 % 7) + 3) },
            speed: .x1_5,
            onPlayPause: {},
            onSeek: { _ in },
            onSpeedChange: { _ in }
        )
        AIAudioPlayer(
            title: "Podcast summary",
            isPlaying: false,
            elapsed: 610,
            duration: 3_725,
            onPlayPause: {},
            onSeek: { _ in },
            onSpeedChange: { _ in }
        )
        AIAudioPlayer(isPlaying: false, isLoading: true, elapsed: 0, duration: .nan, onPlayPause: {})
    }
    .padding(24)
    .frame(width: 420)
}
#endif
