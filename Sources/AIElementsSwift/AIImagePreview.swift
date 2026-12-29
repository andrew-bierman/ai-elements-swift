import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Orientation derived from an image's pixel dimensions.
public enum AIImageOrientation: String, Equatable, Hashable, Sendable, CaseIterable {
    case square
    case landscape
    case portrait

    /// Human-readable orientation name.
    public var label: String {
        switch self {
        case .square: "Square"
        case .landscape: "Landscape"
        case .portrait: "Portrait"
        }
    }
}

/// Pixel dimensions for an image attachment or generated output.
public struct AIImageDimensions: Equatable, Hashable, Sendable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = max(0, width)
        self.height = max(0, height)
    }

    /// Both dimensions must be strictly positive to describe a real image size.
    public var isValid: Bool {
        width > 0 && height > 0
    }

    /// Width divided by height, or `nil` when dimensions are invalid.
    public var aspectRatio: CGFloat? {
        guard isValid else { return nil }
        return CGFloat(width) / CGFloat(height)
    }

    /// Square, landscape, or portrait when dimensions are valid.
    public var orientation: AIImageOrientation? {
        guard isValid else { return nil }
        if width == height { return .square }
        return width > height ? .landscape : .portrait
    }

    /// Formatted pixel size such as `"1024 × 1024"`, or `nil` when invalid.
    public var formattedDimensions: String? {
        AIImageFormatting.formatDimensions(width: width, height: height)
    }

    /// Compact aspect ratio badge such as `"16:9"` or `"1:1"`, or `nil` when invalid.
    public var aspectRatioLabel: String? {
        AIImageFormatting.aspectRatioLabel(width: width, height: height)
    }
}

/// Pure, host-supplied metadata displayed alongside an `AIImagePreview`.
public struct AIImageMetadata: Equatable, Hashable, Sendable {
    public let altText: String?
    public let caption: String?
    public let mediaType: String?
    public let dimensions: AIImageDimensions?
    public let byteCount: Int?
    public let modelName: String?
    public let fileName: String?

    public init(
        altText: String? = nil,
        caption: String? = nil,
        mediaType: String? = nil,
        dimensions: AIImageDimensions? = nil,
        byteCount: Int? = nil,
        modelName: String? = nil,
        fileName: String? = nil
    ) {
        self.altText = altText
        self.caption = caption
        self.mediaType = mediaType
        self.dimensions = dimensions
        self.byteCount = byteCount.map { max(0, $0) }
        self.modelName = modelName
        self.fileName = fileName
    }

    /// Short uppercase media format label such as `"PNG"` or `"WEBP"`.
    public var shortFormatLabel: String? {
        AIImageFormatting.shortFormatLabel(for: mediaType)
    }

    /// Human-readable file size such as `"1.4 MB"`.
    public var formattedByteCount: String? {
        byteCount.map(AIImageFormatting.formatByteCount)
    }

    /// Compact badge text shown over the preview corner (e.g. `"PNG · 16:9"`).
    public var overlayBadge: String? {
        AIImageFormatting.overlayBadge(for: self)
    }

    /// Secondary metadata line shown in the card footer (e.g. `"1920 × 1080 · 2.4 MB · gpt-image-1"`).
    public var metadataSummary: String? {
        AIImageFormatting.metadataSummary(for: self)
    }

    var trimmedCaption: String? {
        AIImageFormatting.trimmedNonEmpty(caption)
    }

    var trimmedFileName: String? {
        AIImageFormatting.trimmedNonEmpty(fileName)
    }
}

/// Lifecycle state of an `AIImagePreview` card.
public enum AIImagePreviewState: Equatable, Sendable {
    case loading(progress: Double? = nil, message: String? = nil)
    case ready
    case failed(message: String? = nil)

