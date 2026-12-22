import SwiftUI

/// Parts of a whole as one rounded bar, each part its own colour, a hairline gap between them.
/// Colours mean something (a family, a stage), never rank; the rows under it carry the words.
public struct ProportionBar: View {
    @Environment(\.kitTheme) private var theme
    let shares: [Double]
    let colors: [Color]
    let height: CGFloat

    public init(shares: [Double], colors: [Color], height: CGFloat = DesignTokens.Space.row + DesignTokens.Space.hairline) {
        let parts = shares.map { $0.isFinite && $0 > 0 ? $0 : 0 }
        let scale = max(parts.max() ?? 0, 1)
        self.shares = parts.map { $0 / scale }
        self.colors = colors
        self.height = height
    }

    public var body: some View {
        GeometryReader { proxy in
            let gap = DesignTokens.Space.hairline
            let total = max(shares.reduce(0) { $0 + max($1, 0) }, .leastNonzeroMagnitude)
            let room = max(proxy.size.width - gap * CGFloat(max(shares.count - 1, 0)), 0)
            HStack(spacing: gap) {
                ForEach(Array(shares.enumerated()), id: \.offset) { index, share in
                    Rectangle().fill(colors.indices.contains(index) ? colors[index] : theme.colors.emptyFill)
                        .frame(width: room * (share / total))
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: height)
        .accessibilityElement()
    }
}

/// One part of a `ProportionBar`: its swatch, name, amount and share.
public struct ShareRow: View {
    @Environment(\.kitTheme) private var theme
    let title: String
    let color: Color
    let value: String
    let share: String?

    public init(_ title: String, color: Color, value: String, share: String? = nil) {
        self.title = title
        self.color = color
        self.value = value
        self.share = share
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: theme.metrics.rowGap) {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.bar).fill(color)
                .frame(width: theme.metrics.rowGap, height: theme.metrics.rowGap)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                .accessibilityHidden(true)
            Text(title)
            Spacer(minLength: theme.metrics.itemGap)
            Text(value).monospacedDigit()
            if let share {
                Text(share).monospacedDigit().foregroundStyle(theme.secondaryStyle)
                    .frame(width: BaselineRow.trailingWidth / 2, alignment: .trailing)
            }
        }
        .font(theme.type.bodyFont)
        .accessibilityElement(children: .combine)
    }
}

/// A reading on one line: its symbol in its family's colour, its name, the value in the text
/// colour, and a host-supplied baseline quietly at the end ("usual 52"). Missing is a dash,
/// never zero.
public struct BaselineRow: View {
    @Environment(\.kitTheme) private var theme
    /// The quiet column's width, so the values of every row line up.
    public static let trailingWidth: CGFloat = 84

    let title: String
    let symbol: String
    let tint: Color?
    let value: String
    let baseline: String?

    public init(_ title: String, symbol: String, tint: Color? = nil, value: String, baseline: String? = nil) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.value = value
        self.baseline = baseline
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: theme.metrics.rowGap) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).foregroundStyle(tint ?? theme.colors.secondary ?? .secondary).frame(width: SystemsDesign.symbolWidth)
            }
            Spacer(minLength: theme.metrics.itemGap)
            Text(value).monospacedDigit()
            Text(baseline ?? " ").monospacedDigit().foregroundStyle(theme.secondaryStyle)
                .frame(width: Self.trailingWidth, alignment: .trailing)
        }
        .font(theme.type.bodyFont)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
