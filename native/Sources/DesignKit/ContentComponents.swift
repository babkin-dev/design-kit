import SwiftUI

// Overview cards share the same layout rules on macOS and iOS.

/// SwiftUI probes layouts with unspecified and infinite proposals as well as
/// concrete sizes. Bound the column count before converting it to an integer.
public struct CardGridSizing: Sendable {
    public let columns: Int
    public let width: Double
    public let cardWidth: Double

    /// `balancesRows`: use the fewest columns that keep the same number of rows, so four
    /// items wrap 2 + 2 rather than 3 + 1.
    public init(proposedWidth: Double?, minimumWidth: Double, maximumColumns: Int, spacing: Double, itemCount: Int,
                balancesRows: Bool = false) {
        let spacing = spacing.isFinite ? max(0, spacing) : 0
        let minimumWidth = minimumWidth.isFinite ? max(1, minimumWidth) : 1
        let limit = max(1, min(maximumColumns, itemCount, 1024))
        let idealWidth = minimumWidth * Double(limit) + spacing * Double(limit - 1)
        width = proposedWidth.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil } ?? idealWidth
        var fitting = max(1, min(Double(limit), floor((width + spacing) / (minimumWidth + spacing))))
        if balancesRows, itemCount > 0 {
            let rows = (Double(itemCount) / fitting).rounded(.up)
            fitting = max(1, (Double(itemCount) / rows).rounded(.up))
        }
        columns = Int(fitting)
        cardWidth = max(0, (width - Double(columns - 1) * spacing) / Double(columns))
    }
}

/// Cards side by side, every one the width and height of the tallest; fewer columns as the window narrows.
public struct SystemsCardGrid: Layout {
    public var minimumWidth: CGFloat
    public var maximumColumns: Int
    public var spacing: CGFloat
    public var keepsColumnWidth: Bool
    /// Wrapped rows stay even (2 + 2, not 3 + 1); see `CardGridSizing`.
    public var balancesRows: Bool

    public init(minimumWidth: CGFloat = 360, maximumColumns: Int = 2, spacing: CGFloat = DesignTokens.Space.item, keepsColumnWidth: Bool = false,
                balancesRows: Bool = false) {
        self.minimumWidth = minimumWidth
        self.maximumColumns = maximumColumns
        self.spacing = spacing.isFinite ? max(0, spacing) : 0
        self.keepsColumnWidth = keepsColumnWidth
        self.balancesRows = balancesRows
    }

    private func dimensions(_ proposal: ProposedViewSize, _ subviews: Subviews) -> (Int, CGFloat, CGFloat, CGFloat) {
        let sizing = CardGridSizing(proposedWidth: proposal.width.map { Double($0) }, minimumWidth: Double(minimumWidth), maximumColumns: maximumColumns, spacing: Double(spacing), itemCount: keepsColumnWidth ? maximumColumns : subviews.count, balancesRows: balancesRows)
        let cardWidth = CGFloat(sizing.cardWidth)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: cardWidth, height: nil)).height }.max() ?? 0
        return (sizing.columns, cardWidth, height, CGFloat(sizing.width))
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (columns, _, height, width) = dimensions(proposal, subviews)
        let rows = (subviews.count + columns - 1) / columns
        return CGSize(width: width, height: CGFloat(rows) * height + CGFloat(max(0, rows - 1)) * spacing)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (columns, width, height, _) = dimensions(ProposedViewSize(width: bounds.width, height: nil), subviews)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + CGFloat(index % columns) * (width + spacing), y: bounds.minY + CGFloat(index / columns) * (height + spacing)), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: height))
        }
    }
}

/// One block, one question: a card whose first row is its title, a quiet count or verdict,
/// and its controls on the right (borderless until hovered). Card titles carry no symbol.
public struct CardSection<Accessory: View, Content: View>: View {
    @Environment(\.kitTheme) private var theme
    let title: String
    let icon: String?
    var detail: String?
    var fills: Bool
    let accessory: Accessory
    let content: Content

