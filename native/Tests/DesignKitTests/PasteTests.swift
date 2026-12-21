#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import DesignKit

/// Synthetic fixtures supply each pasteboard representation and its expected Markdown.
@MainActor
final class PasteTests: XCTestCase {
    private var boards: [NSPasteboard] = []
    private var coordinators: [MarkdownEditor.Coordinator] = []

    override func tearDown() async throws {
        boards.forEach { $0.releaseGlobally() }
        boards = []
        coordinators = []
    }

    /// A private pasteboard, so a test never touches the one the person copies with.
    private func board(_ contents: [NSPasteboard.PasteboardType: Data]) -> NSPasteboard {
        let board = NSPasteboard(name: NSPasteboard.Name("designkit-paste-test-" + UUID().uuidString))
        board.clearContents()
        let item = NSPasteboardItem()
        for (type, data) in contents { item.setData(data, forType: type) }
        board.writeObjects([item])
        boards.append(board)
        return board
    }

    private func board(html: String, plain: String? = nil) -> NSPasteboard {
        var contents: [NSPasteboard.PasteboardType: Data] = [.html: Data(html.utf8)]
        if let plain { contents[.string] = Data(plain.utf8) }
        return board(contents)
    }

    private var fixtures: URL { Bundle.module.resourceURL!.appendingPathComponent("Fixtures/Paste") }

    private func fixture(_ name: String) throws -> NSPasteboard {
        let folder = fixtures.appendingPathComponent(name)
        var contents: [NSPasteboard.PasteboardType: Data] = [:]
        for file in try FileManager.default.contentsOfDirectory(atPath: folder.path) where !file.hasPrefix("expected") && !file.hasPrefix(".") {
            contents[NSPasteboard.PasteboardType(file)] = try Data(contentsOf: folder.appendingPathComponent(file))
        }
        return board(contents)
    }

