#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import DesignKit

@MainActor
final class EditorTests: XCTestCase {
    private static let lines = [
        "# Title", "## Heading", "### Sub", "plain words here", "**bold** and *italic* and ~~gone~~ and `code`",
        "- item one", "1. numbered", "- [ ] to do", "- [x] done", "> a quote", "[a link](https://example.com) then text",
        "[@Sample](mention://person/sample) said", "![shot.png](/v1/attachments/abc)", "", "trailing **open",
    ]

    private var scrolls: [NSScrollView] = []

    private func editor(_ text: String, title: Bool = false, pictures: Bool = false) -> MarkdownTextView {
        let view = MarkdownTextView(frame: NSRect(x: 0, y: 0, width: 500, height: 400))
        view.titleLine = title
        if pictures { view.pictures = MarkdownPictures(add: { _, _ in nil }, load: { _ in nil }) }
        view.isVerticallyResizable = true
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        // In a scroll view, as the editor is: only a screenful is visible.
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 500, height: 400))
        scroll.documentView = view
        scrolls.append(scroll)
        view.string = text
        view.restyle()
        return view
    }

    /// What a restyle leaves behind: the drawn attributes and everything found for drawing and the caret.
    private func state(_ view: MarkdownTextView) -> (NSAttributedString, [NSRange], [String], [NSRange]) {
        let order: (NSRange, NSRange) -> Bool = { ($0.location, $0.length) < ($1.location, $1.length) }
        return (NSAttributedString(attributedString: view.textStorage!), view.hiddenMarks.map(\.range).sorted(by: order),
                view.checkboxes.map { "\($0.range) \($0.done)" }.sorted(), view.pictureRanges.map(\.range).sorted(by: order))
    }

    func testRestylingOnlyTheEditedLinesLeavesWhatAWholeRestyleWould() {
        var generator = SystemRandomNumberGenerator()
        for round in 0..<60 {
            let text = (0..<12).map { _ in Self.lines.randomElement(using: &generator)! }.joined(separator: "\n")
            let view = editor(text, title: round % 3 == 0, pictures: round % 2 == 0)
            _ = view.caretRunChanged()
            for _ in 0..<25 {
                let length = view.textStorage!.length
                let start = Int.random(in: 0...length, using: &generator)
                let removed = Int.random(in: 0...min(6, length - start), using: &generator)
                let inserted = ["a", " ", "\n", "*", "**", "@", "- ", "[x](y)", "", "# ", "\n\n", "`"].randomElement(using: &generator)!
                view.textStorage!.replaceCharacters(in: NSRange(location: start, length: removed), with: inserted)
                let added = (inserted as NSString).length
                view.setSelectedRange(NSRange(location: start + added, length: 0))
                view.restyleAfterEdit(NSRange(location: start, length: added), delta: added - removed)
                let partial = state(view)
                view.restyle()
                let whole = state(view)
                XCTAssertEqual(partial.0, whole.0, "styling differs after replacing \(removed) at \(start) with \(inserted.debugDescription) in \(view.string.debugDescription)")
                XCTAssertEqual(partial.1, whole.1)
                XCTAssertEqual(partial.2, whole.2)
                XCTAssertEqual(partial.3, whole.3)
            }
        }
    }

    func testACaretMoveRestylesOnlyTheLinesItLeftAndEntered() {
        let view = editor("first [a link](https://example.com)\nsecond **bold**\nthird", pictures: false)
        view.setSelectedRange(NSRange(location: 10, length: 0))
        view.restyle(around: [10])
        let partial = state(view)
        view.restyle()
        XCTAssertEqual(partial.0, state(view).0)
    }

    func testAPictureHidesItsTextAndBackspaceRemovesAllOfIt() {
        let view = editor("see\n![shot.png](/v1/attachments/abc)\nafter", pictures: true)
        XCTAssertEqual(view.pictureRanges.map(\.address), ["/v1/attachments/abc"])
        XCTAssertTrue(view.hiddenMarks.map(\.range).contains(view.pictureRanges[0].range))
        view.setSelectedRange(NSRange(location: NSMaxRange(view.pictureRanges[0].range), length: 0))
        XCTAssertTrue(view.deletePictureBeforeCaret())
        XCTAssertEqual(view.string, "see\n\nafter")
        XCTAssertEqual(MarkdownText.plain("![shot.png](/x) and [link](https://example.com)"), "shot.png and link")
        XCTAssertEqual(MarkdownText.picture(alt: "a[b].png", address: "/x"), "![ab.png](/x)")
    }

    func testTheMentionListKeepsItsHighlightWhileTheWordsNarrowIt() {
        let model = MentionMenuModel()
        let people = ["Ann", "Anna", "Annabel", "Bob"].map { MentionCandidate(url: MentionCandidate.url("person", $0), title: $0, symbol: "person") }
        model.show(people, query: "")
        model.move(1); model.move(1)
        XCTAssertEqual(model.candidates[model.highlighted].title, "Annabel")
        // Typing narrows the list: the highlighted name stays highlighted at its new place.
        model.show([people[1], people[2]], query: "ann")
        XCTAssertEqual(model.candidates[model.highlighted].title, "Annabel")
        // Once it is no longer offered, the first is.
        model.show([people[3]], query: "b")
        XCTAssertEqual(model.highlighted, 0)
        // The arrows wrap at both ends.
        model.show(people, query: "")
        XCTAssertEqual(model.candidates[model.highlighted].title, "Bob")
        model.move(1)
        XCTAssertEqual(model.candidates[model.highlighted].title, "Ann")
        model.move(-1)
        XCTAssertEqual(model.candidates[model.highlighted].title, "Bob")
    }

    /// Prints what one keystroke costs in a long note, whole against edited lines only.
    func testTimingOfAKeystrokeInALongNote() {
        var generator = SystemRandomNumberGenerator()
        let text = (0..<700).map { _ in Self.lines.randomElement(using: &generator)! }.joined(separator: "\n")
        let view = editor(text, title: true)
        let middle = (text as NSString).paragraphRange(for: NSRange(location: (text as NSString).length / 2, length: 0)).location
        func time(_ runs: Int, _ work: () -> Void) -> Double {
            let start = CFAbsoluteTimeGetCurrent()
            for _ in 0..<runs { work() }
            return (CFAbsoluteTimeGetCurrent() - start) / Double(runs) * 1000
        }
        view.setSelectedRange(NSRange(location: middle, length: 0))
        // Before: every keystroke restyled the whole text, marked all of it for drawing and read every span again for the caret.
        let whole = time(30) { view.restyle(); view.needsDisplay = true; _ = MarkdownText.spans(view.string) }
        let lines = time(300) {
            view.textStorage!.replaceCharacters(in: NSRange(location: middle, length: 0), with: "a")
            view.restyleAfterEdit(NSRange(location: middle, length: 1), delta: 1)
        }
        print(String(format: "KEYSTROKE in a %d-character note: whole %.3f ms, edited lines %.4f ms, %.0fx", (text as NSString).length, whole, lines, whole / lines))
        XCTAssertLessThan(lines * 10, whole)
    }

    func testTabReturnAndDeletingKeepANumberedListInOrder() {
        let view = editor("1. one\n2. two\n3. three\n4. four")
        // Deleting the third item moves the fourth up.
        let third = (view.string as NSString).range(of: "3. three\n")
        view.insertText("", replacementRange: third)
        view.renumberLists(around: NSRange(location: third.location, length: 0))
        XCTAssertEqual(view.string, "1. one\n2. two\n3. four")
        // Tab on the last item starts a sublist at 1; Return continues it; Tab again goes one deeper.
        view.setSelectedRange(NSRange(location: (view.string as NSString).length, length: 0))
        XCTAssertTrue(view.indentList(outdent: false))
        XCTAssertEqual(view.string, "1. one\n2. two\n    1. four")
        XCTAssertTrue(view.continueList())
        view.insertText("five", replacementRange: view.selectedRange())
        XCTAssertTrue(view.indentList(outdent: false))
        XCTAssertEqual(view.string, "1. one\n2. two\n    1. four\n        1. five")
        // Return on an empty sublist item steps out one level at a time, then ends the list.
        XCTAssertTrue(view.continueList())
        XCTAssertTrue(view.continueList())
        XCTAssertEqual(view.string, "1. one\n2. two\n    1. four\n        1. five\n    2. ")
        XCTAssertTrue(view.continueList())
        XCTAssertEqual(view.string, "1. one\n2. two\n    1. four\n        1. five\n3. ")
        XCTAssertTrue(view.continueList())
        XCTAssertEqual(view.string, "1. one\n2. two\n    1. four\n        1. five\n")
        XCTAssertFalse(view.indentList(outdent: false))
    }

    func testEveryHiddenMarkSaysWhichSideOfItsWordsItIsOn() {
        let view = editor("## Head\nsome **bold** words\n- [ ] do")
        XCTAssertEqual(view.hiddenMarks.sorted { $0.range.location < $1.range.location }.map(\.edge), [.line, .opening, .closing, .line])
    }

    func testARunWithASpaceBeforeItsMarkIsTidiedWhenTheCaretLeaves() {
        let view = editor("**word **")
        view.setSelectedRange(NSRange(location: 7, length: 0))
        view.restyle()
        _ = view.caretRunChanged()
        let typed = view.typedRun
        XCTAssertNotNil(typed)
        view.setSelectedRange(NSRange(location: 9, length: 0))
        view.tidy(typed!)
        XCTAssertEqual(view.string, "**word** ")
        XCTAssertEqual(view.selectedRange().location, 9)
    }

    func testTheKeysReachTheListCommandsThroughTheEditorsDelegate() {
        let view = editor("1. one\n2. two")
        var text = view.string
        let coordinator = MarkdownEditor.Coordinator(text: Binding(get: { text }, set: { text = $0 }))
        view.delegate = coordinator
        view.setSelectedRange(NSRange(location: (view.string as NSString).length, length: 0))
        view.doCommand(by: #selector(NSResponder.insertTab(_:)))
        XCTAssertEqual(view.string, "1. one\n    1. two")
        view.doCommand(by: #selector(NSResponder.insertBacktab(_:)))
        XCTAssertEqual(view.string, "1. one\n2. two")
        view.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        XCTAssertEqual(view.string, "1. one\n2. two\n3. ")
        view.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
        XCTAssertEqual(view.string, "1. one\n2. two\n")
        // Typed and deleted text renumbers through the delegate too.
        view.insertText("", replacementRange: NSRange(location: 0, length: 7))
        XCTAssertEqual(view.string, "1. two\n")
        XCTAssertEqual(text, view.string)
    }
}
#endif
