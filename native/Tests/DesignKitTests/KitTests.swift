import XCTest
@testable import DesignKit

@MainActor final class KitTests: XCTestCase {
    func testLocalThemesAndSurfaces() {
        XCTAssertNotEqual(KitTheme.sage.inset, KitTheme.amber.inset)
        XCTAssertNotEqual(KitTheme.sage.radius, KitTheme.amber.radius)
        XCTAssertEqual(KitTheme(accent: .primary, inset: -1, radius: -1).radius, 0)
        XCTAssertEqual(KitSurface.allCases.count, 3)
    }
    #if os(macOS)
    func testWindowOrigins() {
        for (shown, fullScreen, expectedX) in [(true, false, 248), (false, false, 108), (true, true, 248), (false, true, 36)] {
            let panel = shown ? SystemsDesign.sidebarWidth : SystemsDesign.panelInset
            let clearance = WorkspaceMetrics.headingInset(sidebarShown: shown, fullScreen: fullScreen)
            XCTAssertEqual(panel + WorkspaceMetrics.headingMargin + clearance, CGFloat(expectedX))
            XCTAssertEqual(WorkspaceMetrics.sidebarTop(fullScreen: fullScreen) + DesignTokens.Space.row, fullScreen ? 16 : 52)
        }
        XCTAssertEqual(SystemsDesign.sidebarWidth - 2 * DesignTokens.Space.row, 204)
        XCTAssertEqual(DesignTokens.Workspace.rowHeight, 30)
        XCTAssertEqual(DesignTokens.FontSize.page, 26)
        XCTAssertEqual(DesignTokens.FontSize.body, 13)
    }
    #endif

    func testGridSizingBoundsInfiniteAndNarrowProposals() {
        XCTAssertEqual(CardGridSizing(proposedWidth: .infinity, minimumWidth: 170, maximumColumns: 2, spacing: 16, itemCount: 4).columns, 2)
        XCTAssertEqual(CardGridSizing(proposedWidth: 330, minimumWidth: 170, maximumColumns: 2, spacing: 16, itemCount: 4).columns, 1)
        XCTAssertEqual(CardGridSizing(proposedWidth: nil, minimumWidth: 100, maximumColumns: 3, spacing: 10, itemCount: 2).columns, 2)
    }

    func testFigureSplitsNumberFromUnit() {
        XCTAssertEqual(FactStrip.split("2,343 kcal").number, "2,343")
        XCTAssertEqual(FactStrip.split("2,343 kcal").unit, "kcal")
        XCTAssertNil(FactStrip.split("Sample").unit)
        XCTAssertEqual(FactStrip.split("−306 kcal").number, "−306")
    }

    /// A missing reading breaks the line instead of drawing as zero or a straight bridge.
    func testSparklineBreaksAtMissingReadings() {
        let runs = Sparkline.runs([1, 2, nil, 4, .nan, nil, 6, 7, 8])
        XCTAssertEqual(runs.map { $0.map(\.index) }, [[0, 1], [3], [6, 7, 8]])
        XCTAssertEqual(runs.last?.map(\.value), [6, 7, 8])
        XCTAssertTrue(Sparkline.runs([nil, nil]).isEmpty)
        XCTAssertTrue(Sparkline.runs([]).isEmpty)
    }

    func testTokensMatchTheirRoles() {
        XCTAssertEqual(DesignTokens.Radius.card, 12)
        XCTAssertEqual(DesignTokens.Space.card, 16)
        XCTAssertEqual(DesignTokens.Size.sheetMaxHeight, 680)
        XCTAssertEqual(NativePalette.accent.light, 0x1F6FEB)
        XCTAssertEqual(DesignTokens.Colour.series.count, 6)
        XCTAssertEqual(DesignTokens.Duration.hover, 0.12, accuracy: 0.0001)
    }

    /// Sleep and recovery are roles over the accent and series; the heart's rose is its own and
    /// is neither a status tone nor another series colour.
    func testBodyColoursKeepTheirRoles() {
        func same(_ a: (light: UInt32, dark: UInt32), _ b: (light: UInt32, dark: UInt32)) -> Bool { a.light == b.light && a.dark == b.dark }
        XCTAssertTrue(same(DesignTokens.Colour.bodySleep, DesignTokens.Colour.accentApps))
        XCTAssertTrue(same(DesignTokens.Colour.bodyRecovery, DesignTokens.Colour.seriesSage))
        for other in DesignTokens.Colour.series + [DesignTokens.Colour.statusFailed, DesignTokens.Colour.statusWarning] {
            XCTAssertFalse(DesignTokens.Colour.bodyHeart.light == other.light || DesignTokens.Colour.bodyHeart.dark == other.dark)
        }
        XCTAssertEqual(NativePalette.bodyHeart.light, DesignTokens.Colour.bodyHeart.light >> 8)
    }

