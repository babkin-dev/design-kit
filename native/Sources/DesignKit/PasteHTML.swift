import Foundation

/// An element or text of pasted HTML.
final class HTMLNode {
    let name: String
    var attributes: [String: String]
    var children: [HTMLNode] = []
    var text = ""
    init(_ name: String, _ attributes: [String: String] = [:]) { self.name = name; self.attributes = attributes }

    /// All the words under this node.
    var allText: String { name == "#text" ? text : children.map(\.allText).joined() }
}

/// A forgiving HTML reader: enough of the HTML parsing rules (implied end tags,
/// void elements, raw text, entities) for what browsers, mail and office apps put
/// on a pasteboard. It never fails; what it cannot read stays text.
enum HTMLTree {
    private static let void: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"]
    private static let rawText: Set<String> = ["script", "style", "textarea", "title", "xmp", "iframe", "noembed", "noframes", "noscript"]
    private static let closesParagraph: Set<String> = [
        "address", "article", "aside", "blockquote", "center", "details", "dialog", "dir", "div", "dl", "dd", "dt", "fieldset",
        "figcaption", "figure", "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hgroup", "hr", "li", "main",
        "menu", "nav", "ol", "p", "pre", "section", "summary", "table", "ul",
    ]
    private static let paragraphScope: Set<String> = ["table", "td", "th", "caption", "button", "html", "template", "#root"]
    static let marker = "#marker"

