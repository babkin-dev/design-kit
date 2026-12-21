import Foundation

public extension MarkdownText {
    /// Every picture in the text, "![words](address)": its whole range, the words and the address.
    static func pictures(in text: String) -> [(range: NSRange, alt: String, address: String)] {
        let string = text as NSString
        return pictureSyntax.matches(in: text, range: NSRange(location: 0, length: string.length)).map {
            ($0.range, string.substring(with: $0.range(at: 1)), string.substring(with: $0.range(at: 2)))
        }
    }

    /// "![shot.png](/v1/attachments/abc)"; brackets in the words are dropped.
    static func picture(alt: String, address: String) -> String {
        "![" + alt.replacingOccurrences(of: "[", with: "").replacingOccurrences(of: "]", with: "") + "](" + address + ")"
    }

    private static let pictureSyntax = try! NSRegularExpression(pattern: #"!\[([^\]\n]*)\]\(([^)\s]+)\)"#)
}

#if os(macOS)
import AppKit
import UniformTypeIdentifiers

/// How an editor keeps and reads pictures. The app decides where they live;
/// the editor draws them in the text and takes them from paste or a drop.
public struct MarkdownPictures {
    /// Keeps a pasted picture (its bytes and file name) and answers the Markdown
    /// that shows it, or nil when it could not be kept; the app says why.
    public var add: @MainActor (Data, String) async -> String?
    /// Reads the picture at an address as written in the text.
    public var load: @MainActor (String) async -> NSImage?

    public init(add: @escaping @MainActor (Data, String) async -> String?, load: @escaping @MainActor (String) async -> NSImage?) {
        self.add = add; self.load = load
    }

    /// Pictures already read, by address, shared by every editor and reader in the app.
    @MainActor public static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 200
        return cache
    }()

    /// The picture on a pasteboard: an image file, or image data copied from an app.
    /// Text copied with a preview of itself (a spreadsheet's cells) stays text.
    static func has(_ pasteboard: NSPasteboard) -> Bool {
        if file(pasteboard) != nil { return true }
        guard pasteboard.availableType(from: [.png, .tiff]) != nil else { return false }
        guard let words = pasteboard.string(forType: .string) else { return true }
        // A browser copies a picture with its address as the only text.
        return !words.contains(where: \.isWhitespace) && words.hasPrefix("http")
    }

    static func read(_ pasteboard: NSPasteboard) -> (data: Data, name: String)? {
        if let url = file(pasteboard), let data = try? Data(contentsOf: url) { return (data, url.lastPathComponent) }
        guard has(pasteboard) else { return nil }
        if let png = pasteboard.data(forType: .png) { return (png, "Pasted picture.png") }
        guard let tiff = pasteboard.data(forType: .tiff), let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return nil }
        return (png, "Pasted picture.png")
    }

    private static func file(_ pasteboard: NSPasteboard) -> URL? {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true, .urlReadingContentsConformToTypes: [UTType.image.identifier]]
        return (pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL])?.first
    }
}

extension MarkdownTextView {
    static let pictureGap: CGFloat = 4
    static let pictureCorner: CGFloat = 6
    static let picturePlaceholder = NSSize(width: 200, height: 120)

    /// A picture's drawn size: its own, scaled down to the text's width and a readable height.
    func pictureSize(_ image: NSImage?) -> NSSize {
        guard let image, image.size.width > 0, image.size.height > 0 else { return Self.picturePlaceholder }
        let padding = (textContainer?.lineFragmentPadding ?? 5) * 2
        let room = max(min((textContainer?.containerSize.width ?? 520) - padding - 2, 520), 80)
        let scale = min(1, room / image.size.width, 360 / image.size.height)
        return NSSize(width: floor(image.size.width * scale), height: floor(image.size.height * scale))
    }

