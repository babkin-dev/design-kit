#if os(macOS)
import SwiftUI

/// A dense feed row for inside a section or card: a small bare SF Symbol, the 13 pt title over
/// one quiet line that starts with the time, and the row's actions on the right. No tile, border
/// or card of its own; hover is a neutral fill that bleeds `RecordMetrics.rowBleed` past the text.
/// The caller wraps it in a Button when it opens something and draws the separators, inset by
/// `RecordMetrics.textLeading(dated: false)` to start under the title.
public struct FlatFeedRow<Actions: View>: View {
    @Environment(\.kitTheme) private var theme
    let symbol: String
    let symbolTint: Color?
    let title: String
    let time: String
    let caption: String?
    let dimmed: Bool
    let interactive: Bool
    let actions: Actions
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `time`: "11:20 AM" or "Nov 27, 10:15 AM", first on the quiet line under the title.
    /// `dimmed` greys the row in place (a read item).
    public init(symbol: String, title: String, time: String, caption: String? = nil, dimmed: Bool = false,
                symbolTint: Color? = nil, interactive: Bool = true, @ViewBuilder actions: () -> Actions) {
        self.symbol = symbol
        self.symbolTint = symbolTint
        self.title = title
        self.time = time
        self.caption = caption
        self.dimmed = dimmed
        self.interactive = interactive
        self.actions = actions()
    }

    private var detail: String {
        ([time] + [caption].compactMap { $0 }).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    public var body: some View {
        HStack(alignment: .center, spacing: RecordMetrics.gap) {
            HStack(alignment: .firstTextBaseline, spacing: RecordMetrics.gap) {
                Image(systemName: symbol)
                    .font(.system(size: DesignTokens.FontSize.body, weight: .medium))
                    .foregroundStyle(symbolTint ?? theme.colors.secondary ?? .secondary)
                    .frame(width: RecordMetrics.symbolWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SystemsDesign.titleCaptionGap) {
                    Text(title).font(theme.type.rowTitleFont).lineLimit(1)
                    if !detail.isEmpty {
                        Text(detail).font(theme.type.captionFont).monospacedDigit().foregroundStyle(theme.secondaryStyle).lineLimit(1)
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .opacity(dimmed ? SystemsDesign.dimmedOpacity : 1)
            .layoutPriority(1)
            Spacer(minLength: RecordMetrics.gap)
            actions.fixedSize(horizontal: true, vertical: false)
        }
        .padding(.vertical, theme.metrics.rowGap - DesignTokens.Space.hairline)
        .frame(minHeight: DesignTokens.Size.target)
        .background {
            RoundedRectangle(cornerRadius: theme.metrics.controlRadius, style: .continuous)
                .fill(hovered ? theme.colors.hoverFill : .clear)
                .padding(.horizontal, -RecordMetrics.rowBleed)
        }
        .contentShape(Rectangle())
        .onHover { hovered = interactive && $0 }
        .animation(DesignMotion.respecting(reduceMotion || !theme.animationsEnabled, DesignMotion.hover), value: hovered)
        .animation(DesignMotion.respecting(reduceMotion || !theme.animationsEnabled, DesignMotion.quick), value: dimmed)
    }
}

public extension FlatFeedRow where Actions == EmptyView {
    init(symbol: String, title: String, time: String, caption: String? = nil, dimmed: Bool = false, symbolTint: Color? = nil, interactive: Bool = true) {
        self.init(symbol: symbol, title: title, time: time, caption: caption, dimmed: dimmed, symbolTint: symbolTint, interactive: interactive) { EmptyView() }
    }
}
/// Consecutive rows share one surface with hairlines aligned to the text.
public struct FlatFeedList<Data: RandomAccessCollection, ID: Hashable, Row: View>: View {
    private let data: Data
    private let id: KeyPath<Data.Element, ID>
    private let row: (Data.Element) -> Row

    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder row: @escaping (Data.Element) -> Row) {
        self.data = data
        self.id = id
        self.row = row
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(data, id: id) { item in
                if item[keyPath: id] != data.first?[keyPath: id] {
                    Divider().padding(.leading, RecordMetrics.textLeading(dated: false))
                }
                row(item)
            }
        }
    }
}
#endif
