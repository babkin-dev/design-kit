#if os(macOS)
import AppKit
import SwiftUI

/// Formatting a Markdown editor understands, sent down the responder chain so a
/// toolbar or field menu reaches whichever editor has the keyboard.
public enum MarkdownCommand: CaseIterable, Sendable {
    case bold, italic, strikethrough, code, link
    case title, heading, subheading, body
    case bullets, numbers, checklist, quote

    public var title: String {
        switch self {
        case .bold: "Bold"
        case .italic: "Italic"
        case .strikethrough: "Strikethrough"
        case .code: "Monostyled"
        case .link: "Link…"
        case .title: "Title"
        case .heading: "Heading"
        case .subheading: "Subheading"
        case .body: "Body"
        case .bullets: "Bulleted List"
        case .numbers: "Numbered List"
        case .checklist: "Checklist"
        case .quote: "Block Quote"
        }
    }
    public var symbol: String {
        switch self {
        case .bold: "bold"
        case .italic: "italic"
        case .strikethrough: "strikethrough"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .link: "link"
        case .title: "textformat.size.larger"
        case .heading: "textformat.size"
        case .subheading: "textformat.size.smaller"
        case .body: "text.alignleft"
        case .bullets: "list.bullet"
        case .numbers: "list.number"
        case .checklist: "checklist"
        case .quote: "text.quote"
        }
    }
    /// The keys Apple Notes uses: ⌘B, ⌘I, ⇧⌘X, ⇧⌘M, ⌘K; ⇧⌘T, ⇧⌘H, ⇧⌘J, ⇧⌘B;
    /// ⇧⌘8, ⇧⌘7, ⇧⌘L, ⌘'.
    public var shortcut: KeyboardShortcut {
        switch self {
        case .bold: KeyboardShortcut("b", modifiers: .command)
        case .italic: KeyboardShortcut("i", modifiers: .command)
        case .strikethrough: KeyboardShortcut("x", modifiers: [.command, .shift])
        case .code: KeyboardShortcut("m", modifiers: [.command, .shift])
        case .link: KeyboardShortcut("k", modifiers: .command)
        case .title: KeyboardShortcut("t", modifiers: [.command, .shift])
        case .heading: KeyboardShortcut("h", modifiers: [.command, .shift])
        case .subheading: KeyboardShortcut("j", modifiers: [.command, .shift])
        case .body: KeyboardShortcut("b", modifiers: [.command, .shift])
        case .bullets: KeyboardShortcut("8", modifiers: [.command, .shift])
        case .numbers: KeyboardShortcut("7", modifiers: [.command, .shift])
        case .checklist: KeyboardShortcut("l", modifiers: [.command, .shift])
        case .quote: KeyboardShortcut("'", modifiers: .command)
        }
    }
    /// The shortcut as a menu shows it ("⌘B").
    public var keys: String {
        let shortcut = self.shortcut
        return (shortcut.modifiers.contains(.shift) ? "⇧" : "") + "⌘" + String(shortcut.key.character).uppercased()
    }
    var selector: Selector {
        switch self {
        case .bold: #selector(MarkdownTextView.toggleMarkdownBold(_:))
        case .italic: #selector(MarkdownTextView.toggleMarkdownItalic(_:))
        case .strikethrough: #selector(MarkdownTextView.toggleMarkdownStrikethrough(_:))
        case .code: #selector(MarkdownTextView.toggleMarkdownCode(_:))
        case .link: #selector(MarkdownTextView.insertMarkdownLink(_:))
        case .title: #selector(MarkdownTextView.makeMarkdownTitle(_:))
        case .heading: #selector(MarkdownTextView.makeMarkdownHeading(_:))
        case .subheading: #selector(MarkdownTextView.makeMarkdownSubheading(_:))
        case .body: #selector(MarkdownTextView.makeMarkdownBody(_:))
        case .bullets: #selector(MarkdownTextView.toggleMarkdownBullets(_:))
        case .numbers: #selector(MarkdownTextView.toggleMarkdownNumbers(_:))
        case .checklist: #selector(MarkdownTextView.toggleMarkdownChecklist(_:))
        case .quote: #selector(MarkdownTextView.toggleMarkdownQuote(_:))
        }
    }

    /// Runs on the editor that has the keyboard; does nothing when none has.
    @MainActor public func send() { NSApp.sendAction(selector, to: nil, from: nil) }
}

/// The one Format menu (`textformat`, as Apple Notes' Aa): the word styles as a
/// row of symbols on top, then the line styles, the lists and Block Quote, each
/// with its key.
public struct MarkdownFormatMenu: View {
    var compact = false
    public init(compact: Bool = false) { self.compact = compact }

    public var body: some View {
        Menu {
            ControlGroup {
                ForEach([MarkdownCommand.bold, .italic, .strikethrough, .code, .link], id: \.self) { command in
                    Button { command.send() } label: { Label(command.title, systemImage: command.symbol) }
                        .help(command.title + " (" + command.keys + ")")
                }
            }
            .controlGroupStyle(.palette)
            Divider()
            // The keys live in the editor itself, so ⌘K still searches when no editor has the keyboard.
            ForEach([MarkdownCommand.title, .heading, .subheading, .body], id: \.self, content: item)
            Divider()
            ForEach([MarkdownCommand.bullets, .numbers, .checklist], id: \.self, content: item)
            Divider()
            item(.quote)
        } label: {
            Label("Format", systemImage: "textformat")
        }
        .labelStyle(.iconOnly)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Format (⌘B bold, ⌘I italic, ⇧⌘H heading, ⇧⌘L checklist)")
        .modifier(CompactFormatMenu(compact: compact))
    }

    private func item(_ command: MarkdownCommand) -> some View {
        Button { command.send() } label: { Label(command.title + "  " + command.keys, systemImage: command.symbol) }
    }
}

/// Apple Notes' checklist button beside its Aa: turns the lines the caret is on
/// into a checklist, or back.
public struct MarkdownChecklistButton: View {
    public init() {}
    public var body: some View {
        Button { MarkdownCommand.checklist.send() } label: { Label("Checklist", systemImage: "checklist") }
            .help("Checklist (⇧⌘L)")
    }
}

