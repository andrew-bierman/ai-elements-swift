import SwiftUI

/// The kind of attachment shown in the grid.
public enum AIMediaAttachmentKind: String, Equatable, Sendable, CaseIterable {
    case image
    case file

    public var systemImage: String {
        switch self {
        case .image: "photo"
        case .file: "doc"
        }
    }
}

/// An image or file attached to a message.
public struct AIMediaAttachment: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var kind: AIMediaAttachmentKind
    public var url: URL?
    public var byteCount: Int64?

    public init(id: String, name: String, kind: AIMediaAttachmentKind = .image, url: URL? = nil, byteCount: Int64? = nil) {
        self.id = id
        self.name = name
        self.kind = kind
        self.url = url
        self.byteCount = byteCount
    }

    /// A human-readable size such as "1.2 MB", or `nil` when unknown.
    public var formattedSize: String? {
        guard let byteCount, byteCount >= 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
    }

    /// The text read by VoiceOver.
    public var accessibilityDescription: String {
        let noun = kind == .image ? "Image" : "File"
        return [noun, name, formattedSize].compactMap { $0 }.joined(separator: ", ")
    }
}

/// Pure layout and navigation rules, testable without a view hierarchy.
public enum AIMediaAttachmentLayout {
    /// How many columns fit in `width`, between 1 and `maxColumns`.
    public static func columnCount(width: CGFloat, minimumItemWidth: CGFloat = 120, spacing: CGFloat = 8, maxColumns: Int = 4) -> Int {
        guard width.isFinite, width > 0, minimumItemWidth > 0 else { return 1 }
        let fitted = Int(((width + spacing) / (minimumItemWidth + spacing)).rounded(.down))
        return min(max(fitted, 1), max(maxColumns, 1))
    }

    /// The index reached by moving `step` from `index`, or `nil` when it
    /// would leave the list.
    public static func neighbor(of index: Int, step: Int, count: Int) -> Int? {
        guard count > 0, (0..<count).contains(index) else { return nil }
        let target = index + step
        return (0..<count).contains(target) ? target : nil
    }

    /// The text for the lightbox position indicator, e.g. "2 of 5".
    public static func positionLabel(index: Int, count: Int) -> String {
        guard count > 0, (0..<count).contains(index) else { return "" }
        return "\(index + 1) of \(count)"
    }
}

/// A responsive grid of image and file attachments. Tapping an image opens
/// a Liquid Glass lightbox with previous / next navigation; tapping a file
/// reports it through `onOpenFile`.
public struct AIMediaAttachmentGrid: View {
    private let attachments: [AIMediaAttachment]
    private let minimumItemWidth: CGFloat
    private let onOpenFile: (AIMediaAttachment) -> Void

    @State private var lightboxID: String?
    @Environment(\.aiElementsTheme) private var theme

    public init(
        attachments: [AIMediaAttachment],
        minimumItemWidth: CGFloat = 120,
        onOpenFile: @escaping (AIMediaAttachment) -> Void = { _ in }
    ) {
        self.attachments = attachments
        self.minimumItemWidth = minimumItemWidth
        self.onOpenFile = onOpenFile
    }

    private var images: [AIMediaAttachment] { attachments.filter { $0.kind == .image } }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimumItemWidth), spacing: 8)], spacing: 8) {
            ForEach(attachments) { attachment in
                Button { open(attachment) } label: { tile(attachment) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(attachment.accessibilityDescription)
                    .accessibilityHint(attachment.kind == .image ? "Opens a larger preview" : "Opens the file")
            }
        }
        .sheet(isPresented: Binding(get: { lightboxID != nil }, set: { if !$0 { lightboxID = nil } })) {
            if let lightboxID {
                AIMediaLightbox(images: images, initialID: lightboxID)
            }
        }
    }

    private func open(_ attachment: AIMediaAttachment) {
        switch attachment.kind {
        case .image: lightboxID = attachment.id
        case .file: onOpenFile(attachment)
        }
    }

    @ViewBuilder private func tile(_ attachment: AIMediaAttachment) -> some View {
        Group {
            if attachment.kind == .image {
                AIMediaImage(url: attachment.url, contentMode: .fill)
            } else {
                VStack(spacing: 6) {
                    Image(systemName: attachment.kind.systemImage).font(.title2).foregroundStyle(theme.accent)
                    Text(attachment.name).font(.caption).lineLimit(2).multilineTextAlignment(.center)
                    if let size = attachment.formattedSize {
                        Text(size).font(.caption2).foregroundStyle(theme.muted)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.surface)
            }
        }
        .frame(minHeight: minimumItemWidth * 0.75)
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
    }
}