    func testAFigureKeepsItsStatusBesideItsNote() {
        let fact = FactStrip.Fact(title: "Recovery", value: "72 %", note: "Sample", status: .init("Green", systemImage: "battery.100percent", tone: .success))
        XCTAssertEqual(fact.status?.title, "Green")
        XCTAssertEqual(fact.note, "Sample")
        XCTAssertNil(FactStrip.Fact(title: "Steps", value: "8,214").status)
    }

    /// Every gap is on one scale: 4, 8, 16, 24, 32, 48 (the hairline is a border, not a gap).
    func testSpacingIsOnTheScale() {
        let scale: Set<CGFloat> = [4, 8, 16, 24, 32, 48]
        for gap in [DesignTokens.Space.tight, DesignTokens.Space.row, DesignTokens.Space.item, DesignTokens.Space.card,
                    DesignTokens.Space.page, DesignTokens.Space.section, DesignTokens.Space.block] {
            XCTAssertTrue(scale.contains(gap), "\(gap) is off the scale")
        }
    }

    /// The video's curve: concentric close in (12 − 4 = 8; 12 − 1 − 4 = 7), never below half the
    /// outer radius, and back to its own radius at twice the outer radius.
    func testNestedRadiusFollowsTheConcentricRule() {
        XCTAssertEqual(SystemsDesign.nestedRadius(outer: 12, gap: 4, own: 12), 8)
        XCTAssertEqual(SystemsDesign.nestedRadius(outer: 12, gap: 4, border: 1, own: 12), 7)
        XCTAssertEqual(SystemsDesign.nestedRadius(outer: 12, gap: 11, border: 1, own: 12), 6)
        XCTAssertEqual(SystemsDesign.nestedRadius(outer: 12, gap: 18, own: 12), 9)
        XCTAssertEqual(SystemsDesign.nestedRadius(outer: 12, gap: 24, own: 12), 12)
        XCTAssertEqual(SystemsDesign.nestedRadius(outer: 12, gap: 40, own: 6), 6)
    }

    func testClockTimeReadsTheWaysATimeIsTyped() {
        for (typed, hour, minute) in [("10:36 PM", 22, 36), ("10:36p", 22, 36), ("22:36", 22, 36), ("9a", 9, 0),
                                      ("5:30p.m.", 17, 30), ("5:30a.m.", 5, 30), ("5:30\u{202F}PM", 17, 30),
                                      ("12am", 0, 0), ("12:05 pm", 12, 5), ("2230", 22, 30), ("7", 7, 0), ("0905", 9, 5)] {
            let time = ClockTime.parse(typed)
            XCTAssertEqual(time?.hour, hour, typed)
            XCTAssertEqual(time?.minute, minute, typed)
        }
        for nonsense in ["", "25:00", "10:7", "13pm", "noon", "10:60", "12345"] {
            XCTAssertNil(ClockTime.parse(nonsense), nonsense)
        }
    }

    func testLineStylesAreApplesNotesStylesInMarkdown() {
        let spans = MarkdownText.spans("# Plan\n## Week\n### Monday\n> said so\n- [ ] call\n- [x] done\nuse `npm test`")
        XCTAssertTrue(spans.contains { $0.style == .heading(1) })
        XCTAssertTrue(spans.contains { $0.style == .heading(2) })
        XCTAssertTrue(spans.contains { $0.style == .heading(3) })
        XCTAssertTrue(spans.contains { $0.style == .quote })
        XCTAssertTrue(spans.contains { $0.style == .checkbox(false) })
        XCTAssertTrue(spans.contains { $0.style == .checkbox(true) })
        XCTAssertTrue(spans.contains { $0.style == .code })
        // A checklist's "- " is its box, not a bullet as well.
        XCTAssertFalse(spans.contains { $0.style == .listMarker })
        XCTAssertEqual(MarkdownText.plain("## Week\n> said\n- [ ] call\n- [x] done\n`x`"), "Week\nsaid\n☐ call\n☑ done\nx")
    }

