#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import DesignKit

@MainActor
final class SuggestionFieldTests: XCTestCase {
    private let fruit = ["Apple", "Apricot"].map { MentionCandidate(url: MentionCandidate.url("fruit", $0), title: $0, symbol: "leaf") }

    private func fixture(chosen: @escaping (String) -> Void = { _ in }) -> (NSWindow, NSTextField, SuggestionField.Coordinator) {
        var text = "Ap"
        let coordinator = SuggestionField("Fruit", text: Binding(get: { text }, set: { text = $0 }), candidates: fruit) { chosen($0.title) }.makeCoordinator()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let field = NSTextField(frame: NSRect(x: 20, y: 150, width: 200, height: 22))
        field.stringValue = "Ap"
        window.contentView?.addSubview(field)
        return (window, field, coordinator)
    }

    private func press(_ selector: Selector, _ field: NSTextField, _ coordinator: SuggestionField.Coordinator) -> Bool {
        coordinator.control(field, textView: NSTextView(), doCommandBy: selector)
    }

    func testTheListOpensOnlyForTypedText() {
        let (window, field, coordinator) = fixture()
        coordinator.refresh(field)
        XCTAssertFalse(coordinator.menu.isShown, "a value set from code offers nothing")
        coordinator.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        coordinator.refresh(field)
        XCTAssertTrue(coordinator.menu.isShown)
        coordinator.close()
        withExtendedLifetime(window) {}
    }

    func testArrowsMoveReturnChoosesAndTheListCloses() {
        var chosen: [String] = []
        let (window, field, coordinator) = fixture { chosen.append($0) }
        XCTAssertFalse(press(#selector(NSResponder.insertNewline(_:)), field, coordinator), "Return belongs to the form while no list is open")
        coordinator.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        coordinator.refresh(field)
        XCTAssertTrue(press(#selector(NSResponder.moveDown(_:)), field, coordinator))
        XCTAssertTrue(press(#selector(NSResponder.insertNewline(_:)), field, coordinator))
        XCTAssertEqual(chosen, ["Apricot"])
        XCTAssertFalse(coordinator.menu.isShown)
        withExtendedLifetime(window) {}
    }

    func testTabChoosesAndStillMovesOn() {
        var chosen: [String] = []
        let (window, field, coordinator) = fixture { chosen.append($0) }
        coordinator.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        coordinator.refresh(field)
        XCTAssertFalse(press(#selector(NSResponder.insertTab(_:)), field, coordinator), "Tab is left to move to the next field")
        XCTAssertEqual(chosen, ["Apple"])
        XCTAssertFalse(coordinator.menu.isShown)
        withExtendedLifetime(window) {}
    }

    func testEscapeClosesTheListBeforeTheSheet() {
        let (window, field, coordinator) = fixture()
        coordinator.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        coordinator.refresh(field)
        XCTAssertTrue(press(#selector(NSResponder.cancelOperation(_:)), field, coordinator))
        XCTAssertFalse(coordinator.menu.isShown)
        XCTAssertFalse(press(#selector(NSResponder.cancelOperation(_:)), field, coordinator), "the second Esc reaches the form")
        withExtendedLifetime(window) {}
    }
}
#endif
