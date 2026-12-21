#if os(macOS)
import SwiftUI
import AppKit

/// The one search field outside the toolbar: AppKit's `NSSearchField`, so it has
/// the system's rounded shape, a leading magnifier, a left-aligned prompt and a
/// clear button wherever it sits. A SwiftUI `TextField` inside a popover opened
/// from a grouped Form inherits the Form's row style instead (a right-aligned
/// prompt in a heavy box). ↑/↓ and Return go to `move` and `submit`, so the
/// list below can be walked without leaving the field.
public struct ChooserSearchField: NSViewRepresentable {
    @Binding var text: String
    let prompt: String
    /// Take focus as soon as the field is on screen (a chooser popover).
    var focusesOnAppear = false
    var move: (Int) -> Void = { _ in }
    var submit: () -> Void = {}

    public init(text: Binding<String>, prompt: String, focusesOnAppear: Bool = false,
                move: @escaping (Int) -> Void = { _ in }, submit: @escaping () -> Void = {}) {
        _text = text
        self.prompt = prompt
        self.focusesOnAppear = focusesOnAppear
        self.move = move
        self.submit = submit
    }

    public func makeNSView(context: Context) -> NSSearchField {
        let field = FocusingSearchField()
        field.focusesOnAppear = focusesOnAppear
        field.placeholderString = prompt
        field.setAccessibilityLabel(prompt)
        field.delegate = context.coordinator
        field.sendsSearchStringImmediately = true
        field.lineBreakMode = .byTruncatingTail
        // A chooser's field always has the keyboard; the caret already says so,
        // and the list's highlight shows what Return picks.
        if focusesOnAppear { field.focusRingType = .none }
        field.stringValue = text
        return field
    }

    public func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
    }

    public func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    public final class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: ChooserSearchField
        init(parent: ChooserSearchField) { self.parent = parent }

        public func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            parent.text = field.stringValue
        }

        public func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.moveDown(_:)): parent.move(1); return true
            case #selector(NSResponder.moveUp(_:)): parent.move(-1); return true
            case #selector(NSResponder.insertNewline(_:)): parent.submit(); return true
            default: return false
            }
        }
    }

    final class FocusingSearchField: NSSearchField {
        var focusesOnAppear = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard focusesOnAppear, window != nil else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, let window = self.window else { return }
                window.makeFirstResponder(self)
            }
        }
    }
}

/// A searchable list in a popover (Repository, an Add Task's Meeting): the
/// native search field focused on top, then the caller's rows in an inset List;
/// ↑/↓ move the highlight and Return chooses it. `status` covers the list while
/// it loads, failed, or nothing matches.
public struct SearchChooser<Rows: View>: View {
    let prompt: String
    @Binding var query: String
    @Binding var highlighted: Int
    /// How many rows ↑/↓ walk through.
    let count: Int
    var status: SearchChooserStatus? = nil
    let submit: () -> Void
    @ViewBuilder let rows: () -> Rows

    public init(prompt: String, query: Binding<String>, highlighted: Binding<Int>, count: Int,
                status: SearchChooserStatus? = nil, submit: @escaping () -> Void, @ViewBuilder rows: @escaping () -> Rows) {
        self.prompt = prompt
        _query = query
        _highlighted = highlighted
        self.count = count
        self.status = status
        self.submit = submit
        self.rows = rows
    }

    public var body: some View {
        VStack(spacing: 0) {
            ChooserSearchField(text: $query, prompt: prompt, focusesOnAppear: true, move: { step in
                highlighted = min(max(highlighted + step, 0), max(count - 1, 0))
            }, submit: submit)
            .padding(.horizontal, ChooserStyle.inset).padding(.top, ChooserStyle.inset).padding(.bottom, DesignTokens.Space.row)
            ScrollViewReader { proxy in
                List { rows() }
                    .listStyle(.inset)
                    .overlay {
                        switch status {
                        case .loading: ProgressView()
                        case .failed(let message): ContentUnavailableView(message, systemImage: "exclamationmark.triangle")
                        case .noMatches(let text): ContentUnavailableView.search(text: text)
                        case nil: EmptyView()
                        }
                    }
                    .onChange(of: highlighted) { _, value in withAnimation(nil) { proxy.scrollTo(value) } }
            }
        }
        .frame(width: ChooserStyle.width, height: ChooserStyle.height)
        .onChange(of: query) { _, _ in highlighted = 0 }
    }
}

/// What covers a `SearchChooser`'s list instead of rows.
public enum SearchChooserStatus { case loading, failed(String), noMatches(String) }

public enum ChooserStyle {
    /// The keyboard highlight on a chooser row, and on Calendar's invitee suggestions.
    public static var highlight: Color { SystemsDesign.selectedFill }
    /// Every chooser popover's size (Repository, Meeting, invitees): wider than a menu so a
    /// caption fits on one line, and about ten rows tall.
    public static let width: CGFloat = 360
    public static let height: CGFloat = 420
    /// The search field from the popover's edges.
    public static let inset = DesignTokens.Space.item
}

/// One choice in a `SearchChooser`: its title over an optional caption, a check
/// on the chosen one, the keyboard highlight behind it.
public struct ChooserRow<Caption: View>: View {
    let title: String
    let chosen: Bool
    let index: Int
    let highlighted: Bool
    let choose: () -> Void
    @ViewBuilder var caption: Caption

    public init(title: String, chosen: Bool, index: Int, highlighted: Bool, choose: @escaping () -> Void,
                @ViewBuilder caption: () -> Caption) {
        self.title = title
        self.chosen = chosen
        self.index = index
        self.highlighted = highlighted
        self.choose = choose
        self.caption = caption()
    }

    public var body: some View {
        Button(action: choose) {
            HStack(spacing: DesignTokens.Space.row) {
                VStack(alignment: .leading, spacing: SystemsDesign.titleCaptionGap) {
                    Text(title).font(SystemsDesign.bodyFont).lineLimit(1)
                    caption.font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: DesignTokens.Space.row)
                if chosen { Image(systemName: "checkmark").foregroundStyle(.primary) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(highlighted ? ChooserStyle.highlight : Color.clear)
        .id(index)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

extension ChooserRow where Caption == EmptyView {
    public init(title: String, chosen: Bool, index: Int, highlighted: Bool, choose: @escaping () -> Void) {
        self.init(title: title, chosen: chosen, index: index, highlighted: highlighted, choose: choose) { EmptyView() }
    }
}

/// The value of a Form row that opens a `SearchChooser` (in a `.plain` Button):
/// the chosen value in primary text and the up-down chevron, like the menu
/// pickers beside it, so Repository and Meeting read as values in the same
/// column as Owner and Project rather than as a bordered push button.
public struct ChooserValueLabel: View {
    let text: String
    var locked = false
    public init(text: String, locked: Bool = false) {
        self.text = text
        self.locked = locked
    }

    public var body: some View {
        HStack(spacing: DesignTokens.Space.tight) {
            if locked { Image(systemName: "lock.fill").imageScale(.small).foregroundStyle(.secondary) }
            Text(text).lineLimit(1).truncationMode(.middle).foregroundStyle(.primary)
            Image(systemName: "chevron.up.chevron.down").imageScale(.small).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}
#endif
