import SwiftUI

/// Value semantics keep overrides local to a subtree, including hosted windows.
public struct KitTheme: Sendable {
    public struct Colors: Sendable {
        public var pageBackground = SystemsDesign.pageBackground
        public var cardBackground = SystemsDesign.cardBackground
        public var chromeBackground = SystemsDesign.chromeBackground
        public var raisedBackground = SystemsDesign.raisedBackground
        public var cardOutline = SystemsDesign.cardOutline
        public var cardHighlight = SystemsDesign.cardHighlight
        public var well = SystemsDesign.well
        public var hoverFill = SystemsDesign.hoverFill
        public var selectedFill = SystemsDesign.selectedFill
        public var emptyFill = SystemsDesign.emptyFill
        public var trackFill = SystemsDesign.trackFill
        public var chart = SystemsDesign.chart
        public var control = SystemsDesign.control
        public var neutralTint = SystemsDesign.neutralTint
        public var onNeutral = SystemsDesign.onNeutral
        public var onControl = SystemsDesign.onControl
        public var ok = SystemsDesign.ok
        public var warning = SystemsDesign.warning
        public var failed = SystemsDesign.failed
        public var increasedContrastOutline: Color?
        public var fieldOutline = SystemsDesign.cardOutline
        public var primary: Color?
        public var secondary: Color?
        public var series = SystemsDesign.series

        public init() {}

        public func seriesColor(_ index: Int) -> Color {
            guard !series.isEmpty else { return chart }
            let remainder = index % series.count
            return series[remainder < 0 ? remainder + series.count : remainder]
        }
    }

    public struct Metrics: Sendable {
        public var controlRadius = SystemsDesign.controlRadius {
            didSet { controlRadius = controlRadius.isFinite ? max(0, controlRadius) : SystemsDesign.controlRadius }
        }
        public var cardRadius = SystemsDesign.cardRadius {
            didSet { cardRadius = cardRadius.isFinite ? max(0, cardRadius) : SystemsDesign.cardRadius }
        }
        public var rowRadius = SystemsDesign.rowRadius {
            didSet { rowRadius = rowRadius.isFinite ? max(0, rowRadius) : SystemsDesign.rowRadius }
        }
        public var panelRadius = SystemsDesign.panelRadius {
            didSet { panelRadius = panelRadius.isFinite ? max(0, panelRadius) : SystemsDesign.panelRadius }
        }
        public var smallRadius = SystemsDesign.smallRadius {
            didSet { smallRadius = smallRadius.isFinite ? max(0, smallRadius) : SystemsDesign.smallRadius }
        }
        public var cardPadding = SystemsDesign.cardPadding {
            didSet { cardPadding = cardPadding.isFinite ? max(0, cardPadding) : SystemsDesign.cardPadding }
        }
        public var pageInset = SystemsDesign.pageInset {
            didSet { pageInset = pageInset.isFinite ? max(0, pageInset) : SystemsDesign.pageInset }
        }
        public var sidebarWidth = SystemsDesign.sidebarWidth {
            didSet { sidebarWidth = sidebarWidth.isFinite ? max(0, sidebarWidth) : SystemsDesign.sidebarWidth }
        }
        public var rowHeight = DesignTokens.Workspace.rowHeight {
            didSet { rowHeight = rowHeight.isFinite ? max(0, rowHeight) : DesignTokens.Workspace.rowHeight }
        }
        public var compactRowHeight = DesignTokens.Workspace.compactRowHeight {
            didSet { compactRowHeight = compactRowHeight.isFinite ? max(0, compactRowHeight) : DesignTokens.Workspace.compactRowHeight }
        }
        public var settingHeight: CGFloat = 42 {
            didSet { settingHeight = settingHeight.isFinite ? max(0, settingHeight) : 42 }
        }
        public var rowGap = SystemsDesign.rowGap {
            didSet { rowGap = rowGap.isFinite ? max(0, rowGap) : SystemsDesign.rowGap }
        }
        public var itemGap = SystemsDesign.itemGap {
            didSet { itemGap = itemGap.isFinite ? max(0, itemGap) : SystemsDesign.itemGap }
        }
        public var sectionGap = SystemsDesign.sectionGap {
            didSet { sectionGap = sectionGap.isFinite ? max(0, sectionGap) : SystemsDesign.sectionGap }
        }
        public var controlInset = DesignTokens.Space.row {
            didSet { controlInset = controlInset.isFinite ? max(0, controlInset) : DesignTokens.Space.row }
        }
        public var shadowOpacity: Double = 1 {
            didSet { shadowOpacity = min(1, max(0, shadowOpacity.isFinite ? shadowOpacity : 1)) }
        }
        public var minimumTarget = DesignTokens.Size.target {
            didSet { minimumTarget = minimumTarget.isFinite ? max(0, minimumTarget) : DesignTokens.Size.target }
        }

