#if os(macOS)
import AppKit
import SwiftUI

/// A named item that the host supplies for inline mentions.
public struct MentionCandidate: Identifiable, Hashable, Sendable {
    public let url: URL
    public let title: String
    public let subtitle: String?
    public let symbol: String
    public var id: String { url.absoluteString }
    public init(url: URL, title: String, subtitle: String? = nil, symbol: String) {
        self.url = url; self.title = title; self.subtitle = subtitle; self.symbol = symbol
    }

    /// "mention://person/sample%40example.org", the id escaped so any address or name fits.
    public static func url(_ kind: String, _ id: String) -> URL {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/@?#")
        let escaped = id.addingPercentEncoding(withAllowedCharacters: allowed) ?? id
        return URL(string: "\(MarkdownText.mentionScheme)://\(kind)/\(escaped)")!
    }

    /// The kind and id of a mention link, or nil for any other link.
    public static func parse(_ url: URL) -> (kind: String, id: String)? {
        guard url.scheme == MarkdownText.mentionScheme, let kind = url.host, !kind.isEmpty else { return nil }
        let id = String(url.path.dropFirst()).removingPercentEncoding ?? String(url.path.dropFirst())
        return id.isEmpty ? nil : (kind, id)
    }
}

/// The list under the "@" while a mention is typed. Typing keeps going to the
/// text and narrows it; ↑/↓ move, Return or Tab choose, Esc closes, a click chooses.
@MainActor @Observable
final class MentionMenuModel {
    var theme = KitTheme.standard
    var candidates: [MentionCandidate] = []
    var highlighted = 0
    var query = ""
    @ObservationIgnored var choose: (MentionCandidate) -> Void = { _ in }

    /// A new list keeps the highlighted choice while it is still offered, so
    /// typing another letter never throws the highlight back to the top.
    func show(_ next: [MentionCandidate], query: String) {
        let kept = candidates.indices.contains(highlighted) ? candidates[highlighted].id : nil
        if next != candidates {
            candidates = next
            highlighted = kept.flatMap { id in next.firstIndex { $0.id == id } } ?? 0
        }
        if self.query != query { self.query = query }
    }

    func move(_ step: Int) {
        guard !candidates.isEmpty else { return }
        highlighted = (highlighted + step + candidates.count) % candidates.count
    }
}

enum MentionMenuMetrics {
    static let width: CGFloat = 300
    static let row: CGFloat = 40
    static let plainRow: CGFloat = 28
    static let footer: CGFloat = 24
    static let visibleRows = 7

    static func rowHeight(_ candidate: MentionCandidate) -> CGFloat { candidate.subtitle == nil ? plainRow : row }

    static func height(_ candidates: [MentionCandidate]) -> CGFloat {
        let rows = candidates.prefix(visibleRows).reduce(0) { $0 + rowHeight($1) }
        return rows + CGFloat(DesignTokens.Space.tight) * 2 + footer
    }
}

