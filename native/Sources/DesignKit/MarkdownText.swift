import Foundation

/// The Markdown subset used in notes, ideas and task notes: **bold**,
/// *italic* (or _italic_), ~~strikethrough~~, `monostyled`, [links](https://…),
/// "- " bullets, "1. " numbered lists, "- [ ] " checklists, "# " titles, "## "
/// headings, "### " subheadings and "> " block quotes (Apple Notes styles). Text is stored as typed; the Mac editor draws it
/// formatted with the markers hidden, lists and previews read it here.
public enum MarkdownText {
    public enum Style: Equatable, Sendable {
        case bold, italic, strikethrough
        case link(String)
        /// The syntax itself ("**", "](url)"), drawn quietly.
        case marker
        /// A list item's "- " or "1. ", drawn quietly; its line gets a hanging indent.
        case listMarker
        /// Monostyled words between backticks.
        case code
        /// A line's "# ", "## " or "### " (level 1–3) and "> ": never shown.
        case lineMarker
        /// The words of a title (1), heading (2) or subheading (3) line.
        case heading(Int)
        /// The words of a block quote line.
        case quote
        /// A checklist item's "- [ ] " (false) or "- [x] " (true); drawn as a circle.
        case checkbox(Bool)
    }

    /// What a whole line is: the Format menu's middle part, as Apple Notes lists them.
    public enum LineStyle: Sendable, CaseIterable {
        case title, heading, subheading, body, checklist, quote

        var prefix: String {
            switch self {
            case .title: "# "
            case .heading: "## "
            case .subheading: "### "
            case .body: ""
            case .checklist: "- [ ] "
            case .quote: "> "
            }
        }
    }

    public struct Span: Equatable, Sendable {
        public let range: NSRange
        public let style: Style
        /// The whole formatted run a marker belongs to ("**bold**"), so an editor
        /// shows the marks only while the caret is inside it.
        public var owner: NSRange? = nil
    }