    static func parse(_ html: String) -> HTMLNode {
        let bytes = Array(html.utf8)
        let count = bytes.count
        let root = HTMLNode("#root")
        var stack = [root]
        var index = 0
        var textStart = 0

        func appendText(_ end: Int) {
            guard end > textStart else { return }
            let raw = String(decoding: bytes[textStart..<end], as: UTF8.self)
            let text = decodeEntities(raw)
            let parent = stack[stack.count - 1]
            if let last = parent.children.last, last.name == "#text" { last.text += text } else {
                let node = HTMLNode("#text")
                node.text = text
                parent.children.append(node)
            }
        }
        func find(_ needle: [UInt8], from start: Int, caseInsensitive: Bool = false) -> Int? {
            guard !needle.isEmpty, count >= needle.count else { return nil }
            var at = start
            while at <= count - needle.count {
                var matched = true
                for offset in 0..<needle.count {
                    var byte = bytes[at + offset]
                    if caseInsensitive, byte >= 65, byte <= 90 { byte += 32 }
                    if byte != needle[offset] { matched = false; break }
                }
                if matched { return at }
                at += 1
            }
            return nil
        }
        func isLetter(_ byte: UInt8) -> Bool { (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122) }
        func isSpace(_ byte: UInt8) -> Bool { byte == 32 || byte == 9 || byte == 10 || byte == 13 || byte == 12 }
        func isNameByte(_ byte: UInt8) -> Bool { isLetter(byte) || (byte >= 48 && byte <= 57) || byte == 45 || byte == 58 || byte == 95 }
        /// Pops up to and including the nearest `targets` element, unless a `boundary` comes first.
        func close(_ targets: Set<String>, within boundary: Set<String>) {
            var at = stack.count - 1
            while at > 0 {
                let name = stack[at].name
                if targets.contains(name) { stack.removeLast(stack.count - at); return }
                if boundary.contains(name) { return }
                at -= 1
            }
        }

        while index < count {
            guard bytes[index] == 60 /* < */, index + 1 < count else { index += 1; continue }
            let next = bytes[index + 1]
            if next == 33 /* ! */ {
                appendText(index)
                if find(Array("<!--".utf8), from: index) == index {
                    index = (find(Array("-->".utf8), from: index + 4) ?? count - 3) + 3
                } else if find(Array("<![".utf8), from: index) == index {
                    // Word's downlevel-revealed conditionals: "<![if !supportLists]>·<![endif]>" holds a list's drawn marker.
                    let end = find(Array("]>".utf8), from: index + 3) ?? count - 2
                    let inner = String(decoding: bytes[(index + 3)..<max(end, index + 3)], as: UTF8.self).lowercased()
                    if inner.hasPrefix("if"), inner.contains("supportlists") {
                        let node = HTMLNode(marker)
                        stack[stack.count - 1].children.append(node)
                        stack.append(node)
                    } else if inner.hasPrefix("endif"), stack.last?.name == marker {
                        stack.removeLast()
                    } else if inner.hasPrefix("cdata[") {
                        let close = find(Array("]]>".utf8), from: index) ?? count - 3
                        index = close + 3; textStart = index; continue
                    }
                    index = end + 2
                } else {
                    index = (find([62], from: index) ?? count - 1) + 1
                }
                textStart = index
                continue
            }
            if next == 63 /* ? */ {
                appendText(index)
                index = (find([62], from: index) ?? count - 1) + 1
                textStart = index
                continue
            }
            let closing = next == 47 /* / */
            let nameStart = index + (closing ? 2 : 1)
            guard nameStart < count, isLetter(bytes[nameStart]) else { index += 1; continue }
            appendText(index)
            var at = nameStart
            while at < count, isNameByte(bytes[at]) { at += 1 }
            let name = String(decoding: bytes[nameStart..<at], as: UTF8.self).lowercased()
            // Attributes, up to the tag's end.
            var attributes: [String: String] = [:]
            var selfClosing = false
            while at < count, bytes[at] != 62 {
                if isSpace(bytes[at]) { at += 1; continue }
                if bytes[at] == 47 { selfClosing = true; at += 1; continue }
                selfClosing = false
                let keyStart = at
                while at < count, !isSpace(bytes[at]), bytes[at] != 61, bytes[at] != 62, !(bytes[at] == 47 && at + 1 < count && bytes[at + 1] == 62) { at += 1 }
                let key = String(decoding: bytes[keyStart..<at], as: UTF8.self).lowercased()
                while at < count, isSpace(bytes[at]) { at += 1 }
                var value = ""
                if at < count, bytes[at] == 61 {
                    at += 1
                    while at < count, isSpace(bytes[at]) { at += 1 }
                    if at < count, bytes[at] == 34 || bytes[at] == 39 {
                        let quote = bytes[at]
                        let valueStart = at + 1
                        at = valueStart
                        while at < count, bytes[at] != quote { at += 1 }
                        value = String(decoding: bytes[valueStart..<min(at, count)], as: UTF8.self)
                        at += 1
                    } else {
                        let valueStart = at
                        while at < count, !isSpace(bytes[at]), bytes[at] != 62 { at += 1 }
                        value = String(decoding: bytes[valueStart..<at], as: UTF8.self)
                    }
                }
                if !key.isEmpty, attributes[key] == nil { attributes[key] = decodeEntities(value) }
            }
            index = min(at + 1, count)
            textStart = index

            if closing {
                if name == "br" {
                    stack[stack.count - 1].children.append(HTMLNode("br"))
                } else if let found = stack.lastIndex(where: { $0.name == name }), found > 0 {
                    stack.removeLast(stack.count - found)
                }
                continue
            }
            switch name {
            case "li": close(["li"], within: ["ul", "ol", "menu", "table", "td", "th"])
            case "dt", "dd": close(["dt", "dd"], within: ["dl", "table"])
            case "tr": close(["tr"], within: ["table"])
            case "td", "th": close(["td", "th"], within: ["tr", "table"])
            case "thead", "tbody", "tfoot": close(["thead", "tbody", "tfoot"], within: ["table"])
            default: break
            }
            if closesParagraph.contains(name) { close(["p"], within: paragraphScope) }
            if name.count == 2, name.hasPrefix("h"), let top = stack.last?.name, top.count == 2, top.hasPrefix("h"), top != "hr" { stack.removeLast() }
            let node = HTMLNode(name, attributes)
            stack[stack.count - 1].children.append(node)
            if rawText.contains(name), !selfClosing {
                // Script, style and the like: their contents are never words.
                let end = find(Array(("</" + name).utf8), from: index, caseInsensitive: true) ?? count
                index = min((find([62], from: end) ?? count - 1) + 1, count)
                textStart = index
                continue
            }
            if !void.contains(name), !selfClosing { stack.append(node) }
        }
        appendText(count)
        return root
    }

