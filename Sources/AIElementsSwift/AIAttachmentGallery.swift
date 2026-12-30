import SwiftUI

/// Media or document category for an attachment in `AIAttachmentGallery`.
public enum AIAttachmentKind: String, Equatable, Hashable, Sendable, CaseIterable {
    case image
    case audio
    case video
    case code
    case document
    case archive

    public var label: String {
        switch self {
        case .image: "Image"
        case .audio: "Audio"
        case .video: "Video"
        case .code: "Code"
        case .document: "Document"
        case .archive: "Archive"
        }
    }

    public var iconName: AIIconName {
        switch self {
        case .image: .image
        case .audio: .music2
        case .video: .video
        case .code: .cpu
        case .document: .fileText
        case .archive: .archive
        }
    }
}

/// Explicit upload lifecycle for an attachment card.
public enum AIAttachmentUploadState: Equatable, Sendable {
    case ready
    case uploading(Double)
    case failed(String? = nil)

    /// Clamped progress in `0...1` while uploading, or `nil` otherwise.
    public var clampedProgress: Double? {
        guard case .uploading(let raw) = self, raw.isFinite else { return nil }
        return min(max(raw, 0), 1)
    }

    public var label: String {
        switch self {
        case .ready:
            return "Ready"
        case .uploading:
            if let p = clampedProgress {
                return "Uploading \(Int((p * 100).rounded()))%"
            }
            return "Uploading…"
        case .failed(let message):
            if let message, !message.isEmpty { return message }
            return "Upload failed"
        }
    }
}

/// Layout mode supported by `AIAttachmentGallery`.
public enum AIAttachmentGalleryLayout: String, Equatable, Hashable, Sendable, CaseIterable {
    case grid
    case list

    public var label: String {
        switch self {
        case .grid: "Grid"
        case .list: "List"
        }
    }
}

/// A host-supplied attachment displayed inside `AIAttachmentGallery`.
public struct AIAttachmentEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let kind: AIAttachmentKind
    public let byteSize: Int?
    public let subtitle: String?
    public let uploadState: AIAttachmentUploadState

    public init(
        id: String = UUID().uuidString,
        title: String,
        kind: AIAttachmentKind? = nil,
        byteSize: Int? = nil,
        subtitle: String? = nil,
        uploadState: AIAttachmentUploadState = .ready
    ) {
        self.id = id
        self.title = title
        self.kind = kind ?? AIAttachmentFormatting.inferredKind(forFilename: title)
        self.byteSize = byteSize
        self.subtitle = subtitle
        self.uploadState = uploadState
    }

    public var formattedSize: String? {
        AIAttachmentFormatting.formatFileSize(byteSize)
    }
}

/// Pure, unit-testable file-kind inference and size formatting helpers for `AIAttachmentGallery`.
public enum AIAttachmentFormatting {
    /// Infers a sensible `AIAttachmentKind` from a filename extension.
    public static func inferredKind(forFilename name: String) -> AIAttachmentKind {
        let ext = (name as NSString).pathExtension.lowercased()
        switch ext {
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "svg":
            return .image
        case "mp3", "wav", "m4a", "aac", "flac", "ogg", "opus":
            return .audio
        case "mp4", "mov", "m4v", "webm", "mkv":
            return .video
        case "swift", "ts", "tsx", "js", "jsx", "py", "go", "rs", "json", "yaml", "yml", "md", "sh":
            return .code
        case "zip", "tar", "gz", "tgz", "7z":
            return .archive
        default:
            return .document
        }
    }

    /// Formats a non-negative byte size without locale variance.
    public static func formatFileSize(_ bytes: Int?) -> String? {
        guard let bytes, bytes >= 0 else { return nil }
        if bytes < 1_024 { return "\(bytes) B" }
        let kbTenths = (bytes * 10 + 512) / 1_024
        if kbTenths < 10_240 {
            let whole = kbTenths / 10
            let frac = kbTenths % 10
            return frac == 0 ? "\(whole) KB" : "\(whole).\(frac) KB"
        }
        let mbTenths = (bytes * 10 + 524_288) / 1_048_576
        if mbTenths < 10_240 {
            let whole = mbTenths / 10
            let frac = mbTenths % 10
            return frac == 0 ? "\(whole) MB" : "\(whole).\(frac) MB"
        }
        let gbTenths = Int(((Double(bytes) / 1_073_741_824.0) * 10.0).rounded())
        let whole = gbTenths / 10
        let frac = gbTenths % 10
        return frac == 0 ? "\(whole) GB" : "\(whole).\(frac) GB"
    }

    /// Sums valid non-negative byte sizes across `items`, or returns `nil` if none carry a size.
    public static func totalBytes(_ items: [AIAttachmentEntry]) -> Int? {
        let valid = items.compactMap { entry -> Int? in
            guard let size = entry.byteSize, size >= 0 else { return nil }
            return size
        }
        return valid.isEmpty ? nil : valid.reduce(0, +)
    }

    /// Summarizes attachment count and optional aggregate size.
    public static func summaryLabel(count: Int, totalBytes: Int?) -> String {
        guard count > 0 else { return "No attachments" }
        let base = count == 1 ? "1 attachment" : "\(count) attachments"
        if let size = formatFileSize(totalBytes) {
            return "\(base) · \(size)"
        }
        return base
    }
}

/// Grid and list gallery for rich media and document attachments with upload
/// progress, file-size metadata, Liquid Glass surfaces, and inspect/remove actions.
public struct AIAttachmentGallery: View {
    private let items: [AIAttachmentEntry]
    private let allowsLayoutToggle: Bool
    private let onInspect: ((AIAttachmentEntry) -> Void)?
    private let onRemove: ((AIAttachmentEntry) -> Void)?