    func testSettingALineStyleReplacesTheOldOneAndTogglesBack() {
        let one = NSRange(location: 2, length: 0)
        XCTAssertEqual(MarkdownText.setLineStyle(.heading, in: "Plan", selection: one).0, "## Plan")
        XCTAssertEqual(MarkdownText.setLineStyle(.subheading, in: "## Plan", selection: one).0, "### Plan")
        XCTAssertEqual(MarkdownText.setLineStyle(.heading, in: "## Plan", selection: one).0, "Plan")
        XCTAssertEqual(MarkdownText.setLineStyle(.checklist, in: "- milk\neggs", selection: NSRange(location: 0, length: 11)).0, "- [ ] milk\n- [ ] eggs")
        XCTAssertEqual(MarkdownText.setLineStyle(.body, in: "> quote", selection: one).0, "quote")
        XCTAssertEqual(MarkdownText.setLineStyle(.body, in: "- item", selection: one).0, "- item")
        XCTAssertEqual(MarkdownText.lineStyle(in: "a\n- [ ] b", at: 4), .checklist)
    }

    func testAChecklistTicksAndContinues() {
        XCTAssertEqual(MarkdownText.toggleCheckbox(in: "- [ ] call", at: 0), "- [x] call")
        XCTAssertEqual(MarkdownText.toggleCheckbox(in: "- [x] call", at: 3), "- [ ] call")
        XCTAssertNil(MarkdownText.toggleCheckbox(in: "plain", at: 0))
        XCTAssertEqual(MarkdownText.listItem("- [x] done")?.marker, "- [x] ")
        XCTAssertEqual(MarkdownText.nextMarker(after: "- [x] "), "- [ ] ")
    }

    private func caret(_ at: Int) -> NSRange { NSRange(location: at, length: 0) }
    private func length(_ text: String) -> Int { (text as NSString).length }

    func testTabMakesASublistAndShiftTabTakesItBack() {
        let text = "1. one\n2. two"
        let (indented, place) = MarkdownText.indentList(in: text, selection: caret(length(text)), outdent: false)!
        XCTAssertEqual(indented, "1. one\n    2. two")
        XCTAssertEqual(place.location, length(indented))
        // Numbered where it now sits: the first item of its own list.
        XCTAssertEqual(MarkdownText.renumbered(indented, around: place, selection: place).0, "1. one\n    1. two")
        // A second Tab goes no deeper than one level under the item above.
        XCTAssertEqual(MarkdownText.indentList(in: indented, selection: place, outdent: false)!.0, indented)
        XCTAssertEqual(MarkdownText.indentList(in: indented, selection: place, outdent: true)!.0, text)
        // Bullets and checklists nest the same way, level after level.
        let bullets = "- a\n    - b\n    - c"
        XCTAssertEqual(MarkdownText.indentList(in: bullets, selection: caret(length(bullets)), outdent: false)!.0, "- a\n    - b\n        - c")
        let boxes = "- [ ] a\n- [x] b"
        XCTAssertEqual(MarkdownText.indentList(in: boxes, selection: caret(length(boxes)), outdent: false)!.0, "- [ ] a\n    - [x] b")
        // The first item has nothing to sit under; a line that is no item leaves Tab alone.
        XCTAssertEqual(MarkdownText.indentList(in: "- a", selection: caret(1), outdent: false)!.0, "- a")
        XCTAssertNil(MarkdownText.indentList(in: "plain", selection: caret(1), outdent: false))
        // Every selected item moves.
        XCTAssertEqual(MarkdownText.indentList(in: "- a\n- b\n- c", selection: NSRange(location: 5, length: 6), outdent: false)!.0, "- a\n    - b\n    - c")
    }

    func testNumbersFollowTheirPlace() {
        func numbered(_ text: String, at: Int = 0) -> String { MarkdownText.renumbered(text, around: caret(at), selection: caret(0)).0 }
        XCTAssertEqual(numbered("1. a\n2. b\n4. d"), "1. a\n2. b\n3. d")
        XCTAssertEqual(numbered("2. b\n3. c"), "1. b\n2. c")
        // A sublist counts by itself and the list goes on after it; gaps do not start a new list.
        XCTAssertEqual(numbered("1. a\n    5. x\n    5. y\n7. b\n\n9. c"), "1. a\n    1. x\n    2. y\n2. b\n\n3. c")
        // Words between two lists part them, and a list the edit does not touch keeps its numbers.
        XCTAssertEqual(numbered("3. a\n4. b\nwords\n5. c\n7. d", at: 22), "3. a\n4. b\nwords\n1. c\n2. d")
        // The selection follows a number that grows or shrinks.
        let (text, place) = MarkdownText.renumbered("9. a\n9. b\n11. c", around: caret(0), selection: caret(16))
        XCTAssertEqual(text, "1. a\n2. b\n3. c")
        XCTAssertEqual(place.location, 15)
    }