    private static let entities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}", "ensp": "\u{2002}", "emsp": "\u{2003}",
        "thinsp": "\u{2009}", "zwnj": "\u{200C}", "zwj": "\u{200D}", "shy": "\u{AD}", "mdash": "—", "ndash": "–", "hellip": "…",
        "lsquo": "‘", "rsquo": "’", "sbquo": "‚", "ldquo": "“", "rdquo": "”", "bdquo": "„", "laquo": "«", "raquo": "»",
        "lsaquo": "‹", "rsaquo": "›", "bull": "•", "middot": "·", "copy": "©", "reg": "®", "trade": "™", "deg": "°",
        "plusmn": "±", "times": "×", "divide": "÷", "minus": "−", "frac12": "½", "frac14": "¼", "frac34": "¾", "sup2": "²",
        "sup3": "³", "micro": "µ", "para": "¶", "sect": "§", "euro": "€", "pound": "£", "yen": "¥", "cent": "¢",
        "larr": "←", "rarr": "→", "uarr": "↑", "darr": "↓", "harr": "↔", "rArr": "⇒", "lArr": "⇐", "hArr": "⇔",
        "le": "≤", "ge": "≥", "ne": "≠", "asymp": "≈", "infin": "∞", "check": "✓", "dagger": "†", "Dagger": "‡",
        "prime": "′", "Prime": "″", "iexcl": "¡", "iquest": "¿", "szlig": "ß", "eacute": "é", "egrave": "è", "ecirc": "ê",
        "aacute": "á", "agrave": "à", "acirc": "â", "auml": "ä", "ouml": "ö", "uuml": "ü", "Auml": "Ä", "Ouml": "Ö",
        "Uuml": "Ü", "ccedil": "ç", "ntilde": "ñ", "oacute": "ó", "uacute": "ú", "iacute": "í", "aring": "å", "oslash": "ø",
        "aelig": "æ", "tab": "\t", "newline": "\n", "hearts": "♥", "star": "☆", "starf": "★",
    ]

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var rest = Substring(text)
        while let amp = rest.firstIndex(of: "&") {
            result += rest[..<amp]
            let after = rest[rest.index(after: amp)...]
            if let semicolon = after.prefix(32).firstIndex(of: ";") {
                let name = String(after[..<semicolon])
                var decoded: String?
                if name.hasPrefix("#x") || name.hasPrefix("#X") {
                    decoded = UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
                } else if name.hasPrefix("#") {
                    decoded = UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
                } else {
                    decoded = entities[name]
                }
                if let decoded {
                    result += decoded
                    rest = after[after.index(after: semicolon)...]
                    continue
                }
            } else if after.hasPrefix("nbsp") {
                result += "\u{A0}"; rest = after.dropFirst(4); continue
            } else if after.hasPrefix("amp") {
                result += "&"; rest = after.dropFirst(3); continue
            }
            result += "&"
            rest = after
        }
        result += rest
        return result
    }
}

/// Reads HTML into blocks: semantic elements first (headings, lists, quotes, code,
/// tables), then inline styles for what pages and office apps draw with CSS
/// (Google Docs' bold spans, a code editor's monospaced lines, sizes).
struct HTMLPasteReader {
    struct Style {
        var bold = false, italic = false, strike = false, code = false
        var link: String?
        var size: Double?
        var preserve = false
        var hidden = false
    }
    private struct Item { var depth: Int; var ordered: Bool; var checked: Bool?; var written = false }
    private struct List { var ordered: Bool; var extra: Int }

    let baseURL: URL?
    let pictures: Bool
    private(set) var blocks: [PasteBlock] = []
    private var runs: [PasteRun] = []
    private var heading: Int?
    private var quote = 0
    private var lists: [List] = []
    private var items: [Item] = []
    private var codeGroup: Int?
    private var nextGroup = 1

    static func blocks(_ html: String, baseURL: URL?, pictures: Bool) -> [PasteBlock] {
        let root = HTMLTree.parse(html)
        var reader = HTMLPasteReader(baseURL: baseURL ?? Self.base(in: root), pictures: pictures)
        reader.walk(root, Style())
        reader.flush()
        return reader.blocks
    }

