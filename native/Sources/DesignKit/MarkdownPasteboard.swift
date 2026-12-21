#if os(macOS)
import AppKit

public extension MarkdownPaste {
    /// Markdown for the richest thing on a pasteboard: HTML (a browser's, Mail's, a web
    /// app's), then rich text (Notes, Pages, Word, TextEdit, Xcode). Nil when there is
    /// only plain text, which is pasted as written, Markdown included.
    @MainActor static func markdown(from pasteboard: NSPasteboard, pictures: Bool = false) -> String? {
        if copiedMarkdownSource(pasteboard) { return nil }
        if let (html, base) = html(pasteboard), html.utf8.count <= htmlLimit {
            // A word processor's HTML draws its styles with classes; its rich text says the same plainly.
            if writtenByWordProcessor(html), let rich = attributed(pasteboard) { return nonEmpty(markdown(attributed: rich)) }
            return nonEmpty(markdown(html: html, baseURL: base, plain: pasteboard.string(forType: .string), pictures: pictures))
        }
        if let rich = attributed(pasteboard) { return nonEmpty(markdown(attributed: rich)) }
        return nil
    }

    /// Markdown for rich text as AppKit reads it from RTF.
    static func markdown(attributed: NSAttributedString) -> String { markdown(AttributedPasteReader.blocks(attributed)) }

    /// Whether a pasteboard holds formatted text this can read.
    @MainActor static func canRead(_ pasteboard: NSPasteboard) -> Bool {
        pasteboard.availableType(from: [.html, .rtf, .rtfd, webArchive, legacyWebArchive]) != nil
    }

    private static let htmlLimit = 4_000_000
    private static let webArchive = NSPasteboard.PasteboardType("com.apple.webarchive")
    private static let legacyWebArchive = NSPasteboard.PasteboardType("Apple Web Archive pasteboard type")

    /// VS Code and its kin say what language was copied, in Chrome's custom data: Markdown source stays as written.
    @MainActor private static func copiedMarkdownSource(_ pasteboard: NSPasteboard) -> Bool {
        if let data = pasteboard.data(forType: NSPasteboard.PasteboardType("vscode-editor-data")),
           let info = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return (info["mode"] as? String)?.lowercased() == "markdown"
        }
        guard let data = pasteboard.data(forType: NSPasteboard.PasteboardType("org.chromium.web-custom-data")),
              let text = String(data: data, encoding: .utf16LittleEndian), text.contains("vscode-editor-data") else { return false }
        return text.replacingOccurrences(of: " ", with: "").contains("\"mode\":\"markdown\"")
    }

    private static func nonEmpty(_ text: String) -> String? { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text }

    /// The copy's HTML and the address of the page it came from (Chrome says it; WebKit's web archive holds it).
    @MainActor private static func html(_ pasteboard: NSPasteboard) -> (String, URL?)? {
        var source = pasteboard.string(forType: NSPasteboard.PasteboardType("org.chromium.source-url")).flatMap(URL.init(string:))
        var archived: String?
        for type in [webArchive, legacyWebArchive] {
            guard let data = pasteboard.data(forType: type),
                  let archive = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                  let main = archive["WebMainResource"] as? [String: Any] else { continue }
            source = source ?? (main["WebResourceURL"] as? String).flatMap(URL.init(string:))
            if let bytes = main["WebResourceData"] as? Data { archived = decoded(bytes, encoding: main["WebResourceTextEncodingName"] as? String) }
            break
        }
        if let data = pasteboard.data(forType: .html), let html = decoded(data, encoding: nil) { return (html, source) }
        return archived.map { ($0, source) }
    }

    private static func decoded(_ data: Data, encoding: String?) -> String? {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) { return String(data: data, encoding: .utf16) }
        if let encoding, encoding.lowercased().contains("utf-16") { return String(data: data, encoding: .utf16) }
        return String(decoding: data, as: UTF8.self)
    }

    /// Cocoa's and Word's HTML writers style everything through classes.
    private static func writtenByWordProcessor(_ html: String) -> Bool {
        let head = html.prefix(4000).lowercased()
        return head.contains("cocoa html writer") || head.contains("urn:schemas-microsoft-com:office:word") || head.contains("content=\"microsoft word")
            || head.contains("content=microsoft word")
    }

    @MainActor private static func attributed(_ pasteboard: NSPasteboard) -> NSAttributedString? {
        if let data = pasteboard.data(forType: .rtf), let text = NSAttributedString(rtf: data, documentAttributes: nil) { return text }
        if let data = pasteboard.data(forType: .rtfd), let text = NSAttributedString(rtfd: data, documentAttributes: nil) { return text }
        return nil
    }
}

