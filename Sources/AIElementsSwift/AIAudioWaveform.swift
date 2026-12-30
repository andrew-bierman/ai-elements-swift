import SwiftUI

/// Pure helpers behind `AIAudioWaveform`, kept free of SwiftUI so the maths
/// can be tested directly.
public enum AIAudioWaveformModel {
    /// Clamps every sample into 0...1, treating NaN and infinities as silence.
    public static func clamp(_ levels: [Float]) -> [Float] {
        levels.map { $0.isFinite ? min(max($0, 0), 1) : 0 }
    }

    /// Resamples `levels` to exactly `count` bars, keeping the *newest*
    /// samples at the trailing edge. Missing history is padded with silence
    /// on the leading edge; extra history is averaged into buckets.
    public static func bars(from levels: [Float], count: Int) -> [Float] {
        guard count > 0 else { return [] }
        let clean = clamp(levels)
        if clean.count <= count {
            return [Float](repeating: 0, count: count - clean.count) + clean
        }
        var result: [Float] = []
        result.reserveCapacity(count)
        for index in 0..<count {
            let start = index * clean.count / count
            let end = max(start + 1, (index + 1) * clean.count / count)
            let bucket = clean[start..<min(end, clean.count)]
            result.append(bucket.reduce(0, +) / Float(bucket.count))
        }
        return result
    }

    /// Bar height for a level, never below `minHeight` so silence still
    /// reads as a waveform rather than an empty gap.
    public static func height(for level: Float, minHeight: CGFloat, maxHeight: CGFloat) -> CGFloat {
        let clamped = CGFloat(level.isFinite ? min(max(level, 0), 1) : 0)
        return minHeight + (maxHeight - minHeight) * clamped
    }

    /// Decibel power (typically -160...0 from an audio meter) to a 0...1 level.
    public static func level(fromDecibels db: Float, floor: Float = -60) -> Float {
        guard db.isFinite, db > floor else { return 0 }
        return min(1, (db - floor) / -floor)
    }
}

/// Live voice / dictation waveform. Feed it the most recent audio levels
/// (0...1, newest last); it renders a fixed number of rounded bars.
/// With Reduce Motion on, bars update without animation.
public struct AIAudioWaveform: View {
    private let levels: [Float]
    private let barCount: Int
    private let isActive: Bool
    private let barWidth: CGFloat
    private let spacing: CGFloat
    private let height: CGFloat
    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(levels: [Float], barCount: Int = 32, isActive: Bool = true,
                barWidth: CGFloat = 3, spacing: CGFloat = 2, height: CGFloat = 28) {
        self.levels = levels
        self.barCount = barCount
        self.isActive = isActive
        self.barWidth = barWidth
        self.spacing = spacing
        self.height = height
    }

    public var body: some View {
        let bars = AIAudioWaveformModel.bars(from: levels, count: barCount)
        HStack(alignment: .center, spacing: spacing) {
            ForEach(Array(bars.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .fill(isActive ? theme.accent : theme.muted)
                    .frame(width: barWidth,
                           height: AIAudioWaveformModel.height(for: level, minHeight: barWidth, maxHeight: height))
            }
        }
        .frame(height: height)
        .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeOut(duration: 0.08) : nil, value: bars)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isActive ? "Audio level" : "Audio waveform")
        .accessibilityValue(isActive ? "Recording" : "Idle")
    }
}

#if DEBUG
#Preview("Audio waveform") {
    VStack(spacing: 16) {
        AIAudioWaveform(levels: (0..<32).map { Float(abs(sin(Double($0) / 3))) })
        AIAudioWaveform(levels: [0.2, 0.5, 0.9], isActive: false)
    }
    .padding(24).frame(width: 280)
}
#endif