/// An async image with a neutral placeholder and failure state.
struct AIMediaImage: View {
    let url: URL?
    var contentMode: ContentMode = .fit
    @Environment(\.aiElementsTheme) private var theme

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().aspectRatio(contentMode: contentMode)
            case .failure:
                placeholder("photo.badge.exclamationmark")
            default:
                placeholder("photo")
            }
        }
    }

    private func placeholder(_ symbol: String) -> some View {
        ZStack {
            theme.surface
            Image(systemName: symbol).font(.title2).foregroundStyle(theme.muted)
        }
    }
}

/// The full-size preview with glass navigation controls.
struct AIMediaLightbox: View {
    let images: [AIMediaAttachment]
    @State private var index: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.aiElementsTheme) private var theme

    init(images: [AIMediaAttachment], initialID: String) {
        self.images = images
        _index = State(initialValue: images.firstIndex { $0.id == initialID } ?? 0)
    }

    private var current: AIMediaAttachment? { images.indices.contains(index) ? images[index] : nil }

    var body: some View {
        ZStack {
            Color.black.opacity(0.9).ignoresSafeArea()
            if let current {
                AIMediaImage(url: current.url).padding(16)
                    .accessibilityLabel(current.accessibilityDescription)
            }
            VStack {
                HStack {
                    Text(AIMediaAttachmentLayout.positionLabel(index: index, count: images.count))
                        .font(.footnote.weight(.medium)).monospacedDigit()
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .liquidGlassSurface(cornerRadius: 16)
                    Spacer()
                    control("xmark", label: "Close") { dismiss() }
                }
                Spacer()
                HStack {
                    control("chevron.left", label: "Previous image", enabled: previous != nil) { step(-1) }
                    Spacer()
                    control("chevron.right", label: "Next image", enabled: next != nil) { step(1) }
                }
            }
            .padding(16)
            .foregroundStyle(.white)
        }
        .frame(minWidth: 320, minHeight: 320)
        .focusable()
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        .onKeyPress(.escape) { dismiss(); return .handled }
    }

    private var previous: Int? { AIMediaAttachmentLayout.neighbor(of: index, step: -1, count: images.count) }
    private var next: Int? { AIMediaAttachmentLayout.neighbor(of: index, step: 1, count: images.count) }

    private func step(_ delta: Int) {
        if let target = AIMediaAttachmentLayout.neighbor(of: index, step: delta, count: images.count) { index = target }
    }

    private func control(_ symbol: String, label: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold))
                .frame(width: theme.minimumInteractiveSize, height: theme.minimumInteractiveSize)
                .liquidGlassSurface(style: .interactive, cornerRadius: theme.minimumInteractiveSize / 2)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }
}

#if DEBUG
#Preview("Media attachment grid") {
    AIMediaAttachmentGrid(attachments: [
        .init(id: "1", name: "Sunset.png", kind: .image, url: URL(string: "https://picsum.photos/seed/a/600/400")),
        .init(id: "2", name: "Diagram.png", kind: .image, url: URL(string: "https://picsum.photos/seed/b/600/400")),
        .init(id: "3", name: "Report Q4.pdf", kind: .file, byteCount: 1_250_000),
        .init(id: "4", name: "data.csv", kind: .file, byteCount: 48_000)
    ])
    .padding(24)
    .frame(width: 460)
}
#endif
