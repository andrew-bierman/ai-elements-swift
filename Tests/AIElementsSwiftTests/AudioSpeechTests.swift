import Foundation
import SwiftUI
import Testing
@testable import AIElementsSwift

// MARK: - AIAudioPlayer

@Suite("AIPlaybackSpeed presets and cycling")
struct AIPlaybackSpeedTests {
    @Test("Speed cases expose the expected rates, labels, and spoken forms")
    func metadata() {
        #expect(AIPlaybackSpeed.allCases == [.x1, .x1_25, .x1_5, .x2])
        #expect(AIPlaybackSpeed.allCases.map(\.rate) == [1.0, 1.25, 1.5, 2.0])
        #expect(AIPlaybackSpeed.allCases.map(\.label) == ["1x", "1.25x", "1.5x", "2x"])
        #expect(AIPlaybackSpeed.x1.accessibilityLabel == "Normal speed")
        #expect(AIPlaybackSpeed.x1_25.accessibilityLabel == "1.25 times speed")
        #expect(AIPlaybackSpeed.x1_5.accessibilityLabel == "1.5 times speed")
        #expect(AIPlaybackSpeed.x2.accessibilityLabel == "2 times speed")
    }

    @Test("Next cycles through speeds and wraps back to 1x")
    func cycling() {
        #expect(AIPlaybackSpeed.x1.next == .x1_25)
        #expect(AIPlaybackSpeed.x1_25.next == .x1_5)
        #expect(AIPlaybackSpeed.x1_5.next == .x2)
        #expect(AIPlaybackSpeed.x2.next == .x1)
    }

    @Test("Nearest snaps arbitrary rates and falls back to 1x for non-finite values")
    func nearest() {
        #expect(AIPlaybackSpeed.nearest(to: 0.5) == .x1)
        #expect(AIPlaybackSpeed.nearest(to: 1.2) == .x1_25)
        #expect(AIPlaybackSpeed.nearest(to: 1.6) == .x1_5)
        #expect(AIPlaybackSpeed.nearest(to: 3.0) == .x2)
        #expect(AIPlaybackSpeed.nearest(to: .nan) == .x1)
        #expect(AIPlaybackSpeed.nearest(to: .infinity) == .x1)
        #expect(AIPlaybackSpeed.nearest(to: -.infinity) == .x1)
    }
}

@Suite("AIAudioPlayback time and progress helpers")
struct AIAudioPlaybackTests {
    @Test("Sanitize clamps negative, non-finite, and oversized durations")
    func sanitization() {
        #expect(AIAudioPlayback.sanitized(-10) == 0)
        #expect(AIAudioPlayback.sanitized(.nan) == 0)
        #expect(AIAudioPlayback.sanitized(.infinity) == 0)
        #expect(AIAudioPlayback.sanitized(-.infinity) == 0)
        #expect(AIAudioPlayback.sanitized(42.5) == 42.5)
        #expect(AIAudioPlayback.sanitized(1e12) == AIAudioPlayback.maximumFormattableSeconds)
    }

    @Test("Clock formatting handles seconds, minutes, hours, and invalid input")
    func clockFormatting() {
        #expect(AIAudioPlayback.formatTime(0) == "0:00")
        #expect(AIAudioPlayback.formatTime(5.9) == "0:05")
        #expect(AIAudioPlayback.formatTime(65) == "1:05")
        #expect(AIAudioPlayback.formatTime(3_725) == "1:02:05")
        #expect(AIAudioPlayback.formatTime(-3) == "0:00")
        #expect(AIAudioPlayback.formatTime(.nan) == "0:00")
        #expect(AIAudioPlayback.formatTime(.infinity) == "0:00")
    }

    @Test("Remaining time formats with a leading minus and never goes positive")
    func remainingFormatting() {
        #expect(AIAudioPlayback.formatRemaining(elapsed: 30, duration: 90) == "-1:00")
        #expect(AIAudioPlayback.formatRemaining(elapsed: 120, duration: 90) == "-0:00")
        #expect(AIAudioPlayback.formatRemaining(elapsed: 10, duration: 0) == "-0:00")
    }

    @Test("Spoken time and VoiceOver values use natural singular and plural units")
    func spokenAndAccessibility() {
        #expect(AIAudioPlayback.spokenTime(0) == "0 seconds")
        #expect(AIAudioPlayback.spokenTime(1) == "1 second")
        #expect(AIAudioPlayback.spokenTime(65) == "1 minute 5 seconds")
        #expect(AIAudioPlayback.spokenTime(7_200) == "2 hours")
        #expect(AIAudioPlayback.spokenTime(3_661) == "1 hour 1 minute 1 second")
        #expect(AIAudioPlayback.accessibilityValue(elapsed: 65, duration: 180) == "1 minute 5 seconds of 3 minutes")
        #expect(AIAudioPlayback.accessibilityValue(elapsed: 12, duration: 0) == "12 seconds")
    }

