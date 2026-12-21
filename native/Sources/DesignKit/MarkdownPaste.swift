import Foundation

/// Formatted text from another app, as the editor's Markdown. A pasteboard's HTML
/// (`html`) or rich text (`MarkdownPaste.markdown(from:)` on the Mac) is read into
/// blocks of styled words and written back in the syntax `MarkdownText` draws:
/// headings, bold, italic, strikethrough, monostyled words, links, lists with their
/// nesting, checklists, block quotes and pictures. What the editor cannot hold
/// (fonts, colours, sizes, highlights, underline, rules) is left out; a code block
/// becomes monostyled lines and a table one line per row with tabs between cells.
public enum MarkdownPaste {
    /// Markdown for an HTML fragment as a browser, mail or office app copies it.
    /// `baseURL` resolves relative links; `pictures` keeps web pictures as
    /// `![words](address)`, otherwise they are left out.
    /// `plain` is the same copy as plain text, when the source gave one: it puts back
    /// the spaces some HTML writers (WebKit's) drop between an element and the words after it.
    public static func markdown(html: String, baseURL: URL? = nil, plain: String? = nil, pictures: Bool = false) -> String {
        var blocks = HTMLPasteReader.blocks(html, baseURL: baseURL, pictures: pictures)
        if let plain { blocks = spaced(blocks, like: plain) }
        return markdown(blocks)
    }

    /// Puts a space between two characters that touch in the blocks but have white space
    /// between them in the plain text of the same copy.
    static func spaced(_ blocks: [PasteBlock], like plain: String) -> [PasteBlock] {
        let reference = Array(plain)
        var cursor = 0
        func isSpace(_ character: Character) -> Bool { character.isWhitespace }
        func locate(_ character: Character) -> Int? {
            var at = cursor
            let limit = min(reference.count, cursor + 400)
            while at < limit { if reference[at] == character { return at }; at += 1 }
            return nil
        }
        var result = blocks
        for b in result.indices {
            var last: Int?
            var previousWasSpace = true
            func fix(_ runs: inout [PasteRun], code: Bool) {
                for r in runs.indices {
                    var rebuilt = ""
                    for character in runs[r].text {
                        if isSpace(character) {
                            previousWasSpace = true
                            rebuilt.append(character)
                            continue
                        }
                        if let found = locate(character) {
                            // Words left out between them (a footnote's number) may sit beside that space.
                            if !code, !previousWasSpace, let last, found > last + 1, found - last <= 16,
                               reference[(last + 1)..<found].contains(where: isSpace) {
                                rebuilt.append(" ")
                            }
                            last = found
                            cursor = found + 1
                        }
                        previousWasSpace = false
                        rebuilt.append(character)
                    }
                    runs[r].text = rebuilt
                }
            }
            let code = result[b].kind == .code
            if result[b].cells.isEmpty {
                fix(&result[b].runs, code: code)
            } else {
                for c in result[b].cells.indices {
                    previousWasSpace = true
                    fix(&result[b].cells[c], code: false)
                }
            }
        }
        return result
    }