/// Reads rich text into blocks: lists from their paragraph's text lists, tables from
/// their text blocks, and each run's weight, slant, monospacing, size, strikethrough and link.
enum AttributedPasteReader {
    static func blocks(_ text: NSAttributedString) -> [PasteBlock] {
        let string = text.string as NSString
        var blocks: [PasteBlock] = []
        var table: (id: ObjectIdentifier, group: Int, rows: [Int: [Int: [PasteRun]]])?
        var nextGroup = 1

        func endTable() {
            guard let found = table else { return }
            for row in found.rows.keys.sorted() {
                let cells = found.rows[row]!
                let columns = (cells.keys.max() ?? 0) + 1
                blocks.append(PasteBlock(kind: .row(header: false), group: found.group,
                                         cells: (0..<columns).map { MarkdownPaste.normalized(cells[$0] ?? []) }))
            }
            table = nil
        }

        string.enumerateSubstrings(in: NSRange(location: 0, length: string.length), options: [.byParagraphs, .substringNotRequired]) { _, range, _, _ in
            let paragraph = range.length > 0 ? text.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle
                : (range.location < text.length ? text.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle : nil)
            var words = range
            var kind = PasteBlock.Kind.paragraph
            var depth = 0
            if let lists = paragraph?.textLists, let list = lists.last {
                // AppKit puts the drawn marker in the text: "\t•\t" before the words.
                let line = string.substring(with: range)
                var marker = ""
                if let found = line.range(of: #"^\t?[^\t\n]{0,12}\t"#, options: .regularExpression) {
                    marker = String(line[found]).trimmingCharacters(in: .whitespaces)
                    let length = (String(line[found]) as NSString).length
                    words = NSRange(location: range.location + length, length: range.length - length)
                }
                depth = lists.count - 1
                var checked: Bool?
                switch list.markerFormat {
                case .check: checked = true
                case .box: checked = false
                default:
                    if ["☐", "◻︎", "□"].contains(marker) { checked = false } else if ["☑", "✓", "✔", "☒", "✅"].contains(marker) { checked = true }
                }
                let bullets: [NSTextList.MarkerFormat] = [.disc, .circle, .square, .hyphen, .diamond, .box, .check]
                kind = .item(ordered: !bullets.contains(list.markerFormat), checked: checked)
            }
            let runs = Self.runs(text, in: words)
            if let cell = paragraph?.textBlocks.compactMap({ $0 as? NSTextTableBlock }).last {
                let id = ObjectIdentifier(cell.table)
                if table?.id != id {
                    endTable()
                    table = (id, nextGroup, [:])
                    nextGroup += 1
                }
                var row = table!.rows[cell.startingRow] ?? [:]
                var existing = row[cell.startingColumn] ?? []
                if !existing.isEmpty { existing.append(PasteRun(text: " ")) }
                row[cell.startingColumn] = existing + runs
                table!.rows[cell.startingRow] = row
                return
            }
            endTable()
            let normalized = MarkdownPaste.normalized(runs)
            guard normalized.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { return }
            blocks.append(PasteBlock(kind: kind, runs: normalized, indent: depth))
        }
        endTable()
        return blocks
    }

    private static func runs(_ text: NSAttributedString, in range: NSRange) -> [PasteRun] {
        guard range.length > 0 else { return [] }
        var runs: [PasteRun] = []
        text.enumerateAttributes(in: range) { attributes, part, _ in
            var run = PasteRun(text: (text.string as NSString).substring(with: part))
            if attributes[.attachment] != nil { run.text = run.text.replacingOccurrences(of: "\u{FFFC}", with: "") }
            if let font = attributes[.font] as? NSFont {
                let traits = font.fontDescriptor.symbolicTraits
                let weight = (font.fontDescriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any])?[.weight] as? CGFloat ?? 0
                run.bold = traits.contains(.bold) || weight >= 0.3
                run.italic = traits.contains(.italic)
                run.code = traits.contains(.monoSpace) || font.isFixedPitch || ["menlo", "monaco", "courier", "mono"].contains { font.fontName.lowercased().contains($0) }
                run.size = Double(font.pointSize)
            }
            if let strike = attributes[.strikethroughStyle] as? Int, strike != 0 { run.strike = true }
            if let link = attributes[.link] { run.link = (link as? URL)?.absoluteString ?? link as? String }
            if !run.text.isEmpty { runs.append(run) }
        }
        return runs
    }
}

// MARK: - Pasting in the editor

extension MarkdownTextView {
    /// Pastes the pasteboard's formatted text as Markdown, fitted to where it lands, as one
    /// undo step. False when there is nothing formatted to read (plain text pastes as written).
    @discardableResult
    func pasteFormatted(from pasteboard: NSPasteboard) -> Bool {
        guard isEditable, let markdown = MarkdownPaste.markdown(from: pasteboard, pictures: pictures != nil) else { return false }
        let range = selectedRange()
        guard let (fitted, caret) = MarkdownPaste.fitted(markdown, into: string, replacing: range) else {
            // Inside a link or a run of formatted words, the paste is its plain words.
            guard let words = pasteboard.string(forType: .string) else { return false }
            insertPasted(words, caret: (words as NSString).length)
            return true
        }
        insertPasted(fitted, caret: caret)
        return true
    }

    /// Paste and Match Style: the pasteboard's plain words, as written.
    func pastePlain(from pasteboard: NSPasteboard) -> Bool {
        guard isEditable, let words = pasteboard.string(forType: .string) else { return false }
        insertPasted(words, caret: (words as NSString).length)
        return true
    }

    private func insertPasted(_ text: String, caret: Int) {
        let range = selectedRange()
        breakUndoCoalescing()
        guard shouldChangeText(in: range, replacementString: text) else { return }
        textStorage?.replaceCharacters(in: range, with: text)
        // Before the change is announced, so renumbering the lists it touched keeps the caret in place.
        setSelectedRange(NSRange(location: min(range.location + caret, (string as NSString).length), length: 0))
        didChangeText()
        undoManager?.setActionName("Paste")
        breakUndoCoalescing()
        scrollRangeToVisible(selectedRange())
    }
}
#endif