    private static let bold = try! NSRegularExpression(pattern: #"\*\*(?=\S)(.+?)(?<=\S)\*\*"#)
    private static let strike = try! NSRegularExpression(pattern: #"~~(?=\S)(.+?)(?<=\S)~~"#)
    private static let italicStar = try! NSRegularExpression(pattern: #"(?<![*\w])\*(?=[^\s*])(.+?)(?<=[^\s*])\*(?![*\w])"#)
    private static let italicUnderscore = try! NSRegularExpression(pattern: #"(?<![_\w])_(?=[^\s_])(.+?)(?<=[^\s_])_(?![_\w])"#)
    private static let link = try! NSRegularExpression(pattern: #"\[([^\]\n]+)\]\(([^)\s]+)\)"#)
    private static let list = try! NSRegularExpression(pattern: #"^[ \t]*(?:[-*•]|\d{1,3}\.)[ \t]"#, options: .anchorsMatchLines)
    private static let checkbox = try! NSRegularExpression(pattern: #"^[ \t]*[-*][ \t]\[([ xX])\][ \t]"#, options: .anchorsMatchLines)
    private static let heading = try! NSRegularExpression(pattern: #"^(#{1,3})[ \t]+(?=\S)"#, options: .anchorsMatchLines)
    private static let quoteLine = try! NSRegularExpression(pattern: #"^>[ \t]?"#, options: .anchorsMatchLines)
    private static let code = try! NSRegularExpression(pattern: #"`([^`\n]+)`"#)

    /// Every formatted range in `text`, in UTF-16 offsets (NSString's).
    public static func spans(_ text: String) -> [Span] {
        let string = text as NSString
        let all = NSRange(location: 0, length: string.length)
        var spans: [Span] = []
        var checklistLines = Set<Int>()
        for match in checkbox.matches(in: text, range: all) {
            let done = string.substring(with: match.range(at: 1)).lowercased() == "x"
            spans.append(Span(range: match.range, style: .checkbox(done)))
            checklistLines.insert(match.range.location)
        }
        for match in list.matches(in: text, range: all) where !checklistLines.contains(match.range.location) {
            spans.append(Span(range: match.range, style: .listMarker))
        }
        func rest(of marker: NSRange) -> NSRange {
            let line = string.lineRange(for: marker)
            var end = NSMaxRange(line)
            while end > NSMaxRange(marker), [10, 13].contains(string.character(at: end - 1)) { end -= 1 }
            return NSRange(location: NSMaxRange(marker), length: end - NSMaxRange(marker))
        }
        for match in heading.matches(in: text, range: all) {
            spans.append(Span(range: match.range, style: .lineMarker))
            spans.append(Span(range: rest(of: match.range), style: .heading(match.range(at: 1).length)))
        }
        for match in quoteLine.matches(in: text, range: all) {
            spans.append(Span(range: match.range, style: .lineMarker))
            spans.append(Span(range: rest(of: match.range), style: .quote))
        }
        for match in link.matches(in: text, range: all) {
            let label = match.range(at: 1), url = string.substring(with: match.range(at: 2))
            spans.append(Span(range: NSRange(location: match.range.location, length: 1), style: .marker, owner: match.range))
            spans.append(Span(range: label, style: .link(url)))
            spans.append(Span(range: NSRange(location: NSMaxRange(label), length: NSMaxRange(match.range) - NSMaxRange(label)), style: .marker, owner: match.range))
        }
        func wrapped(_ regex: NSRegularExpression, _ style: Style, marker: Int) {
            for match in regex.matches(in: text, range: all) {
                let inner = match.range(at: 1)
                spans.append(Span(range: NSRange(location: inner.location - marker, length: marker), style: .marker, owner: match.range))
                spans.append(Span(range: inner, style: style))
                spans.append(Span(range: NSRange(location: NSMaxRange(inner), length: marker), style: .marker, owner: match.range))
            }
        }
        wrapped(bold, .bold, marker: 2)
        wrapped(strike, .strikethrough, marker: 2)
        wrapped(italicStar, .italic, marker: 1)
        wrapped(italicUnderscore, .italic, marker: 1)
        wrapped(code, .code, marker: 1)
        return spans
    }

    /// One line of text for a list row or preview: no markers, links as their words, bullets as "•".
    public static func plain(_ text: String) -> String {
        var result = text
        // A picture reads as its words, without the "!" its link would leave behind.
        for picture in pictures(in: result).reversed() {
            result = (result as NSString).replacingCharacters(in: picture.range, with: picture.alt)
        }
        let replace: [(NSRegularExpression, String)] = [(link, "$1"), (bold, "$1"), (strike, "$1"), (italicStar, "$1"), (italicUnderscore, "$1"),
                                                        (code, "$1"), (heading, ""), (quoteLine, "")]
        for (regex, template) in replace {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(location: 0, length: (result as NSString).length), withTemplate: template)
        }
        for (pattern, template) in [(#"^[ \t]*[-*][ \t]\[[xX]\][ \t]"#, "☑ "), (#"^[ \t]*[-*][ \t]\[ \][ \t]"#, "☐ "), (#"^[ \t]*[-*][ \t]"#, "• ")] {
            let regex = try! NSRegularExpression(pattern: pattern, options: .anchorsMatchLines)
            result = regex.stringByReplacingMatches(in: result, range: NSRange(location: 0, length: (result as NSString).length), withTemplate: template)
        }
        return result
    }

    /// The line style the line holding `location` has.
    public static func lineStyle(in text: String, at location: Int) -> LineStyle {
        let string = text as NSString
        guard location <= string.length else { return .body }
        let line = string.substring(with: string.lineRange(for: NSRange(location: location, length: 0)))
        return linePrefix(line).style
    }

    /// The prefix a line starts with that sets its style ("## ", "> ", "- [ ] ", a list marker) and that style.
    static func linePrefix(_ line: String) -> (length: Int, style: LineStyle) {
        let range = NSRange(location: 0, length: (line as NSString).length)
        if let match = checkbox.firstMatch(in: line, range: range) { return (match.range.length, .checklist) }
        if let match = heading.firstMatch(in: line, range: range) {
            return (match.range.length, [.title, .heading, .subheading][match.range(at: 1).length - 1])
        }
        if let match = quoteLine.firstMatch(in: line, range: range) { return (match.range.length, .quote) }
        if let match = list.firstMatch(in: line, range: range) { return (match.range.length, .body) }
        return (0, .body)
    }

    /// Gives every line the selection touches `style`, replacing the style or list it had;
    /// when all of them already have it they become body text (as Apple Notes toggles a checklist).
    public static func setLineStyle(_ style: LineStyle, in text: String, selection: NSRange) -> (String, NSRange) {
        let string = text as NSString
        let lines = string.lineRange(for: selection)
        var items = string.substring(with: lines).components(separatedBy: "\n")
        let trailing = items.last == "" && items.count > 1
        if trailing { items.removeLast() }
        let already = style != .body && items.allSatisfy { linePrefix($0).style == style }
        let target = already ? LineStyle.body : style
        var shift = 0
        let changed = items.enumerated().map { index, line -> String in
            let prefix = linePrefix(line)
            let words = (line as NSString).substring(from: prefix.length)
            // A list's own marker stays when the line becomes body text by the Body command alone.
            let kept = target == .body && prefix.style == .body ? line : target.prefix + words
            if index == 0 { shift = (kept as NSString).length - (line as NSString).length }
            return kept
        }
        let replacement = changed.joined(separator: "\n") + (trailing ? "\n" : "")
        let result = string.replacingCharacters(in: lines, with: replacement)
        if selection.length == 0 {
            let caret = max(lines.location, min(selection.location + shift, lines.location + (replacement as NSString).length))
            return (result, NSRange(location: caret, length: 0))
        }
        return (result, NSRange(location: lines.location, length: (replacement as NSString).length - (trailing ? 1 : 0)))
    }

    /// Ticks or unticks the checklist item whose box is at `location`; nil when there is none.
    public static func toggleCheckbox(in text: String, at location: Int) -> String? {
        let string = text as NSString
        guard location <= string.length else { return nil }
        let line = string.lineRange(for: NSRange(location: location, length: 0))
        guard let match = checkbox.firstMatch(in: text, range: line) else { return nil }
        let box = match.range(at: 1)
        let done = string.substring(with: box).lowercased() == "x"
        return string.replacingCharacters(in: box, with: done ? " " : "x")
    }

    // MARK: Editing

    /// The list marker a line starts with ("- ", "  3. "), and the item's text after it.
    public static func listItem(_ line: String) -> (marker: String, rest: String)? {
        let string = line as NSString
        guard let match = checkbox.firstMatch(in: line, range: NSRange(location: 0, length: string.length))
                ?? list.firstMatch(in: line, range: NSRange(location: 0, length: string.length)) else { return nil }
        return (string.substring(with: match.range), string.substring(from: NSMaxRange(match.range)))
    }

    /// What Return starts the next line with inside a list: the same bullet, or the next number.
    public static func nextMarker(after marker: String) -> String {
        let indent = String(marker.prefix { $0 == " " || $0 == "\t" })
        let body = marker.trimmingCharacters(in: .whitespaces)
        if body.hasSuffix("]") { return indent + String(body.prefix(1)) + " [ ] " }
        if body.hasSuffix("."), let number = Int(body.dropLast()) { return indent + "\(number + 1). " }
        return indent + body + " "
    }

    /// The run of marks the caret is typing inside while the strict patterns
    /// do not match it yet ("**|**", "**word |**", "*word |*"), on the caret's
    /// line: its style and the ranges of its opening and closing marks. The
    /// editor hides those marks and styles the words between, so formatting
    /// never shows its syntax while it is being typed.
    public static func openRun(in text: String, caret: Int) -> (style: Style, open: NSRange, close: NSRange)? {
        let string = text as NSString
        guard caret >= 0, caret <= string.length else { return nil }
        let line = string.lineRange(for: NSRange(location: caret, length: 0))
        let end = NSMaxRange(line) - (NSMaxRange(line) > line.location && string.character(at: NSMaxRange(line) - 1) == 10 ? 1 : 0)
        func isStar(_ i: Int) -> Bool { i >= line.location && i < end && string.character(at: i) == 42 }
        func occurrences(of marker: String) -> [Int] {
            let length = (marker as NSString).length
            var found: [Int] = []
            var i = line.location
            while i + length <= end {
                if string.substring(with: NSRange(location: i, length: length)) == marker {
                    // A single "*" is italic only when it is not half of "**".
                    if marker == "*", isStar(i - 1) || isStar(i + 1) { i += 1; continue }
                    found.append(i); i += length
                } else { i += 1 }
            }
            return found
        }
        let pairs: [(String, Style)] = [("**", .bold), ("~~", .strikethrough), ("*", .italic), ("_", .italic), ("`", .code)]
        for (marker, style) in pairs {
            let length = (marker as NSString).length
            let all = occurrences(of: marker)
            // Pair them in order; the pair whose marks enclose the caret is the run.
            var index = 0
            while index + 1 < all.count {
                let open = all[index], close = all[index + 1]
                if open + length <= caret, caret <= close {
                    if length == 1 {
                        // A lone "_" or "*" inside a word ("snake_case", "2*3") is not a mark.
                        let before = open == line.location ? nil : Character(UnicodeScalar(string.character(at: open - 1)) ?? " ")
                        if let before, before.isLetter || before.isNumber { break }
                    }
                    return (style, NSRange(location: open, length: length), NSRange(location: close, length: length))
                }
                index += 2
            }
        }
        return nil
    }

    /// Wraps the selection in `marker` ("**", "*", "~~"), or unwraps it when it already is.
    /// An empty selection inserts the pair with the caret between; at the end of
    /// a run of that mark it steps the caret out past the closing mark instead,
    /// as ⌘B does in Notes. Returns the new text and selection.
    public static func toggle(_ marker: String, in text: String, selection: NSRange) -> (String, NSRange) {
        let string = text as NSString
        let length = (marker as NSString).length
        let before = NSRange(location: selection.location - length, length: length)
        let after = NSRange(location: NSMaxRange(selection), length: length)
        if selection.length == 0, NSMaxRange(after) <= string.length, string.substring(with: after) == marker,
           !(before.location >= 0 && string.substring(with: before) == marker),
           let run = openRun(in: text, caret: selection.location) ?? strictRun(in: text, caret: selection.location),
           run.close.location == selection.location, (run.close.length == length) {
            return (text, NSRange(location: NSMaxRange(run.close), length: 0))
        }
        if selection.length == 0 {
            if before.location >= 0, NSMaxRange(after) <= string.length,
               string.substring(with: before) == marker, string.substring(with: after) == marker {
                let unwrapped = string.replacingCharacters(in: after, with: "") as NSString
                return (unwrapped.replacingCharacters(in: before, with: ""), NSRange(location: before.location, length: 0))
            }
            return (string.replacingCharacters(in: selection, with: marker + marker), NSRange(location: selection.location + length, length: 0))
        }
        // The words on each selected line, without the line's own marker or the spaces
        // around them: a mark beside a space, across a line break or before "- " is not read.
        var parts: [NSRange] = []
        let lines = string.lineRange(for: selection)
        var at = lines.location
        while at < NSMaxRange(lines) {
            let line = string.lineRange(for: NSRange(location: at, length: 0))
            let words = string.substring(with: line).trimmingCharacters(in: .newlines)
            var start = max(selection.location, line.location + linePrefix(words).length)
            var end = min(NSMaxRange(selection), line.location + (words as NSString).length)
            while start < end, [32, 9].contains(string.character(at: start)) { start += 1 }
            while end > start, [32, 9].contains(string.character(at: end - 1)) { end -= 1 }
            if end > start { parts.append(NSRange(location: start, length: end - start)) }
            at = NSMaxRange(line)
        }
        guard !parts.isEmpty else { return (text, selection) }
        let mark = (marker as NSString).character(at: 0)
        func run(from place: Int, by step: Int, within bounds: NSRange) -> Int {
            var count = 0, i = place
            while i >= bounds.location, i < NSMaxRange(bounds), string.character(at: i) == mark { count += 1; i += step }
            return count
        }
        // "**" needs two marks on each side; one "*" is italic only beside an odd count, since two are bold.
        func has(_ count: Int) -> Bool { length == 2 ? count >= 2 : count % 2 == 1 }
        enum Wrapped { case outside, inside }
        func wrapped(_ part: NSRange) -> Wrapped? {
            let line = string.lineRange(for: NSRange(location: part.location, length: 0))
            if has(min(run(from: part.location - 1, by: -1, within: line), run(from: NSMaxRange(part), by: 1, within: line))) { return .outside }
            if part.length > 2 * length, has(min(run(from: part.location, by: 1, within: part), run(from: NSMaxRange(part) - 1, by: -1, within: part))) { return .inside }
            return nil
        }
        let states = parts.map(wrapped)
        let unwrap = states.allSatisfy { $0 != nil }
        let result = NSMutableString(string: text)
        var placed: [NSRange] = []
        var shift = 0
        var edits: [(NSRange, String)] = []
        for (part, state) in zip(parts, states) {
            let inner = state == .inside ? NSRange(location: part.location + length, length: part.length - 2 * length) : part
            if unwrap {
                edits.append((NSRange(location: inner.location - length, length: length), ""))
                edits.append((NSRange(location: NSMaxRange(inner), length: length), ""))
                placed.append(NSRange(location: inner.location - length + shift, length: inner.length))
                shift -= 2 * length
            } else if state == nil {
                edits.append((NSRange(location: inner.location, length: 0), marker))
                edits.append((NSRange(location: NSMaxRange(inner), length: 0), marker))
                placed.append(NSRange(location: inner.location + length + shift, length: inner.length))
                shift += 2 * length
            } else {
                placed.append(NSRange(location: inner.location + shift, length: inner.length))
            }
        }
        for (range, replacement) in edits.reversed() { result.replaceCharacters(in: range, with: replacement) }
        let from = placed[0].location, to = NSMaxRange(placed[placed.count - 1])
        return (result as String, NSRange(location: from, length: to - from))
    }

    // MARK: Mentions

    /// The app's own links: a mention is "[@Name](mention://kind/id)".
    public static let mentionScheme: String = {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "DesignKitMentionScheme") as? String,
              value.wholeMatch(of: /[A-Za-z][A-Za-z0-9+.\-]*/) != nil else { return "mention" }
        return value.lowercased()
    }()

    /// "[@Sample Person](mention://person/sample%40example.org)": brackets in the name are dropped.
    public static func mention(title: String, url: URL) -> String {
        let name = title.replacingOccurrences(of: "[", with: "").replacingOccurrences(of: "]", with: "")
        return "[@" + name + "](" + url.absoluteString + ")"
    }

    /// Whether a link's text ("[…](…)") is a mention.
    public static func isMention(_ link: String) -> Bool {
        link.range(of: "](\(mentionScheme)://") != nil
    }

    /// The words typed after an "@" that starts a mention ("@jo" → "jo"), and
    /// the range from the "@" to the caret. An "@" inside a word (an address)
    /// or more than 40 characters back starts none.
    public static func mentionQuery(in text: String, caret: NSRange) -> (text: String, range: NSRange)? {
        guard caret.length == 0 else { return nil }
        let string = text as NSString
        let line = string.lineRange(for: NSRange(location: caret.location, length: 0))
        var i = caret.location - 1
        while i >= line.location, caret.location - i <= 41 {
            let c = string.character(at: i)
            if c == 64 /* @ */ {
                if i > line.location, let before = UnicodeScalar(string.character(at: i - 1)),
                   !CharacterSet.whitespaces.union(CharacterSet(charactersIn: "([{\"'")).contains(before) { return nil }
                let range = NSRange(location: i, length: caret.location - i)
                let typed = string.substring(with: NSRange(location: i + 1, length: caret.location - i - 1))
                // Two spaces in a row, or one at the end after a word, end the mention.
                if typed.contains("  ") || typed.hasPrefix(" ") { return nil }
                return (typed, range)
            }
            if c == 10 || c == 91 || c == 93 || c == 40 || c == 41 { return nil } // newline [ ] ( )
            i -= 1
        }
        return nil
    }

    /// The finished run of marks enclosing `caret`, from the strict patterns.
    static func strictRun(in text: String, caret: Int) -> (style: Style, open: NSRange, close: NSRange)? {
        let marks = spans(text).filter { $0.style == .marker && $0.owner != nil }
        let owners = Dictionary(grouping: marks, by: { $0.owner! })
        for (owner, pair) in owners where pair.count == 2 && owner.location < caret && caret <= NSMaxRange(owner) {
            let sorted = pair.sorted { $0.range.location < $1.range.location }
            let style = spans(text).first { $0.range.location == NSMaxRange(sorted[0].range) && $0.style != .marker }?.style ?? .bold
            return (style, sorted[0].range, sorted[1].range)
        }
        return nil
    }

    /// Makes the selection a link: "[words](https://)" with the address selected to type over.
    public static func link(in text: String, selection: NSRange) -> (String, NSRange) {
        let string = text as NSString
        let words = selection.length > 0 ? string.substring(with: selection) : "link"
        let placeholder = "https://"
        let inserted = "[" + words + "](" + placeholder + ")"
        let result = string.replacingCharacters(in: selection, with: inserted)
        let start = selection.location + 1 + (words as NSString).length + 2
        return (result, NSRange(location: start, length: (placeholder as NSString).length))
    }

    /// Turns every line the selection touches into a bullet or numbered item, or back to text when all already are.
    public static func toggleList(numbered: Bool, in text: String, selection: NSRange) -> (String, NSRange) {
        let string = text as NSString
        let lines = string.lineRange(for: selection)
        let block = string.substring(with: lines)
        var items = block.components(separatedBy: "\n")
        let trailing = items.last == "" && items.count > 1
        if trailing { items.removeLast() }
        let already = items.allSatisfy { line in
            guard let item = listItem(line) else { return false }
            return item.marker.trimmingCharacters(in: .whitespaces).hasSuffix(".") == numbered
        }
        let changed = items.enumerated().map { index, line -> String in
            let rest = listItem(line)?.rest ?? line
            if already { return rest }
            return (numbered ? "\(index + 1). " : "- ") + rest
        }
        let replacement = changed.joined(separator: "\n") + (trailing ? "\n" : "")
        let result = string.replacingCharacters(in: lines, with: replacement)
        return (result, NSRange(location: lines.location, length: (replacement as NSString).length - (trailing ? 1 : 0)))
    }
}