    public var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    public var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    public var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }

    /// Progress clamped to `0...1` when loading with a finite progress value.
    public var normalizedProgress: Double? {
        guard case .loading(let rawProgress, _) = self,
              let progress = rawProgress,
              progress.isFinite else {
            return nil
        }
        return min(1, max(0, progress))
    }

    /// Rounded whole-number percentage (`0...100`) when loading progress is known.
    public var progressPercentage: Int? {
        normalizedProgress.map { Int(($0 * 100).rounded()) }
    }

    /// Short human-readable label describing the current state.
    public var statusLabel: String {
        switch self {
        case .loading(_, let message):
            return AIImageFormatting.trimmedNonEmpty(message) ?? "Generating image…"
        case .ready:
            return "Ready"
        case .failed(let message):
            return AIImageFormatting.trimmedNonEmpty(message) ?? "Failed to load image"
        }
    }

    /// Semantic icon representing the current state.
    public var iconName: AIIconName {
        switch self {
        case .loading: .loaderCircle
        case .ready: .image
        case .failed: .circleAlert
        }
    }

    /// Plain-language status announcement for VoiceOver.
    public var accessibilityLabel: String {
        switch self {
        case .loading(_, let message):
            let base = AIImageFormatting.trimmedNonEmpty(message) ?? "Loading image"
            if let percent = progressPercentage {
                return "\(base), \(percent) percent"
            }
            return base
        case .ready:
            return "Image ready"
        case .failed(let message):
            if let detail = AIImageFormatting.trimmedNonEmpty(message) {
                return "Image failed: \(detail)"
            }
            return "Failed to load image"
        }
    }
}

/// Pure, unit-testable formatting, aspect-ratio, metadata, and decoding helpers
/// shared by `AIImagePreview` and its callers.
public enum AIImageFormatting {
    private static let standardAspectRatios: [(Int, Int)] = [
        (1, 1),
        (16, 9),
        (9, 16),
        (4, 3),
        (3, 4),
        (3, 2),
        (2, 3),
        (16, 10),
        (10, 16),
        (21, 9),
        (9, 21),
        (5, 4),
        (4, 5),
        (2, 1),
        (1, 2)
    ]

    /// Euclidean greatest common divisor; safe for zero and negative integers.
    public static func greatestCommonDivisor(_ lhs: Int, _ rhs: Int) -> Int {
        var a = lhs.magnitude
        var b = rhs.magnitude
        while b != 0 {
            let remainder = a % b
            a = b
            b = remainder
        }
        return a > UInt(Int.max) ? Int.max : Int(a)
    }

    /// Formats pixel dimensions as `"width × height"`, returning `nil` for non-positive inputs.
    public static func formatDimensions(width: Int, height: Int) -> String? {
        guard width > 0, height > 0 else { return nil }
        return "\(width) × \(height)"
    }

    /// Formats an aspect ratio label such as `"16:9"`, `"1:1"`, or `"1.91:1"`.
    ///
    /// Exact reduced integer ratios up to `21` on either side are returned verbatim.
    /// Near-standard display ratios within 1.5% snap to their canonical ratio (e.g.
    /// `1366 × 768` -> `"16:9"`). Unusual ratios fall back to two decimal places.
    public static func aspectRatioLabel(width: Int, height: Int) -> String? {
        guard width > 0, height > 0 else { return nil }
        let divisor = greatestCommonDivisor(width, height)
        guard divisor > 0 else { return nil }
        let reducedWidth = width / divisor
        let reducedHeight = height / divisor
        if reducedWidth <= 21 && reducedHeight <= 21 {
            return "\(reducedWidth):\(reducedHeight)"
        }

        let ratio = Double(width) / Double(height)
        for (standardWidth, standardHeight) in standardAspectRatios {
            let target = Double(standardWidth) / Double(standardHeight)
            let relativeError = abs(ratio - target) / target
            if relativeError <= 0.015 {
                return "\(standardWidth):\(standardHeight)"
            }
        }

        if width >= height {
            return "\(formatFixed(ratio, decimals: 2)):1"
        } else {
            let inverse = Double(height) / Double(width)
            return "1:\(formatFixed(inverse, decimals: 2))"
        }
    }

