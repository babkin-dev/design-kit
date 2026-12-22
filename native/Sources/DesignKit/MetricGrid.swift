import SwiftUI

/// Metric card columns: as many as fit at `minimumWidth`, sharing the whole width. The count
/// follows the width, never the number of metrics, so one metric on a wide window keeps a
/// column's width instead of stretching across the page.
struct MetricColumns: Equatable, Sendable {
    /// More columns than any screen holds at the minimum; bounds the integer conversion.
    static let columnLimit = 32

    let columns: Int
    let width: Double
    let cardWidth: Double

    /// An unspecified or infinite proposal reports up to three columns at the minimum width.
    init(proposedWidth: Double?, minimumWidth: Double, spacing: Double, itemCount: Int) {
        let minimum = max(minimumWidth.isFinite ? minimumWidth : 1, 1)
        let gap = max(spacing.isFinite ? spacing : 0, 0)
        if let proposed = proposedWidth, proposed.isFinite, proposed >= 0 {
            width = proposed
            columns = Int(max(1, min(Double(Self.columnLimit), floor((proposed + gap) / (minimum + gap)))))
        } else {
            columns = max(1, min(itemCount, 3))
            width = minimum * Double(columns) + gap * Double(columns - 1)
        }
        cardWidth = max(0, (width - Double(columns - 1) * gap) / Double(columns))
    }
}

/// Places metric cards by `MetricColumns`, leading-aligned, each row as tall as its tallest card.
public struct MetricGrid: Layout {
    public init(minimumWidth: CGFloat = SystemsDesign.metricColumnWidth, spacing: CGFloat = DesignTokens.Space.item) {
        self.minimumWidth = minimumWidth.isFinite ? max(1, minimumWidth) : SystemsDesign.metricColumnWidth
        self.spacing = spacing.isFinite ? max(0, spacing) : 0
    }

    let minimumWidth: CGFloat
    let spacing: CGFloat

    private func measure(width: CGFloat?, subviews: Subviews) -> (sizing: MetricColumns, rows: [CGFloat]) {
        let sizing = MetricColumns(proposedWidth: width.map { Double($0) }, minimumWidth: Double(minimumWidth),
                                       spacing: Double(spacing), itemCount: subviews.count)
        let proposal = ProposedViewSize(width: CGFloat(sizing.cardWidth), height: nil)
        let rows = stride(from: 0, to: subviews.count, by: sizing.columns).map { start in
            subviews[start..<min(start + sizing.columns, subviews.count)].map { $0.sizeThatFits(proposal).height }.max() ?? 0
        }
        return (sizing, rows)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (sizing, rows) = measure(width: proposal.width, subviews: subviews)
        return CGSize(width: CGFloat(sizing.width), height: rows.reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1)))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (sizing, rows) = measure(width: bounds.width, subviews: subviews)
        let cardWidth = CGFloat(sizing.cardWidth)
        var y = bounds.minY
        for (row, height) in rows.enumerated() {
            for column in 0..<sizing.columns {
                let index = row * sizing.columns + column
                guard index < subviews.count else { break }
                subviews[index].place(at: CGPoint(x: bounds.minX + CGFloat(column) * (cardWidth + spacing), y: y),
                                      anchor: .topLeading, proposal: ProposedViewSize(width: cardWidth, height: height))
            }
            y += height + spacing
        }
    }
}
