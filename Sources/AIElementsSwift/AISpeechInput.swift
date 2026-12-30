import Foundation
import SwiftUI

/// Events a host feeds through `AISpeechInputState.applying(_:)` when it
/// wants the component's reference state machine instead of its own.
public enum AISpeechInputEvent: Sendable, Equatable {
    /// The user asked to start (or retry) dictation.
    case start
    /// The user finished speaking and wants the audio transcribed.
    case confirm
    /// The user abandoned the recording or dismissed an error.
    case cancel
    /// The recognizer delivered its final transcript.
    case finishTranscription
    /// Recording or recognition failed with a user-facing message.
    case fail(String)
    /// Return to idle unconditionally.
    case reset
}

/// Haptic moments emitted by `AISpeechInput` state changes.
public enum AISpeechHaptic: Sendable, Equatable {
    case start
    case confirm
    case cancel
    case error
}

/// The dictation lifecycle shown by `AISpeechInput`.
///
/// `idle → listening → transcribing → idle`, with `cancel` returning to idle
/// and `fail` jumping to `error` from anywhere. The host owns the real state
/// (microphone, recognizer); `applying(_:)` is a pure reference reducer.
public enum AISpeechInputState: Sendable, Equatable {
    case idle
    case listening
    case transcribing
    case error(String)

    /// Fallback copy when a host reports an empty error message.
    public static let defaultErrorMessage = "Something went wrong"

    public var isIdle: Bool { self == .idle }
    public var isListening: Bool { self == .listening }
    public var isTranscribing: Bool { self == .transcribing }

    public var isError: Bool {
        if case .error = self { return true }
        return false
    }

    /// Listening or transcribing: work is in flight.
    public var isActive: Bool { isListening || isTranscribing }

    /// Dictation can be started (or retried) from idle and error.
    public var canStart: Bool { isIdle || isError }

    /// In-flight work can be cancelled.
    public var canCancel: Bool { isActive }

    /// Only a live recording can be confirmed for transcription.
    public var canConfirm: Bool { isListening }

    /// The live level meter is only meaningful while listening.
    public var showsLevelMeter: Bool { isListening }

    /// The user-facing error message, normalized, when in `error`.
    public var errorMessage: String? {
        guard case let .error(message) = self else { return nil }
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultErrorMessage : trimmed
    }

    /// Primary copy for the pill.
    public var title: String {
        switch self {
        case .idle: "Tap to dictate"
        case .listening: "Listening…"
        case .transcribing: "Transcribing…"
        case .error: errorMessage ?? Self.defaultErrorMessage
        }
    }

    /// State summary for VoiceOver.
    public var accessibilityValue: String {
        switch self {
        case .idle: "Not recording"
        case .listening: "Recording"
        case .transcribing: "Transcribing"
        case .error: "Error: \(errorMessage ?? Self.defaultErrorMessage)"
        }
    }

    /// Reference transition table. Events that make no sense in the current
    /// state leave it unchanged; `fail` and `reset` apply from any state.
    public func applying(_ event: AISpeechInputEvent) -> Self {
        switch (self, event) {
        case (_, .fail(let message)): .error(message)
        case (_, .reset): .idle
        case (.idle, .start), (.error, .start): .listening
        case (.listening, .confirm): .transcribing
        case (.transcribing, .finishTranscription): .idle
        case (.listening, .cancel), (.transcribing, .cancel), (.error, .cancel): .idle
        default: self
        }
    }

    /// The haptic a transition should play, if any.
    public static func haptic(from old: Self, to new: Self) -> AISpeechHaptic? {
        guard old != new else { return nil }
        switch (old, new) {
        case (_, .error): return .error
        case (_, .listening): return .start
        case (.listening, .transcribing), (.transcribing, .idle): return .confirm
        case (.listening, .idle): return .cancel
        default: return nil
        }
    }
}

/// Pure audio-level helpers behind the `AISpeechInput` meter.
public enum AISpeechLevel {
    /// Decibel floor treated as silence when normalizing dBFS readings.
    public static let defaultFloorDecibels: Double = -50

    /// Clamps a level to `0...1`; non-finite levels are silent.
    public static func normalize(_ level: Double) -> Double {
        level.isFinite ? min(1, max(0, level)) : 0
    }