    /// Fits pasted Markdown to where it lands in `text`. A paste of one line takes the
    /// style of the line it joins unless that line is empty; a paste of several lines
    /// starts on a line of its own and leaves the words after the caret on theirs, in
    /// their style. Inside a list, pasted items nest under the item the caret is in.
    /// Nil inside a link or a run of formatted words, where the paste is plain text.
    public static func fitted(_ markdown: String, into text: String, replacing range: NSRange) -> (text: String, caret: Int)? {
        let string = text as NSString
        let start = min(range.location, string.length), end = min(NSMaxRange(range), string.length)
        let line = string.lineRange(for: NSRange(location: start, length: 0))
        let lineText = string.substring(with: line).trimmingCharacters(in: .newlines)
        let endLine = string.lineRange(for: NSRange(location: end, length: 0))
        let endText = string.substring(with: endLine).trimmingCharacters(in: .newlines)
        let before = string.substring(with: NSRange(location: line.location, length: start - line.location))
        let afterEnd = min(endLine.location + (endText as NSString).length, string.length)
        let after = end <= afterEnd ? string.substring(with: NSRange(location: end, length: afterEnd - end)) : ""

        // A run's marks would end up inside one another; plain words keep it whole.
        let offset = start - line.location
        if MarkdownText.spans(lineText).contains(where: { span in
            guard let owner = span.owner else { return false }
            return offset > owner.location && offset < NSMaxRange(owner)
        }) { return nil }

        var lines = markdown.components(separatedBy: "\n")
        while lines.count > 1, lines.last?.trimmingCharacters(in: .whitespaces).isEmpty == true { lines.removeLast() }
        while lines.count > 1, lines.first?.trimmingCharacters(in: .whitespaces).isEmpty == true { lines.removeFirst() }
        let prefix = MarkdownText.linePrefix(lineText).length
        let marker = (lineText as NSString).substring(to: min(prefix, (lineText as NSString).length))
        let afterMarker = before == marker && prefix > 0
        let atStart = before.trimmingCharacters(in: .whitespaces).isEmpty
        let emptyLine = lineText.trimmingCharacters(in: .whitespaces).isEmpty || (prefix > 0 && (lineText as NSString).length == prefix)

        func stripped(_ line: String) -> String {
            let length = MarkdownText.linePrefix(line).length
            let words = (line as NSString).substring(from: length)
            return length > 0 ? words : line.trimmingCharacters(in: .whitespaces)
        }

        if lines.count == 1 {
            let single = lines[0]
            let keep = emptyLine && (atStart || afterMarker) && !(afterMarker && MarkdownText.linePrefix(single).length > 0)
            let placed = keep ? single : stripped(single)
            return (placed, (placed as NSString).length)
        }

        // Pasted items nest under the item the caret is in.
        if MarkdownText.listItem(lineText) != nil {
            let indent = String(lineText.prefix { $0 == " " || $0 == "\t" })
            if !indent.isEmpty {
                lines = lines.map { pasted in
                    MarkdownText.listItem(pasted) != nil || (pasted.first.map { $0 == " " || $0 == "\t" } ?? false) ? indent + pasted : pasted
                }
            }
        }
        var lead = ""
        if afterMarker {
            lines[0] = stripped(lines[0])
        } else if !atStart {
            lead = "\n"
        }
        let body = lead + lines.joined(separator: "\n")
        var tail = ""
        if !after.trimmingCharacters(in: .whitespaces).isEmpty {
            // The words after the caret keep their line's style; from the line's start they carry its marker already.
            tail = "\n" + (atStart && !afterMarker ? "" : continuation(marker))
        }
        return (body + tail, (body as NSString).length)
    }

    /// The marker the rest of a split line keeps: the next number or bullet of a list, an unticked box, a heading's own.
    private static func continuation(_ marker: String) -> String {
        marker.isEmpty || MarkdownText.listItem(marker + "x") == nil ? marker : MarkdownText.nextMarker(after: marker)
    }
}

// MARK: - Blocks

/// A stretch of words with one style, as the source drew it.
struct PasteRun: Equatable {
    var text: String
    var bold = false, italic = false, strike = false, code = false
    var link: String?
    /// The size the source gave, in points; nil when it said nothing.
    var size: Double?

    func sameStyle(_ other: PasteRun) -> Bool {
        bold == other.bold && italic == other.italic && strike == other.strike && code == other.code && link == other.link
    }
}

/// One line of the result: a paragraph, heading, list item, code line, picture or table row.
struct PasteBlock: Equatable {
    enum Kind: Equatable {
        case paragraph
        case heading(Int)
        case item(ordered: Bool, checked: Bool?)
        case code
        case picture(alt: String, address: String)
        case row(header: Bool)
    }
    var kind: Kind
    var runs: [PasteRun] = []
    /// List levels: an item's depth, or how deep a paragraph or code line sits inside an item.
    var indent = 0
    var quote = false
    /// Code lines and table rows of one block share it, so no empty line parts them.
    var group = 0
    var cells: [[PasteRun]] = []

