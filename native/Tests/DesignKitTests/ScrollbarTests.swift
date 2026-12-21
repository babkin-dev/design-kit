#if os(macOS)
import SwiftUI
import XCTest
@testable import DesignKit

@MainActor
final class ScrollbarTests: XCTestCase {
    func testWorkspaceScrollsInBothDirectionsWithoutBars() throws {
        let scroll = try hostedScroll(ScrollView([.vertical, .horizontal]) {
            Text("Page").frame(width: 1200, height: 1400)
        })
        XCTAssertFalse(scroll.hasHorizontalScroller)
        XCTAssertFalse(scroll.hasVerticalScroller)
        scroll.contentView.scroll(to: NSPoint(x: 100, y: 100))
        XCTAssertEqual(scroll.contentView.bounds.origin, NSPoint(x: 100, y: 100))
    }

    func testEditorHidesBothBars() throws {
        let scroll = try hostedScroll(MarkdownEditor(text: .constant(String(repeating: "A line\n", count: 100))))
        XCTAssertFalse(scroll.hasHorizontalScroller)
        XCTAssertFalse(scroll.hasVerticalScroller)
    }

    func testWhatsNewRestoresOnlyVerticalBar() throws {
        let entry = WhatsNewEntry(id: "sample", title: "Sample", date: "2026-01-01",
                                  versions: ["macos": "1.0.0"], fixed: (1...60).map { "Item \($0)" })
        let scroll = try hostedScroll(WhatsNewView(notes: WhatsNew(entries: [entry]), component: "macos",
                                                  product: "Sample", available: nil, close: {}))
        XCTAssertFalse(scroll.hasHorizontalScroller)
        XCTAssertTrue(scroll.hasVerticalScroller)
    }

    private func hostedScroll<V: View>(_ view: V) throws -> NSScrollView {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: view.modifier(MainWindowChrome()))
        host.frame = NSRect(x: 0, y: 0, width: 600, height: 700)
        host.layoutSubtreeIfNeeded()
        func scrolls(in view: NSView) -> [NSScrollView] {
            if let scroll = view as? NSScrollView { return [scroll] }
            return view.subviews.flatMap { scrolls(in: $0) }
        }
        let scrolls = scrolls(in: host)
        XCTAssertEqual(scrolls.count, 1)
        return try XCTUnwrap(scrolls.first)
    }
}
#endif
