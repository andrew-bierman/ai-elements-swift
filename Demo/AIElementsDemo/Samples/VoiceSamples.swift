import AIElementsSwift
import SwiftUI

// One sample per component file, with the kind of content an app would show.

struct MicSelectorSample: View {
    var body: some View {
        let devices = [
            AIMicDevice(id: "builtin", name: "MacBook Pro Microphone", transport: .builtIn, channelCount: 1, sampleRateHz: 48_000, isDefault: true),
            AIMicDevice(id: "shure", name: "Shure MV7+", transport: .usb, channelCount: 2, sampleRateHz: 48_000),
            AIMicDevice(id: "airpods", name: "AirPods Pro", transport: .bluetooth, channelCount: 1, sampleRateHz: 24_000),
            AIMicDevice(id: "iphone", name: "Sam's iPhone", transport: .continuity, channelCount: 1, sampleRateHz: 48_000, isAvailable: false)
        ]
        return VStack(spacing: 16) {
            AIMicSelector(
                devices: devices,
                selectedID: "shure",
                inputDecibels: -16,
                onSelect: { _ in },
                onToggleMute: {},
                onRefresh: {}
            )
            AIMicSelector(
                devices: [],
                selectedID: nil,
                permission: .denied,
                onSelect: { _ in },
                onRequestPermission: {}
            )
        }
    }
}

struct AudioPlayerSample: View {
    var body: some View {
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
    }
}

struct SpeechInputSample: View {
    var body: some View {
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
    }
}

struct AudioWaveformSample: View {
    var body: some View {
        VStack(spacing: 16) {
            AIAudioWaveform(levels: (0..<32).map { Float(abs(sin(Double($0) / 3))) })
            AIAudioWaveform(levels: [0.2, 0.5, 0.9], isActive: false)
        }
    }
}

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
                TextField("Ask anything…", text: .constant("")).textFieldStyle(.plain)
            } footer: {
                HStack { Spacer(); AIVoiceInputBar(state: .idle, onStart: {}, onCancel: {}, onSend: {}) }
            }
        }
    }
}

struct VoiceInputBarSample: View {
    var body: some View {
        AIVoiceInputBarPreviewHost()
    }
}

struct TranscriptionSample: View {
    var body: some View {
        AITranscription(
            title: "Design review",
            segments: [
                AITranscriptSegment(id: "1", speaker: "Alex", startTime: 0, endTime: 14, text: "Let's review the Liquid Glass fallback when Reduce Transparency is enabled."),
                AITranscriptSegment(id: "2", speaker: "Sam", startTime: 14, endTime: 29, text: "It switches cleanly to regular material on both macOS 26 and iOS 26."),
                AITranscriptSegment(id: "3", speaker: "Alex", startTime: 29, endTime: 44, text: "Great, let's ship it once the Swift Testing suite is green.")
            ],
            currentTime: 18,
            onSeek: { _ in }
        )
    }
}

struct VoicePersonaSample: View {
    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 20) {
                AIPersona(name: "Nova", state: .listening, level: 0.4)
                AIPersona(name: "Nova", state: .speaking, level: 0.7)
                AIPersona(name: "Nova", state: .idle)
            }
            AIVoiceSelector(
                voices: [
                    AIVoiceOption(id: "nova", name: "Nova", accent: "US English", styleTags: ["Warm", "Clear"], description: "Balanced conversational voice"),
                    AIVoiceOption(id: "cedar", name: "Cedar", accent: "British", styleTags: ["Calm", "Narrative"], description: "Steady editorial delivery"),
                    AIVoiceOption(id: "spark", name: "Spark", accent: "Australian", styleTags: ["Energetic", "Clear"], description: "Upbeat assistant tone")
                ],
                selectedID: "nova",
                previewingID: "cedar",
                onSelect: { _ in },
                onPreview: { _ in }
            )
        }
    }
}