    func testBackspaceAfterAMarkerRemovesAllOfIt() {
        XCTAssertEqual(MarkdownText.removeLineMarker(in: "1. a\n2. b", caret: caret(8))!.0, "1. a\nb")
        XCTAssertEqual(MarkdownText.removeLineMarker(in: "## Head", caret: caret(3))!.0, "Head")
        XCTAssertEqual(MarkdownText.removeLineMarker(in: "- a\n    - b", caret: caret(10))!.0, "- a\n- b")
        XCTAssertNil(MarkdownText.removeLineMarker(in: "- abc", caret: caret(4)))
    }

    func testBoldNeverLandsWhereMarkdownWouldNotReadIt() {
        // Spaces, a list marker and a line break stay outside the marks.
        XCTAssertEqual(MarkdownText.toggle("**", in: "a word b", selection: NSRange(location: 1, length: 6)).0, "a **word** b")
        XCTAssertEqual(MarkdownText.toggle("**", in: "- item", selection: NSRange(location: 0, length: 6)).0, "- **item**")
        XCTAssertEqual(MarkdownText.toggle("**", in: "# Title\n1. one\n\ntwo", selection: NSRange(location: 0, length: 19)).0, "# **Title**\n1. **one**\n\n**two**")
        // The same selection again takes it back, whether the marks are inside it or just outside.
        XCTAssertEqual(MarkdownText.toggle("**", in: "- **item**", selection: NSRange(location: 0, length: 10)).0, "- item")
        XCTAssertEqual(MarkdownText.toggle("**", in: "- **item**", selection: NSRange(location: 4, length: 4)).0, "- item")
        // Italic on bold words adds to it instead of eating one of bold's marks.
        XCTAssertEqual(MarkdownText.toggle("*", in: "**word**", selection: NSRange(location: 2, length: 4)).0, "***word***")
        XCTAssertEqual(MarkdownText.toggle("*", in: "***word***", selection: NSRange(location: 3, length: 4)).0, "**word**")
        for text in ["a **word** b", "- **item**", "# **Title**\n1. **one**\n\n**two**"] {
            XCTAssertFalse(MarkdownText.plain(text).contains("*"), text)
        }
    }

    func testARunLeftBehindIsTidied() {
        func tidy(_ text: String, _ open: Int, _ close: Int) -> String? {
            MarkdownText.tidiedRun(in: text, open: NSRange(location: open, length: 2), close: NSRange(location: close, length: 2))
                .map { (text as NSString).replacingCharacters(in: $0.range, with: $0.replacement) }
        }
        XCTAssertEqual(tidy("**word **after", 0, 7), "**word** after")
        XCTAssertEqual(tidy("a ****", 2, 4), "a ")
        XCTAssertNil(tidy("**word**", 0, 6))
        XCTAssertNil(tidy("2 ** 3 ** 4", 2, 7))
    }

    func testTheCaretHasOneStopBesideAHiddenMark() {
        let text = "a **bold** b\n## Head"
        let marks = [MarkdownText.HiddenMark(range: NSRange(location: 2, length: 2), edge: .opening),
                     MarkdownText.HiddenMark(range: NSRange(location: 8, length: 2), edge: .closing),
                     MarkdownText.HiddenMark(range: NSRange(location: 13, length: 3), edge: .line)]
        func stop(_ to: Int, from: Int) -> Int { MarkdownText.caretStop(to, from: from, marks: marks, in: text) }
        // Right through the word: each press moves, and the end of the word is outside the bold.
        XCTAssertEqual(stop(3, from: 2), 5)
        XCTAssertEqual(stop(8, from: 7), 10)
        // Left from after the word passes its last letter; left from its first letter is before the bold.
        XCTAssertEqual(stop(9, from: 10), 7)
        XCTAssertEqual(stop(4, from: 5), 2)
        // A click at either end lands outside.
        XCTAssertEqual(stop(8, from: 0), 10)
        XCTAssertEqual(stop(4, from: 12), 2)
        // A heading's marker is never typed into: the line starts after it.
        XCTAssertEqual(stop(13, from: 12), 16)
        XCTAssertEqual(stop(15, from: 16), 12)
        XCTAssertEqual(stop(13, from: 20), 16)
    }
}