    /// Maps a dBFS reading (e.g. `AVAudioRecorder.averagePower`) to `0...1`
    /// linearly between `floor` (silence) and 0 dB (full scale). An invalid
    /// floor (non-finite or not negative) falls back to the default.
    public static func normalize(decibels: Double, floor: Double = defaultFloorDecibels) -> Double {
        guard !decibels.isNaN else { return 0 }
        let lower = floor.isFinite && floor < 0 ? floor : defaultFloorDecibels
        if decibels <= lower { return 0 }
        if decibels >= 0 { return 1 }
        return (decibels - lower) / -lower
    }

    /// One-pole smoothing with a fast attack and slower release so the meter
    /// jumps up with speech and decays gently.
    public static func smoothed(previous: Double, current: Double, attack: Double = 0.6, release: Double = 0.2) -> Double {
        let from = normalize(previous)
        let to = normalize(current)
        let factor = normalize(to > from ? attack : release)
        return from + (to - from) * factor
    }

    /// Bar heights in `0...1` for a symmetric meter: the centre bar tracks
    /// the level and the edges taper to 40%, never below `minimum`.
    public static func barHeights(level: Double, barCount: Int, minimum: Double = 0.12) -> [Double] {
        guard barCount > 0 else { return [] }
        let value = normalize(level)
        let floor = normalize(minimum)
        let center = Double(barCount - 1) / 2
        return (0..<barCount).map { index in
            let distance = center > 0 ? abs(Double(index) - center) / center : 0
            let envelope = 1 - 0.6 * distance
            return max(floor, min(1, value * envelope))
        }
    }

    /// Clock-style recording time, matching `AIAudioPlayer`: `0:05`, `1:05`.
    public static func formatElapsed(_ seconds: TimeInterval) -> String {
        AIAudioPlayback.formatTime(seconds)
    }
}

/// Host-driven voice / dictation input pill.
///
/// The host owns the microphone, permissions, and speech recognizer; it
/// reports `state`, a normalized `level` (see `AISpeechLevel`), the
/// recording `elapsed` time, and an optional live `transcript`. Callbacks:
/// `onStart` (start or retry), `onCancel` (abandon or dismiss an error),
/// and `onConfirm` (stop recording and transcribe).
public struct AISpeechInput: View {
    private let state: AISpeechInputState
    private let level: Double
    private let elapsed: TimeInterval
    private let transcript: String?
    private let barCount: Int
    private let onStart: () -> Void
    private let onCancel: (() -> Void)?
    private let onConfirm: (() -> Void)?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var buttonSize: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var meterHeight: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var barWidth: CGFloat = 3
    @ScaledMetric(relativeTo: .body) private var padding: CGFloat = 6