private struct CompactFormatMenu: ViewModifier {
    let compact: Bool
    func body(content: Content) -> some View {
        // Text colour, never the window tint: a borderless menu would otherwise draw its label in it.
        if compact { content.menuStyle(.borderlessButton).tint(.secondary).foregroundStyle(.secondary).controlSize(.small) } else { content }
    }
}

/// Markdown typed as plain text and drawn formatted: bold, italic, struck and
/// linked words, lists with a hanging indent, the syntax dimmed. Return inside
/// a list starts the next item; Return on an empty item ends the list. With
/// `titleLine`, the first non-empty line is drawn as a title (Notes).
public struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    var editable: Bool
    var titleLine: Bool
    var fontSize: CGFloat
    var focus: Bool
    var placeholder: String?
    var insets: NSSize
    /// What "@" offers for the words typed after it; nil turns mentions off.
    var mentions: ((String) -> [MentionCandidate])?
    /// A click on a link; true when the app handled it (a mention), false to open it as usual.
    var openLink: ((URL) -> Bool)?
    /// Pictures: where a pasted or dropped one is kept and how a linked one is read; nil leaves pictures as text.
    var pictures: MarkdownPictures?
    /// ⌘Return, for an editor that sends what was typed (a comment).
    var submit: (() -> Void)?

    public init(text: Binding<String>, editable: Bool = true, titleLine: Bool = false, fontSize: CGFloat = NSFont.systemFontSize,
                focus: Bool = false, placeholder: String? = nil, insets: NSSize = NSSize(width: 0, height: 6),
                mentions: ((String) -> [MentionCandidate])? = nil, openLink: ((URL) -> Bool)? = nil,
                pictures: MarkdownPictures? = nil, submit: (() -> Void)? = nil) {
        _text = text; self.editable = editable; self.titleLine = titleLine; self.fontSize = fontSize
        self.focus = focus; self.placeholder = placeholder; self.insets = insets
        self.mentions = mentions; self.openLink = openLink
        self.pictures = pictures; self.submit = submit
    }

    public func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    public func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.borderType = .noBorder
        let view = MarkdownTextView()
        view.titleLine = titleLine
        view.fontSize = fontSize
        view.placeholder = placeholder
        view.delegate = context.coordinator
        view.isRichText = false
        view.importsGraphics = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.isEditable = editable
        view.usesFindBar = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.textContainerInset = insets
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        view.linkTextAttributes = [.foregroundColor: NSColor.linkColor, .cursor: NSCursor.pointingHand]
        view.setAccessibilityLabel(placeholder ?? "Text")
        view.pictures = pictures
        view.submit = submit
        view.string = text
        view.restyle()
        scroll.documentView = view
        scroll.contentView.postsBoundsChangedNotifications = true
        context.coordinator.follow(scroll.contentView)
        if focus { DispatchQueue.main.async { view.window?.makeFirstResponder(view) } }
        return scroll
    }

    public func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.menu.updateTheme(context.environment.kitTheme)
        context.coordinator.text = $text
        context.coordinator.mentions = mentions
        context.coordinator.openLink = openLink
        guard let view = scroll.documentView as? MarkdownTextView else { return }
        view.isEditable = editable
        view.pictures = pictures
        view.submit = submit
        // Only an incoming edit from another device replaces the local draft.
        if view.string != text, !context.coordinator.typing {
            view.string = text
            view.restyle()
        }
    }

    public static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) { coordinator.stop() }

    @MainActor public final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var typing = false
        var mentions: ((String) -> [MentionCandidate])?
        var openLink: ((URL) -> Bool)?
        fileprivate let menu = MentionMenuController()
        /// Where the "@" sits whose list Esc closed; it stays closed until another "@" is typed.
        private var dismissed: Int?
        private var scrolling: NSObjectProtocol?
        init(text: Binding<String>) { self.text = text }

        /// The list follows its "@" while the text scrolls under it.
        func follow(_ clip: NSClipView) {
            scrolling = NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.scrolled() }
            }
        }

        func stop() {
            if let scrolling { NotificationCenter.default.removeObserver(scrolling) }
            scrolling = nil
            menu.close()
        }

        private func scrolled() {
            guard menu.isShown, let view = menuView, let at = menuAt else { return }
            menu.reanchor(view.rect(for: NSRange(location: at, length: 1)))
        }

        private weak var menuView: MarkdownTextView?
        private var menuAt: Int?

        public func textDidEndEditing(_ notification: Notification) {
            menu.close()
            if let view = notification.object as? MarkdownTextView, let typed = view.typedRun { view.tidy(typed) }
        }

        /// The one edit between "about to change" and "changed": where it starts, how much it replaced and with how much.
        private var edit: (range: NSRange, length: Int)?
        private var edits = 0

        public func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange, replacementString: String?) -> Bool {
            edits += 1
            edit = replacementString.map { (range, ($0 as NSString).length) }
            // An edit that was announced and then never made must not leave the caret's styling switched off.
            let announced = edits
            DispatchQueue.main.async { [weak self] in
                guard let self, self.edits == announced else { return }
                self.edits = 0
                self.edit = nil
            }
            return true
        }

        public func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? MarkdownTextView else { return }
            typing = true
            // One known edit restyles its own lines; anything else restyles everything.
            var edited = NSRange(location: 0, length: view.textStorage?.length ?? 0)
            if edits == 1, let edit {
                edited = NSRange(location: edit.range.location, length: edit.length)
                view.restyleAfterEdit(edited, delta: edit.length - edit.range.length)
            } else {
                view.restyle()
                _ = view.caretRunChanged()
            }
            edit = nil
            edits = 0
            text.wrappedValue = view.string
            DispatchQueue.main.async { self.typing = false }
            view.renumberLists(around: edited)
            updateMentions(view)
        }

        public func textViewDidChangeSelection(_ notification: Notification) {
            guard let view = notification.object as? MarkdownTextView else { return }
            // In the middle of an edit the styling is redone when the edit lands.
            guard edits == 0 else { return }
            // Moving into or out of a link or a run being typed restyles the lines it left and entered.
            let left = view.caretRun?.location
            let typed = view.typedRun
            if view.caretRunChanged() {
                view.restyle(around: [left, view.selectedRange().location].compactMap { $0 })
            } else {
                view.updateTypingAttributes()
            }
            if let typed, typed != view.typedRun { view.tidy(typed) }
            if menu.isShown { updateMentions(view) }
        }

        /// Hidden marks take no room, so the caret has one stop beside each (`MarkdownText.caretStop`).
        public func textView(_ textView: NSTextView, willChangeSelectionFromCharacterRange old: NSRange,
                             toCharacterRange new: NSRange) -> NSRange {
            // Only a move: while the text itself changes, the marks found at the last restyle are stale,
            // and a caret the editor placed itself (between the marks ⌘B typed) stays where it was put.
            guard new.length == 0, let view = textView as? MarkdownTextView, view.marksAreCurrent, !view.placingCaret else { return new }
            return NSRange(location: MarkdownText.caretStop(new.location, from: old.location, marks: view.hiddenMarks, in: view.string), length: 0)
        }

        public func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            guard let url = (link as? URL) ?? (link as? String).flatMap(URL.init(string:)) else { return false }
            return openLink?(url) ?? false
        }

        public func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard let view = textView as? MarkdownTextView else { return false }
            if menu.isShown {
                switch selector {
                case #selector(NSResponder.moveDown(_:)): menu.move(1); return true
                case #selector(NSResponder.moveUp(_:)): menu.move(-1); return true
                case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)):
                    if let chosen = menu.highlighted { insert(chosen, in: view); return true }
                case #selector(NSResponder.cancelOperation(_:)):
                    dismissed = MarkdownText.mentionQuery(in: view.string, caret: view.selectedRange())?.range.location
                    menu.close()
                    return true
                default: break
                }
            }
            switch selector {
            case #selector(NSResponder.deleteBackward(_:)): return view.deletePictureBeforeCaret() || view.removeLineMarker()
            case #selector(NSResponder.insertTab(_:)): return view.indentList(outdent: false)
            case #selector(NSResponder.insertBacktab(_:)): return view.indentList(outdent: true)
            case #selector(NSResponder.insertNewline(_:)): return view.continueList()
            default: return false
            }
        }

        /// Shows, narrows or closes the "@" menu for the words typed after "@".
        private func updateMentions(_ view: MarkdownTextView) {
            // Marked text is a character still being composed (an accent, an input method): not a query yet.
            guard let mentions, view.isEditable, !view.hasMarkedText(), view.window?.firstResponder === view,
                  let query = MarkdownText.mentionQuery(in: view.string, caret: view.selectedRange()) else {
                dismissed = nil
                menu.close(); return
            }
            if dismissed == query.range.location { return }
            dismissed = nil
            let found = mentions(query.text)
            guard !found.isEmpty else { menu.close(); return }
            menuView = view
            menuAt = query.range.location
            // Anchored to the "@" alone, so the list stays put while the words after it grow.
            menu.show(found, query: query.text, at: view.rect(for: NSRange(location: query.range.location, length: 1)), in: view) { [weak self, weak view] chosen in
                guard let self, let view else { return }
                self.insert(chosen, in: view)
            }
        }

        /// Replaces "@words" with the mention, a link the editor draws as its name.
        private func insert(_ chosen: MentionCandidate, in view: MarkdownTextView) {
            menu.close()
            guard let query = MarkdownText.mentionQuery(in: view.string, caret: view.selectedRange()) else { return }
            let mention = MarkdownText.mention(title: chosen.title, url: chosen.url) + " "
            guard view.shouldChangeText(in: query.range, replacementString: mention) else { return }
            view.textStorage?.replaceCharacters(in: query.range, with: mention)
            view.didChangeText()
            view.setSelectedRange(NSRange(location: query.range.location + (mention as NSString).length, length: 0))
        }
    }
}