        public init() {}
    }

    public struct Typography: Sendable {
        public var detailFont = SystemsDesign.detailFont
        public var disclosureFont = SystemsDesign.disclosureFont
        public var badgeIconFont = SystemsDesign.badgeIconFont
        public var identityIconFont = SystemsDesign.identityIconFont
        public var cardTitleFont = SystemsDesign.cardTitleFont
        public var compactCardTitleFont = SystemsDesign.compactCardTitleFont
        public var sectionTitleFont = SystemsDesign.sectionTitleFont
        public var bodyFont = SystemsDesign.bodyFont
        public var rowTitleFont = SystemsDesign.rowTitleFont
        public var captionFont = SystemsDesign.captionFont
        public var figureLabelFont = SystemsDesign.figureLabelFont
        public var figureFont = SystemsDesign.figureFont
        public var pageTitleFont = SystemsDesign.pageTitleFont
        public var titleFont = SystemsDesign.titleFont
        public var eyebrowFont = SystemsDesign.eyebrowFont
        public var metricFont = SystemsDesign.metricFont
        public var overviewMetricFont = SystemsDesign.overviewMetricFont
        public var paneTitleFont = SystemsDesign.paneTitleFont
        public var meterFont = SystemsDesign.meterFont

        public init() {}

        /// Use native text styles for a dynamically sized interface.
        public static var scalable: Self {
            var t = Self()
            t.bodyFont = .body
            t.captionFont = .caption
            t.detailFont = .caption2
            t.rowTitleFont = .body.weight(.medium)
            t.cardTitleFont = .headline
            t.compactCardTitleFont = .subheadline
            t.sectionTitleFont = .headline
            t.figureLabelFont = .caption.weight(.medium)
            t.figureFont = .title.weight(.light)
            t.titleFont = .title3.weight(.semibold)
            t.paneTitleFont = .title2.weight(.semibold)
            t.pageTitleFont = .largeTitle.bold()
            t.eyebrowFont = .caption.monospaced()
            t.overviewMetricFont = .title2.monospacedDigit()
            t.meterFont = .headline.monospacedDigit()
            return t
        }
    }