    @State private var layout: AIAttachmentGalleryLayout
    @State private var actionTrigger = 0

    private let summaryText: String

    @Environment(\.aiElementsTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 18

    public init(
        items: [AIAttachmentEntry],
        layout: AIAttachmentGalleryLayout = .grid,
        allowsLayoutToggle: Bool = true,
        onInspect: ((AIAttachmentEntry) -> Void)? = nil,
        onRemove: ((AIAttachmentEntry) -> Void)? = nil
    ) {
        self.items = items
        self.allowsLayoutToggle = allowsLayoutToggle
        self.onInspect = onInspect
        self.onRemove = onRemove
        self.summaryText = AIAttachmentFormatting.summaryLabel(
            count: items.count,
            totalBytes: AIAttachmentFormatting.totalBytes(items)
        )
        _layout = State(initialValue: layout)
    }

    public var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                header
                AILiquidGlassContainer(spacing: 10) {
                    if layout == .grid {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                            ForEach(items) { item in
                                gridCard(item)
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(items) { item in
                                listRow(item)
                            }
                        }
                    }
                }
            }
            .animation(AIHIG.shouldAnimate(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.18) : nil, value: layout)
            .sensoryFeedback(.selection, trigger: layout)
            .sensoryFeedback(.selection, trigger: actionTrigger)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(summaryText)
        }
    }

    private var header: some View {
        HStack {
            Text(summaryText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.muted)
            Spacer()
            if allowsLayoutToggle {
                HStack(spacing: 4) {
                    ForEach(AIAttachmentGalleryLayout.allCases, id: \.self) { option in
                        let isSelected = layout == option
                        Button {
                            layout = option
                        } label: {
                            Text(option.label)
                                .font(.caption2.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? theme.accent : theme.muted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                    }
                }
            }
        }
    }

    private func gridCard(_ item: AIAttachmentEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                AIIcon(item.kind.iconName, size: iconSize)
                    .foregroundStyle(theme.accent)
                    .frame(width: 34, height: 34)
                    .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                Spacer()
                if let onRemove {
                    removeButton(for: item, handler: onRemove)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                metadataLine(for: item)
            }

            uploadIndicator(for: item.uploadState)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassSurface(cornerRadius: 12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor(for: item.uploadState), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture {
            if let onInspect {
                actionTrigger += 1
                onInspect(item)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(item.kind.label): \(item.title), \(item.uploadState.label)")
    }

    private func listRow(_ item: AIAttachmentEntry) -> some View {
        HStack(spacing: 10) {
            AIIcon(item.kind.iconName, size: 15)
                .foregroundStyle(theme.accent)
                .frame(width: 32, height: 32)
                .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                metadataLine(for: item)
                uploadIndicator(for: item.uploadState)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let onInspect {
                Button {
                    actionTrigger += 1
                    onInspect(item)
                } label: {
                    AIIcon(.arrowUpRight, size: 13)
                        .foregroundStyle(theme.muted)
                        .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Inspect \(item.title)")
            }

            if let onRemove {
                removeButton(for: item, handler: onRemove)
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .liquidGlassSurface(cornerRadius: 12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor(for: item.uploadState), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(item.kind.label): \(item.title), \(item.uploadState.label)")
    }

    private func removeButton(for item: AIAttachmentEntry, handler: @escaping (AIAttachmentEntry) -> Void) -> some View {
        Button {
            actionTrigger += 1
            handler(item)
        } label: {
            AIIcon(.x, size: 12)
                .foregroundStyle(theme.muted)
                .frame(minWidth: theme.minimumInteractiveSize, minHeight: theme.minimumInteractiveSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(item.title)")
    }

    @ViewBuilder private func metadataLine(for item: AIAttachmentEntry) -> some View {
        let parts = [item.kind.label, item.formattedSize, item.subtitle].compactMap { value -> String? in
            guard let value, !value.isEmpty else { return nil }
            return value
        }
        if !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(.caption2)
                .foregroundStyle(theme.muted)
                .lineLimit(1)
        }
    }

    @ViewBuilder private func uploadIndicator(for state: AIAttachmentUploadState) -> some View {
        switch state {
        case .ready:
            EmptyView()
        case .uploading:
            if let progress = state.clampedProgress {
                VStack(alignment: .leading, spacing: 2) {
                    ProgressView(value: progress)
                        .tint(theme.accent)
                    Text(state.label)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.muted)
                }
            }
        case .failed:
            HStack(spacing: 4) {
                AIIcon(.circleAlert, size: 11)
                    .foregroundStyle(.red)
                Text(state.label)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(1)
            }
        }
    }

    private func borderColor(for state: AIAttachmentUploadState) -> Color {
        if case .failed = state { return Color.red.opacity(0.35) }
        return theme.border
    }
}

#if DEBUG
#Preview("Attachment gallery") {
    ScrollView {
        AIAttachmentGallery(
            items: [
                AIAttachmentEntry(id: "1", title: "architecture.png", byteSize: 482_000, subtitle: "1920×1080"),
                AIAttachmentEntry(id: "2", title: "AILiquidGlass.swift", byteSize: 3_420, subtitle: "101 lines"),
                AIAttachmentEntry(id: "3", title: "standup-recording.m4a", byteSize: 2_350_000, uploadState: .uploading(0.65)),
                AIAttachmentEntry(id: "4", title: "demo-capture.mp4", byteSize: 14_200_000, uploadState: .failed("Exceeds 10 MB limit"))
            ],
            onInspect: { _ in },
            onRemove: { _ in }
        )
        .padding(24)
    }
    .frame(width: 540, height: 420)
}
#endif