/// The text view behind `MarkdownEditor`: styling, list continuation and the formatting actions.
private extension NSRange {
    var nonEmpty: NSRange? { location == NSNotFound || length == 0 ? nil : self }
}

public final class MarkdownTextView: NSTextView, @preconcurrency NSLayoutManagerDelegate {
    var titleLine = false
    var pictures: MarkdownPictures?
    var submit: (() -> Void)?
    /// Pictures found at the last restyle, each with the size it is drawn at.
    var pictureRanges: [(range: NSRange, alt: String, address: String, size: NSSize)] = []
    var readingPictures: Set<String> = []
    var missingPictures: Set<String> = []
    var addingPictures = 0
    var addingIndicator: NSProgressIndicator?
    /// The marks drawn with no width at the last restyle; the caret steps over them.
    private(set) var hiddenMarks: [MarkdownText.HiddenMark] = []
    /// True while the editor itself sets the selection, which no caret rule then moves.
    private(set) var placingCaret = false
    private var restyledText = ""
    private var restyledLength = 0
    /// The text has not changed since `hiddenMarks` were found.
    var marksAreCurrent: Bool { string == restyledText }
    var fontSize = NSFont.systemFontSize
    var placeholder: String?

    private var bodyFont: NSFont { .systemFont(ofSize: fontSize) }
    private var titleFont: NSFont { .systemFont(ofSize: round(fontSize * 1.7), weight: .bold) }
    private func headingFont(_ level: Int) -> NSFont {
        switch level {
        case 1: .systemFont(ofSize: round(fontSize * 1.5), weight: .bold)
        case 2: .systemFont(ofSize: round(fontSize * 1.25), weight: .bold)
        default: .systemFont(ofSize: round(fontSize * 1.07), weight: .semibold)
        }
    }
    private var codeFont: NSFont { .monospacedSystemFont(ofSize: round(fontSize * 0.93), weight: .regular) }
    /// Checklist items and block quotes found at the last restyle, drawn over the text.
    private(set) var checkboxes: [(range: NSRange, done: Bool)] = []
    private var quotes: [NSRange] = []

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self, isEditable else { return super.performKeyEquivalent(with: event) }
        let keys = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if let submit, keys == .command, event.keyCode == 36 || event.keyCode == 76 {
            submit()
            return true
        }
        let character = event.charactersIgnoringModifiers?.lowercased() ?? ""
        for command in MarkdownCommand.allCases {
            let shortcut = command.shortcut
            var wanted: NSEvent.ModifierFlags = []
            if shortcut.modifiers.contains(.command) { wanted.insert(.command) }
            if shortcut.modifiers.contains(.shift) { wanted.insert(.shift) }
            let key = String(shortcut.key.character)
            // ⇧⌘8 and ⇧⌘7 arrive as "*" and "&" on some layouts; match the key's own digit too.
            if keys == wanted, character == key || (keys.contains(.shift) && event.keyCode == (key == "8" ? 28 : key == "7" ? 26 : 999)) {
                NSApp.sendAction(command.selector, to: self, from: nil)
                return true
            }
        }
        return super.performKeyEquivalent(with: event)
    }

    @objc func toggleMarkdownBold(_ sender: Any?) { wrap("**") }
    @objc func toggleMarkdownItalic(_ sender: Any?) { wrap("*") }
    @objc func toggleMarkdownStrikethrough(_ sender: Any?) { wrap("~~") }
    @objc func insertMarkdownLink(_ sender: Any?) { replace { MarkdownText.link(in: $0, selection: $1) } }
    @objc func toggleMarkdownBullets(_ sender: Any?) { replace { MarkdownText.toggleList(numbered: false, in: $0, selection: $1) } }
    @objc func toggleMarkdownNumbers(_ sender: Any?) { replace { MarkdownText.toggleList(numbered: true, in: $0, selection: $1) } }
    @objc func toggleMarkdownCode(_ sender: Any?) { wrap("`") }
    @objc func makeMarkdownTitle(_ sender: Any?) { line(.title) }
    @objc func makeMarkdownHeading(_ sender: Any?) { line(.heading) }
    @objc func makeMarkdownSubheading(_ sender: Any?) { line(.subheading) }
    @objc func makeMarkdownBody(_ sender: Any?) { line(.body) }
    @objc func toggleMarkdownChecklist(_ sender: Any?) { line(.checklist) }
    @objc func toggleMarkdownQuote(_ sender: Any?) { line(.quote) }

    private func line(_ style: MarkdownText.LineStyle) { replace { MarkdownText.setLineStyle(style, in: $0, selection: $1) } }

    /// The link under the pointer, underlined while it is there.
    private var hoveredLink: NSRange?
    private var hoverArea: NSTrackingArea?

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
        addTrackingArea(area)
        hoverArea = area
    }

    public override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        underlineLink(at: convert(event.locationInWindow, from: nil))
    }

    public override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        underlineLink(at: nil)
    }

    private func underlineLink(at point: NSPoint?) {
        var found: NSRange?
        if let point, let manager = layoutManager, let container = textContainer, let storage = textStorage, storage.length > 0 {
            let inContainer = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
            let glyph = manager.glyphIndex(for: inContainer, in: container)
            let box = manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
            let index = manager.characterIndexForGlyph(at: glyph)
            var range = NSRange()
            if box.contains(inContainer), index < storage.length, storage.attribute(.link, at: index, effectiveRange: &range) != nil { found = range }
        }
        guard found != hoveredLink, let manager = layoutManager else { return }
        if let old = hoveredLink, NSMaxRange(old) <= (textStorage?.length ?? 0) {
            manager.removeTemporaryAttribute(.underlineStyle, forCharacterRange: old)
        }
        if let found { manager.addTemporaryAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, forCharacterRange: found) }
        hoveredLink = found
    }

    /// A click on a checklist item's circle ticks or unticks it, as in Apple Notes.
    public override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if isEditable, let box = checkboxes.first(where: { boxRect(for: $0.range).insetBy(dx: -3, dy: -3).contains(point) }),
           let ticked = MarkdownText.toggleCheckbox(in: string, at: box.range.location) {
            apply(ticked, selection: selectedRange())
            return
        }
        super.mouseDown(with: event)
    }

    private func wrap(_ marker: String) { replace { MarkdownText.toggle(marker, in: $0, selection: $1) } }

    /// Changes the text through the undo-aware path, so ⌘Z takes a formatting change back.
    private func replace(_ change: (String, NSRange) -> (String, NSRange)) {
        guard isEditable else { return }
        let (result, selection) = change(string, selectedRange())
        apply(result, selection: selection)
    }

    /// Makes the text `wanted` by replacing only the part that differs, numbers the
    /// lists that part touches, and puts the selection where it belongs afterwards.
    func apply(_ wanted: String, selection: NSRange) {
        func difference(_ old: NSString, _ new: NSString) -> (range: NSRange, replacement: String) {
            let limit = min(old.length, new.length)
            var prefix = 0
            while prefix < limit, old.character(at: prefix) == new.character(at: prefix) { prefix += 1 }
            var suffix = 0
            while suffix < limit - prefix, old.character(at: old.length - 1 - suffix) == new.character(at: new.length - 1 - suffix) { suffix += 1 }
            // Never between the two halves of one character.
            if prefix > 0, UTF16.isLeadSurrogate(old.character(at: prefix - 1)) { prefix -= 1 }
            if suffix > 0, UTF16.isTrailSurrogate(old.character(at: old.length - suffix)) { suffix -= 1 }
            return (NSRange(location: prefix, length: old.length - prefix - suffix),
                    new.substring(with: NSRange(location: prefix, length: new.length - prefix - suffix)))
        }
        let first = difference(string as NSString, wanted as NSString)
        let (result, placed) = MarkdownText.renumbered(wanted, around: NSRange(location: first.range.location, length: (first.replacement as NSString).length),
                                                       selection: selection)
        let change = difference(string as NSString, result as NSString)
        if change.range.length > 0 || !change.replacement.isEmpty {
            guard shouldChangeText(in: change.range, replacementString: change.replacement) else { return }
            textStorage?.replaceCharacters(in: change.range, with: change.replacement)
            didChangeText()
        }
        placingCaret = true
        setSelectedRange(placed)
        placingCaret = false
    }

    /// After typing or deleting: the numbered lists around the edit count in order again.
    func renumberLists(around edited: NSRange) {
        guard isEditable, !hasMarkedText(), undoManager?.isUndoing != true, undoManager?.isRedoing != true else { return }
        let (result, selection) = MarkdownText.renumbered(string, around: edited, selection: selectedRange())
        if result != string { apply(result, selection: selection) }
    }

    /// Tab and ⇧Tab inside a list move its items one level in or out; false leaves the key to the text.
    func indentList(outdent: Bool) -> Bool {
        guard isEditable, let (result, selection) = MarkdownText.indentList(in: string, selection: selectedRange(), outdent: outdent) else { return false }
        apply(result, selection: selection)
        return true
    }

    /// Backspace just after a line's marker removes the marker, never half of it.
    func removeLineMarker() -> Bool {
        guard isEditable, let (result, selection) = MarkdownText.removeLineMarker(in: string, caret: selectedRange()) else { return false }
        apply(result, selection: selection)
        return true
    }

    /// The run the caret just left reads as Markdown again: no marks beside spaces or around nothing.
    func tidy(_ run: MarkdownText.TypedRun) {
        guard isEditable, undoManager?.isUndoing != true, undoManager?.isRedoing != true,
              let now = MarkdownText.openRun(in: string, caret: NSMaxRange(run.open)), now.open == run.open, now.close == run.close,
              let change = MarkdownText.tidiedRun(in: string, open: run.open, close: run.close) else { return }
        let selection = selectedRange()
        let delta = (change.replacement as NSString).length - change.range.length
        func moved(_ place: Int) -> Int { place >= NSMaxRange(change.range) ? place + delta : min(place, change.range.location + (change.replacement as NSString).length) }
        let from = moved(selection.location), to = moved(NSMaxRange(selection))
        apply((string as NSString).replacingCharacters(in: change.range, with: change.replacement), selection: NSRange(location: from, length: to - from))
    }

    /// Return inside a list item starts the next one; on an empty item it ends the list.
    func continueList() -> Bool {
        let text = string as NSString
        let caret = selectedRange()
        guard caret.length == 0 else { return false }
        let line = text.lineRange(for: NSRange(location: caret.location, length: 0))
        let content = text.substring(with: line).trimmingCharacters(in: .newlines)
        guard let item = MarkdownText.listItem(content) else { return false }
        if item.rest.trimmingCharacters(in: .whitespaces).isEmpty {
            // An empty sublist item steps out a level first, as Return does in Notes.
            if MarkdownText.indentWidth(content) > 0 { return indentList(outdent: true) }
            let markerRange = NSRange(location: line.location, length: (item.marker as NSString).length)
            if shouldChangeText(in: markerRange, replacementString: "") {
                textStorage?.replaceCharacters(in: markerRange, with: "")
                didChangeText()
            }
            return true
        }
        insertText("\n" + MarkdownText.nextMarker(after: item.marker), replacementRange: caret)
        return true
    }

    /// Styles the whole text.
    func restyle() {
        guard let length = textStorage?.length else { return }
        style(NSRange(location: 0, length: length), delta: 0, whole: true)
    }

    /// Styles only the lines an edit touched. `edited` is where the new text sits and
    /// `delta` how much longer the text became. Every mark is confined to its line, so
    /// the other lines keep their styling and only move.
    func restyle(edited: NSRange, delta: Int) {
        guard let storage = textStorage else { return }
        let text = storage.string as NSString
        guard restyledLength + delta == text.length, NSMaxRange(edited) <= text.length else { return restyle() }
        // One character further: text pushed onto a new line by an inserted line break is restyled too.
        let reach = NSRange(location: edited.location, length: min(edited.length + 1, text.length - edited.location))
        let lines = text.paragraphRange(for: reach)
        guard NSMaxRange(lines) - delta >= lines.location, !touchesTitle(lines, text) else { return restyle() }
        style(lines, delta: delta, whole: false)
    }

    /// After one edit: its lines, then the line the caret was in before when the edit moved the caret out of a link or run there.
    func restyleAfterEdit(_ edited: NSRange, delta: Int) {
        let left = caretRun.map { $0.location >= edited.location ? max($0.location + delta, edited.location) : $0.location }
        restyle(edited: edited, delta: delta)
        if caretRunChanged() { restyle(around: [left, selectedRange().location].compactMap { $0 }) }
    }

    /// Styles the lines holding these places again, for a caret that moved into or out of a link or run.
    func restyle(around places: [Int]) {
        guard let storage = textStorage else { return }
        let text = storage.string as NSString
        guard restyledLength == text.length else { return restyle() }
        var done: [NSRange] = []
        for place in places where place <= text.length {
            let lines = text.paragraphRange(for: NSRange(location: place, length: 0))
            if done.contains(lines) { continue }
            if touchesTitle(lines, text) { return restyle() }
            done.append(lines)
            style(lines, delta: 0, whole: false)
        }
    }

    /// The title is the first line with words: a change at or above it can make another line the title.
    private func touchesTitle(_ lines: NSRange, _ text: NSString) -> Bool {
        guard titleLine else { return false }
        guard let title = Self.titleRange(text) else { return true }
        return lines.location <= NSMaxRange(title)
    }

    private func style(_ range: NSRange, delta: Int, whole: Bool) {
        guard let storage = textStorage else { return }
        let text = storage.string as NSString
        let all = NSRange(location: 0, length: text.length)
        // What was found on other lines stays, moved by the edit's length; what was on these lines is found again.
        let oldEnd = NSMaxRange(range) - delta
        func moved(_ old: NSRange) -> NSRange? {
            if whole { return nil }
            if NSMaxRange(old) <= range.location { return old }
            return old.location >= oldEnd ? NSRange(location: old.location + delta, length: old.length) : nil
        }
        storage.beginEditing()
        storage.setAttributes(Self.attributes(font: bodyFont, spacing: 3), range: range)
        if whole, titleLine, let title = Self.titleRange(text) {
            storage.setAttributes(Self.attributes(font: titleFont, spacing: 2, after: 8), range: title)
        }
        let manager = NSFontManager.shared
        let caret = selectedRange()
        var hidden: [MarkdownText.HiddenMark] = hiddenMarks.compactMap { mark in moved(mark.range).map { .init(range: $0, edge: mark.edge) } }
        checkboxes = checkboxes.compactMap { box in moved(box.range).map { ($0, box.done) } }
        quotes = quotes.compactMap(moved)
        let source = whole ? storage.string : text.substring(with: range)
        let offset = range.location
        func placed(_ local: NSRange) -> NSRange { NSRange(location: local.location + offset, length: local.length) }
        func hide(_ range: NSRange, _ edge: MarkdownText.HiddenMark.Edge = .other) {
            storage.addAttributes([.font: NSFont.systemFont(ofSize: 0.01), .foregroundColor: NSColor.clear, .kern: 0], range: range)
            hidden.append(.init(range: range, edge: edge))
        }
        func emphasize(_ style: MarkdownText.Style, _ range: NSRange) {
            switch style {
            case .bold, .italic:
                storage.enumerateAttribute(.font, in: range) { value, part, _ in
                    guard let font = value as? NSFont else { return }
                    storage.addAttribute(.font, value: manager.convert(font, toHaveTrait: style == .bold ? .boldFontMask : .italicFontMask), range: part)
                }
            case .strikethrough:
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: range)
            case .code:
                storage.addAttributes([.font: codeFont, .backgroundColor: NSColor.quaternarySystemFill], range: range)
            default: break
            }
        }
        for found in MarkdownText.spans(source) where NSMaxRange(found.range) + offset <= text.length {
            let span = MarkdownText.Span(range: placed(found.range), style: found.style, owner: found.owner.map(placed))
            switch span.style {
            case .bold, .italic, .strikethrough:
                emphasize(span.style, span.range)
            case .link(let address):
                if let url = URL(string: address), url.scheme != nil { storage.addAttribute(.link, value: url, range: span.range) }
            case .marker:
                // Bold, italic and strikethrough marks never show. A link's syntax shows, dimmed, only while the
                // caret is inside the link so its address can be edited.
                guard let owner = span.owner, text.character(at: owner.location) == 91 /* [ */ else {
                    hide(span.range, span.range.location == span.owner?.location ? .opening : .closing)
                    break
                }
                let editing = caret.location >= owner.location && caret.location <= NSMaxRange(owner) || NSIntersectionRange(owner, caret).length > 0
                if editing && !MarkdownText.isMention(text.substring(with: owner)) {
                    storage.addAttribute(.foregroundColor, value: NSColor.tertiaryLabelColor, range: span.range)
                } else {
                    hide(span.range)
                }
            case .code:
                storage.addAttributes([.font: codeFont, .backgroundColor: NSColor.quaternarySystemFill], range: span.range)
            case .lineMarker:
                hide(span.range, .line)
            case .heading(let level):
                let line = text.paragraphRange(for: span.range)
                storage.addAttribute(.paragraphStyle, value: Self.paragraph(spacing: 2, before: level == 3 ? 4 : 8, after: 4), range: line)
                storage.enumerateAttribute(.font, in: span.range) { value, part, _ in
                    // Bold or italic words inside a heading keep their trait at its size.
                    let traits = (value as? NSFont).map { manager.traits(of: $0) } ?? []
                    var font = self.headingFont(level)
                    if traits.contains(.italicFontMask) { font = manager.convert(font, toHaveTrait: .italicFontMask) }
                    storage.addAttribute(.font, value: font, range: part)
                }
            case .quote:
                let line = text.paragraphRange(for: span.range)
                let paragraph = Self.paragraph(spacing: 3, before: 0, after: 2)
                paragraph.firstLineHeadIndent = 14
                paragraph.headIndent = 14
                storage.addAttribute(.paragraphStyle, value: paragraph, range: line)
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: span.range)
                quotes.append(line)
            case .checkbox(let done):
                // The marker keeps its width for the circle drawn over it, and the caret steps over it.
                storage.addAttribute(.foregroundColor, value: NSColor.clear, range: span.range)
                hidden.append(.init(range: span.range, edge: .line))
                checkboxes.append((span.range, done))
                let line = text.paragraphRange(for: span.range)
                // "x" is wider than " ": a ticked item's words start where an unticked one's do.
                if done, let box = (text.substring(with: span.range) as NSString).range(of: "x", options: .caseInsensitive).nonEmpty {
                    let extra = ("x" as NSString).size(withAttributes: [.font: bodyFont]).width - (" " as NSString).size(withAttributes: [.font: bodyFont]).width
                    storage.addAttribute(.kern, value: -extra, range: NSRange(location: span.range.location + box.location, length: 1))
                }
                let width = (text.substring(with: span.range).replacingOccurrences(of: "x", with: " ").replacingOccurrences(of: "X", with: " ") as NSString)
                    .size(withAttributes: [.font: bodyFont]).width
                let paragraph = Self.paragraph(spacing: 3, before: 0, after: 2)
                paragraph.headIndent = width
                storage.addAttribute(.paragraphStyle, value: paragraph, range: line)
                if done {
                    let words = NSRange(location: NSMaxRange(span.range), length: NSMaxRange(line) - NSMaxRange(span.range))
                    storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: words)
                }
            case .listMarker:
                storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: span.range)
                // A hanging indent: wrapped lines of the item start under its text, not its marker.
                let line = text.paragraphRange(for: span.range)
                let width = (text.substring(with: span.range) as NSString).size(withAttributes: [.font: bodyFont]).width
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineSpacing = 3
                paragraph.paragraphSpacing = 2
                paragraph.headIndent = width
                storage.addAttribute(.paragraphStyle, value: paragraph, range: line)
            }
        }
        pictureRanges = pictureRanges.compactMap { picture in moved(picture.range).map { ($0, picture.alt, picture.address, picture.size) } }
        if pictures != nil {
            if layoutManager?.delegate == nil { layoutManager?.delegate = self }
            for found in MarkdownText.pictures(in: source) {
                // Its text takes no room; the last character's spacing reserves the picture's width
                // and the line is made tall enough for it where it is laid out.
                let whole = placed(found.range)
                let size = pictureSize(picture(at: found.address))
                storage.removeAttribute(.link, range: whole)
                hidden.removeAll { NSIntersectionRange($0.range, whole).length > 0 }
                hide(whole)
                storage.addAttribute(.kern, value: size.width, range: NSRange(location: NSMaxRange(whole) - 1, length: 1))
                pictureRanges.append((whole, found.alt, found.address, size))
            }
        }
        // A run still being typed ("**|**", "**word |**") hides its marks and shows its style already.
        if caret.location >= range.location, caret.location <= NSMaxRange(range),
           let run = MarkdownText.openRun(in: storage.string, selection: caret),
           !hidden.contains(where: { $0.range == run.open }), NSMaxRange(run.close) <= text.length {
            hide(run.open, .opening)
            hide(run.close, .closing)
            let inner = NSRange(location: NSMaxRange(run.open), length: run.close.location - NSMaxRange(run.open))
            if inner.length > 0 { emphasize(run.style, inner) }
        }
        hiddenMarks = hidden
        restyledText = storage.string
        restyledLength = text.length
        if whole {
            layoutManager?.removeTemporaryAttribute(.underlineStyle, forCharacterRange: all)
            hoveredLink = nil
        } else if let hovered = hoveredLink {
            if let kept = moved(hovered) {
                hoveredLink = kept
            } else {
                layoutManager?.removeTemporaryAttribute(.underlineStyle, forCharacterRange: range)
                hoveredLink = nil
            }
        }
        alignColumns(around: range)
        storage.endEditing()
        updateTypingAttributes()
        // Only what is on screen: marking the whole text lays out every line of a long note on each keystroke.
        setNeedsDisplay(visibleRect)
    }

    /// The link or unfinished run the caret sat in at the last restyle; a move that changes it restyles.
    private(set) var caretRun: NSRange?
    /// The unfinished run among them, which is tidied when the caret leaves it.
    private(set) var typedRun: MarkdownText.TypedRun?

    func caretRunChanged() -> Bool {
        let caret = selectedRange()
        let text = string as NSString
        let typed = MarkdownText.openRun(in: string, selection: caret)
        typedRun = typed.map { .init(open: $0.open, close: $0.close) }
        let open = typed.map { NSUnionRange($0.open, $0.close) }
        // A run never leaves its line, so only the caret's line is read.
        let line = text.paragraphRange(for: NSRange(location: min(caret.location, text.length), length: 0))
        let run = open ?? MarkdownText.spans(text.substring(with: line)).compactMap(\.owner)
            .map { NSRange(location: $0.location + line.location, length: $0.length) }
            .first { caret.location >= $0.location && caret.location <= NSMaxRange($0) }
        defer { caretRun = run }
        return run != caretRun
    }

    /// Where a range of the text is drawn, in this view's coordinates.
    func rect(for range: NSRange) -> NSRect {
        guard let manager = layoutManager, let container = textContainer else { return .zero }
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        var rect = manager.boundingRect(forGlyphRange: glyphs, in: container)
        rect.origin.x += textContainerOrigin.x
        rect.origin.y += textContainerOrigin.y
        return rect
    }

    func updateTypingAttributes() {
        let inTitle: Bool = {
            guard titleLine else { return false }
            let text = string as NSString
            guard let title = Self.titleRange(text) else { return true }
            let caret = selectedRange().location
            return caret >= title.location && caret <= NSMaxRange(title)
        }()
        typingAttributes = inTitle ? Self.attributes(font: titleFont, spacing: 2, after: 8) : Self.attributes(font: bodyFont, spacing: 3)
    }

    static func paragraph(spacing: CGFloat, before: CGFloat, after: CGFloat) -> NSMutableParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = spacing
        paragraph.paragraphSpacingBefore = before
        paragraph.paragraphSpacing = after
        return paragraph
    }

    /// Where a checklist item's circle is drawn: a square at the start of its marker.
    func boxRect(for marker: NSRange) -> NSRect {
        // A sublist's circle sits after its indent.
        let text = string as NSString
        var start = marker.location
        while start < NSMaxRange(marker) - 1, start < text.length, [32, 9].contains(text.character(at: start)) { start += 1 }
        let line = rect(for: NSRange(location: start, length: max(NSMaxRange(marker) - start - 1, 1)))
        let side = round(fontSize * 1.15)
        return NSRect(x: line.minX + 1, y: line.midY - side / 2, width: side, height: side)
    }

    static func attributes(font: NSFont, spacing: CGFloat, after: CGFloat = 2) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = spacing
        paragraph.paragraphSpacing = after
        return [.font: font, .foregroundColor: NSColor.labelColor, .paragraphStyle: paragraph]
    }

    static func titleRange(_ string: NSString) -> NSRange? {
        var found: NSRange?
        string.enumerateSubstrings(in: NSRange(location: 0, length: string.length), options: .byParagraphs) { text, range, _, stop in
            if let text, !text.trimmingCharacters(in: .whitespaces).isEmpty { found = range; stop.pointee = true }
        }
        return found
    }

    public override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        // A block quote's bar, in the separator colour, the height of its lines.
        NSColor.separatorColor.setFill()
        for line in quotes {
            let drawn = self.rect(for: line)
            let bar = NSRect(x: textContainerOrigin.x + (textContainer?.lineFragmentPadding ?? 5), y: drawn.minY + 2, width: 3, height: max(drawn.height - 4, 4))
            if bar.intersects(rect) { NSBezierPath(roundedRect: bar, xRadius: 1.5, yRadius: 1.5).fill() }
        }
    }

    /// A line that holds a picture is as tall as the picture; the other lines of its paragraph keep their height.
    public func layoutManager(_ layoutManager: NSLayoutManager, shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
                              lineFragmentUsedRect: UnsafeMutablePointer<NSRect>, baselineOffset: UnsafeMutablePointer<CGFloat>,
                              in textContainer: NSTextContainer, forGlyphRange glyphRange: NSRange) -> Bool {
        guard !pictureRanges.isEmpty else { return false }
        let characters = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
        let heights = pictureRanges.filter { NSLocationInRange(NSMaxRange($0.range) - 1, characters) }.map(\.size.height)
        guard let tallest = heights.max() else { return false }
        let extra = tallest + Self.pictureGap * 2 - lineFragmentRect.pointee.height
        guard extra > 0 else { return false }
        lineFragmentRect.pointee.size.height += extra
        lineFragmentUsedRect.pointee.size.height += extra
        baselineOffset.pointee += extra
        return true
    }

    public override func setFrameSize(_ newSize: NSSize) {
        let width = frame.width
        super.setFrameSize(newSize)
        // Pictures are sized to the text's width; a restyle inside this layout pass would re-enter it.
        if !pictureRanges.isEmpty, abs(width - newSize.width) > 0.5 {
            DispatchQueue.main.async { [weak self] in self?.restyle() }
        }
    }

    /// A picture, then formatted text as Markdown (`MarkdownPaste`), then plain text as written.
    public override func paste(_ sender: Any?) {
        if pictures != nil, isEditable, let picture = MarkdownPictures.read(.general) {
            addPicture(picture.data, name: picture.name)
            return
        }
        if pasteFormatted(from: .general) { return }
        super.paste(sender)
    }

    /// Paste and Match Style (⌥⇧⌘V): the plain words, as written.
    public override func pasteAsPlainText(_ sender: Any?) {
        if !pastePlain(from: .general) { super.pasteAsPlainText(sender) }
    }

    public override func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(paste(_:)), pictures != nil, isEditable, MarkdownPictures.has(.general) { return true }
        if item.action == #selector(paste(_:)), isEditable, MarkdownPaste.canRead(.general) { return true }
        if item.action == #selector(pasteAsPlainText(_:)) { return isEditable && NSPasteboard.general.availableType(from: [.string]) != nil }
        return super.validateUserInterfaceItem(item)
    }

    public override var acceptableDragTypes: [NSPasteboard.PasteboardType] {
        pictures == nil ? super.acceptableDragTypes : super.acceptableDragTypes + [.fileURL, .png, .tiff]
    }

    public override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        pictures != nil && isEditable && MarkdownPictures.has(sender.draggingPasteboard) ? .copy : super.draggingEntered(sender)
    }

    public override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        pictures != nil && isEditable && MarkdownPictures.has(sender.draggingPasteboard) ? .copy : super.draggingUpdated(sender)
    }

    public override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard pictures != nil, isEditable, let picture = MarkdownPictures.read(sender.draggingPasteboard) else {
            return super.performDragOperation(sender)
        }
        setSelectedRange(NSRange(location: characterIndexForInsertion(at: convert(sender.draggingLocation, from: nil)), length: 0))
        addPicture(picture.data, name: picture.name)
        return true
    }

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        drawPictures(in: dirtyRect)
        for box in checkboxes {
            let frame = boxRect(for: box.range)
            // Grey, ticked or open: never the accent.
            let configuration = NSImage.SymbolConfiguration(pointSize: round(fontSize * 0.95), weight: .regular)
                .applying(.init(paletteColors: [.secondaryLabelColor]))
            guard frame.intersects(dirtyRect),
                  let tinted = NSImage(systemSymbolName: box.done ? "checkmark.circle.fill" : "circle", accessibilityDescription: box.done ? "Done" : "Not done")?
                    .withSymbolConfiguration(configuration) else { continue }
            tinted.draw(in: NSRect(x: frame.midX - tinted.size.width / 2, y: frame.midY - tinted.size.height / 2,
                                   width: tinted.size.width, height: tinted.size.height),
                        from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        guard string.isEmpty, let placeholder else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 5), y: textContainerInset.height)
        (placeholder as NSString).draw(at: origin, withAttributes: [.font: bodyFont, .foregroundColor: NSColor.placeholderTextColor])
    }
}