    /// `fills`: cards side by side stretch to the tallest, so a row of them lines up.
    public init(title: String, icon: String? = nil, detail: String? = nil, fills: Bool = true,
                @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.detail = detail
        self.fills = fills
        self.accessory = accessory()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.metrics.cardPadding) {
            HStack(alignment: .firstTextBaseline, spacing: theme.metrics.rowGap) {
                if theme.showsSectionSymbols, let icon, !icon.isEmpty {
                    Image(systemName: icon).foregroundStyle(theme.secondaryStyle).accessibilityHidden(true)
                }
                Text(title).font(theme.type.cardTitleFont).accessibilityAddTraits(.isHeader)
                if let detail { Text(detail).font(theme.type.captionFont.monospacedDigit()).foregroundStyle(theme.secondaryStyle).lineLimit(1) }
                Spacer(minLength: 8)
                #if os(macOS)
                accessory.buttonStyle(.quiet)
                #else
                accessory
                #endif
            }
            VStack(alignment: .leading, spacing: theme.metrics.itemGap) { content }
        }
        .padding(theme.metrics.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: fills ? .infinity : nil, alignment: .topLeading)
        .systemsCard()
    }
}

public extension CardSection where Accessory == EmptyView {
    init(title: String, icon: String? = nil, detail: String? = nil, fills: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(title: title, icon: icon, detail: detail, fills: fills, accessory: { EmptyView() }, content: content)
    }
}

/// One group of `RecordList` rows, headed by its label alone ("November"). Totals belong in the
/// card's title or the page's FactStrip, never on every group.
public struct RecordGroup<Item: Identifiable>: Identifiable {
    public let id: Date
    public let title: String
    public let items: [Item]
    public init(id: Date, title: String, items: [Item]) {
        self.id = id
        self.title = title
        self.items = items
    }
}

public extension RecordGroup {
    /// A dated table's groups: one untitled group, newest first, unless the rows reach into
    /// another year; then one group per year under the year ("2025").
    static func byYear(_ items: [Item], date: (Item) -> Date?, calendar: Calendar = .current) -> [RecordGroup] {
        let sorted = items.sorted { (date($0) ?? .distantPast) > (date($1) ?? .distantPast) }
        let years = Dictionary(grouping: sorted) { item in date(item).flatMap { calendar.dateInterval(of: .year, for: $0)?.start } ?? .distantPast }
        guard years.count > 1 else { return [RecordGroup(id: .distantPast, title: "", items: sorted)] }
        return years.keys.sorted(by: >).map { start in
            RecordGroup(id: start, title: start == .distantPast ? "Undated" : String(calendar.component(.year, from: start)), items: years[start] ?? [])
        }
    }
}

/// Shared measurements of `RecordList` and `RecordRow`, in points.
public enum RecordMetrics {
    public static let symbolWidth: CGFloat = 24
    public static let dateWidth: CGFloat = 64
    public static let gap: CGFloat = 12
    /// A table row's hover fill reaches this far past its text on both sides.
    public static let rowBleed: CGFloat = 8
    /// A list row's trailing chevron, and the slot column headings keep for it.
    public static let chevronSize: CGFloat = 10
    /// Where a row's title starts when it has a symbol; separators begin there.
    public static func textLeading(dated: Bool) -> CGFloat {
        (dated ? dateWidth + gap : 0) + symbolWidth + gap
    }
}

/// The list look for records: uppercase column
/// headings, groups under their label alone, one-line rows separated by inset lines. A stack inside the
/// page's scroll, so every row takes the height its text needs (a nested `List` clipped rows).
public struct RecordList<Item: Identifiable, Row: View>: View {
    @Environment(\.kitTheme) private var theme
    let groups: [RecordGroup<Item>]
    let columns: (lead: String, trailing: [(String, CGFloat)])?
    let dated: Bool
    let row: (Item) -> Row

    /// `columns`: headings for the trailing figures, each with its width, only when a value
    /// alone could be read two ways (Distance and Time). `dated`: rows lead with a date column.
    public init(groups: [RecordGroup<Item>], columns: (lead: String, trailing: [(String, CGFloat)])? = nil,
                dated: Bool = false, @ViewBuilder row: @escaping (Item) -> Row) {
        self.groups = groups
        self.columns = columns
        self.dated = dated
        self.row = row
    }