    @Test("Progress, seek mapping, touch fractions, and relative skips clamp cleanly")
    func progressAndSeeking() {
        #expect(AIAudioPlayback.progress(elapsed: 30, duration: 120) == 0.25)
        #expect(AIAudioPlayback.progress(elapsed: 200, duration: 120) == 1.0)
        #expect(AIAudioPlayback.progress(elapsed: -5, duration: 120) == 0.0)
        #expect(AIAudioPlayback.progress(elapsed: 30, duration: 0) == 0.0)
        #expect(AIAudioPlayback.progress(elapsed: .nan, duration: 120) == 0.0)

        #expect(AIAudioPlayback.time(forProgress: 0.5, duration: 200) == 100)
        #expect(AIAudioPlayback.time(forProgress: 1.5, duration: 200) == 200)
        #expect(AIAudioPlayback.time(forProgress: -0.5, duration: 200) == 0)
        #expect(AIAudioPlayback.time(forProgress: .nan, duration: 200) == 0)

        #expect(AIAudioPlayback.fraction(forLocation: 50, width: 200) == 0.25)
        #expect(AIAudioPlayback.fraction(forLocation: -10, width: 200) == 0.0)
        #expect(AIAudioPlayback.fraction(forLocation: 250, width: 200) == 1.0)
        #expect(AIAudioPlayback.fraction(forLocation: 50, width: 0) == 0.0)
        #expect(AIAudioPlayback.fraction(forLocation: .nan, width: 200) == 0.0)

        #expect(AIAudioPlayback.skip(from: 20, by: 15, duration: 100) == 35)
        #expect(AIAudioPlayback.skip(from: 95, by: 15, duration: 100) == 100)
        #expect(AIAudioPlayback.skip(from: 5, by: -15, duration: 100) == 0)
        #expect(AIAudioPlayback.skip(from: 20, by: .nan, duration: 100) == 20)
        #expect(AIAudioPlayback.skip(from: 20, by: 15, duration: 0) == 35)
    }

    @Test("Waveform resampling normalizes peaks, ignores non-finite values, and tracks played bars")
    func waveformNormalization() {
        #expect(AIAudioPlayback.normalizedWaveform([], barCount: 8).isEmpty)
        #expect(AIAudioPlayback.normalizedWaveform([0.5, 1.0], barCount: 0).isEmpty)

        let downsampled = AIAudioPlayback.normalizedWaveform([0.2, -0.8, 0.4, 0.1], barCount: 2)
        #expect(downsampled.count == 2)
        #expect(abs(downsampled[0] - 1.0) < 1e-9)
        #expect(abs(downsampled[1] - 0.5) < 1e-9)

        let upsampled = AIAudioPlayback.normalizedWaveform([0.5, 1.0], barCount: 4)
        #expect(upsampled == [0.5, 0.5, 1.0, 1.0])

        let silent = AIAudioPlayback.normalizedWaveform([0, .nan, -.infinity], barCount: 3)
        #expect(silent == [0, 0, 0])

        #expect(AIAudioPlayback.playedBarCount(progress: 0, barCount: 10) == 0)
        #expect(AIAudioPlayback.playedBarCount(progress: 0.35, barCount: 10) == 3)
        #expect(AIAudioPlayback.playedBarCount(progress: 1.0, barCount: 10) == 10)
        #expect(AIAudioPlayback.playedBarCount(progress: 1.5, barCount: 10) == 10)
        #expect(AIAudioPlayback.playedBarCount(progress: 0.5, barCount: 0) == 0)
    }

    @Test("Player title normalization trims whitespace and drops blank strings")
    func titleNormalization() {
        #expect(AIAudioPlayer.normalizedTitle(nil) == nil)
        #expect(AIAudioPlayer.normalizedTitle("   \n ") == nil)
        #expect(AIAudioPlayer.normalizedTitle("  Voice reply  ") == "Voice reply")
    }

    @MainActor
    @Test("AIAudioPlayer constructs for waveform, plain scrubber, and loading states")
    func viewConstruction() {
        let waveformPlayer = AIAudioPlayer(
            title: "Voice reply",
            isPlaying: true,
            elapsed: 30,
            duration: 90,
            waveform: [0.2, 0.8, 0.4, 1.0],
            speed: .x1_5,
            onPlayPause: {},
            onSeek: { _ in },
            onSpeedChange: { _ in }
        )
        _ = waveformPlayer.body

        let plainPlayer = AIAudioPlayer(
            isPlaying: false,
            isLoading: true,
            elapsed: 0,
            duration: .nan,
            onPlayPause: {}
        )
        _ = plainPlayer.body
    }
}