    var text: String { runs.map(\.text).joined() }
    var isListy: Bool {
        if case .item = kind { return true }
        return indent > 0
    }
}

extension MarkdownPaste {
    /// The Markdown for read blocks: sizes become headings, all-monostyled paragraphs code.
    static func markdown(_ read: [PasteBlock]) -> String {
        let blocks = refined(read)
        var lines: [String] = []
        var previous: PasteBlock?
        var numbers: [Int] = []
        for block in blocks {
            if case .item(let ordered, let checked) = block.kind {
                if numbers.count <= block.indent { numbers += Array(repeating: 0, count: block.indent + 1 - numbers.count) }
                numbers = Array(numbers.prefix(block.indent + 1))
                numbers[block.indent] = ordered && checked == nil ? numbers[block.indent] + 1 : 0
            } else if !block.isListy {
                numbers = []
            }
            let rendered = render(block, number: numbers.indices.contains(block.indent) ? numbers[block.indent] : 1)
            guard !rendered.isEmpty else { continue }
            if let previous, !tight(previous, block) { lines.append("") }
            lines += rendered
            previous = block
        }
        var result: [String] = []
        for line in lines.map(trimmedRight) {
            if line.isEmpty, result.last?.isEmpty ?? true { continue }
            result.append(line)
        }
        while result.last?.isEmpty == true { result.removeLast() }
        return result.joined(separator: "\n")
    }

    private static func trimmedRight(_ line: String) -> String {
        var line = line
        while let last = line.last, last == " " || last == "\t" { line.removeLast() }
        return line
    }

    /// No empty line between the items of a list, the lines of one code block or table, quote lines, or after a heading.
    private static func tight(_ a: PasteBlock, _ b: PasteBlock) -> Bool {
        if case .heading = a.kind { return true }
        if a.isListy && b.isListy { return true }
        if a.quote && b.quote { return true }
        switch (a.kind, b.kind) {
        case (.code, .code), (.row, .row): return a.group == b.group
        default: return false
        }
    }

    private static func render(_ block: PasteBlock, number: Int) -> [String] {
        let lead = (block.quote ? "> " : "") + String(repeating: MarkdownText.listIndent, count: block.indent)
        switch block.kind {
        case .paragraph:
            return inline(block.runs).components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.map { lead + $0 }
        case .heading(let level):
            let words = inline(block.runs.map { var run = $0; run.bold = false; return run }).replacingOccurrences(of: "\n", with: " ")
            guard !words.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
            return [(block.quote ? "> " : String(repeating: "#", count: level) + " ") + words.trimmingCharacters(in: .whitespaces)]
        case .item(let ordered, let checked):
            let words = inline(block.runs).replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
            guard !words.isEmpty else { return [] }
            let marker = checked.map { $0 ? "- [x] " : "- [ ] " } ?? (ordered ? "\(max(number, 1)). " : "- ")
            return [lead + marker + words]
        case .code:
            let line = trimmedRight(block.text)
            if line.trimmingCharacters(in: .whitespaces).isEmpty { return [""] }
            // A line holding a backtick cannot be monostyled; it stays plain words.
            return [lead + (line.contains("`") ? line : "`" + line + "`")]
        case .picture(let alt, let address):
            return [lead + MarkdownText.picture(alt: alt, address: address)]
        case .row(let header):
            let cells = block.cells.map { cell -> String in
                let runs = header ? cell.map { var run = $0; run.bold = !run.code; return run } : cell
                return inline(runs).replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\t", with: " ")
                    .trimmingCharacters(in: .whitespaces)
            }
            guard cells.contains(where: { !$0.isEmpty }) else { return [] }
            return [lead + cells.joined(separator: "\t")]
        }
    }