    public var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if let columns {
                // Short uppercase headings keep columns aligned.
                HStack(spacing: RecordMetrics.gap) {
                    if dated {
                        EyebrowText("Date").frame(width: RecordMetrics.dateWidth, alignment: .leading)
                    }
                    EyebrowText(columns.lead)
                        .padding(.leading, RecordMetrics.symbolWidth + RecordMetrics.gap)
                    Spacer()
                    ForEach(Array(columns.trailing.enumerated()), id: \.offset) { _, column in
                        EyebrowText(column.0).frame(width: column.1, alignment: .trailing)
                    }
                    if !dated { Color.clear.frame(width: RecordMetrics.chevronSize, height: 1) }
                }
                .padding(.horizontal, dated ? RecordMetrics.rowBleed : 0)
                .padding(.bottom, DesignTokens.Space.row)
                SystemsHairline()
            }
            ForEach(groups) { group in
                // A group without a title is one ungrouped list (posts sorted by views).
                if !group.title.isEmpty {
                    Text(group.title).font(theme.type.rowTitleFont)
                        .padding(.top, group.id == groups.first?.id && columns == nil ? 0 : SystemsDesign.groupHeadingTop)
                        .padding(.bottom, SystemsDesign.groupHeadingBottom)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    // Dated rows read as a table, so their lines run the full width.
                    if index > 0 { SystemsHairline().padding(.leading, dated ? 0 : RecordMetrics.textLeading(dated: false)) }
                    row(item)
                }
            }
        }
    }
}

/// One `RecordList` row on one line: an optional date column ("Nov 26"), a quiet symbol, the
/// title (with an optional short caption after it), right-aligned figures. A row that opens
/// something (`opens`) highlights on hover; a list row adds a chevron, a dated table row does not
/// (rules/primitives/record-list.md). Wrap it in a plain-style Button when it opens something.
public struct RecordRow<Figures: View>: View {
    @Environment(\.kitTheme) private var theme
    let icon: String
    let title: String
    let caption: String?
    let date: String?
    let opens: Bool
    let figures: Figures
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(icon: String, title: String, caption: String? = nil, date: String? = nil, chevron: Bool = false,
                @ViewBuilder figures: () -> Figures) {
        self.icon = icon
        self.title = title
        self.caption = caption
        self.date = date
        self.opens = chevron
        self.figures = figures()
    }

    public var body: some View {
        HStack(spacing: RecordMetrics.gap) {
            if let date {
                Text(date).font(theme.type.bodyFont).monospacedDigit().foregroundStyle(theme.secondaryStyle)
                    .lineLimit(1).frame(width: RecordMetrics.dateWidth, alignment: .leading)
            }
            Image(systemName: icon).font(.system(size: DesignTokens.FontSize.body, weight: .medium)).foregroundStyle(theme.secondaryStyle)
                .frame(width: RecordMetrics.symbolWidth).accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: theme.metrics.rowGap) {
                Text(title).font(theme.type.rowTitleFont).lineLimit(1)
                if let caption { Text(caption).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle).lineLimit(1) }
            }
            .layoutPriority(1)
            Spacer(minLength: 8)
            figures
            if opens && date == nil { Image(systemName: "chevron.right").font(.system(size: RecordMetrics.chevronSize, weight: .semibold)).foregroundStyle(.tertiary) }
        }
        .frame(minHeight: DesignTokens.Size.target)
        .padding(.vertical, 4)
        .padding(.horizontal, date == nil ? 0 : RecordMetrics.rowBleed)
        .background {
            RoundedRectangle(cornerRadius: theme.metrics.controlRadius, style: .continuous)
                .fill(opens && hovered ? theme.colors.hoverFill : .clear)
        }
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .animation(DesignMotion.respecting(reduceMotion || !theme.animationsEnabled, DesignMotion.hover), value: hovered)
    }
}

/// A page's lead figures: two to five in one card, split by hairlines, each a small grey label
/// over a large light value and at most one short note. Too narrow for one row, they wrap into an
/// even grid without dividers (four facts as 2 + 2, never 3 + 1).
/// `footer` holds what belongs to the figures.
public struct FactStrip: View {
    @Environment(\.kitTheme) private var theme
    public struct Fact: Identifiable {
        public let title: String
        public let value: String
        public var note: String?
        /// The state the value puts it in, drawn with `StatusLabel`
        /// before the note; the value itself stays in the text colour.
        public var status: Status?
        public var id: String { title }
        public init(title: String, value: String, note: String? = nil, status: Status? = nil) {
            self.title = title
            self.value = value
            self.note = note
            self.status = status
        }
    }
    /// A word and its symbol in a tone: never a colour on its own.
    public struct Status {
        public let title: String
        public let systemImage: String
        public let tone: StatusTone
        public init(_ title: String, systemImage: String, tone: StatusTone) {
            self.title = title
            self.systemImage = systemImage
            self.tone = tone
        }
    }
    let facts: [Fact]
    let footer: AnyView?

