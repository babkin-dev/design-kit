#if os(macOS)
import SwiftUI

/// Read-only text whose links underline while the pointer is over them, as links do in the
/// editors. Words without a link draw
/// as plain `Text`. On macOS 14, which has no text renderer, links stay without the underline.
public struct HoverLinkText: View {
    let value: AttributedString
    @Environment(\.kitTheme) private var theme
    private let linkColor: Color?
    private var color: Color { linkColor ?? theme.colors.control }
    @State private var pointer: CGPoint?

    public init(_ value: AttributedString, linkColor: Color? = nil) {
        self.value = value
        self.linkColor = linkColor
    }

    public var body: some View {
        if #available(macOS 15, *), value.runs.contains(where: { $0.link != nil }) {
            Self.marked(value)
                .textRenderer(LinkUnderline(pointer: pointer, color: color))
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): pointer = point
                    case .ended: pointer = nil
                    }
                }
        } else {
            Text(value)
        }
    }

    /// The text with each link's words carrying their address, so the renderer can find them.
    @available(macOS 15, *)
    static func marked(_ value: AttributedString) -> Text {
        value.runs.reduce(Text(verbatim: "")) { text, run in
            let part = Text(AttributedString(value[run.range]))
            guard let url = run.link else { return text + part }
            return text + part.customAttribute(HoverLink(url: url))
        }
    }
}

@available(macOS 15, *)
struct HoverLink: TextAttribute {
    let url: URL
}

/// Draws the text, then a 1 pt line under every part of the link the pointer is over
/// (a link that wraps underlines on each of its lines).
@available(macOS 15, *)
struct LinkUnderline: TextRenderer {
    var pointer: CGPoint?
    var color: Color

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        var hovered: URL?
        if let pointer {
            for line in layout {
                for run in line {
                    if let link = run[HoverLink.self], run.typographicBounds.rect.insetBy(dx: 0, dy: -2).contains(pointer) { hovered = link.url }
                }
            }
        }
        for line in layout {
            for run in line {
                context.draw(run)
                guard let hovered, run[HoverLink.self]?.url == hovered else { continue }
                let bounds = run.typographicBounds
                let y = bounds.origin.y + max(1, (bounds.descent * 0.45).rounded())
                context.fill(Path(CGRect(x: bounds.rect.minX, y: y, width: bounds.width, height: 1)), with: .color(color))
            }
        }
    }
}
#endif