    /// Sizes become headings, paragraphs that are all monostyled become code lines, and
    /// an item that starts with a box ("[ ] ", "☐ ") becomes a checklist item.
    static func refined(_ blocks: [PasteBlock]) -> [PasteBlock] {
        var tally: [Double: Int] = [:]
        for block in blocks {
            switch block.kind {
            case .paragraph, .item:
                for run in block.runs where !run.code {
                    if let size = run.size { tally[size, default: 0] += run.text.filter { !$0.isWhitespace }.count }
                }
            default: break
            }
        }
        let body = tally.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
        var result: [PasteBlock] = []
        var nextGroup = (blocks.map(\.group).max() ?? 0) + 1
        for var block in blocks {
            let words = block.runs.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            if block.kind == .paragraph, !words.isEmpty, words.allSatisfy(\.code) {
                let group: Int
                if let last = result.last, last.kind == .code, last.indent == block.indent, last.quote == block.quote { group = last.group } else {
                    group = nextGroup; nextGroup += 1
                }
                for line in block.text.components(separatedBy: "\n") {
                    result.append(PasteBlock(kind: .code, runs: [PasteRun(text: line)], indent: block.indent, quote: block.quote, group: group))
                }
                continue
            }
            if block.kind == .paragraph, block.indent == 0, !block.quote, let body, body > 0, !words.isEmpty,
               words.allSatisfy({ $0.size != nil }), !block.text.contains("\n") {
                let smallest = words.compactMap(\.size).min() ?? body
                let ratio = smallest / body
                let count = block.text.trimmingCharacters(in: .whitespaces).count
                if ratio >= 1.15, count <= 150, ratio >= 1.3 || words.allSatisfy(\.bold) {
                    block.kind = .heading(ratio >= 1.7 ? 1 : ratio >= 1.3 ? 2 : 3)
                }
            }
            if case .item(let ordered, nil) = block.kind, let box = leadingBox(block) {
                block.kind = .item(ordered: ordered, checked: box.checked)
                block.runs = box.runs
            } else if block.kind == .paragraph, let box = leadingBox(block), box.glyph {
                block.kind = .item(ordered: false, checked: box.checked)
                block.runs = box.runs
            }
            result.append(block)
        }
        return result
    }

    /// "[ ] ", "[x] ", "☐ ", "☑ " at the start of an item; `glyph` when it was a drawn box.
    private static func leadingBox(_ block: PasteBlock) -> (checked: Bool, runs: [PasteRun], glyph: Bool)? {
        let text = block.text
        let trimmed = text.drop { $0 == " " }
        let boxes: [(String, Bool, Bool)] = [("[ ] ", false, false), ("[x] ", true, false), ("[X] ", true, false),
                                             ("☐ ", false, true), ("☑ ", true, true), ("☒ ", true, true), ("✅ ", true, true)]
        guard let (box, checked, glyph) = boxes.first(where: { trimmed.hasPrefix($0.0) }) else { return nil }
        var drop = text.count - trimmed.count + box.count
        var runs = block.runs
        while drop > 0, !runs.isEmpty {
            let count = runs[0].text.count
            if count <= drop { drop -= count; runs.removeFirst() } else { runs[0].text = String(runs[0].text.dropFirst(drop)); drop = 0 }
        }
        return (checked, runs, glyph)
    }

    // MARK: Words

