import SwiftUI

/// Recording lifecycle state rendered by `AIVoiceInputBar`.
public enum AIVoiceInputState: String, CaseIterable, Sendable, Equatable {
    case idle
    case recording
    case processing

    public var isRecording: Bool { self == .recording }
}

/// Pure elapsed-time formatting helper for `AIVoiceInputBar`.
public enum AIVoiceInputFormat {
    /// 0:07, 1:05, 12:30 — negative and non-finite values read as 0:00.
    public static func elapsed(_ seconds: TimeInterval) -> String {
        let total = seconds.isFinite ? max(0, Int(seconds)) : 0
        let minutes = total / 60
        let secs = total % 60
        return "\(minutes):" + (secs < 10 ? "0\(secs)" : "\(secs)")
    }
}

/// Liquid Glass recording pill for `AIPromptInput`: a mic button when idle,
/// and cancel · live waveform · timer · send while recording.
public struct AIVoiceInputBar: View {
    private let state: AIVoiceInputState
    private let levels: [Float]
    private let elapsed: TimeInterval
    private let onStart: () -> Void
    private let onCancel: () -> Void
    private let onSend: () -> Void
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(state: AIVoiceInputState, levels: [Float] = [], elapsed: TimeInterval = 0,
                onStart: @escaping () -> Void, onCancel: @escaping () -> Void,
                onSend: @escaping () -> Void) {
        self.state = state
        self.levels = levels
        self.elapsed = elapsed
        self.onStart = onStart
        self.onCancel = onCancel
        self.onSend = onSend
    }

    public var body: some View {
        Group {
            switch state {
            case .idle: idleButton
            case .recording, .processing: pill
            }
        }
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .snappy(duration: 0.2) : nil, value: state)
    }

    private var idleButton: some View {
        Button(action: onStart) {
            Image(systemName: "mic.fill")
                .frame(width: theme.minimumInteractiveSize, height: theme.minimumInteractiveSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .liquidGlassSurface(style: .interactive, cornerRadius: theme.minimumInteractiveSize / 2)
        .accessibilityLabel("Start voice input")
    }

    private var pill: some View {
        let busy = state == .processing
        return HStack(spacing: 10) {
            Button(action: onCancel) {
                AIIcon(.x, size: 14)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel recording")
            AIAudioWaveform(levels: levels, barCount: 28, isActive: state.isRecording, height: 24)
            Text(AIVoiceInputFormat.elapsed(elapsed))
                .font(.callout.monospacedDigit())
                .foregroundStyle(theme.muted)
                .accessibilityLabel("Elapsed time")
                .accessibilityValue(AIVoiceInputFormat.elapsed(elapsed))
            Button(action: onSend) {
                AIIcon(.arrowUp, size: 14)
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(theme.accent, in: Circle())
                    .opacity(busy ? 0.5 : 1)
            }
            .buttonStyle(.plain)
            .disabled(busy)
            .accessibilityLabel(busy ? "Transcribing" : "Send recording")
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .liquidGlassSurface(style: .regular, cornerRadius: 24)
    }
}

#if DEBUG
private struct AIVoiceInputBarPreviewHost: View {
    @State private var state = AIVoiceInputState.recording
    var body: some View {
        VStack(spacing: 16) {
            AIVoiceInputBar(
                state: state,
                levels: (0..<40).map { Float(abs(sin(Double($0) / 4))) },
                elapsed: 37,
                onStart: { state = .recording },
                onCancel: { state = .idle },
                onSend: { state = .processing }
            )
            AIPromptInput {
                EmptyView()
            } editor: {
                TextField("Ask anything…", text: .constant("")).aiPlainTextFieldStyle()
            } footer: {
                HStack { Spacer(); AIVoiceInputBar(state: .idle, onStart: {}, onCancel: {}, onSend: {}) }
            }
        }
        .padding(24).frame(width: 420)
    }
}

#Preview("Voice input bar") { AIVoiceInputBarPreviewHost() }
#endif