// MARK: - AISpeechInput

@Suite("AISpeechInputState transitions and capabilities")
struct AISpeechInputStateTests {
    @Test("Happy path flows idle -> listening -> transcribing -> idle")
    func happyPath() {
        let s0: AISpeechInputState = .idle
        let s1 = s0.applying(.start)
        let s2 = s1.applying(.confirm)
        let s3 = s2.applying(.finishTranscription)

        #expect(s1 == .listening)
        #expect(s2 == .transcribing)
        #expect(s3 == .idle)
    }

    @Test("Cancel returns active or errored states to idle and ignores idle")
    func cancellation() {
        #expect(AISpeechInputState.listening.applying(.cancel) == .idle)
        #expect(AISpeechInputState.transcribing.applying(.cancel) == .idle)
        #expect(AISpeechInputState.error("Denied").applying(.cancel) == .idle)
        #expect(AISpeechInputState.idle.applying(.cancel) == .idle)
    }

    @Test("Fail and reset apply from any state, and error can retry via start")
    func failureAndRecovery() {
        #expect(AISpeechInputState.idle.applying(.fail("No mic")) == .error("No mic"))
        #expect(AISpeechInputState.listening.applying(.fail("Interrupted")) == .error("Interrupted"))
        #expect(AISpeechInputState.transcribing.applying(.fail("Timeout")) == .error("Timeout"))
        #expect(AISpeechInputState.error("Timeout").applying(.start) == .listening)
        #expect(AISpeechInputState.transcribing.applying(.reset) == .idle)
    }

    @Test("Invalid transitions are no-ops")
    func ignoredTransitions() {
        #expect(AISpeechInputState.idle.applying(.confirm) == .idle)
        #expect(AISpeechInputState.idle.applying(.finishTranscription) == .idle)
        #expect(AISpeechInputState.listening.applying(.start) == .listening)
        #expect(AISpeechInputState.listening.applying(.finishTranscription) == .listening)
        #expect(AISpeechInputState.transcribing.applying(.start) == .transcribing)
        #expect(AISpeechInputState.transcribing.applying(.confirm) == .transcribing)
        #expect(AISpeechInputState.error("Oops").applying(.confirm) == .error("Oops"))
    }

    @Test("State flags, copy, and blank error fallbacks stay consistent")
    func stateFlagsAndCopy() {
        #expect(AISpeechInputState.idle.canStart == true)
        #expect(AISpeechInputState.idle.canCancel == false)
        #expect(AISpeechInputState.idle.canConfirm == false)
        #expect(AISpeechInputState.idle.showsLevelMeter == false)
        #expect(AISpeechInputState.idle.isActive == false)

        #expect(AISpeechInputState.listening.canStart == false)
        #expect(AISpeechInputState.listening.canCancel == true)
        #expect(AISpeechInputState.listening.canConfirm == true)
        #expect(AISpeechInputState.listening.showsLevelMeter == true)
        #expect(AISpeechInputState.listening.isActive == true)

        #expect(AISpeechInputState.transcribing.canStart == false)
        #expect(AISpeechInputState.transcribing.canCancel == true)
        #expect(AISpeechInputState.transcribing.canConfirm == false)
        #expect(AISpeechInputState.transcribing.showsLevelMeter == false)
        #expect(AISpeechInputState.transcribing.isActive == true)

        let blankError = AISpeechInputState.error("   ")
        #expect(blankError.isError == true)
        #expect(blankError.canStart == true)
        #expect(blankError.errorMessage == AISpeechInputState.defaultErrorMessage)
        #expect(blankError.title == AISpeechInputState.defaultErrorMessage)
        #expect(blankError.accessibilityValue == "Error: \(AISpeechInputState.defaultErrorMessage)")

        let specificError = AISpeechInputState.error("  Microphone denied  ")
        #expect(specificError.errorMessage == "Microphone denied")
        #expect(specificError.accessibilityValue == "Error: Microphone denied")
    }