    /// The editor's inline syntax for styled runs. Marks never sit beside a space,
    /// italic is left out where its mark would touch a letter (it would not draw),
    /// and a link's words lose their brackets.
    static func inline(_ source: [PasteRun]) -> String {
        // One run per style; a link's words lose their brackets.
        var runs: [PasteRun] = []
        for var run in source where !run.text.isEmpty {
            if run.link != nil { run.text = run.text.replacingOccurrences(of: "[", with: "").replacingOccurrences(of: "]", with: "") }
            if let last = runs.last, last.sameStyle(run) { runs[runs.count - 1].text += run.text } else if !run.text.isEmpty { runs.append(run) }
        }
        func blank(_ run: PasteRun) -> Bool { run.text.allSatisfy(\.isWhitespace) }
        // Italic whose mark would touch a letter outside it does not draw: leave it out.
        var index = 0
        while index < runs.count {
            guard runs[index].italic, !blank(runs[index]) else { index += 1; continue }
            var end = index
            while end + 1 < runs.count, runs[end + 1].italic || blank(runs[end + 1]) { end += 1 }
            while end > index, blank(runs[end]) { end -= 1 }
            let first = runs[index].text.first!, last = runs[end].text.last!
            let before = first.isWhitespace ? nil : (index > 0 ? runs[index - 1].text.last : nil)
            let after = last.isWhitespace ? nil : (end + 1 < runs.count ? runs[end + 1].text.first : nil)
            if before.map(isWordCharacter) == true || after.map(isWordCharacter) == true {
                for spot in index...end { runs[spot].italic = false }
            }
            index = end + 1
        }

        enum Mark: Equatable {
            case link(String), strike, bold, italic(String)
            func same(_ other: Mark) -> Bool {
                if case .italic = self, case .italic = other { return true }
                return self == other
            }
        }
        func marks(_ position: Int) -> [Mark] {
            let run = runs[position]
            var found: [Mark] = []
            if let link = run.link.flatMap(linkAddress) { found.append(.link(link)) }
            guard !run.code else { return found }
            if run.strike { found.append(.strike) }
            if run.bold { found.append(.bold) }
            if run.italic {
                // Beside a bold mark "*" would merge with it; "_" stays apart.
                let nearBold = run.bold || (position > 0 && runs[position - 1].bold) || (position + 1 < runs.count && runs[position + 1].bold)
                found.append(.italic(nearBold ? "_" : "*"))
            }
            return found
        }
        let wantedAt = runs.indices.map(marks)
        /// How many runs from `position` keep `mark`: the longer stretch opens first, outside the shorter.
        func reach(_ mark: Mark, from position: Int) -> Int {
            var end = position
            while end < runs.count, blank(runs[end]) || wantedAt[end].contains(where: { $0.same(mark) }) { end += 1 }
            return end - position
        }
        var out = ""
        var open: [Mark] = []
        func closer(_ mark: Mark) -> String {
            switch mark {
            case .link(let address): "](" + address + ")"
            case .strike: "~~"
            case .bold: "**"
            case .italic(let sign): sign
            }
        }
        /// Closes marks before the spaces that end the words, never after them.
        func close(down to: Int) {
            guard open.count > to else { return }
            var spaces = ""
            while let end = out.last, end.isWhitespace { spaces.insert(out.removeLast(), at: spaces.startIndex) }
            for mark in open[to...].reversed() { out += closer(mark) }
            open.removeLast(open.count - to)
            out += spaces
        }
        for (position, run) in runs.enumerated() {
            let wanted = wantedAt[position]
            // Open marks stay while every mark under them is still wanted.
            var kept = 0
            while kept < open.count, wanted.contains(where: { $0.same(open[kept]) }) { kept += 1 }
            if blank(run) {
                // Spaces open nothing; they stay inside the marks both sides share.
                if kept < open.count, position + 1 < runs.count, !blank(runs[position + 1]) {
                    out += run.text
                    continue
                }
                close(down: kept)
                out += run.text
                continue
            }
            close(down: kept)
            let leading = String(run.text.prefix { $0.isWhitespace })
            let trailing = String(run.text.reversed().prefix { $0.isWhitespace }.reversed())
            let core = String(run.text.dropFirst(leading.count).dropLast(trailing.count))
            out += leading
            let opening = wanted.filter { mark in !open.contains { $0.same(mark) } }
                .sorted { reach($0, from: position) > reach($1, from: position) }
            for mark in opening {
                switch mark {
                case .link: out += "["
                case .strike: out += "~~"
                case .bold: out += "**"
                case .italic(let sign): out += sign
                }
                open.append(mark)
            }
            if run.code, !core.contains("`"), !core.contains("\n") {
                out += "`" + core + "`"
            } else {
                out += core
            }
            out += trailing
        }
        close(down: 0)
        return out
    }