    public var colors = Colors()
    public var metrics = Metrics()
    public var type = Typography()
    public var animationsEnabled = true
    public var showsSectionSymbols = false
    var secondaryStyle: AnyShapeStyle {
        colors.secondary.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary)
    }
    /// Set the accent before assigning any independent chart or selection color.
    public var accent: Color {
        didSet { colors.chart = accent; colors.selectedFill = accent.opacity(0.15) }
    }
    public var inset: CGFloat { metrics.controlInset }
    public var radius: CGFloat { metrics.controlRadius }

    private init() { accent = SystemsDesign.neutralTint }

    /// A data accent never changes the semantic warning, switch or prominent action colors.
    public init(accent: Color, inset: CGFloat = DesignTokens.Space.row,
                radius: CGFloat = SystemsDesign.controlRadius) {
        self.init()
        self.accent = accent
        colors.chart = accent
        colors.selectedFill = accent.opacity(0.15)
        let padding = inset.isFinite ? max(0, inset) : 0
        let corner = radius.isFinite ? max(0, radius) : 0
        metrics.controlInset = padding
        metrics.controlRadius = corner
        metrics.cardRadius = max(0, SystemsDesign.cardRadius + corner - SystemsDesign.controlRadius)
        metrics.rowRadius = max(0, SystemsDesign.rowRadius + corner - SystemsDesign.controlRadius)
        metrics.cardPadding = SystemsDesign.cardPadding + padding - DesignTokens.Space.row
        metrics.rowGap = padding
        metrics.itemGap = SystemsDesign.itemGap + padding - DesignTokens.Space.row
        metrics.settingHeight = max(32, 42 + 2 * (padding - DesignTokens.Space.row))
    }

    public static let standard = KitTheme()
    public static let slate = KitTheme(accent: SystemsDesign.series(0))
    public static let sage = KitTheme(accent: SystemsDesign.series(1), inset: DesignTokens.Space.tight, radius: SystemsDesign.smallRadius)
    public static let amber = KitTheme(accent: SystemsDesign.series(2), inset: DesignTokens.Space.row + DesignTokens.Space.tight, radius: SystemsDesign.rowRadius)
    public static let minimal: Self = {
        var t = Self.standard
        t.metrics.shadowOpacity = 0
        t.colors.cardBackground = t.colors.pageBackground
        t.colors.well = .clear
        t.colors.cardHighlight = .clear
        return t
    }()
    public static let compact: Self = {
        var t = Self(accent: SystemsDesign.chart, inset: 5, radius: 4)
        t.metrics.rowHeight = 26
        t.metrics.compactRowHeight = 24
        t.metrics.pageInset = 16
        t.metrics.sectionGap = 20
        t.metrics.sidebarWidth = 196
        return t
    }()
    public static let soft: Self = {
        var t = Self(accent: SystemsDesign.series(1), inset: 10, radius: 10)
        t.metrics.shadowOpacity = 0.5
        t.colors.well = t.accent.opacity(0.06)
        return t
    }()
    public static let technical: Self = {
        var t = Self(accent: SystemsDesign.series(0), inset: 6, radius: 2)
        t.type.figureFont = .title.monospaced()
        t.type.captionFont = .caption.monospaced()
        t.type.rowTitleFont = .body.monospaced()
        t.metrics.shadowOpacity = 0
        return t
    }()
    public static let highContrast: Self = {
        var t = Self.standard
        t.colors.cardOutline = .primary.opacity(0.65)
        t.colors.fieldOutline = t.colors.cardOutline
        t.colors.increasedContrastOutline = t.colors.cardOutline
        t.colors.secondary = .primary
        t.colors.selectedFill = .primary.opacity(0.24)
        t.metrics.shadowOpacity = 0
        t.type = .scalable
        return t
    }()
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = KitTheme.standard
}

public extension EnvironmentValues {
    var kitTheme: KitTheme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

public extension View {
    func kitTheme(_ theme: KitTheme) -> some View {
        modifier(ThemeScope { _ in theme })
    }

    /// Change only the specified roles and inherit the other values from the parent.
    func kitThemeOverride(_ change: @escaping (inout KitTheme) -> Void) -> some View {
        modifier(ThemeScope { inherited in
            var theme = inherited
            change(&theme)
            return theme
        })
    }
}

private struct ThemeScope: ViewModifier {
    @Environment(\.kitTheme) private var inherited
    let resolve: (KitTheme) -> KitTheme

    func body(content: Content) -> some View {
        let theme = resolve(inherited)
        let style = theme.colors.primary.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.foreground)
        content.environment(\.kitTheme, theme).foregroundStyle(style)
    }
}

/// Resolves roles inside static view factories and view extensions.
struct ThemeReader<Content: View>: View {
    @Environment(\.kitTheme) private var theme
    let content: (KitTheme) -> Content

    init(@ViewBuilder _ content: @escaping (KitTheme) -> Content) {
        self.content = content
    }

    var body: some View { content(theme) }
}