    public init(facts: [Fact], footer: AnyView? = nil) {
        self.facts = facts
        self.footer = footer
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(facts.enumerated()), id: \.element.id) { index, fact in
                        if index > 0 { Rectangle().fill(theme.colors.cardOutline).frame(width: 1).padding(.horizontal, 24) }
                        figure(fact).frame(minWidth: 120, idealWidth: 120, maxWidth: .infinity, alignment: .leading)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                SystemsCardGrid(minimumWidth: 132, maximumColumns: max(facts.count, 1), spacing: 24, balancesRows: true) {
                    ForEach(facts) { figure($0).frame(maxWidth: .infinity, alignment: .leading) }
                }
            }
            if let footer { footer }
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .systemsCard()
    }

    private func figure(_ fact: Fact) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(fact.title).font(theme.type.figureLabelFont).foregroundStyle(theme.secondaryStyle)
            let parts = Self.split(fact.value)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                // Always the text colour: what a figure means is in its note, never a grey value.
                Text(parts.number).font(theme.type.figureFont).monospacedDigit().foregroundStyle(.primary)
                if let unit = parts.unit { Text(unit).font(theme.type.bodyFont).foregroundStyle(theme.secondaryStyle) }
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            if let status = fact.status {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    StatusLabel(status.title, systemImage: status.systemImage, tone: status.tone).labelStyle(CompactLabelStyle())
                    if let note = fact.note { Text("· " + note).foregroundStyle(theme.secondaryStyle) }
                }.font(theme.type.captionFont)
            } else if let note = fact.note {
                Text(note).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// "2,343 kcal" → ("2,343", "kcal"); a value that does not start with a number stays whole.
    public static func split(_ value: String) -> (number: String, unit: String?) {
        guard let space = value.firstIndex(of: " "), let first = value.first,
              first.isNumber || "−-+".contains(first) else { return (value, nil) }
        return (String(value[..<space]), String(value[value.index(after: space)...]))
    }
}

