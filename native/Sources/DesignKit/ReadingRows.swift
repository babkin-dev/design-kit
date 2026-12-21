import SwiftUI

// The rows inside a reading card (Body → Activity's Last night and Vitals): parts of a whole as
// one bar over a row per part, and readings beside the person's usual value (rules/primitives/figures.md).

/// Parts of a whole as one rounded bar, each part its own colour, a hairline gap between them.
/// Colours mean something (a family, a stage), never rank; the rows under it carry the words.
public struct ProportionBar: View {
    let shares: [Double]
    let colors: [Color]
    let height: CGFloat

    public init(shares: [Double], colors: [Color], height: CGFloat = DesignTokens.Space.row + DesignTokens.Space.hairline) {
        self.shares = shares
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
                    Rectangle().fill(colors.indices.contains(index) ? colors[index] : SystemsDesign.emptyFill)
                        .frame(width: room * max(share, 0) / total)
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
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Space.row) {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.bar).fill(color)
                .frame(width: DesignTokens.Space.row, height: DesignTokens.Space.row)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                .accessibilityHidden(true)
            Text(title)
            Spacer(minLength: DesignTokens.Space.item)
            Text(value).monospacedDigit()
            if let share {
                Text(share).monospacedDigit().foregroundStyle(.secondary)
                    .frame(width: BaselineRow.trailingWidth / 2, alignment: .trailing)
            }
        }
        .font(SystemsDesign.bodyFont)
        .accessibilityElement(children: .combine)
    }
}

/// A reading on one line: its symbol in its family's colour, its name, the value in the text
/// colour, and the person's usual value quietly at the end ("usual 52"). Missing is a dash,
/// never zero.
public struct BaselineRow: View {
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
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Space.row) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).foregroundStyle(tint ?? .secondary).frame(width: SystemsDesign.symbolWidth)
            }
            Spacer(minLength: DesignTokens.Space.item)
            Text(value).monospacedDigit()
            Text(baseline ?? " ").monospacedDigit().foregroundStyle(.secondary)
                .frame(width: Self.trailingWidth, alignment: .trailing)
        }
        .font(SystemsDesign.bodyFont)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
