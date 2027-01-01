import SwiftUI

/// Semantic icon names for the foundation views.
///
/// The public API is unchanged from the Lucide-backed implementation: callers
/// still use `AIIcon(.search, size: 16)`. Each case now maps to a system
/// SF Symbol instead of a hand-drawn vector path, so icons inherit the
/// platform's weight, rendering, and Dynamic Type behaviour for free.
public enum AIIconName: String, CaseIterable, Sendable {
    case archive
    case arrowDown
    case arrowLeft
    case arrowRight
    case arrowUpRight
    case arrowUp
    case atSign
    case bookOpen
    case book
    case bookmark
    case brain
    case check
    case chevronDown
    case chevronLeft
    case chevronRight
    case chevronUp
    case chevronsUpDown
    case circleAlert
    case circleCheckBig
    case circleX
    case circle
    case clock
    case copy
    case cornerDownLeft
    case cpu
    case dot
    case download
    case ellipsis
    case fileText
    case globe
    case image
    case loaderCircle
    case loader
    case monitor
    case music2
    case panelLeft
    case paperclip
    case plus
    case rotateCcw
    case search
    case slidersHorizontal
    case squarePen
    case square
    case trash
    case video
    case wrench
    case x

    /// The SF Symbol name rendered for this case.
    public var systemName: String {
        switch self {
        case .archive: "archivebox"
        case .arrowDown: "arrow.down"
        case .arrowLeft: "arrow.left"
        case .arrowRight: "arrow.right"
        case .arrowUpRight: "arrow.up.right"
        case .arrowUp: "arrow.up"
        case .atSign: "at"
        case .bookOpen: "book.pages"
        case .book: "book"
        case .bookmark: "bookmark"
        case .brain: "brain"
        case .check: "checkmark"
        case .chevronDown: "chevron.down"
        case .chevronLeft: "chevron.left"
        case .chevronRight: "chevron.right"
        case .chevronUp: "chevron.up"
        case .chevronsUpDown: "chevron.up.chevron.down"
        case .circleAlert: "exclamationmark.circle"
        case .circleCheckBig: "checkmark.circle"
        case .circleX: "xmark.circle"
        case .circle: "circle"
        case .clock: "clock"
        case .copy: "doc.on.doc"
        case .cornerDownLeft: "arrow.turn.down.left"
        case .cpu: "cpu"
        case .dot: "circle.fill"
        case .download: "arrow.down.to.line"
        case .ellipsis: "ellipsis"
        case .fileText: "doc.text"
        case .globe: "globe"
        case .image: "photo"
        case .loaderCircle: "arrow.triangle.2.circlepath"
        case .loader: "circle.dashed"
        case .monitor: "display"
        case .music2: "music.note"
        case .panelLeft: "sidebar.left"
        case .paperclip: "paperclip"
        case .plus: "plus"
        case .rotateCcw: "arrow.counterclockwise"
        case .search: "magnifyingglass"
        case .slidersHorizontal: "slider.horizontal.3"
        case .squarePen: "square.and.pencil"
        case .square: "square"
        case .trash: "trash"
        case .video: "video"
        case .wrench: "wrench"
        case .x: "xmark"
        }
    }

    /// A short, human-readable name for VoiceOver when the icon is used
    /// standalone (the enclosing control usually supplies its own label).
    public var accessibilityLabel: String {
        switch self {
        case .archive: "Archive"
        case .arrowDown: "Arrow down"
        case .arrowLeft: "Arrow left"
        case .arrowRight: "Arrow right"
        case .arrowUpRight: "Arrow up right"
        case .arrowUp: "Arrow up"
        case .atSign: "At sign"
        case .bookOpen: "Open book"
        case .book: "Book"
        case .bookmark: "Bookmark"
        case .brain: "Thinking"
        case .check: "Checkmark"
        case .chevronDown: "Expand"
        case .chevronLeft: "Previous"
        case .chevronRight: "Next"
        case .chevronUp: "Collapse"
        case .chevronsUpDown: "Sort"
        case .circleAlert: "Alert"
        case .circleCheckBig: "Completed"
        case .circleX: "Failed"
        case .circle: "Pending"
        case .clock: "Running"
        case .copy: "Copy"
        case .cornerDownLeft: "Return"
        case .cpu: "Model"
        case .dot: "Separator"
        case .download: "Download"
        case .ellipsis: "More options"
        case .fileText: "Document"
        case .globe: "Web"
        case .image: "Image"
        case .loaderCircle: "Loading"
        case .loader: "Loading"
        case .monitor: "Display"
        case .music2: "Audio"
        case .panelLeft: "Sidebar"
        case .paperclip: "Attach"
        case .plus: "Add"
        case .rotateCcw: "Reset"
        case .search: "Search"
        case .slidersHorizontal: "Adjust"
        case .squarePen: "Compose"
        case .square: "Stop"
        case .trash: "Delete"
        case .video: "Video"
        case .wrench: "Tool"
        case .x: "Close"
        }
    }
}

/// An SF Symbol whose size follows the reader's text size. Decorative by default; the
/// enclosing control supplies its accessible label. Use
/// `accessibilityLabel` on the icon itself only when it stands alone.
public struct AIIcon: View, Equatable {
    public let name: AIIconName
    /// The side of its box at the default text size.
    public let size: CGFloat
    private let scales: Bool
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    public init(_ name: AIIconName, size: CGFloat = 16) {
        self.name = name
        self.size = size
        scales = true
    }

    /// For a size the caller has already scaled.
    init(_ name: AIIconName, scaledSize: CGFloat) {
        self.name = name
        size = scaledSize
        scales = false
    }

    nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.size == rhs.size && lhs.scales == rhs.scales
    }

    /// The SF Symbol name this icon renders.
    public var systemName: String { name.systemName }

    public var body: some View {
        let side = scales ? size * textScale : size
        Image(systemName: name.systemName)
            .resizable()
            .scaledToFit()
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("SF Symbol icon grid") {
    let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
    return ScrollView {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(AIIconName.allCases, id: \.self) { icon in
                VStack(spacing: 6) {
                    AIIcon(icon, size: 18)
                    Text(icon.rawValue)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(8)
                .frame(maxWidth: .infinity)
                .aiContentGroup()
            }
        }
        .padding(16)
    }
    .frame(width: 440, height: 520)
}
#endif
