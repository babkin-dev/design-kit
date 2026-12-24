#if os(macOS)
import AppKit
import SwiftUI

/// A plain text field that offers matches under it while someone types: the same list as an
/// editor's mentions, with the same keys. ↑/↓ move, Return or Tab choose, Esc closes, a click
/// chooses, and the keyboard never leaves the field.
///
/// The host searches as `text` changes and supplies `candidates`. Setting `text` from code never
/// opens the list, so filling in a chosen value leaves it closed.
public struct SuggestionField: NSViewRepresentable {
    private let title: String
    @Binding private var text: String
    private let prompt: String
    private let candidates: [MentionCandidate]
    private let alignment: NSTextAlignment
    private let choose: (MentionCandidate) -> Void

    /// `title`: the field's accessible name. `alignment`: trailing in a form row beside its label.
    public init(_ title: String, text: Binding<String>, prompt: String = "", candidates: [MentionCandidate],
                alignment: NSTextAlignment = .natural, choose: @escaping (MentionCandidate) -> Void) {
        self.title = title
        _text = text
        self.prompt = prompt
        self.candidates = candidates
        self.alignment = alignment
        self.choose = choose
    }

    public func makeNSView(context: Context) -> NSTextField {
        let field = Field()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byTruncatingTail
        field.cell?.isScrollable = true
        field.font = .preferredFont(forTextStyle: .body)
        field.delegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.left = { [weak coordinator = context.coordinator] in coordinator?.close() }
        return field
    }

    public func updateNSView(_ field: NSTextField, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        coordinator.menu.updateTheme(context.environment.kitTheme)
        field.alignment = alignment
        field.placeholderString = prompt
        field.isEnabled = context.environment.isEnabled
        field.setAccessibilityLabel(title)
        if field.stringValue != text {
            field.stringValue = text
            coordinator.close()
        }
        coordinator.refresh(field)
    }

    public static func dismantleNSView(_ field: NSTextField, coordinator: Coordinator) { coordinator.close() }
    public func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    public final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SuggestionField
        let menu = MentionMenuController()
        /// Someone typed since the last choice, Esc or change from code.
        private(set) var typing = false

        init(parent: SuggestionField) { self.parent = parent }

        func refresh(_ field: NSTextField) {
            guard typing, !parent.candidates.isEmpty, !parent.text.isEmpty else { menu.close(); return }
            menu.show(parent.candidates, query: parent.text, at: field.bounds, in: field) { [weak self, weak field] chosen in
                self?.take(chosen, in: field)
            }
        }

        func close() {
            typing = false
            menu.close()
        }

        private func take(_ chosen: MentionCandidate, in field: NSTextField?) {
            close()
            parent.choose(chosen)
            guard let field else { return }
            field.window?.selectKeyView(following: field)
        }

        public func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            typing = true
            parent.text = field.stringValue
        }

        public func controlTextDidEndEditing(_ notification: Notification) { close() }

        public func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard menu.isShown else { return false }
            switch selector {
            case #selector(NSResponder.moveDown(_:)): menu.move(1); return true
            case #selector(NSResponder.moveUp(_:)): menu.move(-1); return true
            case #selector(NSResponder.insertNewline(_:)):
                guard let chosen = menu.highlighted else { return false }
                take(chosen, in: control as? NSTextField)
                return true
            case #selector(NSResponder.insertTab(_:)):
                // The key's own work, moving on, still happens.
                if let chosen = menu.highlighted { take(chosen, in: nil) }
                return false
            case #selector(NSResponder.cancelOperation(_:)): close(); return true
            default: return false
            }
        }
    }

    private final class Field: NSTextField {
        var left: () -> Void = {}
        override func viewWillMove(toWindow window: NSWindow?) {
            super.viewWillMove(toWindow: window)
            if window == nil { left() }
        }
    }
}
#endif
