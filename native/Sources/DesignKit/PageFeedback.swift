import SwiftUI

#if os(macOS)

/// The one look for a page or panel with nothing to show: still loading, empty, or failed.
/// Inline "showing older data" notices stay `SystemsEmptyPanel`.
public struct PageStatus: View {
    public enum Kind { case loading, empty, failed }
    let kind: Kind
    let title: String
    var detail: String? = nil
    var symbol: String? = nil
    var retry: (() -> Void)? = nil
    /// The one next step an empty state offers ("Show 1 Year", "Log This Day").
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    public init(kind: Kind, title: String, detail: String? = nil, symbol: String? = nil, retry: (() -> Void)? = nil,
                actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.retry = retry
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        ContentUnavailableView {
            if kind == .loading {
                ProgressView().controlSize(.small)
                Text(title)
            } else {
                Label(title, systemImage: symbol ?? (kind == .failed ? "exclamationmark.triangle" : "tray"))
            }
        } description: {
            if let detail { Text(detail) }
        } actions: {
            if let retry { Button("Retry", action: retry) }
            if let actionTitle, let action { Button(actionTitle, action: action) }
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}

/// One history control in the native toolbar for every section that has a range: `ToolbarSegments` on the Mac, a stock segmented Picker on the iPhone.
public struct HistoryRangePicker: View {
    @Binding var selection: String
    var options: [String]
    var loading: Bool

    public init(selection: Binding<String>, options: [String], loading: Bool = false) {
        _selection = selection
        self.options = options
        self.loading = loading
    }
    public var body: some View {
        #if os(macOS)
        ToolbarSegments("History range", selection: $selection, options: options.map { ($0, Self.title($0)) })
            .help("Time range shown on this page")
            .overlay(alignment: .leading) { if loading { ProgressView().controlSize(.small).offset(x: -24).accessibilityLabel("Loading history") } }
        #else
        Picker("History range", selection: $selection) {
            ForEach(options, id: \.self) { option in Text(Self.title(option)).tag(option) }
        }
        .pickerStyle(.segmented).labelsHidden().fixedSize()
        .help("Time range shown on this page")
        .overlay(alignment: .leading) { if loading { ProgressView().controlSize(.small).offset(x: -24).accessibilityLabel("Loading history") } }
        #endif
    }

    /// The range in words, as Calendar names its scale: "7d" is Week, "30d" Month, "1y" Year.
    public static func title(_ option: String) -> String {
        switch option {
        case "24h": "Day"
        case "7d": "Week"
        case "30d": "Month"
        case "90d": "Quarter"
        case "1y": "Year"
        default: option
        }
    }
}

#endif

/// Presentation severity shared by apps. Each domain supplies its own state and wording.
public enum StatusTone: Sendable {
    case success, warning, failure, accent, neutral

    public var color: Color {
        switch self {
        case .success: SystemsDesign.ok
        case .warning: SystemsDesign.warning
        case .failure: SystemsDesign.failed
        case .accent: SystemsDesign.control
        case .neutral: .secondary
        }
    }

    var isProblem: Bool { self == .warning || self == .failure }
}

/// The symbol always carries the tone. The words carry it only for problems.
public struct StatusLabel: View {
    let title: String
    let systemImage: String
    let tone: StatusTone
    let iconWidth: CGFloat?
    let showsIcon: Bool

    public init(_ title: String, systemImage: String, tone: StatusTone, iconWidth: CGFloat? = nil, showsIcon: Bool = true) {
        self.title = title
        self.systemImage = systemImage
        self.tone = tone
        self.iconWidth = iconWidth
        self.showsIcon = showsIcon
    }

    public init(problem message: String, tone: StatusTone = .failure) {
        self.init(message, systemImage: tone == .failure ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill", tone: tone)
    }

    public var body: some View {
        Label {
            if tone.isProblem { Text(title).foregroundStyle(tone.color) } else { Text(title) }
        } icon: {
            Image(systemName: systemImage).foregroundStyle(tone.color)
                .opacity(showsIcon ? 1 : 0).frame(width: iconWidth)
                .accessibilityHidden(true)
        }
    }
}