/// A row's symbol on a small soft tile (entity rows, service logos).
public struct SymbolTile: View {
    @Environment(\.kitTheme) private var theme
    let symbol: String
    let size: CGFloat
    let tint: Color?
    public init(symbol: String, size: CGFloat = DesignTokens.Size.symbolTile, tint: Color? = nil) {
        self.symbol = symbol
        self.size = size
        self.tint = tint
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        shape.fill(tint.map { $0.opacity(0.15) } ?? theme.colors.hoverFill)
            .overlay { shape.strokeBorder(theme.colors.cardOutline, lineWidth: 1) }
            .overlay { Image(systemName: symbol).font(.system(size: size * 0.44, weight: .medium)).foregroundStyle(tint ?? theme.colors.secondary ?? .secondary) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Tiny uppercase monospaced words for column headings and group labels.
public struct EyebrowText: View {
    @Environment(\.kitTheme) private var theme
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View { Text(text.uppercased()).font(theme.type.eyebrowFont).tracking(0.7).foregroundStyle(theme.secondaryStyle) }
}

/// Amounts from zero as a grid of dots, the design system's signature chart: each column a
/// bucket, filled from the bottom in proportion to the largest. Drawn once per size change.
public struct DotBars: View {
    @Environment(\.kitTheme) private var theme
    let values: [Double]
    let labels: [Int: String]
    let height: CGFloat
    private let explicitTint: Color?
    private var tint: Color { explicitTint ?? theme.colors.chart }
    /// `labels`: words under some columns ("Nov 1"), by column index.
    public init(values: [Double], labels: [Int: String], height: CGFloat = SystemsDesign.plotHeight, tint: Color? = nil) {
        self.values = values.map { $0.isFinite && $0 > 0 ? $0 : 0 }
        self.labels = labels
        self.height = height.isFinite ? max(0, height) : 0
        self.explicitTint = tint
    }
    static func scale(_ values: [Double]) -> Double {
        values.lazy.filter { $0.isFinite && $0 > 0 }.max() ?? 1
    }

    public var body: some View {
        let top = Self.scale(values)
        VStack(spacing: 8) {
            Canvas { context, size in
                let columns = max(values.count, 1)
                let pitch = size.width / CGFloat(columns)
                let cell = min(pitch, 18)
                guard cell.isFinite, cell > 0, size.height.isFinite, size.height > 0 else { return }
                let rows = Int(min(512, max(4, size.height / cell)))
                let rowHeight = size.height / CGFloat(rows)
                let dot = min(cell, rowHeight) * 0.64
                for (column, value) in values.enumerated() {
                    let filled = value > 0 ? Int((value / top * Double(rows)).rounded(.up)) : 0
                    let x = CGFloat(column) * pitch + (pitch - dot) / 2
                    for row in 0..<rows {
                        let y = size.height - CGFloat(row + 1) * rowHeight + (rowHeight - dot) / 2
                        context.fill(Path(roundedRect: CGRect(x: x, y: y, width: dot, height: dot), cornerRadius: dot * 0.28),
                                     with: .color(row < filled ? tint : theme.colors.emptyFill))
                    }
                }
            }
            .frame(height: height)
            HStack(spacing: 0) {
                ForEach(values.indices, id: \.self) { index in
                    Text(labels[index] ?? "").font(.system(size: DesignTokens.FontSize.eyebrow)).foregroundStyle(theme.secondaryStyle).fixedSize().frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityChildren {
            ForEach(values.indices, id: \.self) { index in
                Text(labels[index] ?? "Column \(index + 1)")
                    .accessibilityValue(values[index].formatted())
            }
        }
    }
}

/// Bars preserve the order and display strings supplied by the host.
public struct BarList: View {
    @Environment(\.kitTheme) private var theme
    public struct Item: Identifiable {
        public let label: String
        public let symbol: String
        public let value: Double
        public let display: String
        public var id: String { label }
        public init(label: String, symbol: String, value: Double, display: String) {
            self.label = label
            self.symbol = symbol
            self.value = value
            self.display = display
        }
    }
    let items: [Item]
    public init(items: [Item]) { self.items = items }
    public var body: some View {
        let top = DotBars.scale(items.map(\.value))
        VStack(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                // The value sits in its own column beside the track, so a bar never ends partway through its label.
                HStack(spacing: 16) {
                    ZStack(alignment: .leading) {
                        GeometryReader { geometry in
                            RoundedRectangle(cornerRadius: theme.metrics.controlRadius, style: .continuous).fill(theme.colors.chart.opacity(0.17))
                                .frame(width: geometry.size.width * (MetricReading.normalized(item.value / top) ?? 0))
                        }
                        HStack(spacing: 8) {
                            Image(systemName: item.symbol).font(.system(size: 11, weight: .medium)).foregroundStyle(theme.colors.chart).frame(width: 16)
                            Text(item.label).font(theme.type.bodyFont).lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                    }
                    Text(item.display).font(theme.type.bodyFont).monospacedDigit().foregroundStyle(theme.secondaryStyle)
                        .lineLimit(1)
                        .frame(width: 88, alignment: .trailing)
                }
                .frame(height: 30)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// How full something is: a storage disk, a memory reading, a budget. One rounded track, filled
/// from the left in the accent, or in a status tone when its owner says the level needs a look.
/// Never colour alone: the words beside it say the level (rules/primitives/level-bar.md).
public struct LevelBar: View {
    @Environment(\.kitTheme) private var theme
    let fraction: Double
    private let explicitTint: Color?
    private var tint: Color { explicitTint ?? theme.colors.chart }
    let height: CGFloat
    public init(fraction: Double, tint: Color? = nil, height: CGFloat = 6) {
        self.fraction = MetricReading.normalized(fraction) ?? 0
        self.explicitTint = tint
        self.height = height.isFinite ? max(0, height) : 0
    }
    public var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width * min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(theme.colors.emptyFill)
                Capsule().fill(tint).frame(width: fraction > 0 ? min(geometry.size.width, max(width, height)) : 0)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue("\(Int((min(max(fraction, 0), 1) * 100).rounded()))%")
    }
}

/// A level's recent course beside its figure: a thin line over a soft wash, on a fixed scale so
/// two cards compare. A missing reading (`nil`) breaks the line: a gap is never drawn as zero or
/// bridged by a straight line, and a reading with no neighbours is a short dash.
public struct Sparkline: View {
    @Environment(\.kitTheme) private var theme
    let values: [Double?]
    let range: ClosedRange<Double>
    private let explicitTint: Color?
    private var tint: Color { explicitTint ?? theme.colors.chart }
    let height: CGFloat

    public init(values: [Double?], range: ClosedRange<Double>, tint: Color? = nil,
                height: CGFloat = DesignTokens.Size.sparklineHeight) {
        self.values = values
        self.range = range
        self.explicitTint = tint
        self.height = height.isFinite ? max(0, height) : 0
    }

    /// Runs of consecutive readings; every missing or non-finite value ends one.
    static func runs(_ values: [Double?]) -> [[(index: Int, value: Double)]] {
        var runs: [[(index: Int, value: Double)]] = []
        var current: [(index: Int, value: Double)] = []
        for (index, value) in values.enumerated() {
            if let value, value.isFinite { current.append((index, value)); continue }
            if !current.isEmpty { runs.append(current); current = [] }
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }

    public var body: some View {
        let runs = Self.runs(values)
        GeometryReader { geometry in
            let line = DesignTokens.Size.sparklineLine
            let size = geometry.size
            let step = values.count > 1 ? size.width / CGFloat(values.count - 1) : size.width
            let span = max(range.upperBound - range.lowerBound, .ulpOfOne)
            let x = { (index: Int) in values.count > 1 ? CGFloat(index) * step : size.width }
            let y = { (value: Double) in
                let share = MetricReading.normalized((value - range.lowerBound) / span) ?? 0
                return line / 2 + (size.height - line) * (1 - CGFloat(share))
            }
            ZStack {
                ForEach(runs.indices, id: \.self) { number in
                    let run = runs[number]
                    let points = run.count == 1
                        ? [CGPoint(x: max(x(run[0].index) - step / 2, 0), y: y(run[0].value)),
                           CGPoint(x: min(x(run[0].index) + step / 2, size.width), y: y(run[0].value))]
                        : run.map { CGPoint(x: x($0.index), y: y($0.value)) }
                    Path { path in
                        path.addLines(points)
                        path.addLine(to: CGPoint(x: points[points.count - 1].x, y: size.height))
                        path.addLine(to: CGPoint(x: points[0].x, y: size.height))
                        path.closeSubpath()
                    }
                    .fill(tint.opacity(0.15))
                    Path { $0.addLines(points) }
                        .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true) // the figure beside it says the level
    }
}

/// A small triangle beside a figure that needs a look, its words in the tooltip and for
/// VoiceOver. It sits in the figure's line, so a card with one is the same size as one without.
public struct WarningMark: View {
    @Environment(\.kitTheme) private var theme
    let words: String
    private let explicitTint: Color?
    private var tint: Color { explicitTint ?? theme.colors.warning }

    public init(_ words: String, tint: Color? = nil) {
        self.words = words
        self.explicitTint = tint
    }

    public var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .imageScale(.small)
            .foregroundStyle(tint)
            .help(words)
            .accessibilityLabel(words)
    }
}

/// A task's checkbox as a circle: empty, or filled with a check.
public struct CircleCheckboxStyle: ToggleStyle {
    private let showsLabel: Bool
    @Environment(\.kitTheme) private var theme
    public init(showsLabel: Bool = false) { self.showsLabel = showsLabel }
    public func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: theme.metrics.rowGap) {
                ZStack {
                    Circle().strokeBorder(configuration.isOn ? theme.colors.control : Color.secondary.opacity(0.7), lineWidth: 1.5)
                    if configuration.isOn {
                        Circle().fill(theme.colors.control)
                        Image(systemName: "checkmark").font(.system(size: 8, weight: .bold)).foregroundStyle(theme.colors.onControl)
                    }
                }
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
                if showsLabel { configuration.label }
            }
            .frame(minWidth: theme.metrics.minimumTarget, minHeight: theme.metrics.minimumTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.automatic)
        }
    }
}

/// A label with a small icon close to its words.
public struct CompactLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) { configuration.icon; configuration.title }
    }
}

/// A one-point line between rows inside a card.
public struct SystemsHairline: View {
    @Environment(\.kitTheme) private var theme
    public init() {}
    public var body: some View { Rectangle().fill(theme.colors.cardOutline).frame(height: 1) }
}