    public init(
        state: AISpeechInputState,
        level: Double = 0,
        elapsed: TimeInterval = 0,
        transcript: String? = nil,
        barCount: Int = 24,
        onStart: @escaping () -> Void,
        onCancel: (() -> Void)? = nil,
        onConfirm: (() -> Void)? = nil
    ) {
        self.state = state
        self.level = AISpeechLevel.normalize(level)
        self.elapsed = elapsed
        self.transcript = transcript
        self.barCount = max(1, barCount)
        self.onStart = onStart
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    /// Trimmed live transcript, or `nil` when there is nothing to show.
    nonisolated public static func normalizedTranscript(_ transcript: String?) -> String? {
        guard let trimmed = transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private var animate: Bool { AIHIG.shouldAnimate(reduceMotion: reduceMotion) }
    private var hitTarget: CGFloat { AIHIG.hitTargetSize(for: buttonSize, minimum: theme.minimumInteractiveSize) }
    private var liveTranscript: String? { Self.normalizedTranscript(transcript) }

    private var cornerRadius: CGFloat {
        liveTranscript == nil ? (hitTarget + padding * 2) / 2 : theme.glassCornerRadius
    }

    private var strokeColor: Color {
        switch state {
        case .listening: theme.accent.opacity(0.55)
        case .error: Color.red.opacity(0.45)
        case .idle, .transcribing: theme.border
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let liveTranscript {
                Text(liveTranscript)
                    .font(.callout)
                    .foregroundStyle(theme.muted)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.top, 6)
                    .transition(.opacity)
                    .accessibilityLabel("Live transcript")
                    .accessibilityValue(liveTranscript)
            }
            HStack(spacing: 8) {
                row
            }
        }
        .padding(padding)
        .liquidGlassSurface(style: .interactive, cornerRadius: cornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(strokeColor, lineWidth: state.isListening ? 1.25 : 1)
        )
        .animation(animate ? .easeInOut(duration: 0.2) : nil, value: state)
        .animation(animate ? .easeInOut(duration: 0.2) : nil, value: liveTranscript)
        .sensoryFeedback(trigger: state) { old, new in
            AISpeechInputState.haptic(from: old, to: new)?.sensoryFeedback
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Voice input")
        .accessibilityValue(state.accessibilityValue)
    }

    // MARK: - Rows

    @ViewBuilder private var row: some View {
        switch state {
        case .idle:
            circleButton(systemName: "mic.fill", label: "Start dictation",
                         hint: "Starts recording your voice", prominent: true, action: onStart)
            Text(state.title)
                .font(.callout)
                .foregroundStyle(theme.muted)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
        case .listening:
            if let onCancel {
                circleButton(systemName: "xmark", label: "Cancel recording",
                             hint: "Discards this recording", prominent: false, action: onCancel)
            }
            Image(systemName: "mic.fill")
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(Color.red)
                .symbolEffect(.pulse, isActive: animate)
                .accessibilityHidden(true)
            levelMeter
            Text(AISpeechLevel.formatElapsed(elapsed))
                .font(.callout.monospacedDigit())
                .foregroundStyle(theme.muted)
                .accessibilityLabel("Recording time")
                .accessibilityValue(AIAudioPlayback.spokenTime(elapsed))
            if let onConfirm {
                circleButton(systemName: "arrow.up", label: "Finish recording",
                             hint: "Stops recording and transcribes it", prominent: true, action: onConfirm)
            }
        case .transcribing:
            if let onCancel {
                circleButton(systemName: "xmark", label: "Cancel transcription",
                             hint: "Stops transcribing and discards the recording", prominent: false, action: onCancel)
            }
            ProgressView()
                .aiSmallControlSize()
                .accessibilityHidden(true)
            Text(state.title)
                .font(.callout)
                .foregroundStyle(theme.muted)
            Spacer(minLength: 0)
        case .error:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(Color.red)
                .padding(.leading, 8)
                .accessibilityHidden(true)
            Text(state.title)
                .font(.callout)
                .foregroundStyle(.primary)
                .lineLimit(2)
            Spacer(minLength: 0)
            circleButton(systemName: "arrow.clockwise", label: "Try again",
                         hint: "Starts recording again", prominent: true, action: onStart)
            if let onCancel {
                circleButton(systemName: "xmark", label: "Dismiss error",
                             hint: "Returns to the idle state", prominent: false, action: onCancel)
            }
        }
    }

    private var levelMeter: some View {
        let heights = AISpeechLevel.barHeights(level: level, barCount: barCount)
        return HStack(alignment: .center, spacing: 2) {
            ForEach(heights.indices, id: \.self) { index in
                Capsule()
                    .fill(theme.accent)
                    .frame(minWidth: 2, maxWidth: barWidth)
                    .frame(height: max(3, meterHeight * CGFloat(heights[index])))
            }
        }
        .frame(maxWidth: .infinity, minHeight: meterHeight, maxHeight: meterHeight)
        .clipped()
        .animation(animate ? .easeOut(duration: 0.08) : nil, value: level)
        .accessibilityHidden(true)
    }

    private func circleButton(
        systemName: String,
        label: String,
        hint: String,
        prominent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(prominent ? Color.white : theme.muted)
                .frame(width: buttonSize, height: buttonSize)
                .background(prominent ? theme.accent : theme.surface, in: Circle())
                .frame(minWidth: hitTarget, minHeight: hitTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }
}

extension AISpeechHaptic {
    /// The platform feedback played for this moment.
    var sensoryFeedback: SensoryFeedback {
        switch self {
        case .start: .selection
        case .confirm: .success
        case .cancel: .selection
        case .error: .error
        }
    }
}

#if DEBUG
#Preview("Speech input") {
    VStack(alignment: .leading, spacing: 16) {
        AISpeechInput(state: .idle, onStart: {})
        AISpeechInput(
            state: .listening,
            level: 0.7,
            elapsed: 14,
            transcript: "Summarize the meeting notes and",
            onStart: {},
            onCancel: {},
            onConfirm: {}
        )
        AISpeechInput(state: .transcribing, onStart: {}, onCancel: {})
        AISpeechInput(state: .error("Microphone access is turned off."), onStart: {}, onCancel: {})
    }
    .padding(24)
    .frame(width: 420)
}
#endif