    private static func isWordCharacter(_ character: Character) -> Bool { character.isLetter || character.isNumber || character == "_" }

    /// An address as a link can carry it: no spaces or parentheses, and only schemes a click can open.
    static func linkAddress(_ address: String) -> String? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let scheme = trimmed.range(of: ":").map({ trimmed[..<$0.lowerBound].lowercased() }),
              ["http", "https", "mailto", "tel", "ftp", MarkdownText.mentionScheme].contains(scheme) else { return nil }
        return trimmed.replacingOccurrences(of: " ", with: "%20").replacingOccurrences(of: "(", with: "%28")
            .replacingOccurrences(of: ")", with: "%29").replacingOccurrences(of: "\n", with: "")
    }

    /// Text as the editor keeps it: no-break and odd spaces as spaces, invisible characters gone.
    static func cleaned(_ text: String) -> String {
        var result = ""
        result.unicodeScalars.reserveCapacity(text.unicodeScalars.count)
        var lastWasCR = false
        for scalar in text.unicodeScalars {
            defer { lastWasCR = scalar == "\r" }
            switch scalar.value {
            case 0x0D: result.unicodeScalars.append("\n")
            case 0x0A: if !lastWasCR { result.unicodeScalars.append("\n") }
            case 0x2028, 0x2029: result.unicodeScalars.append("\n")
            case 0xA0, 0x2000...0x200A, 0x202F, 0x205F, 0x3000: result.unicodeScalars.append(" ")
            case 0x200B, 0xFEFF, 0x00AD, 0xFFFC, 0x2060: break
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    /// A block's words with spaces collapsed, hard line breaks kept and the ends trimmed.
    static func normalized(_ runs: [PasteRun]) -> [PasteRun] {
        // A line that is all monostyled is code: its spaces are its indentation.
        let words = runs.filter { !$0.text.allSatisfy(\.isWhitespace) }
        if !words.isEmpty, words.allSatisfy(\.code) {
            var kept = runs.map { run -> PasteRun in var run = run; run.text = cleaned(run.text).replacingOccurrences(of: "\t", with: "    "); return run }
            while let last = kept.last, last.text.allSatisfy({ $0 == "\n" || $0 == " " }) { kept.removeLast() }
            while kept.last?.text.last == "\n" { kept[kept.count - 1].text.removeLast() }
            return kept
        }
        var result: [PasteRun] = []
        var last: Character? = "\n"
        for var run in runs {
            let text = cleaned(run.text)
            var kept = ""
            for character in text {
                if character == "\n" {
                    // A break takes the spaces before it with it.
                    while kept.last == " " { kept.removeLast() }
                    if kept.isEmpty, var previous = result.popLast() {
                        while previous.text.last == " " { previous.text.removeLast() }
                        if !previous.text.isEmpty { result.append(previous) }
                    }
                    kept.append("\n"); last = "\n"
                } else if character == " " || character == "\t" {
                    if last != " " && last != "\n" { kept.append(" "); last = " " }
                } else {
                    kept.append(character); last = character
                }
            }
            run.text = kept
            if !kept.isEmpty { result.append(run) }
        }
        while var final = result.popLast() {
            while let end = final.text.last, end == " " || end == "\n" { final.text.removeLast() }
            if !final.text.isEmpty { result.append(final); break }
        }
        while var first = result.first {
            while let start = first.text.first, start == " " || start == "\n" { first.text.removeFirst() }
            if first.text.isEmpty { result.removeFirst() } else { result[0] = first; break }
        }
        return result
    }
}