    /// Resolves a layout-safe card aspect ratio from an explicit override, image dimensions,
    /// or a fallback ratio, clamped to avoid extreme horizontal or vertical cards.
    public static func clampedAspectRatio(
        explicit: CGFloat? = nil,
        dimensions: AIImageDimensions? = nil,
        fallback: CGFloat = 16.0 / 9.0,
        minRatio: CGFloat = 0.5,
        maxRatio: CGFloat = 2.5
    ) -> CGFloat {
        let validLower = (minRatio.isFinite && minRatio > 0) ? minRatio : 0.5
        let validUpper = (maxRatio.isFinite && maxRatio > 0) ? maxRatio : 2.5
        let lower = min(validLower, validUpper)
        let upper = max(validLower, validUpper)
        let safeFallback = (fallback.isFinite && fallback > 0) ? fallback : (16.0 / 9.0)

        let candidate: CGFloat
        if let explicit, explicit.isFinite, explicit > 0 {
            candidate = explicit
        } else if let dimRatio = dimensions?.aspectRatio, dimRatio.isFinite, dimRatio > 0 {
            candidate = dimRatio
        } else {
            candidate = safeFallback
        }

        return min(upper, max(lower, candidate))
    }

    /// Deterministic decimal file-size formatting (`"0 B"`, `"512 B"`, `"1.5 KB"`, `"2.4 MB"`, `"1.2 GB"`).
    public static func formatByteCount(_ bytes: Int) -> String {
        let clamped = max(0, bytes)
        if clamped < 1_000 {
            return "\(clamped) B"
        }
        if clamped < 1_000_000 {
            return "\(formatFixed(Double(clamped) / 1_000.0, decimals: 1)) KB"
        }
        if clamped < 1_000_000_000 {
            return "\(formatFixed(Double(clamped) / 1_000_000.0, decimals: 1)) MB"
        }
        return "\(formatFixed(Double(clamped) / 1_000_000_000.0, decimals: 1)) GB"
    }

    /// Normalizes MIME types (e.g. `"image/png"`, `"image/svg+xml; charset=utf-8"`) or
    /// short format tokens (e.g. `"jpg"`) into concise uppercase labels.
    public static func shortFormatLabel(for mediaType: String?) -> String? {
        guard let trimmed = trimmedNonEmpty(mediaType) else { return nil }
        let withoutParameters = trimmed
            .split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
            .first
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
        guard !withoutParameters.isEmpty else { return nil }

        let parts = withoutParameters.split(separator: "/", omittingEmptySubsequences: false)
        let token = (parts.count > 1 ? String(parts[parts.count - 1]) : withoutParameters)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return nil }