    /// The picture if it is already read; otherwise starts reading it and restyles when it arrives.
    func picture(at address: String) -> NSImage? {
        if let image = MarkdownPictures.cache.object(forKey: address as NSString) { return image }
        guard let pictures, !readingPictures.contains(address), !missingPictures.contains(address) else { return nil }
        readingPictures.insert(address)
        Task { @MainActor [weak self] in
            let image = await pictures.load(address)
            guard let self else { return }
            self.readingPictures.remove(address)
            if let image {
                MarkdownPictures.cache.setObject(image, forKey: address as NSString)
                self.restyle()
            } else {
                self.missingPictures.insert(address)
                self.needsDisplay = true
            }
        }
        return nil
    }

    /// Where a picture is drawn: at its last hidden character, whose spacing reserves its width.
    func pictureFrame(_ picture: (range: NSRange, alt: String, address: String, size: NSSize)) -> NSRect {
        let line = rect(for: NSRange(location: NSMaxRange(picture.range) - 1, length: 1))
        return NSRect(x: line.minX, y: line.minY + Self.pictureGap, width: picture.size.width, height: picture.size.height)
    }

    func drawPictures(in dirtyRect: NSRect) {
        for picture in pictureRanges {
            let frame = pictureFrame(picture)
            guard frame.intersects(dirtyRect) else { continue }
            let shape = NSBezierPath(roundedRect: frame, xRadius: Self.pictureCorner, yRadius: Self.pictureCorner)
            if let image = MarkdownPictures.cache.object(forKey: picture.address as NSString) {
                NSGraphicsContext.saveGraphicsState()
                shape.addClip()
                image.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true,
                           hints: [.interpolation: NSImageInterpolation.high.rawValue])
                NSGraphicsContext.restoreGraphicsState()
            } else {
                NSColor.quaternarySystemFill.setFill()
                shape.fill()
                let words = missingPictures.contains(picture.address) ? "Picture unavailable" : "Loading picture…"
                let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize), .foregroundColor: NSColor.secondaryLabelColor]
                let size = (words as NSString).size(withAttributes: attributes)
                (words as NSString).draw(at: NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2), withAttributes: attributes)
            }
        }
    }

    /// Backspace right after a picture removes the whole picture, not one hidden character of it.
    func deletePictureBeforeCaret() -> Bool {
        let caret = selectedRange()
        guard isEditable, caret.length == 0, let picture = pictureRanges.first(where: { NSMaxRange($0.range) == caret.location }),
              shouldChangeText(in: picture.range, replacementString: "") else { return false }
        textStorage?.replaceCharacters(in: picture.range, with: "")
        didChangeText()
        return true
    }

    /// Keeps a pasted or dropped picture through the app, then writes it on a line of its own at the caret.
    func addPicture(_ data: Data, name: String) {
        guard let pictures, isEditable else { return }
        addingPictures += 1
        showAddingPicture()
        Task { @MainActor [weak self] in
            let markdown = await pictures.add(data, name)
            guard let self else { return }
            self.addingPictures -= 1
            self.showAddingPicture()
            guard let markdown else { NSSound.beep(); return }
            // The bytes are already here: the picture shows without reading it back.
            if let address = MarkdownText.pictures(in: markdown).first?.address, let image = NSImage(data: data) {
                MarkdownPictures.cache.setObject(image, forKey: address as NSString)
            }
            let caret = self.selectedRange()
            let text = self.string as NSString
            let atLineStart = caret.location == 0 || text.character(at: caret.location - 1) == 10
            self.insertText((atLineStart ? "" : "\n") + markdown + "\n", replacementRange: caret)
        }
    }

    private func showAddingPicture() {
        if addingPictures > 0, addingIndicator == nil {
            let spinner = NSProgressIndicator()
            spinner.style = .spinning
            spinner.controlSize = .small
            spinner.toolTip = "Adding picture…"
            spinner.setAccessibilityLabel("Adding picture")
            let caret = rect(for: NSRange(location: min(selectedRange().location, max((string as NSString).length - 1, 0)), length: 0))
            spinner.frame = NSRect(x: max(caret.maxX + 6, textContainerOrigin.x + 6), y: caret.minY, width: 16, height: 16)
            addSubview(spinner)
            spinner.startAnimation(nil)
            addingIndicator = spinner
        } else if addingPictures == 0 {
            addingIndicator?.removeFromSuperview()
            addingIndicator = nil
        }
    }
}
#endif
