import Foundation

/// Lists as an editor keeps them: Tab makes a sublist, numbers follow their
/// place, and the caret has one stop on each side of a mark that is not drawn.
extension MarkdownText {
    /// One level of a sublist. Four spaces nest under "- " and "1. " alike in CommonMark.
    public static let listIndent = "    "
    private static let indentColumns = 4

    private static let numbered = try! NSRegularExpression(pattern: #"^([ \t]*)(\d{1,3})\.[ \t]"#)

    /// Columns of white space a line starts with; a tab is one level.
    static func indentWidth(_ line: String) -> Int {
        var width = 0
        for character in line.utf16 {
            if character == 32 { width += 1 } else if character == 9 { width += indentColumns } else { break }
        }
        return width
    }

    /// A line that ends the list above it: words that are neither an item nor
    /// indented under one. An empty line does not, so a list with gaps is one list.
    static func endsList(_ line: String) -> Bool {
        guard !line.trimmingCharacters(in: .whitespaces).isEmpty, listItem(line) == nil else { return false }
        return indentWidth(line) == 0
    }

    private static func content(_ string: NSString, _ line: NSRange) -> String {
        string.substring(with: line).trimmingCharacters(in: .newlines)
    }

    /// The indent of the nearest item above `location` in the same list; nil when there is none.
    private static func itemWidth(_ string: NSString, above location: Int) -> Int? {
        var at = location
        while at > 0 {
            let line = string.lineRange(for: NSRange(location: at - 1, length: 0))
            let words = content(string, line)
            if listItem(words) != nil { return indentWidth(words) }
            if endsList(words) { return nil }
            at = line.location
        }
        return nil
    }

    /// Tab and ⇧Tab on list items: every item the selection touches moves one
    /// level in or out. An item goes at most one level under the item above it.
    /// Nil when the selection holds no item, so Tab stays a tab there.
    public static func indentList(in text: String, selection: NSRange, outdent: Bool) -> (String, NSRange)? {
        let string = text as NSString
        let lines = string.lineRange(for: selection)
        var items = string.substring(with: lines).components(separatedBy: "\n")
        let trailing = items.last == "" && items.count > 1
        if trailing { items.removeLast() }
        guard items.contains(where: { listItem($0) != nil }) else { return nil }
        var above = itemWidth(string, above: lines.location)
        var shift = 0
        let changed = items.enumerated().map { index, line -> String in
            guard listItem(line) != nil else {
                if endsList(line) { above = nil }
                return line
            }
            var moved = line
            if outdent {
                if line.hasPrefix("\t") { moved = String(line.dropFirst()) } else {
                    moved = String(line.dropFirst(min(line.prefix { $0 == " " }.count, indentColumns)))
                }
            } else if let above, indentWidth(line) <= above {
                moved = listIndent + line
            }
            above = indentWidth(moved)
            if index == 0 { shift = (moved as NSString).length - (line as NSString).length }
            return moved
        }
        let replacement = changed.joined(separator: "\n") + (trailing ? "\n" : "")
        let result = string.replacingCharacters(in: lines, with: replacement)
        if selection.length == 0 {
            return (result, NSRange(location: max(lines.location, selection.location + shift), length: 0))
        }
        return (result, NSRange(location: lines.location, length: (replacement as NSString).length - (trailing ? 1 : 0)))
    }

    /// Backspace just after a line's own marker ("- ", "3. ", "- [ ] ", "## ", "> "):
    /// a sublist item moves out one level, anything else loses the marker and is body text.
    public static func removeLineMarker(in text: String, caret: NSRange) -> (String, NSRange)? {
        guard caret.length == 0 else { return nil }
        let string = text as NSString
        let line = string.lineRange(for: caret)
        let words = content(string, line)
        let prefix = linePrefix(words).length
        guard prefix > 0, caret.location == line.location + prefix else { return nil }
        if listItem(words) != nil, indentWidth(words) > 0 { return indentList(in: text, selection: caret, outdent: true) }
        let result = string.replacingCharacters(in: NSRange(location: line.location, length: prefix), with: "")
        return (result, NSRange(location: line.location, length: 0))
    }

    /// The numbers a numbered list should carry, for the lists that touch `edited`:
    /// each level counts from 1, and a sublist starts again. Returns the digits to replace.
    static func numbers(in text: String, around edited: NSRange) -> [(range: NSRange, digits: String)] {
        let string = text as NSString
        guard string.length > 0 else { return [] }
        let safe = NSRange(location: min(edited.location, string.length), length: min(edited.length, string.length - min(edited.location, string.length)))
        var start = string.lineRange(for: safe).location
        var end = NSMaxRange(string.lineRange(for: safe))
        // Out to the ends of the lists these lines belong to or now sit between.
        while start > 0 {
            let line = string.lineRange(for: NSRange(location: start - 1, length: 0))
            if endsList(content(string, line)) { break }
            start = line.location
        }
        while end < string.length {
            let line = string.lineRange(for: NSRange(location: end, length: 0))
            if endsList(content(string, line)) { break }
            end = NSMaxRange(line)
        }
        var changes: [(NSRange, String)] = []
        var levels: [(width: Int, count: Int)] = []
        var at = start
        while at < end {
            let line = string.lineRange(for: NSRange(location: at, length: 0))
            defer { at = NSMaxRange(line) }
            let words = content(string, line)
            guard listItem(words) != nil else {
                if endsList(words) { levels = [] }
                continue
            }
            let width = indentWidth(words)
            while let last = levels.last, last.width > width { levels.removeLast() }
            let match = numbered.firstMatch(in: words, range: NSRange(location: 0, length: (words as NSString).length))
            if levels.last?.width == width {
                levels[levels.count - 1].count = match == nil ? 0 : levels[levels.count - 1].count + 1
            } else {
                levels.append((width, match == nil ? 0 : 1))
            }
            guard let match else { continue }
            let digits = match.range(at: 2), wanted = String(levels[levels.count - 1].count)
            if (words as NSString).substring(with: digits) != wanted {
                changes.append((NSRange(location: line.location + digits.location, length: digits.length), wanted))
            }
        }
        return changes
    }

    /// `text` with the lists that touch `edited` numbered in order, and where `selection` is afterwards.
    public static func renumbered(_ text: String, around edited: NSRange, selection: NSRange) -> (String, NSRange) {
        let changes = numbers(in: text, around: edited)
        guard !changes.isEmpty else { return (text, selection) }
        let result = NSMutableString(string: text)
        for change in changes.reversed() { result.replaceCharacters(in: change.range, with: change.digits) }
        func moved(_ place: Int) -> Int {
            var shift = 0
            for change in changes {
                let grown = (change.digits as NSString).length
                if place >= NSMaxRange(change.range) { shift += grown - change.range.length } else {
                    if place > change.range.location { return change.range.location + shift + grown }
                    break
                }
            }
            return place + shift
        }
        let from = moved(selection.location), to = moved(NSMaxRange(selection))
        return (result as String, NSRange(location: from, length: max(to - from, 0)))
    }

    // MARK: The caret beside marks that are not drawn

    /// A mark the editor draws with no width, and which side of its words it is on.
    public struct HiddenMark: Equatable, Sendable {
        public enum Edge: Sendable {
            /// The marks before and after emphasised words ("**" … "**").
            case opening, closing
            /// A line's own marker ("## ", "> ", a checklist's "- [ ] ").
            case line
            /// A link's or picture's syntax.
            case other
        }
        public let range: NSRange
        public let edge: Edge
        public init(range: NSRange, edge: Edge) { self.range = range; self.edge = edge }
    }

    /// Where a caret moving from `old` to `proposed` stops. A hidden mark takes no
    /// room, so both of its sides look the same: the caret keeps one of them, the
    /// side outside emphasised words and the side after a line's marker. Typing
    /// there is then never in a style that does not show, and each arrow press moves.
    public static func caretStop(_ proposed: Int, from old: Int, marks: [HiddenMark], in text: String) -> Int {
        let string = text as NSString
        var place = proposed
        var stepping = true
        for _ in 0..<6 {
            guard let mark = marks.first(where: { mark in
                switch mark.edge {
                case .opening: mark.range.location < place && place <= NSMaxRange(mark.range)
                case .closing, .line: mark.range.location <= place && place < NSMaxRange(mark.range)
                case .other: mark.range.location < place && place < NSMaxRange(mark.range)
                }
            }) else { return place }
            let start = mark.range.location, end = NSMaxRange(mark.range)
            switch mark.edge {
            case .opening:
                // Stepping in from the outside passes the mark and the first letter with it.
                if stepping, old == start, end < string.length {
                    place = NSMaxRange(string.rangeOfComposedCharacterSequence(at: end))
                } else { place = start }
            case .closing:
                if stepping, old == end, start > 0 {
                    place = string.rangeOfComposedCharacterSequence(at: start - 1).location
                } else { place = end }
            case .line:
                place = stepping && old == end && proposed < old && start > 0 ? start - 1 : end
            case .other:
                place = proposed >= old ? end : start
            }
            stepping = false
        }
        return place
    }

    /// The marks of a run still being typed.
    public struct TypedRun: Equatable, Sendable {
        public let open: NSRange
        public let close: NSRange
    }

    /// The run being typed that holds the whole selection, not only its start.
    public static func openRun(in text: String, selection: NSRange) -> (style: Style, open: NSRange, close: NSRange)? {
        guard let run = openRun(in: text, caret: selection.location), NSMaxRange(selection) <= run.close.location else { return nil }
        return run
    }

    /// A run left behind with its marks where Markdown does not read them
    /// ("**word **", "****"): the spaces move outside the marks, and marks around
    /// nothing go. Nil when it reads as written, or has spaces on both sides and
    /// may be meant literally ("2 * 3 * 4").
    public static func tidiedRun(in text: String, open: NSRange, close: NSRange) -> (range: NSRange, replacement: String)? {
        let string = text as NSString
        guard NSMaxRange(open) <= close.location, NSMaxRange(close) <= string.length else { return nil }
        let inner = string.substring(with: NSRange(location: NSMaxRange(open), length: close.location - NSMaxRange(open)))
        let whole = NSRange(location: open.location, length: NSMaxRange(close) - open.location)
        let words = inner.trimmingCharacters(in: .whitespaces)
        if words.isEmpty { return (whole, inner) }
        let leading = String(inner.prefix { $0 == " " || $0 == "\t" })
        let trailing = String(inner.reversed().prefix { $0 == " " || $0 == "\t" }.reversed())
        guard leading.isEmpty != trailing.isEmpty else { return nil }
        let mark = string.substring(with: open)
        return (whole, leading + mark + words + mark + trailing)
    }
}