    private static func base(in root: HTMLNode) -> URL? {
        var queue = [root]
        while !queue.isEmpty {
            let node = queue.removeFirst()
            if node.name == "base", let href = node.attributes["href"], let url = URL(string: href) { return url }
            if node.name == "body" { return nil }
            queue += node.children
        }
        return nil
    }

    private static let skipped: Set<String> = [
        "head", "script", "style", "noscript", "template", "title", "meta", "link", "button", "select", "textarea", "svg",
        "canvas", "iframe", "object", "embed", "audio", "video", "map", "rt", "rp", "math", "datalist", HTMLTree.marker,
    ]
    private static let blockElements: Set<String> = [
        "address", "article", "aside", "body", "center", "dd", "details", "dialog", "div", "dl", "dt", "fieldset", "figcaption",
        "figure", "footer", "form", "header", "hgroup", "html", "legend", "main", "nav", "p", "section", "summary", "caption",
        "tbody", "thead", "tfoot", "tr", "td", "th", "table", "center", "listing", "output", "frameset", "frame",
    ]

    private var indent: Int { items.last.map { $0.depth + 1 } ?? 0 }
    private var inCode: Bool { codeGroup != nil }

    // MARK: Blocks

    /// Ends the block being read and keeps it if it holds words.
    mutating func flush() {
        let pending = runs
        runs = []
        guard !pending.isEmpty else { return }
        if let codeGroup {
            var text = MarkdownPaste.cleaned(pending.map(\.text).joined())
            if text.hasSuffix("\n") { text.removeLast() }
            guard !text.isEmpty || pending.contains(where: { $0.text.contains("\n") }) else { return }
            for line in text.components(separatedBy: "\n") {
                blocks.append(PasteBlock(kind: .code, runs: [PasteRun(text: line.replacingOccurrences(of: "\u{A0}", with: " "))],
                                         indent: indent, quote: quote > 0, group: codeGroup))
            }
            return
        }
        let words = MarkdownPaste.normalized(pending)
        guard words.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { return }
        if let last = items.indices.last, !items[last].written {
            items[last].written = true
            let item = items[last]
            blocks.append(PasteBlock(kind: .item(ordered: item.ordered, checked: item.checked), runs: words, indent: item.depth, quote: quote > 0))
        } else if let heading, items.isEmpty, quote == 0 {
            blocks.append(PasteBlock(kind: .heading(heading), runs: words))
        } else {
            blocks.append(PasteBlock(kind: .paragraph, runs: words, indent: indent, quote: quote > 0))
        }
    }

    private mutating func block(_ node: HTMLNode, _ style: Style) {
        flush()
        walkChildren(node, style)
        flush()
    }

    // MARK: Walking

    mutating func walk(_ node: HTMLNode, _ style: Style) {
        walkChildren(node, style)
    }

    private mutating func walkChildren(_ node: HTMLNode, _ style: Style) {
        for child in node.children { visit(child, style) }
    }