    @Test("Haptic transitions map meaningful state changes and ignore self-transitions")
    func hapticMapping() {
        #expect(AISpeechInputState.haptic(from: .idle, to: .idle) == nil)
        #expect(AISpeechInputState.haptic(from: .idle, to: .listening) == .start)
        #expect(AISpeechInputState.haptic(from: .listening, to: .transcribing) == .confirm)
        #expect(AISpeechInputState.haptic(from: .transcribing, to: .idle) == .confirm)
        #expect(AISpeechInputState.haptic(from: .listening, to: .idle) == .cancel)
        #expect(AISpeechInputState.haptic(from: .listening, to: .error("Failed")) == .error)
        #expect(AISpeechInputState.haptic(from: .error("Failed"), to: .idle) == nil)
    }
}

@Suite("AISpeechLevel normalization and meter geometry")
struct AISpeechLevelTests {
    @Test("Linear normalization clamps out-of-range and non-finite inputs")
    func linearNormalization() {
        #expect(AISpeechLevel.normalize(-0.5) == 0)
        #expect(AISpeechLevel.normalize(0.4) == 0.4)
        #expect(AISpeechLevel.normalize(1.8) == 1)
        #expect(AISpeechLevel.normalize(.nan) == 0)
        #expect(AISpeechLevel.normalize(.infinity) == 0)
    }

    @Test("Decibel normalization maps floor..0 dBFS linearly and tolerates bad floors")
    func decibelNormalization() {
        #expect(AISpeechLevel.normalize(decibels: -50) == 0)
        #expect(AISpeechLevel.normalize(decibels: -80) == 0)
        #expect(abs(AISpeechLevel.normalize(decibels: -25) - 0.5) < 1e-9)
        #expect(AISpeechLevel.normalize(decibels: 0) == 1)
        #expect(AISpeechLevel.normalize(decibels: 3) == 1)
        #expect(AISpeechLevel.normalize(decibels: .nan) == 0)
        #expect(AISpeechLevel.normalize(decibels: -.infinity) == 0)
        #expect(AISpeechLevel.normalize(decibels: .infinity) == 1)
        #expect(abs(AISpeechLevel.normalize(decibels: -30, floor: -60) - 0.5) < 1e-9)
        #expect(abs(AISpeechLevel.normalize(decibels: -25, floor: 10) - 0.5) < 1e-9)
    }

    @Test("Smoothing rises faster on attack than it decays on release")
    func attackReleaseSmoothing() {
        let rising = AISpeechLevel.smoothed(previous: 0.0, current: 1.0, attack: 0.6, release: 0.2)
        let falling = AISpeechLevel.smoothed(previous: 1.0, current: 0.0, attack: 0.6, release: 0.2)
        #expect(abs(rising - 0.6) < 1e-9)
        #expect(abs(falling - 0.8) < 1e-9)
    }

    @Test("Meter bar heights are symmetric, peak at the centre, and respect the minimum floor")
    func barHeights() {
        #expect(AISpeechLevel.barHeights(level: 0.8, barCount: 0).isEmpty)

        let single = AISpeechLevel.barHeights(level: 0.8, barCount: 1)
        #expect(single.count == 1)
        #expect(abs(single[0] - 0.8) < 1e-9)

        let bars = AISpeechLevel.barHeights(level: 1.0, barCount: 5, minimum: 0.12)
        #expect(bars.count == 5)
        #expect(abs(bars[2] - 1.0) < 1e-9)
        #expect(abs(bars[0] - bars[4]) < 1e-9)
        #expect(abs(bars[1] - bars[3]) < 1e-9)
        #expect(bars[2] > bars[1] && bars[1] > bars[0])

        let silent = AISpeechLevel.barHeights(level: 0.0, barCount: 5, minimum: 0.15)
        #expect(silent.allSatisfy { abs($0 - 0.15) < 1e-9 })
    }

    @Test("Elapsed recording time and transcript normalization match UI expectations")
    func elapsedAndTranscript() {
        #expect(AISpeechLevel.formatElapsed(0) == "0:00")
        #expect(AISpeechLevel.formatElapsed(74) == "1:14")
        #expect(AISpeechInput.normalizedTranscript(nil) == nil)
        #expect(AISpeechInput.normalizedTranscript("  \n\t ") == nil)
        #expect(AISpeechInput.normalizedTranscript("  Hello world  ") == "Hello world")
    }

    @MainActor
    @Test("AISpeechInput constructs across all lifecycle states")
    func viewConstruction() {
        let states: [AISpeechInputState] = [
            .idle,
            .listening,
            .transcribing,
            .error("Microphone unavailable")
        ]
        for state in states {
            let view = AISpeechInput(
                state: state,
                level: 0.65,
                elapsed: 12,
                transcript: state.isListening ? "Draft transcript" : nil,
                onStart: {},
                onCancel: {},
                onConfirm: {}
            )
            _ = view.body
        }
    }
}
