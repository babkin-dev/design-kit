#if os(macOS)
import AppKit

extension MarkdownTextView {
    /// Two or more lines in a row that hold tabs are a table (a pasted table is written so): they
    /// share tab stops set by their widest cells, so the columns line up whatever the cells hold.
    /// The lines around `range` are grown to the whole tables they are in or were beside.
    func alignColumns(around range: NSRange) {
        guard let storage = textStorage else { return }
        let text = storage.string as NSString
        guard text.range(of: "\t").location != NSNotFound, NSMaxRange(range) <= text.length else { return }
        func hasTab(_ line: NSRange) -> Bool { text.range(of: "\t", options: .literal, range: line).location != NSNotFound }
        var lines = text.paragraphRange(for: range)
        while lines.location > 0 {
            let above = text.paragraphRange(for: NSRange(location: lines.location - 1, length: 0))
            guard hasTab(above) else { break }
            lines = NSUnionRange(above, lines)
        }
        while NSMaxRange(lines) < text.length {
            let below = text.paragraphRange(for: NSRange(location: NSMaxRange(lines), length: 0))
            guard hasTab(below) else { break }
            lines = NSUnionRange(lines, below)
        }
        let gap = round(fontSize * 1.5)
        var table: [NSRange] = []
        func align() {
            defer { table = [] }
            guard table.count > 1 else { return }
            var widths: [CGFloat] = []
            for line in table {
                var start = line.location
                var column = 0
                let end = line.location + (text.substring(with: line) as NSString).trimmingCharacters(in: .newlines).utf16.count
                while start < end {
                    let tab = text.range(of: "\t", options: .literal, range: NSRange(location: start, length: end - start))
                    guard tab.location != NSNotFound else { break }
                    let width = ceil(storage.attributedSubstring(from: NSRange(location: start, length: tab.location - start)).size().width)
                    if widths.count <= column { widths.append(0) }
                    widths[column] = max(widths[column], width)
                    start = NSMaxRange(tab)
                    column += 1
                }
            }
            var position: CGFloat = 0
            let stops = widths.map { width -> NSTextTab in
                position += width + gap
                return NSTextTab(textAlignment: .left, location: position)
            }
            for line in table {
                let current = storage.attribute(.paragraphStyle, at: line.location, effectiveRange: nil) as? NSParagraphStyle
                let paragraph = (current?.mutableCopy() as? NSMutableParagraphStyle) ?? NSMutableParagraphStyle()
                paragraph.tabStops = stops
                paragraph.defaultTabInterval = gap
                storage.addAttribute(.paragraphStyle, value: paragraph, range: line)
            }
        }
        var place = lines.location
        while place < NSMaxRange(lines) {
            let line = text.paragraphRange(for: NSRange(location: place, length: 0))
            if hasTab(line) { table.append(line) } else { align() }
            place = NSMaxRange(line)
        }
        align()
    }
}
#endif
