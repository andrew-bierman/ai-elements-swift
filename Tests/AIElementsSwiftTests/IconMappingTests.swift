import Foundation
#if os(macOS)
import AppKit
#endif
import Testing
@testable import AIElementsSwift

@Suite("SF Symbol icon mapping")
struct IconMappingTests {
    @Test("Every case maps to a non-empty, unique SF Symbol with a VoiceOver label")
    func everyCaseHasUniqueSymbolAndLabel() {
        let names = AIIconName.allCases.map(\.systemName)
        #expect(names.allSatisfy { !$0.isEmpty })
        #expect(Set(names).count == names.count)
        #expect(AIIconName.allCases.allSatisfy { !$0.accessibilityLabel.isEmpty })
    }

    #if os(macOS)
    @Test("Every symbol exists, so no icon draws as an empty space")
    func everySymbolExists() {
        for icon in AIIconName.allCases {
            #expect(NSImage(systemSymbolName: icon.systemName, accessibilityDescription: nil) != nil, "\(icon.systemName)")
        }
    }
    #endif

    @Test("Semantic cases use the expected SF Symbols")
    func semanticMappings() {
        #expect(AIIconName.search.systemName == "magnifyingglass")
        #expect(AIIconName.check.systemName == "checkmark")
        #expect(AIIconName.chevronDown.systemName == "chevron.down")
        #expect(AIIconName.paperclip.systemName == "paperclip")
        #expect(AIIconName.brain.systemName == "brain")
        #expect(AIIconName.wrench.systemName == "wrench")
        #expect(AIIconName.loaderCircle.systemName == "arrow.triangle.2.circlepath")
        #expect(AIIconName.loader.systemName == "circle.dashed")
        #expect(AIIconName.squarePen.systemName == "square.and.pencil")
        #expect(AIIconName.chevronsUpDown.systemName == "chevron.up.chevron.down")
        #expect(AIIconName.cornerDownLeft.systemName == "arrow.turn.down.left")
        #expect(AIIconName.slidersHorizontal.systemName == "slider.horizontal.3")
        #expect(AIIconName.panelLeft.systemName == "sidebar.left")
        #expect(AIIconName.music2.systemName == "music.note")
        #expect(AIIconName.image.systemName == "photo")
        #expect(AIIconName.fileText.systemName == "doc.text")
        #expect(AIIconName.download.systemName == "arrow.down.to.line")
        #expect(AIIconName.rotateCcw.systemName == "arrow.counterclockwise")
        #expect(AIIconName.dot.systemName == "circle.fill")
        #expect(AIIconName.circle.systemName == "circle")
        #expect(AIIconName.square.systemName == "square")
        #expect(AIIconName.x.systemName == "xmark")
        #expect(AIIconName.ellipsis.systemName == "ellipsis")
        #expect(AIIconName.atSign.systemName == "at")
        #expect(AIIconName.globe.systemName == "globe")
        #expect(AIIconName.video.systemName == "video")
        #expect(AIIconName.cpu.systemName == "cpu")
        #expect(AIIconName.clock.systemName == "clock")
        #expect(AIIconName.trash.systemName == "trash")
        #expect(AIIconName.plus.systemName == "plus")
        #expect(AIIconName.bookmark.systemName == "bookmark")
        #expect(AIIconName.book.systemName == "book")
        #expect(AIIconName.bookOpen.systemName == "book.pages")
        #expect(AIIconName.archive.systemName == "archivebox")
        #expect(AIIconName.monitor.systemName == "display")
        #expect(AIIconName.copy.systemName == "doc.on.doc")
        #expect(AIIconName.arrowUpRight.systemName == "arrow.up.right")
        #expect(AIIconName.circleAlert.systemName == "exclamationmark.circle")
        #expect(AIIconName.circleCheckBig.systemName == "checkmark.circle")
        #expect(AIIconName.circleX.systemName == "xmark.circle")
        #expect(AIIconName.arrowDown.systemName == "arrow.down")
        #expect(AIIconName.arrowLeft.systemName == "arrow.left")
        #expect(AIIconName.arrowRight.systemName == "arrow.right")
        #expect(AIIconName.arrowUp.systemName == "arrow.up")
        #expect(AIIconName.chevronLeft.systemName == "chevron.left")
        #expect(AIIconName.chevronRight.systemName == "chevron.right")
        #expect(AIIconName.chevronUp.systemName == "chevron.up")
    }

    @Test("Audited Chatbot imports still resolve to cases and pinned Lucide references")
    func auditedChatImportsHaveCases() throws {
        struct Coverage: Decodable {
            struct Source: Decodable {
                struct Icon: Decodable { let swift: String; let svg: String }
                let icons: [Icon]
            }
            let chatbotComponents: [String]
            let files: [Source]
        }
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Upstream/chat-icon-coverage.json"))
        let coverage = try JSONDecoder().decode(Coverage.self, from: data)
        #expect(coverage.chatbotComponents.count == 19)
        #expect(coverage.files.count == 40)
        let imported = coverage.files.flatMap(\.icons)
        #expect(Set(imported.map(\.svg)).count == 33)
        for icon in imported {
            #expect(AIIconName(rawValue: icon.swift) != nil)
            #expect(FileManager.default.fileExists(atPath:
                root.appendingPathComponent("Upstream/Lucide/\(icon.svg).svg").path))
        }
    }
}
