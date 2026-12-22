import SwiftUI

/// A wide row for a feed of items (rules/primitives/feed-row.md).
/// What it is reads from its symbol (a calendar for an invitation, the task's type for a task),
/// never a text tag; the title over one quiet line that starts with the time; the row's own
/// actions on the right. A row that opens something says so with the grey hover alone, no chevron. `unread` adds an accent dot; `dimmed` greys the row in place.
public struct FeedRow<Actions: View>: View {
    @Environment(\.kitTheme) private var theme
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
        HStack(spacing: theme.metrics.itemGap) {
            SymbolTile(symbol: symbol, tint: symbolTint)
            VStack(alignment: .leading, spacing: SystemsDesign.titleCaptionGap) {
                HStack(spacing: theme.metrics.rowGap) {
                    Text(title).font(theme.type.rowTitleFont).fontWeight(unread ? .semibold : .medium).lineLimit(1)
                    if unread {
                        Circle().fill(theme.colors.control).frame(width: FeedMetrics.unreadDot, height: FeedMetrics.unreadDot)
                            .accessibilityLabel("Unread")
                    }
                }
                Text(([time] + [caption].compactMap { $0 }).joined(separator: " · "))
                    .font(theme.type.captionFont).monospacedDigit().foregroundStyle(theme.secondaryStyle).lineLimit(1)
            }
            .layoutPriority(1)
            Spacer(minLength: theme.metrics.itemGap)
            actions
        }
        .padding(.horizontal, theme.metrics.itemGap)
        .frame(minHeight: FeedMetrics.rowHeight)
        .opacity(dimmed ? SystemsDesign.dimmedOpacity : 1)
        .background {
            RoundedRectangle(cornerRadius: theme.metrics.rowRadius, style: .continuous)
                .fill(hovered && opens ? theme.colors.hoverFill : theme.colors.cardBackground)
        }
        .overlay {
            RoundedRectangle(cornerRadius: theme.metrics.rowRadius, style: .continuous)
                .strokeBorder(theme.colors.cardOutline, lineWidth: 1)
        }
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(DesignMotion.respecting(reduceMotion || !theme.animationsEnabled, DesignMotion.hover), value: hovered)
        .animation(DesignMotion.respecting(reduceMotion || !theme.animationsEnabled, DesignMotion.quick), value: dimmed)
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
    @Environment(\.kitTheme) private var theme
    let title: String
    public init(_ title: String) { self.title = title }
    public var body: some View {
        Text(title).font(theme.type.figureLabelFont).foregroundStyle(theme.secondaryStyle)
            .padding(.top, SystemsDesign.groupHeadingTop).padding(.bottom, SystemsDesign.groupHeadingBottom)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A row's small icon action (mark read, clear): secondary until hovered, its name in help.
public struct FeedRowAction: View {
    @Environment(\.kitTheme) private var theme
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
                .background(hovered ? theme.colors.selectedFill : .clear, in: .rect(cornerRadius: theme.metrics.controlRadius))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}