        let lowered = token.lowercased()
        switch lowered {
        case "jpg", "jpeg":
            return "JPEG"
        case "svg+xml", "svg":
            return "SVG"
        case "x-icon", "vnd.microsoft.icon", "ico":
            return "ICO"
        default:
            let base = lowered.split(separator: "+").first.map(String.init) ?? lowered
            return base.uppercased()
        }
    }

    /// Compact corner badge string combining format and aspect ratio (e.g. `"PNG · 16:9"`).
    public static func overlayBadge(for metadata: AIImageMetadata) -> String? {
        let parts = [
            shortFormatLabel(for: metadata.mediaType),
            metadata.dimensions?.aspectRatioLabel
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Secondary footer summary combining pixel dimensions, byte size, and generating model.
    public static func metadataSummary(for metadata: AIImageMetadata) -> String? {
        let parts = [
            metadata.dimensions?.formattedDimensions,
            metadata.byteCount.map(formatByteCount),
            trimmedNonEmpty(metadata.modelName)
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Ordered non-empty metadata tokens for display or inspection.
    public static func badgeItems(for metadata: AIImageMetadata) -> [String] {
        [
            shortFormatLabel(for: metadata.mediaType),
            metadata.dimensions?.aspectRatioLabel,
            metadata.dimensions?.formattedDimensions,
            metadata.byteCount.map(formatByteCount),
            trimmedNonEmpty(metadata.modelName)
        ].compactMap { $0 }
    }

    /// Plain-language VoiceOver description combining state, alt/caption text, and metadata.
    public static func accessibilityDescription(
        state: AIImagePreviewState,
        metadata: AIImageMetadata
    ) -> String {
        let title = trimmedNonEmpty(metadata.altText)
            ?? trimmedNonEmpty(metadata.caption)
            ?? trimmedNonEmpty(metadata.fileName)

        switch state {
        case .loading:
            if let title {
                return "\(title). \(state.accessibilityLabel)"
            }
            return state.accessibilityLabel

        case .failed:
            if let title {
                return "\(title). \(state.accessibilityLabel)"
            }
            return state.accessibilityLabel

        case .ready:
            var segments: [String] = [title ?? "Image preview"]
            if let format = shortFormatLabel(for: metadata.mediaType) {
                segments.append(format)
            }
            if let dimensions = metadata.dimensions, dimensions.isValid {
                segments.append("\(dimensions.width) by \(dimensions.height) pixels")
            }
            if let size = metadata.formattedByteCount {
                segments.append(size)
            }
            if let model = trimmedNonEmpty(metadata.modelName) {
                segments.append("generated by \(model)")
            }
            return segments.joined(separator: ", ")
        }
    }

    /// Decodes raw image bytes into a SwiftUI `Image` when valid.
    public static func decodeImage(from data: Data) -> Image? {
        decodeImageAndDimensions(from: data)?.image
    }

    /// Decodes pixel dimensions from raw image bytes when valid.
    public static func decodeDimensions(from data: Data) -> AIImageDimensions? {
        decodeImageAndDimensions(from: data)?.dimensions
    }

    static func decodeImageAndDimensions(from data: Data) -> (image: Image, dimensions: AIImageDimensions?)? {
        guard !data.isEmpty else { return nil }
        #if canImport(UIKit)
        guard let uiImage = UIImage(data: data) else { return nil }
        let width = Int((uiImage.size.width * uiImage.scale).rounded())
        let height = Int((uiImage.size.height * uiImage.scale).rounded())
        let dims = AIImageDimensions(width: width, height: height)
        return (Image(uiImage: uiImage), dims.isValid ? dims : nil)
        #elseif canImport(AppKit)
        guard let nsImage = NSImage(data: data) else { return nil }
        let dims: AIImageDimensions?
        if let rep = nsImage.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
            dims = AIImageDimensions(width: rep.pixelsWide, height: rep.pixelsHigh)
        } else {
            let width = Int(nsImage.size.width.rounded())
            let height = Int(nsImage.size.height.rounded())
            let candidate = AIImageDimensions(width: width, height: height)
            dims = candidate.isValid ? candidate : nil
        }
        return (Image(nsImage: nsImage), dims)
        #else
        return nil
        #endif
    }

    static func trimmedNonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private static func formatFixed(_ value: Double, decimals: Int) -> String {
        let scale = decimals == 2 ? 100.0 : 10.0
        let divisor = decimals == 2 ? 100 : 10
        let scaled = Int((value * scale).rounded())
        let whole = scaled / divisor
        let fraction = abs(scaled % divisor)
        if decimals == 2 {
            return fraction < 10 ? "\(whole).0\(fraction)" : "\(whole).\(fraction)"
        }
        return "\(whole).\(fraction)"
    }
}

/// A native SwiftUI + Liquid Glass card for generated or attached AI images.
///
/// Supports loading (indeterminate or progress-tracked), ready, and failed states,
/// an aspect-ratio/format overlay badge, optional caption and metadata footer, and
/// host-owned copy, save, expand, and retry actions.
public struct AIImagePreview<Content: View>: View {
    private let state: AIImagePreviewState
    private let metadata: AIImageMetadata
    private let aspectRatio: CGFloat?
    private let onCopy: (() -> Void)?
    private let onSave: (() -> Void)?
    private let onExpand: (() -> Void)?
    private let onRetry: (() -> Void)?
    private let content: () -> Content

    @State private var didCopy = false
    @State private var didSave = false
    @State private var copyTrigger = 0
    @State private var saveTrigger = 0
    @State private var expandTrigger = 0
    @State private var retryTrigger = 0
    @State private var resetCopyTask: Task<Void, Never>?
    @State private var resetSaveTask: Task<Void, Never>?

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .title2) private var statusIconSize: CGFloat = 26

    public init(
        state: AIImagePreviewState = .ready,
        metadata: AIImageMetadata = AIImageMetadata(),
        aspectRatio: CGFloat? = nil,
        onCopy: (() -> Void)? = nil,
        onSave: (() -> Void)? = nil,
        onExpand: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.state = state
        self.metadata = metadata
        self.aspectRatio = aspectRatio
        self.onCopy = onCopy
        self.onSave = onSave
        self.onExpand = onExpand
        self.onRetry = onRetry
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            mediaCanvas
            if showsFooter {
                Rectangle().fill(theme.border).frame(height: 1)
                footer
            }
        }
        .background(theme.surface, in: RoundedRectangle(cornerRadius: theme.glassCornerRadius))
        .clipShape(RoundedRectangle(cornerRadius: theme.glassCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: theme.glassCornerRadius)
                .stroke(theme.border, lineWidth: 1)
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: state
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: didCopy
        )
        .animation(
            AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
            value: didSave
        )
        .onDisappear {
            resetCopyTask?.cancel()
            resetSaveTask?.cancel()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(AIImageFormatting.accessibilityDescription(state: state, metadata: metadata))
    }

    // MARK: - Media Canvas

    private var resolvedAspectRatio: CGFloat {
        AIImageFormatting.clampedAspectRatio(
            explicit: aspectRatio,
            dimensions: metadata.dimensions
        )
    }

    private var mediaCanvas: some View {
        Color.clear
            .aspectRatio(resolvedAspectRatio, contentMode: .fit)
            .overlay {
                mediaStage
            }
            .clipped()
            .overlay(alignment: .topLeading) {
                if let badge = metadata.overlayBadge {
                    overlayBadgePill(badge)
                }
            }
            .overlay(alignment: .topTrailing) {
                if state.isReady && hasActions {
                    actionCluster
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if didCopy || didSave {
                    confirmationPill(didCopy ? "Copied" : "Saved")
                }
            }
    }

    @ViewBuilder
    private var mediaStage: some View {
        switch state {
        case .loading:
            loadingStage
        case .failed:
            failedStage
        case .ready:
            content()
                .id(retryTrigger)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel(
                    AIImageFormatting.accessibilityDescription(state: state, metadata: metadata)
                )
                .accessibilityAddTraits(.isImage)
        }
    }

    private var loadingStage: some View {
        VStack(spacing: 10) {
            if let fraction = state.normalizedProgress {
                VStack(spacing: 6) {
                    ProgressView(value: fraction)
                        .progressViewStyle(.linear)
                        .tint(theme.accent)
                        .frame(maxWidth: 160)
                    if let percent = state.progressPercentage {
                        Text("\(percent)%")
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(theme.muted)
                    }
                }
            } else {
                ProgressView()
            }
            AIShimmer(state.statusLabel)
                .font(.footnote.weight(.medium))
                .foregroundStyle(theme.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.surface)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.accessibilityLabel)
    }

    private var failedStage: some View {
        VStack(spacing: 10) {
            AIIcon(.circleAlert, size: statusIconSize)
                .foregroundStyle(theme.muted)
            Text(state.statusLabel)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
            if let onRetry {
                Button {
                    retryTrigger += 1
                    onRetry()
                } label: {
                    HStack(spacing: 6) {
                        AIIcon(.rotateCcw, size: iconSize)
                        Text("Retry")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .liquidGlassSurface(style: .interactive, cornerRadius: 999)
                    .overlay(Capsule().stroke(theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .frame(minHeight: theme.minimumInteractiveSize)
                .sensoryFeedback(.selection, trigger: retryTrigger)
                .accessibilityLabel("Retry image")
                .accessibilityHint("Attempts to generate or load the image again")
                .accessibilityAddTraits(.isButton)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.surface)
    }

    private func overlayBadgePill(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .liquidGlassSurface(style: .regular, cornerRadius: 999)
            .overlay(Capsule().stroke(theme.border, lineWidth: 1))
            .padding(10)
            .accessibilityHidden(true)
    }

    private func confirmationPill(_ text: String) -> some View {
        HStack(spacing: 4) {
            AIIcon(.check, size: iconSize - 2)
                .foregroundStyle(theme.accent)
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .liquidGlassSurface(style: .regular, cornerRadius: 999)
        .overlay(Capsule().stroke(theme.border, lineWidth: 1))
        .padding(10)
        .transition(.opacity)
        .accessibilityHidden(true)
    }

    // MARK: - Actions

    private var hasActions: Bool {
        onCopy != nil || onSave != nil || onExpand != nil
    }

    private var actionCluster: some View {
        HStack(spacing: 0) {
            if onCopy != nil {
                actionButton(
                    label: "Copy image",
                    value: didCopy ? "Copied" : "Not copied",
                    hint: "Copies the image",
                    isActive: didCopy
                ) {
                    AIIcon(didCopy ? .check : .copy, size: iconSize)
                } action: {
                    performCopy()
                }
            }
            if onSave != nil {
                actionButton(
                    label: "Save image",
                    value: didSave ? "Saved" : "Not saved",
                    hint: "Saves the image",
                    isActive: didSave
                ) {
                    AIIcon(didSave ? .check : .download, size: iconSize)
                } action: {
                    performSave()
                }
            }
            if onExpand != nil {
                actionButton(
                    label: "Expand image",
                    value: nil,
                    hint: "Opens a larger view of the image",
                    isActive: false
                ) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: iconSize, weight: .medium))
                        .accessibilityHidden(true)
                } action: {
                    performExpand()
                }
            }
        }
        .liquidGlassSurface(style: .interactive, cornerRadius: 999)
        .overlay(Capsule().stroke(theme.border, lineWidth: 1))
        .padding(10)
        .sensoryFeedback(.success, trigger: copyTrigger)
        .sensoryFeedback(.success, trigger: saveTrigger)
        .sensoryFeedback(.selection, trigger: expandTrigger)
    }

    private func actionButton<Icon: View>(
        label: String,
        value: String?,
        hint: String,
        isActive: Bool,
        @ViewBuilder icon: () -> Icon,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            icon()
                .foregroundStyle(isActive ? theme.accent : Color.primary)
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(value ?? "")
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }

    private func performCopy() {
        copyTrigger += 1
        didCopy = true
        didSave = false
        onCopy?()
        resetCopyTask?.cancel()
        resetCopyTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            didCopy = false
        }
    }

    private func performSave() {
        saveTrigger += 1
        didSave = true
        didCopy = false
        onSave?()
        resetSaveTask?.cancel()
        resetSaveTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            didSave = false
        }
    }

    private func performExpand() {
        expandTrigger += 1
        onExpand?()
    }

    // MARK: - Footer

    private var showsFooter: Bool {
        metadata.trimmedCaption != nil
            || metadata.trimmedFileName != nil
            || metadata.metadataSummary != nil
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let caption = metadata.trimmedCaption {
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if metadata.trimmedFileName != nil || metadata.metadataSummary != nil {
                HStack(spacing: 8) {
                    if let fileName = metadata.trimmedFileName {
                        HStack(spacing: 4) {
                            AIIcon(.image, size: iconSize - 2)
                                .foregroundStyle(theme.muted)
                            Text(fileName)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(theme.muted)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    Spacer(minLength: 4)
                    if let summary = metadata.metadataSummary {
                        Text(summary)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

/// Built-in media renderer backing the convenience `AIImagePreview` initializers.
public struct AIImagePreviewContent: View {
    enum Source {
        case image(Image, ContentMode)
        case remote(URL?, ContentMode, (() -> Void)?)
        case placeholder
    }

    private let source: Source
    @State private var localReloadToken = 0
    @Environment(\.aiElementsTheme) private var theme
    @ScaledMetric(relativeTo: .footnote) private var iconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .title2) private var statusIconSize: CGFloat = 26

    init(source: Source) {
        self.source = source
    }

    public var body: some View {
        switch source {
        case .image(let image, let contentMode):
            image
                .resizable()
                .aspectRatio(contentMode: contentMode)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

        case .remote(let url, let contentMode, let onRetry):
            if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        VStack(spacing: 10) {
                            ProgressView()
                            AIShimmer("Loading image…")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(theme.muted)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(theme.surface)

                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: contentMode)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()

                    case .failure:
                        VStack(spacing: 10) {
                            AIIcon(.circleAlert, size: statusIconSize)
                                .foregroundStyle(theme.muted)
                            Text("Failed to load image")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.primary)
                            Button {
                                localReloadToken += 1
                                onRetry?()
                            } label: {
                                HStack(spacing: 6) {
                                    AIIcon(.rotateCcw, size: iconSize)
                                    Text("Retry")
                                        .font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .liquidGlassSurface(style: .interactive, cornerRadius: 999)
                                .overlay(Capsule().stroke(theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .frame(minHeight: theme.minimumInteractiveSize)
                            .sensoryFeedback(.selection, trigger: localReloadToken)
                            .accessibilityLabel("Retry loading image")
                            .accessibilityHint("Attempts to load the image again")
                            .accessibilityAddTraits(.isButton)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(theme.surface)

                    @unknown default:
                        EmptyView()
                    }
                }
                .id(localReloadToken)
            } else {
                VStack(spacing: 10) {
                    AIIcon(.circleAlert, size: statusIconSize)
                        .foregroundStyle(theme.muted)
                    Text("No image URL")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(theme.muted)
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.surface)
            }

        case .placeholder:
            VStack(spacing: 8) {
                AIIcon(.image, size: statusIconSize)
                    .foregroundStyle(theme.muted)
                Text("Image preview")
                    .font(.footnote)
                    .foregroundStyle(theme.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.surface)
        }
    }
}

public extension AIImagePreview where Content == AIImagePreviewContent {
    /// Displays an already-loaded SwiftUI `Image`.
    init(
        image: Image,
        state: AIImagePreviewState = .ready,
        metadata: AIImageMetadata = AIImageMetadata(),
        aspectRatio: CGFloat? = nil,
        contentMode: ContentMode = .fill,
        onCopy: (() -> Void)? = nil,
        onSave: (() -> Void)? = nil,
        onExpand: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        self.init(
            state: state,
            metadata: metadata,
            aspectRatio: aspectRatio,
            onCopy: onCopy,
            onSave: onSave,
            onExpand: onExpand,
            onRetry: onRetry
        ) {
            AIImagePreviewContent(source: .image(image, contentMode))
        }
    }

    /// Decodes raw image `Data` once during initialization, inferring pixel dimensions
    /// and byte count when not supplied in `metadata`.
    init(
        data: Data,
        state: AIImagePreviewState = .ready,
        metadata: AIImageMetadata = AIImageMetadata(),
        aspectRatio: CGFloat? = nil,
        contentMode: ContentMode = .fill,
        onCopy: (() -> Void)? = nil,
        onSave: (() -> Void)? = nil,
        onExpand: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        let decoded = AIImageFormatting.decodeImageAndDimensions(from: data)
        let decodedImage = decoded?.image
        let inferredDimensions = metadata.dimensions ?? decoded?.dimensions
        let inferredBytes = metadata.byteCount ?? (data.isEmpty ? nil : data.count)
        let resolvedMetadata = AIImageMetadata(
            altText: metadata.altText,
            caption: metadata.caption,
            mediaType: metadata.mediaType,
            dimensions: inferredDimensions,
            byteCount: inferredBytes,
            modelName: metadata.modelName,
            fileName: metadata.fileName
        )
        let resolvedState: AIImagePreviewState
        if state.isReady, decodedImage == nil {
            resolvedState = .failed(message: "Unable to decode image")
        } else {
            resolvedState = state
        }
        self.init(
            state: resolvedState,
            metadata: resolvedMetadata,
            aspectRatio: aspectRatio,
            onCopy: onCopy,
            onSave: onSave,
            onExpand: onExpand,
            onRetry: onRetry
        ) {
            if let decodedImage {
                AIImagePreviewContent(source: .image(decodedImage, contentMode))
            } else {
                AIImagePreviewContent(source: .placeholder)
            }
        }
    }

    /// Loads a remote image from `url` via `AsyncImage`.
    init(
        url: URL?,
        state: AIImagePreviewState = .ready,
        metadata: AIImageMetadata = AIImageMetadata(),
        aspectRatio: CGFloat? = nil,
        contentMode: ContentMode = .fill,
        onCopy: (() -> Void)? = nil,
        onSave: (() -> Void)? = nil,
        onExpand: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        self.init(
            state: state,
            metadata: metadata,
            aspectRatio: aspectRatio,
            onCopy: onCopy,
            onSave: onSave,
            onExpand: onExpand,
            onRetry: onRetry
        ) {
            AIImagePreviewContent(source: .remote(url, contentMode, onRetry))
        }
    }

    /// Placeholder card for loading or failed states before an image exists.
    init(
        state: AIImagePreviewState,
        metadata: AIImageMetadata = AIImageMetadata(),
        aspectRatio: CGFloat? = nil,
        onCopy: (() -> Void)? = nil,
        onSave: (() -> Void)? = nil,
        onExpand: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        self.init(
            state: state,
            metadata: metadata,
            aspectRatio: aspectRatio,
            onCopy: onCopy,
            onSave: onSave,
            onExpand: onExpand,
            onRetry: onRetry
        ) {
            AIImagePreviewContent(source: .placeholder)
        }
    }
}

#if DEBUG
#Preview("Image preview states") {
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            AIImagePreview(
                metadata: AIImageMetadata(
                    altText: "Alpine sunrise over granite peaks",
                    caption: "Alpine sunrise over granite peaks with warm mist in the valley.",
                    mediaType: "image/png",
                    dimensions: AIImageDimensions(width: 1920, height: 1080),
                    byteCount: 2_450_000,
                    modelName: "gpt-image-1",
                    fileName: "alpine-sunrise.png"
                ),
                onCopy: {},
                onSave: {},
                onExpand: {}
            ) {
                LinearGradient(
                    colors: [.indigo, .purple, .orange],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            AIImagePreview(
                state: .loading(progress: 0.64, message: "Rendering high-res pass…"),
                metadata: AIImageMetadata(
                    caption: "Architectural diagram of the streaming pipeline.",
                    mediaType: "image/webp",
                    dimensions: AIImageDimensions(width: 1024, height: 1024),
                    modelName: "imagen-3"
                )
            )

            AIImagePreview(
                state: .failed(message: "Image generation timed out"),
                metadata: AIImageMetadata(
                    caption: "Retry to generate the requested concept sketch.",
                    dimensions: AIImageDimensions(width: 1200, height: 900)
                ),
                onRetry: {}
            )
        }
        .padding(24)
    }
    .frame(width: 460, height: 760)
}
#endif
