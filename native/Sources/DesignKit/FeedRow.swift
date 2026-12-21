import SwiftUI

/// A wide row for a feed: Inbox items (rules/primitives/feed-row.md).
/// What it is reads from its symbol (a calendar for an invitation, the task's type for a task),
/// never a text tag; the title over one quiet line that starts with the time; the row's own
/// actions on the right. A row that opens something says so with the grey hover alone, no chevron. `unread` adds an accent dot; `dimmed` greys the row in place.
public struct FeedRow<Actions: View>: View {
    let symbol: String
    let symbolTint: Color?
    let title: String
    let time: String
    let caption: String?
    let unread: Bool
    let dimmed: Bool
    let opens: Bool
    let actions: Actions
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `time`: "11:20 AM" or "Nov 27, 10:15 AM", shown first on the quiet line under the title.
    public init(symbol: String, title: String, time: String, caption: String? = nil, unread: Bool = false, dimmed: Bool = false,
                opens: Bool = true, symbolTint: Color? = nil, @ViewBuilder actions: () -> Actions) {
        self.symbol = symbol
        self.symbolTint = symbolTint
        self.title = title
        self.time = time
        self.caption = caption
        self.unread = unread
        self.dimmed = dimmed
        self.opens = opens
        self.actions = actions()
    }

    public var body: some View {
        HStack(spacing: DesignTokens.Space.item) {
            SymbolTile(symbol: symbol, tint: symbolTint)
            VStack(alignment: .leading, spacing: SystemsDesign.titleCaptionGap) {
                HStack(spacing: DesignTokens.Space.row) {
                    Text(title).font(SystemsDesign.rowTitleFont).fontWeight(unread ? .semibold : .medium).lineLimit(1)
                    if unread {
                        Circle().fill(SystemsDesign.control).frame(width: FeedMetrics.unreadDot, height: FeedMetrics.unreadDot)
                            .accessibilityLabel("Unread")
                    }
                }
                Text(([time] + [caption].compactMap { $0 }).joined(separator: " · "))
                    .font(SystemsDesign.captionFont).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
            }
            .layoutPriority(1)
            Spacer(minLength: DesignTokens.Space.item)
            actions
        }
        .padding(.horizontal, DesignTokens.Space.item)
        .frame(minHeight: FeedMetrics.rowHeight)
        .opacity(dimmed ? SystemsDesign.dimmedOpacity : 1)
        .background {
            RoundedRectangle(cornerRadius: SystemsDesign.rowRadius, style: .continuous)
                .fill(hovered && opens ? SystemsDesign.hoverFill : SystemsDesign.cardBackground)
        }
        .overlay {
            RoundedRectangle(cornerRadius: SystemsDesign.rowRadius, style: .continuous)
                .strokeBorder(SystemsDesign.cardOutline, lineWidth: 1)
        }
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(DesignMotion.respecting(reduceMotion, DesignMotion.hover), value: hovered)
        .animation(DesignMotion.respecting(reduceMotion, DesignMotion.quick), value: dimmed)
    }
}

public extension FeedRow where Actions == EmptyView {
    init(symbol: String, title: String, time: String, caption: String? = nil, unread: Bool = false, dimmed: Bool = false, opens: Bool = true, symbolTint: Color? = nil) {
        self.init(symbol: symbol, title: title, time: time, caption: caption, unread: unread, dimmed: dimmed, opens: opens, symbolTint: symbolTint) { EmptyView() }
    }
}

/// Shared measurements of `FeedRow` and its actions, in points.
public enum FeedMetrics {
    /// A symbol tile with 12 pt above and below, so a one-line and a two-line row match.
    public static let rowHeight = DesignTokens.Size.symbolTile + DesignTokens.Space.page
    /// The accent dot after an unread title.
    public static let unreadDot = DesignTokens.Space.row - DesignTokens.Space.hairline
}

/// A feed's day heading ("Today", "Yesterday", "Earlier this week"), spaced like every list's
/// group heading (`SystemsDesign.groupHeadingTop`).
public struct FeedHeading: View {
    let title: String
    public init(_ title: String) { self.title = title }
    public var body: some View {
        Text(title).font(SystemsDesign.figureLabelFont).foregroundStyle(.secondary)
            .padding(.top, SystemsDesign.groupHeadingTop).padding(.bottom, SystemsDesign.groupHeadingBottom)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A row's small icon action (mark read, clear): secondary until hovered, its name in help.
public struct FeedRowAction: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @State private var hovered = false
    public init(_ title: String, symbol: String, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: DesignTokens.FontSize.caption, weight: .medium))
                .foregroundStyle(hovered ? .primary : .secondary)
                .frame(width: ControlMetrics.smallTarget, height: ControlMetrics.smallTarget)
                .background(hovered ? SystemsDesign.selectedFill : .clear, in: .rect(cornerRadius: SystemsDesign.controlRadius))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}