/// A form's notes field (Add Task, a task's details, an idea): the editor a few
/// lines tall with its placeholder, and the Format menu small in its corner.
public struct MarkdownField: View {
    @Binding var text: String
    var placeholder: String
    var minHeight: CGFloat
    var maxHeight: CGFloat
    var focus: Bool
    var mentions: ((String) -> [MentionCandidate])?
    var openLink: ((URL) -> Bool)?
    var pictures: MarkdownPictures?
    var submit: (() -> Void)?

    public init(text: Binding<String>, placeholder: String = "Add Note", minHeight: CGFloat = 54, maxHeight: CGFloat = 160, focus: Bool = false,
                mentions: ((String) -> [MentionCandidate])? = nil, openLink: ((URL) -> Bool)? = nil,
                pictures: MarkdownPictures? = nil, submit: (() -> Void)? = nil) {
        _text = text; self.placeholder = placeholder; self.minHeight = minHeight; self.maxHeight = maxHeight; self.focus = focus
        self.mentions = mentions; self.openLink = openLink; self.pictures = pictures; self.submit = submit
    }

    public var body: some View {
        MarkdownEditor(text: $text, focus: focus, placeholder: placeholder, insets: NSSize(width: 0, height: 4),
                       mentions: mentions, openLink: openLink, pictures: pictures, submit: submit)
            .frame(minHeight: minHeight, idealHeight: estimatedHeight, maxHeight: maxHeight)
            .overlay(alignment: .bottomTrailing) { MarkdownFormatMenu(compact: true).padding(.bottom, 2) }
            .accessibilityElement(children: .contain)
    }

    /// Grows with its lines up to `maxHeight`, then scrolls.
    private var estimatedHeight: CGFloat {
        let lines = max(text.components(separatedBy: "\n").count, 1) + text.count / 60
        return min(max(CGFloat(lines) * 19 + 12, minHeight), maxHeight)
    }
}
#endif
