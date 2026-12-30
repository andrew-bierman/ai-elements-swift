import Foundation
import Testing
@testable import AIElementsSwift

@Suite("Audio waveform model")
struct AIAudioWaveformModelTests {
    @Test("Clamp bounds samples and zeroes non-finite values")
    func clamp() {
        let out = AIAudioWaveformModel.clamp([-1, 0.5, 2, .nan, .infinity])
        #expect(out == [0, 0.5, 1, 0, 0])
    }

    @Test("Short history is left-padded with silence")
    func padding() {
        #expect(AIAudioWaveformModel.bars(from: [0.5, 1], count: 4) == [0, 0, 0.5, 1])
    }

    @Test("Long history is averaged into the requested bar count")
    func downsample() {
        let bars = AIAudioWaveformModel.bars(from: [0, 1, 0, 1, 1, 1], count: 3)
        #expect(bars == [0.5, 0.5, 1])
    }

    @Test("Zero or negative count yields no bars")
    func zeroCount() {
        #expect(AIAudioWaveformModel.bars(from: [1], count: 0).isEmpty)
        #expect(AIAudioWaveformModel.bars(from: [1], count: -3).isEmpty)
    }

    @Test("Heights stay within min and max")
    func heights() {
        #expect(AIAudioWaveformModel.height(for: 0, minHeight: 3, maxHeight: 23) == 3)
        #expect(AIAudioWaveformModel.height(for: 1, minHeight: 3, maxHeight: 23) == 23)
        #expect(AIAudioWaveformModel.height(for: 5, minHeight: 3, maxHeight: 23) == 23)
        #expect(AIAudioWaveformModel.height(for: .nan, minHeight: 3, maxHeight: 23) == 3)
    }

    @Test("Decibels map to 0...1")
    func decibels() {
        #expect(AIAudioWaveformModel.level(fromDecibels: -80) == 0)
        #expect(AIAudioWaveformModel.level(fromDecibels: 0) == 1)
        #expect(AIAudioWaveformModel.level(fromDecibels: -30) == 0.5)
        #expect(AIAudioWaveformModel.level(fromDecibels: .nan) == 0)
    }
}

@Suite("Voice input bar")
struct AIVoiceInputBarTests {
    @Test("Elapsed time formatting")
    func elapsed() {
        #expect(AIVoiceInputFormat.elapsed(0) == "0:00")
        #expect(AIVoiceInputFormat.elapsed(7.9) == "0:07")
        #expect(AIVoiceInputFormat.elapsed(65) == "1:05")
        #expect(AIVoiceInputFormat.elapsed(750) == "12:30")
        #expect(AIVoiceInputFormat.elapsed(-4) == "0:00")
        #expect(AIVoiceInputFormat.elapsed(.nan) == "0:00")
    }

    @Test("Only the recording state is recording")
    func states() {
        #expect(AIVoiceInputState.recording.isRecording)
        #expect(!AIVoiceInputState.idle.isRecording)
        #expect(!AIVoiceInputState.processing.isRecording)
    }
}