    private mutating func visit(_ node: HTMLNode, _ inherited: Style) {
        if node.name == "#text" {
            guard !inherited.hidden else { return }
            var text = node.text
            if !(inherited.preserve || inCode) {
                text = Self.collapsed(text)
            }
            guard !text.isEmpty else { return }
            runs.append(PasteRun(text: text, bold: inherited.bold, italic: inherited.italic, strike: inherited.strike,
                                 code: inherited.code, link: inherited.link, size: inherited.size))
            return
        }
        let name = node.name
        if Self.skipped.contains(name) || node.attributes["hidden"] != nil || node.attributes["aria-hidden"] == "true" { return }
        let css = Self.declarations(node.attributes["style"])
        if css["mso-list"] == "ignore" { return }
        var style = Self.style(for: node, css: css, inherited: inherited)
        if style.hidden { return }

        switch name {
        case "br":
            if node.attributes["class"]?.contains("Apple-interchange-newline") == true { return }
            runs.append(PasteRun(text: "\n", bold: style.bold, italic: style.italic, strike: style.strike, code: style.code, link: style.link, size: style.size))
        case "hr":
            flush()
        case "img":
            image(node, style)
        case "input":
            if node.attributes["type"]?.lowercased() == "checkbox", let last = items.indices.last, !items[last].written {
                items[last].checked = node.attributes["checked"] != nil
            }
        case "a":
            if let href = node.attributes["href"], let address = resolved(href) { style.link = address }
            walkChildren(node, style)
        case "sup" where isFootnote(node):
            // A footnote's number links within its page, which a note does not have.
            return
        case "ul", "ol", "menu", "dir":
            flush()
            let type = css["list-style-type"] ?? node.attributes["type"]
            let ordered = type.map(Self.ordered) ?? (name == "ol")
            let extra = node.attributes["data-indent"].flatMap(Int.init) ?? 0
            lists.append(List(ordered: ordered, extra: extra))
            walkChildren(node, style)
            flush()
            lists.removeLast()
        case "li":
            flush()
            let level = (node.attributes["aria-level"] ?? node.attributes["data-aria-level"]).flatMap(Int.init)
            let depth = level.map { max($0 - 1, 0) } ?? max(lists.count - 1, 0) + (lists.last?.extra ?? 0)
            let type = css["list-style-type"]
            let ordered = type.map(Self.ordered) ?? lists.last?.ordered ?? false
            var checked: Bool?
            if node.attributes["role"] == "checkbox" || node.attributes["aria-checked"] != nil {
                checked = node.attributes["aria-checked"] == "true"
            }
            items.append(Item(depth: depth, ordered: ordered, checked: checked))
            walkChildren(node, style)
            flush()
            items.removeLast()
        case "blockquote":
            flush()
            quote += 1
            walkChildren(node, style)
            flush()
            quote -= 1
        case "pre", "listing", "plaintext", "xmp":
            codeBlock(node, style)
        case "h1", "h2", "h3", "h4", "h5", "h6":
            flush()
            let level = Int(name.dropFirst()) ?? 3
            let previous = heading
            heading = min(level, 3)
            walkChildren(node, style)
            flush()
            heading = previous
        case "table":
            if let ordered = Self.bulletTable(node) { bulletList(node, ordered: ordered, style) } else if Self.isDataTable(node) { table(node, style) } else { block(node, style) }
        default:
            if let list = css["mso-list"], let level = Self.msoLevel(list) {
                // Word's list paragraphs: the drawn marker sits in a conditional the tree keeps apart.
                flush()
                let marker = Self.firstMarker(in: node)?.allText.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                items.append(Item(depth: level - 1, ordered: marker.range(of: #"^[0-9A-Za-z]{1,5}[.)]"#, options: .regularExpression) != nil, checked: nil))
                walkChildren(node, style)
                flush()
                items.removeLast()
            } else if Self.blockElements.contains(name) {
                if Self.isMonospaced(css["font-family"]), css["white-space"].map({ $0.hasPrefix("pre") || $0 == "break-spaces" }) == true {
                    // A code editor's copy: one monospaced block with a line per element.
                    codeBlock(node, style)
                } else {
                    block(node, style)
                }
            } else {
                walkChildren(node, style)
            }
        }
    }

    private mutating func codeBlock(_ node: HTMLNode, _ style: Style) {
        flush()
        let previous = codeGroup
        if codeGroup == nil { codeGroup = nextGroup; nextGroup += 1 }
        var inner = style
        inner.preserve = true
        // The first line break straight after <pre> is not part of its text.
        if node.name == "pre", let first = node.children.first, first.name == "#text", first.text.hasPrefix("\n") {
            first.text.removeFirst()
        }
        // A chat app's code block carries its language and a Copy button inside <pre>; the code is in <code>.
        let codes = node.name == "pre" ? Self.descendants(of: node, named: "code") : []
        if codes.isEmpty { walkChildren(node, inner) } else { for code in codes { walkChildren(code, inner) } }
        flush()
        codeGroup = previous
    }

    /// The outermost elements called `name` under a node, in order.
    private static func descendants(of node: HTMLNode, named name: String) -> [HTMLNode] {
        node.children.flatMap { $0.name == name ? [$0] : descendants(of: $0, named: name) }
    }

    private mutating func image(_ node: HTMLNode, _ style: Style) {
        let alt = MarkdownPaste.cleaned(node.attributes["alt"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let css = Self.declarations(node.attributes["style"])
        let width = Self.pixels(node.attributes["width"] ?? css["width"])
        let height = Self.pixels(node.attributes["height"] ?? css["height"])
        // Spacers and tracking pixels.
        if let width, width <= 2 { return }
        if let height, height <= 2 { return }
        // An emoji drawn as a picture reads as its own words (":tada:", "🎉"); other small pictures are icons.
        let emoji = node.attributes["class"]?.lowercased().contains("emoji") == true || (alt.hasPrefix(":") && alt.hasSuffix(":") && alt.count > 2)
            || (alt.count <= 2 && alt.unicodeScalars.contains { $0.properties.isEmojiPresentation })
        let small = (width.map { $0 <= 48 } ?? false) || (height.map { $0 <= 48 } ?? false)
        if emoji || small {
            if emoji, !alt.isEmpty { runs.append(PasteRun(text: alt, bold: style.bold, italic: style.italic, strike: style.strike, link: style.link, size: style.size)) }
            return
        }
        guard pictures, let source = node.attributes["src"], let address = resolved(source),
              address.hasPrefix("https://") || address.hasPrefix("http://") else { return }
        flush()
        blocks.append(PasteBlock(kind: .picture(alt: alt, address: address), indent: indent, quote: quote > 0))
    }

    private mutating func table(_ node: HTMLNode, _ style: Style) {
        flush()
        let group = nextGroup
        nextGroup += 1
        if let caption = node.children.first(where: { $0.name == "caption" }) { block(caption, style) }
        for (row, inHead) in Self.rows(of: node) {
            let cells = row.children.filter { $0.name == "td" || $0.name == "th" }
            guard !cells.isEmpty else { continue }
            let header = inHead || cells.allSatisfy { $0.name == "th" }
            var collected: [[PasteRun]] = []
            for cell in cells {
                var reader = HTMLPasteReader(baseURL: baseURL, pictures: false)
                reader.walk(cell, Self.style(for: cell, css: Self.declarations(cell.attributes["style"]), inherited: style))
                reader.flush()
                // A cell is one line: its paragraphs and items run together.
                var words: [PasteRun] = []
                for found in reader.blocks {
                    if !words.isEmpty { words.append(PasteRun(text: " ")) }
                    words += found.cells.isEmpty ? found.runs : found.cells.flatMap { $0 }
                }
                collected.append(MarkdownPaste.normalized(words.map { var run = $0; run.text = run.text.replacingOccurrences(of: "\n", with: " "); return run }))
            }
            blocks.append(PasteBlock(kind: .row(header: header), indent: indent, quote: quote > 0, group: group, cells: collected))
        }
    }

    /// A mail's list drawn as a table: a bullet or number in one cell, the words in the next.
    private mutating func bulletList(_ node: HTMLNode, ordered: Bool, _ style: Style) {
        flush()
        for (row, _) in Self.rows(of: node) {
            let cells = row.children.filter { $0.name == "td" || $0.name == "th" }
            items.append(Item(depth: items.last.map { $0.depth + 1 } ?? lists.count, ordered: ordered, checked: nil))
            walk(cells[1], Self.style(for: cells[1], css: Self.declarations(cells[1].attributes["style"]), inherited: style))
            flush()
            items.removeLast()
        }
    }

    /// Whether a table only draws a list (nil when it does not), and whether that list is numbered.
    static func bulletTable(_ table: HTMLNode) -> Bool? {
        let rows = rows(of: table)
        guard !rows.isEmpty else { return nil }
        var numbered = 0
        for (row, _) in rows {
            let cells = row.children.filter { $0.name == "td" || $0.name == "th" }
            guard cells.count == 2 else { return nil }
            let mark = MarkdownPaste.cleaned(cells[0].allText).trimmingCharacters(in: .whitespacesAndNewlines)
            if ["•", "·", "◦", "▪", "■", "●", "○", "-", "–", "—", "*", "✓", "✔"].contains(mark) { continue }
            if mark.range(of: #"^\d{1,3}[.)]$"#, options: .regularExpression) != nil { numbered += 1; continue }
            return nil
        }
        return numbered == rows.count
    }

    // MARK: Helpers

    private static func rows(of table: HTMLNode) -> [(HTMLNode, Bool)] {
        var found: [(HTMLNode, Bool)] = []
        func collect(_ node: HTMLNode, head: Bool) {
            for child in node.children {
                switch child.name {
                case "tr": found.append((child, head))
                case "thead": collect(child, head: true)
                case "tbody", "tfoot": collect(child, head: false)
                default: break
                }
            }
        }
        collect(table, head: false)
        return found
    }

    /// A table of facts rather than one that lays out a page: no table inside it, more than one column, not marked as presentation.
    static func isDataTable(_ table: HTMLNode) -> Bool {
        if ["presentation", "none"].contains(table.attributes["role"]?.lowercased() ?? "") { return false }
        var nested = false
        var widest = 0
        func scan(_ node: HTMLNode, top: Bool) {
            for child in node.children {
                if child.name == "table" { nested = true; return }
                if child.name == "tr" { widest = max(widest, child.children.filter { $0.name == "td" || $0.name == "th" }.count) }
                scan(child, top: false)
            }
        }
        scan(table, top: true)
        return !nested && widest > 1
    }

    private static func firstMarker(in node: HTMLNode) -> HTMLNode? {
        for child in node.children {
            if child.name == HTMLTree.marker { return child }
            if let found = firstMarker(in: child) { return found }
        }
        return nil
    }

    private static func msoLevel(_ value: String) -> Int? {
        guard let range = value.range(of: #"level(\d+)"#, options: .regularExpression) else { return nil }
        return Int(value[range].dropFirst(5))
    }

    static func ordered(_ type: String) -> Bool {
        let type = type.lowercased().trimmingCharacters(in: .whitespaces)
        if ["1", "a", "i"].contains(type) { return true }
        return ["decimal", "alpha", "roman", "latin", "greek", "armenian", "georgian", "cjk", "hiragana", "katakana", "hebrew"]
            .contains { type.contains($0) }
    }

    private static func collapsed(_ text: String) -> String {
        var result = ""
        var space = false
        for scalar in text.unicodeScalars {
            if scalar == " " || scalar == "\n" || scalar == "\t" || scalar == "\r" || scalar == "\u{0C}" {
                if !space { result.unicodeScalars.append(" "); space = true }
            } else {
                result.unicodeScalars.append(scalar); space = false
            }
        }
        return result
    }

    /// The address a link or picture leads to; nil for one within the same page, which leads nowhere once pasted.
    private func resolved(_ address: String) -> String? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.hasPrefix("#") { return nil }
        var url: URL?
        if let absolute = URL(string: trimmed), absolute.scheme != nil { url = absolute } else if trimmed.hasPrefix("//") { url = URL(string: "https:" + trimmed) } else if let baseURL {
            url = URL(string: trimmed, relativeTo: baseURL)?.absoluteURL
        }
        guard let url else { return nil }
        if url.fragment != nil, let baseURL, Self.withoutFragment(url) == Self.withoutFragment(baseURL) { return nil }
        return Self.unwrapped(url).absoluteString
    }

    /// The address behind a redirect that Google Docs and Outlook wrap every link in.
    private static func unwrapped(_ url: URL) -> URL {
        guard let host = url.host?.lowercased(), let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        let key: String? = (host == "www.google.com" || host == "google.com") && parts.path == "/url" ? "q"
            : host.hasSuffix("safelinks.protection.outlook.com") ? "url" : nil
        guard let key, let inner = parts.queryItems?.first(where: { $0.name == key })?.value, let target = URL(string: inner),
              target.scheme == "https" || target.scheme == "http" else { return url }
        return target
    }

    private static func withoutFragment(_ url: URL) -> String {
        url.absoluteString.components(separatedBy: "#")[0]
    }

    /// A superscript whose words are all links within the page: a footnote's number.
    private func isFootnote(_ node: HTMLNode) -> Bool {
        var linked = false
        func check(_ node: HTMLNode, inLink: Bool) -> Bool {
            if node.name == "#text" { return inLink || node.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || node.text.allSatisfy { "[]() ".contains($0) } }
            var inside = inLink
            if node.name == "a", let href = node.attributes["href"] {
                guard resolved(href) == nil else { return false }
                inside = true; linked = true
            }
            return node.children.allSatisfy { check($0, inLink: inside) }
        }
        return check(node, inLink: false) && linked
    }

    static func declarations(_ style: String?) -> [String: String] {
        guard let style, !style.isEmpty else { return [:] }
        var result: [String: String] = [:]
        for declaration in style.split(separator: ";") {
            guard let colon = declaration.firstIndex(of: ":") else { continue }
            let key = declaration[..<colon].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            var value = declaration[declaration.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if value.hasSuffix("!important") { value = value.dropLast(10).trimmingCharacters(in: .whitespaces) }
            result[key] = value
        }
        return result
    }

    static func style(for node: HTMLNode, css: [String: String], inherited: Style) -> Style {
        var style = inherited
        switch node.name {
        case "b", "strong": style.bold = true
        case "i", "em", "var", "dfn": style.italic = true
        case "s", "strike", "del": style.strike = true
        case "code", "kbd", "samp", "tt": style.code = true
        case "th", "dt": style.bold = true
        default: break
        }
        if let weight = css["font-weight"] {
            if weight == "bold" || weight == "bolder" { style.bold = true } else if weight == "normal" || weight == "lighter" { style.bold = false } else if let number = Double(weight) { style.bold = number >= 600 }
        }
        if let font = css["font-style"] { style.italic = font.hasPrefix("italic") || font.hasPrefix("oblique") }
        if let decoration = css["text-decoration"] ?? css["text-decoration-line"], decoration.contains("line-through") { style.strike = true }
        if let family = css["font-family"] {
            if isMonospaced(family) { style.code = true } else if !["code", "kbd", "samp", "tt"].contains(node.name) { style.code = false }
        }
        if let size = css["font-size"] { style.size = points(size, parent: inherited.size) ?? style.size }
        if let space = css["white-space"] { style.preserve = space.hasPrefix("pre") || space == "break-spaces" }
        if css["display"] == "none" || css["visibility"] == "hidden" { style.hidden = true }
        if node.name == "font", let face = node.attributes["face"], isMonospaced(face) { style.code = true }
        if node.name == "font", let size = node.attributes["size"].flatMap({ Int($0.trimmingCharacters(in: .whitespaces)) }) {
            style.size = [7.5, 10, 12, 13.5, 18, 24, 36][min(max(size, 1), 7) - 1]
        }
        return style
    }

    static func isMonospaced(_ family: String?) -> Bool {
        guard let family = family?.lowercased() else { return false }
        let first = family.split(separator: ",").first.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \"'")) } ?? family
        if first.contains("monotype") { return false }
        return ["mono", "menlo", "monaco", "courier", "consolas", "inconsolata", "fira code", "source code", "lucida console", "cascadia", "hack"]
            .contains { first.contains($0) }
    }

    private static func points(_ value: String, parent: Double?) -> Double? {
        let value = value.trimmingCharacters(in: .whitespaces)
        func number(_ suffix: String) -> Double? { value.hasSuffix(suffix) ? Double(value.dropLast(suffix.count).trimmingCharacters(in: .whitespaces)) : nil }
        if let pt = number("pt") { return pt }
        if let px = number("px") { return px * 0.75 }
        if let rem = number("rem") { return rem * 12 }
        if let em = number("em") { return parent.map { $0 * em } }
        if let percent = number("%") { return parent.map { $0 * percent / 100 } }
        return nil
    }

    private static func pixels(_ value: String?) -> Double? {
        guard let value = value?.trimmingCharacters(in: .whitespaces).lowercased(), !value.hasSuffix("%") else { return nil }
        return Double(value.hasSuffix("px") ? String(value.dropLast(2)) : value)
    }
}