    func testEveryFixtureBecomesItsExpectedMarkdown() throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: fixtures.path).filter { !$0.contains(".") }.sorted()
        XCTAssertGreaterThanOrEqual(names.count, 14)
        for name in names {
            let folder = fixtures.appendingPathComponent(name)
            let start = Date()
            let result = MarkdownPaste.markdown(from: try fixture(name), pictures: true)
            print("paste fixture \(name): \(Int(Date().timeIntervalSince(start) * 1000)) ms")
            if FileManager.default.fileExists(atPath: folder.appendingPathComponent("expected-plain").path) {
                XCTAssertNil(result, "\(name) should paste as plain text")
                continue
            }
            let expected = try String(contentsOf: folder.appendingPathComponent("expected.md"), encoding: .utf8)
            XCTAssertEqual(result, expected.trimmingCharacters(in: .newlines), name)
            // Never stray HTML or junk characters.
            let text = result ?? ""
            XCTAssertNil(text.range(of: #"</?[a-zA-Z][a-zA-Z0-9]*[ >/]"#, options: .regularExpression).flatMap { range in
                // Words about tags inside monostyled text are allowed ("`<b>tag</b>`").
                text[text.lineRange(for: range)].contains("`") ? nil : range
            }, "\(name) has a tag")
            for junk in ["&nbsp;", "&amp;", "&#", "\u{A0}", "\u{200B}", "\u{FEFF}", "\u{FFFC}", "\r"] {
                XCTAssertFalse(text.contains(junk), "\(name) holds \(junk.debugDescription)")
            }
        }
    }

    func testSafariAndChromeCopiesOfThePageReadTheSame() throws {
        for page in ["wikipedia", "chat-answer"] {
            XCTAssertEqual(MarkdownPaste.markdown(from: try fixture("chrome-" + page), pictures: true),
                           MarkdownPaste.markdown(from: try fixture("safari-" + page), pictures: true), page)
        }
    }

    func testPicturesStayOutOfAnEditorThatCannotKeepThem() throws {
        let with = MarkdownPaste.markdown(from: try fixture("chrome-github"), pictures: true) ?? ""
        let without = MarkdownPaste.markdown(from: try fixture("chrome-github"), pictures: false) ?? ""
        XCTAssertTrue(with.contains("![rendered footnotes](https://"))
        XCTAssertFalse(without.contains("![rendered footnotes]"))
        XCTAssertFalse(without.split(separator: "\n").contains { $0.hasPrefix("![") })
    }

    func testPlainTextAloneIsPastedAsWritten() {
        let markdown = "# Plan\n- **one**\n- two"
        XCTAssertNil(MarkdownPaste.markdown(from: board([.string: Data(markdown.utf8)])))
    }

    // MARK: HTML

    func testStylesThatAreNotStructureAreDropped() {
        let html = """
        <meta charset="utf-8"><b style="font-weight:normal;" id="docs-internal-guid-1"><span style="font-weight:400;color:#ff0000;background-color:#ffff00;font-family:Georgia;font-size:30pt">Plain words</span> <span style="font-weight:700">bold</span> <u>underlined</u> <mark>marked</mark></b>
        """
        XCTAssertEqual(MarkdownPaste.markdown(html: html), "Plain words **bold** underlined marked")
    }

    func testMarksNeverTouchSpacesAndNestCleanly() {
        XCTAssertEqual(MarkdownPaste.markdown(html: "<p>a<b> bold </b>b <strong>x <em>y</em></strong> <em>it<b>both</b></em></p>"),
                       "a **bold** b **x _y_** _it**both**_")
        // Italic inside a word cannot draw, so it is left out rather than shown as asterisks.
        XCTAssertEqual(MarkdownPaste.markdown(html: "<p>un<i>believ</i>able</p>"), "unbelievable")
        XCTAssertEqual(MarkdownPaste.markdown(html: "<p><s>gone</s> <code>x()</code> <a href='https://e.com/a b'>[1] link</a></p>"),
                       "~~gone~~ `x()` [1 link](https://e.com/a%20b)")
    }

    func testBrokenAndOddHTMLStillReadsAsText() {
        XCTAssertEqual(MarkdownPaste.markdown(html: "<p>one<p>two<ul><li>a<li>b</ul><b>unclosed"), "one\n\ntwo\n\n- a\n- b\n\n**unclosed**")
        XCTAssertEqual(MarkdownPaste.markdown(html: "<style>p{color:red}</style><script>alert(1)</script><p>5 &lt; 6 &amp;&nbsp;7 &#x1F600; &unknown;</p>"),
                       "5 < 6 & 7 😀 &unknown;")
        XCTAssertEqual(MarkdownPaste.markdown(html: "a < b and 1<2"), "a < b and 1<2")
        XCTAssertEqual(MarkdownPaste.markdown(html: ""), "")
    }

    func testLinksThatLeadNowhereOncePastedLoseTheirAddress() {
        let html = "<p>See <a href='#top'>top</a>, <a href='javascript:void(0)'>this</a>, <a href='/docs'>docs</a> and <a href='https://example.com/page#part'>here</a>.<sup><a href='#cite-1'>[1]</a></sup></p>"
        XCTAssertEqual(MarkdownPaste.markdown(html: html, baseURL: URL(string: "https://example.com/page")),
                       "See top, this, [docs](https://example.com/docs) and here.")
    }

    func testPicturesTrackingPixelsAndEmoji() {
        let html = "<p>Hi <img src='https://e.com/wave.png' alt=':wave:' class='emoji'> <img src='https://e.com/px.gif' width='1' height='1'></p><img src='https://e.com/chart.png' alt='Chart [Q4]'><img src='data:image/png;base64,AAAA' alt='inline'>"
        XCTAssertEqual(MarkdownPaste.markdown(html: html, pictures: true), "Hi :wave:\n\n![Chart Q4](https://e.com/chart.png)")
        XCTAssertEqual(MarkdownPaste.markdown(html: html, pictures: false), "Hi :wave:")
    }

    func testLayoutTablesAreReadAsTheirBlocksAndDataTablesAsRows() {
        let html = "<table role='presentation'><tr><td><h2>News</h2><p>Body text</p></td></tr></table><table><tr><td><table><tr><td>Inner</td><td>cell</td></tr></table></td></tr></table>"
        XCTAssertEqual(MarkdownPaste.markdown(html: html), "## News\nBody text\n\nInner\tcell")
    }

    // MARK: Where a paste lands

    func testAOneLinePasteJoinsTheLineItLandsIn() {
        let line = "## Title"
        XCTAssertEqual(MarkdownPaste.fitted(line, into: "Hello world", replacing: NSRange(location: 6, length: 0))?.text, "Title")
        XCTAssertEqual(MarkdownPaste.fitted(line, into: "Hello\n", replacing: NSRange(location: 6, length: 0))?.text, "## Title")
        XCTAssertEqual(MarkdownPaste.fitted("- item", into: "- ", replacing: NSRange(location: 2, length: 0))?.text, "item")
        XCTAssertEqual(MarkdownPaste.fitted("**bold** words", into: "start ", replacing: NSRange(location: 6, length: 0))?.text, "**bold** words")
    }

    func testSeveralLinesStartOnTheirOwnLineAndLeaveTheRestOnTheirs() {
        let pasted = "## Heading\nwords"
        // At a line's start: the line keeps its own marker after the paste.
        let start = MarkdownPaste.fitted(pasted, into: "- item", replacing: NSRange(location: 0, length: 0))
        XCTAssertEqual(start?.text, "## Heading\nwords\n")
        XCTAssertEqual(start?.caret, ("## Heading\nwords" as NSString).length)
        // In the middle of a line: a line of its own, and the words after the caret keep the line's style.
        XCTAssertEqual(MarkdownPaste.fitted(pasted, into: "3. first second", replacing: NSRange(location: 9, length: 0))?.text,
                       "\n## Heading\nwords\n4. ")
        // At the end of a line: nothing follows.
        XCTAssertEqual(MarkdownPaste.fitted(pasted, into: "Intro", replacing: NSRange(location: 5, length: 0))?.text, "\n## Heading\nwords")
    }

    func testPastedItemsNestUnderTheItemTheCaretIsIn() {
        let fitted = MarkdownPaste.fitted("- a\n    - b\n- c", into: "- top\n    - ", replacing: NSRange(location: 12, length: 0))
        XCTAssertEqual(fitted?.text, "a\n        - b\n    - c")
    }

    func testInsideARunOfFormattedWordsThePasteIsPlain() {
        XCTAssertNil(MarkdownPaste.fitted("**x**\ny", into: "a **bold** b", replacing: NSRange(location: 5, length: 0)))
        XCTAssertNil(MarkdownPaste.fitted("x", into: "[link](https://e.com)", replacing: NSRange(location: 3, length: 0)))
    }

    // MARK: In the editor

    private func editor(_ text: String) -> (MarkdownTextView, NSWindow) {
        let view = MarkdownTextView(frame: NSRect(x: 0, y: 0, width: 500, height: 400))
        view.allowsUndo = true
        view.isRichText = false
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 400), styleMask: [.titled], backing: .buffered, defer: true)
        window.contentView = view
        view.string = text
        view.restyle()
        // The editor's own delegate, which restyles and renumbers after each change.
        var bound = text
        let coordinator = MarkdownEditor.Coordinator(text: Binding(get: { bound }, set: { bound = $0 }))
        view.delegate = coordinator
        coordinators.append(coordinator)
        view.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        return (view, window)
    }

    func testAFormattedPasteIsOneUndoStep() throws {
        let (view, window) = editor("Intro")
        XCTAssertTrue(view.pasteFormatted(from: board(html: "<h2>Plan</h2><ul><li><b>One</b></li><li>Two</li></ul>")))
        XCTAssertEqual(view.string, "Intro\n## Plan\n- **One**\n- Two")
        XCTAssertEqual(view.selectedRange().location, (view.string as NSString).length)
        RunLoop.current.run(until: Date())
        let undo = try XCTUnwrap(window.undoManager)
        XCTAssertEqual(undo.undoActionName, "Paste")
        undo.undo()
        XCTAssertEqual(view.string, "Intro")
    }

    func testAPastedTableLinesUpItsColumns() throws {
        let (view, _) = editor("Note\n")
        XCTAssertTrue(view.pasteFormatted(from: board(html: "<table><tr><th>Step</th><th>Owner</th><th>Time</th></tr><tr><td>Replica</td><td>Sam</td><td>10 min</td></tr><tr><td>Cutover window</td><td>Ops</td><td>2 min</td></tr></table>")))
        let text = view.string as NSString
        let stops = ["Step", "Replica", "Cutover"].map { word -> [CGFloat] in
            let style = view.textStorage?.attribute(.paragraphStyle, at: text.range(of: word).location, effectiveRange: nil) as? NSParagraphStyle
            return style?.tabStops.map(\.location) ?? []
        }
        XCTAssertEqual(stops[0].count, 2)
        XCTAssertEqual(stops[0], stops[1])
        XCTAssertEqual(stops[1], stops[2])
        let widest = ("Cutover window" as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: NSFont.systemFontSize)]).width
        XCTAssertGreaterThan(stops[0][0], widest)
        // Typing in a row moves the columns for every row.
        view.setSelectedRange(NSRange(location: text.range(of: "Ops").location + 3, length: 0))
        view.insertText(" and the database team", replacementRange: view.selectedRange())
        let moved = view.textStorage?.attribute(.paragraphStyle, at: 5, effectiveRange: nil) as? NSParagraphStyle
        XCTAssertGreaterThan(moved?.tabStops.last?.location ?? 0, stops[0][1])
    }

    func testPasteAndMatchStylePastesThePlainWords() {
        let (view, _) = editor("")
        XCTAssertTrue(view.pastePlain(from: board(html: "<h1>Title</h1><p><b>bold</b></p>", plain: "Title\nbold")))
        XCTAssertEqual(view.string, "Title\nbold")
    }

    func testAPlainOnlyPasteboardIsLeftToThePlainPaste() {
        let (view, _) = editor("")
        XCTAssertFalse(view.pasteFormatted(from: board([.string: Data("# Heading".utf8)])))
        XCTAssertEqual(view.string, "")
    }
}
#endif