private struct MentionMenuView: View {
    @Environment(\.kitTheme) private var theme
    let model: MentionMenuModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(model.candidates.enumerated()), id: \.element.id) { index, candidate in
                            row(candidate, index: index).id(candidate.id)
                        }
                    }
                    .padding(DesignTokens.Space.tight)
                }
                .scrollIndicators(.never)
                .onChange(of: model.highlighted) { _, index in
                    if model.candidates.indices.contains(index) { proxy.scrollTo(model.candidates[index].id) }
                }
            }
            Text("↑↓ to move  ·  ↩ to choose  ·  esc to close")
                .font(.caption2).foregroundStyle(theme.secondaryStyle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DesignTokens.Space.row + DesignTokens.Space.tight)
                .frame(height: MentionMenuMetrics.footer)
                .overlay(alignment: .top) { Rectangle().fill(theme.colors.cardOutline).frame(height: 1) }
                .accessibilityHidden(true)
        }
        .font(.callout)
        .frame(width: MentionMenuMetrics.width, height: MentionMenuMetrics.height(model.candidates))
        .background(theme.colors.raisedBackground, in: .rect(cornerRadius: theme.metrics.cardRadius))
        .overlay { RoundedRectangle(cornerRadius: theme.metrics.cardRadius).strokeBorder(theme.colors.cardOutline) }
        .clipShape(.rect(cornerRadius: theme.metrics.cardRadius))
        .accessibilityIdentifier("mention-menu")
    }

    private func row(_ candidate: MentionCandidate, index: Int) -> some View {
        Button { model.choose(candidate) } label: {
            HStack(spacing: DesignTokens.Space.row) {
                Image(systemName: candidate.symbol).frame(width: 18).foregroundStyle(theme.secondaryStyle)
                VStack(alignment: .leading, spacing: 0) {
                    Text(Self.title(candidate.title, matching: model.query)).lineLimit(1)
                    if let subtitle = candidate.subtitle {
                        Text(subtitle).font(.caption).lineLimit(1).foregroundStyle(theme.secondaryStyle)
                    }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, DesignTokens.Space.row)
            .frame(height: MentionMenuMetrics.rowHeight(candidate))
            .background(index == model.highlighted ? theme.colors.selectedFill : .clear, in: .rect(cornerRadius: theme.metrics.controlRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        // Only a pointer that moves takes the highlight: a list opening under a resting pointer leaves it alone.
        .onContinuousHover { phase in
            if case .active = phase, model.highlighted != index { model.highlighted = index }
        }
        .accessibilityAddTraits(index == model.highlighted ? .isSelected : [])
    }

    /// The name with the typed letters in semibold, so the eye finds why it matched.
    static func title(_ title: String, matching query: String) -> AttributedString {
        var text = AttributedString(title)
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty, let found = text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) else { return text }
        text[found].font = .callout.weight(.semibold)
        return text
    }
}

/// A panel that never takes the keyboard: the text view stays first responder, so typing continues.
private final class MentionPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Shows the mention list at the "@" without taking focus from the text.
private struct MentionMenuHost: View {
    let model: MentionMenuModel
    var body: some View { MentionMenuView(model: model).kitTheme(model.theme) }
}

@MainActor
final class MentionMenuController {
    private let model = MentionMenuModel()
    func updateTheme(_ theme: KitTheme) { model.theme = theme }
    private var panel: MentionPanel?
    private weak var owner: NSView?
    private var anchor = NSRect.zero
    var isShown: Bool { panel != nil }
    var highlighted: MentionCandidate? { model.candidates.indices.contains(model.highlighted) ? model.candidates[model.highlighted] : nil }

    /// `rect` is where the "@" is drawn in `view`; the list stays there while the words after it change.
    func show(_ candidates: [MentionCandidate], query: String, at rect: NSRect, in view: NSView, choose: @escaping (MentionCandidate) -> Void) {
        model.show(candidates, query: query)
        model.choose = choose
        owner = view
        anchor = rect
        if panel == nil, let window = view.window {
            let panel = MentionPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.level = .popUpMenu
            panel.hidesOnDeactivate = true
            panel.isReleasedWhenClosed = false
            panel.contentView = NSHostingView(rootView: MentionMenuHost(model: model))
            window.addChildWindow(panel, ordered: .above)
            self.panel = panel
        }
        place()
    }

    /// Under the "@", or above it when the screen has no room below; called again when the text scrolls.
    func place() {
        guard let panel, let view = owner, let window = view.window else { return }
        let size = NSSize(width: MentionMenuMetrics.width, height: MentionMenuMetrics.height(model.candidates))
        let onScreen = window.convertToScreen(view.convert(anchor, to: nil))
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame ?? .infinite
        let gap = CGFloat(DesignTokens.Space.tight)
        var origin = NSPoint(x: onScreen.minX, y: onScreen.minY - gap - size.height)
        if origin.y < visible.minY { origin.y = onScreen.maxY + gap }
        origin.x = max(visible.minX + gap, min(origin.x, visible.maxX - size.width - gap))
        let frame = NSRect(origin: origin, size: size)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    func reanchor(_ rect: NSRect) {
        anchor = rect
        place()
    }

    func move(_ step: Int) { model.move(step) }

    func close() {
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        self.panel = nil
        model.candidates = []
        model.highlighted = 0
    }
}
#endif
