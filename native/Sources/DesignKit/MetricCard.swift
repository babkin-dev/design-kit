import SwiftUI

/// Display values are formatted by the host. A missing fraction omits the meter.
public struct MetricReading: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let value: String
    public let fraction: Double?
    public let samples: [Double?]
    public let note: String?

    public init(id: String, label: String, value: String, fraction: Double? = nil,
                samples: [Double?] = [], note: String? = nil) {
        self.id = id
        self.label = label
        self.value = value
        self.fraction = Self.normalized(fraction)
        self.samples = samples.map(Self.normalized)
        self.note = note
    }

    static func normalized(_ value: Double?) -> Double? {
        guard let value, value.isFinite else { return nil }
        return min(1, max(0, value))
    }
}

public struct MetricGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String?
    public let rows: [MetricReading]

    public init(id: String, title: String, detail: String? = nil, rows: [MetricReading]) {
        self.id = id
        self.title = title
        self.detail = detail
        self.rows = rows
    }
}

public struct MetricRow: View {
    private let reading: MetricReading
    private let tint: Color?
    @Environment(\.kitTheme) private var theme

    public init(_ reading: MetricReading, tint: Color? = nil) {
        self.reading = reading
        self.tint = tint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(reading.label).fixedSize()
                    Spacer()
                    Text(reading.value).monospacedDigit().fixedSize()
                }
                VStack(alignment: .leading) {
                    Text(reading.label)
                    Text(reading.value).monospacedDigit()
                }
            }
            .font(theme.type.bodyFont)
            if reading.samples.contains(where: { $0 != nil }) {
                Sparkline(values: reading.samples, range: 0...1, tint: tint ?? theme.colors.chart)
                    .accessibilityHidden(true)
            }
            if let fraction = reading.fraction {
                LevelBar(fraction: fraction, tint: tint ?? theme.colors.chart)
                    .accessibilityHidden(true)
            }
            if let note = reading.note {
                Text(note).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

public struct MetricCard: View {
    private let group: MetricGroup
    private let tint: Color?
    public init(_ group: MetricGroup, tint: Color? = nil) {
        self.group = group
        self.tint = tint
    }

    public var body: some View {
        CardSection(title: group.title, detail: group.detail) {
            ForEach(group.rows) { row in MetricRow(row, tint: tint) }
        }
    }
}
