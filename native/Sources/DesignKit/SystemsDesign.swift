import SwiftUI
#if os(macOS)
import AppKit
#endif

/// Shared native workspace styling (docs/research/design-system.md): surfaces
/// darkest first — chrome (window, sidebar, toolbar), page, card, raised (sheets).
/// A card is one flat colour with a hairline, a lit top edge of fixed height and
/// one soft shadow, so every card has the same depth whatever its height.
public enum SystemsDesign {
    /// A 12 pt corner keeps neighboring cards visually distinct.
    public static let cardRadius = DesignTokens.Radius.card
    /// Buttons, fields, nav items and a row's hover.
    public static let controlRadius = DesignTokens.Radius.control
    public static let smallRadius = DesignTokens.Radius.small
    /// A row or tile that stands alone in a list (Inbox's feed rows, record rows): between a
    /// control and a card, so it never reads as either.
    public static let rowRadius = DesignTokens.Radius.control + DesignTokens.Space.hairline
    /// The outer corner follows the macOS 26 window.
    public static let windowRadius: CGFloat = 16
    /// How far the page panel sits inside the window's edges.
    public static let panelInset = DesignTokens.Space.row
    /// The page panel's corner: concentric with the window's (16 − 8 = 8), so the gap is even.
    public static let panelRadius = nestedRadius(outer: windowRadius, gap: panelInset, own: cardRadius)

    /// The radius of a rounded shape inside another (rules/primitives/radius.md), so the two
    /// corners read as a pair. `gap` is the space between their edges, `border` the outer
    /// shape's stroke. Close together they share a centre (outer − gap − border); the inner
    /// corner never goes below half the outer radius; and as the edges move apart it eases
    /// back to its own radius, fully at a gap of twice the outer radius.
    public static func nestedRadius(outer: CGFloat, gap: CGFloat, border: CGFloat = 0, own: CGFloat) -> CGFloat {
        let distance = gap + border, half = outer / 2
        if distance <= half { return max(outer - distance, half) }
        if distance <= outer { return half }
        if distance >= outer * 2 { return own }
        return half + (own - half) * (distance - outer) / outer
    }
    public static let cardPadding = DesignTokens.Space.card
    public static let cardGap = DesignTokens.Space.item
    public static let sidebarWidth = DesignTokens.Workspace.sidebarWidth
    public static let pageInset = DesignTokens.Space.page
    public static let pageBackground = DesignColour.adaptive(DesignTokens.Colour.surfacePage)
    public static let cardBackground = DesignColour.adaptive(DesignTokens.Colour.surfaceCard)
    /// The window, sidebar and toolbar: the darkest surface, behind the inset page.
    public static let chromeBackground = DesignColour.adaptive(DesignTokens.Colour.surfaceChrome)
    /// Sheets, popovers and the Settings panel: one step above a card.
    public static let raisedBackground = DesignColour.adaptive(DesignTokens.Colour.surfaceRaised)
    public static let cardOutline = DesignColour.adaptive(DesignTokens.Colour.lineHairline)
    /// The lit top edge of a card in dark mode, the same few points on every card.
    public static let cardHighlight = DesignColour.adaptive(DesignTokens.Colour.lineHighlight)
    /// A form group's faint well inside a sheet or panel.
    public static let well = DesignColour.adaptive(DesignTokens.Colour.fillWell)
    /// Hover on a row or quiet control; the chosen row or nav item.
    public static let hoverFill = DesignColour.adaptive(DesignTokens.Colour.fillHover)
    public static let selectedFill = DesignColour.adaptive(DesignTokens.Colour.fillSelected)
    /// An empty dot or track in a chart or level bar.
    public static let emptyFill = DesignColour.adaptive(DesignTokens.Colour.fillEmpty)
    /// The capsule behind a toolbar track (`ToolbarSegments`, `PeriodStepper`, `toolbarPill`)
    /// and a quiet tag such as a release's version.
    public static let trackFill = emptyFill
    /// A control that cannot act now.
    public static let disabledOpacity: Double = 0.4
    /// A row greyed in place (a read feed item).
    public static let dimmedOpacity: Double = 0.55
    /// Chart series in order: slate, sage, sand, plum, steel, clay. Muted on purpose,
    /// so data reads before colour; status tones stay reserved for `SystemsState`.
    public static let series: [Color] = NativePalette.series.map { DesignColour.adaptive(light: $0.light, dark: $0.dark) }
    /// The one-series colour (a trend, a sparkline, energy balance bars).
    public static let chart = DesignColour.adaptive(light: NativePalette.accent.light, dark: NativePalette.accent.dark)
    /// The one main action, links and today markers: the accent blue, always asked for by name.
    public static let control = DesignColour.adaptive(light: NativePalette.control.light, dark: NativePalette.control.dark)
    /// The window's and every sheet's tint, so stock controls (pickers, switches, menus,
    /// checkboxes, date fields) draw in grey and the blue appears only where code names
    /// `control`.
    public static let neutralTint = DesignColour.adaptive(light: NativePalette.neutral.light, dark: NativePalette.neutral.dark)
    /// Words and symbols on a filled neutral action or a filled accent mark.
    public static let onNeutral = DesignColour.adaptive(DesignTokens.Colour.onAccentNeutral)
    public static let onControl = DesignColour.adaptive(DesignTokens.Colour.onAccentApps)
    #if os(macOS)
    public static let controlNSColor = DesignColour.platform((NativePalette.control.light << 8 | 0xFF, NativePalette.control.dark << 8 | 0xFF))
    #endif
    /// A Body reading's symbol: the page blue, the one-series chart colour.
    public static var symbol: Color { chart }
    /// One colour per family of Body readings, the same on every chart and symbol of that family
    ///
    /// Fixed roles: a day's state (a recovery zone) is a `StatusLabel`, never the line's colour.
    public enum BodyColour {
        /// Sleep and its stages: the page blue.
        public static let sleep = DesignColour.adaptive(DesignTokens.Colour.bodySleep)
        /// The recovery score and its history (sage).
        public static let recovery = DesignColour.adaptive(DesignTokens.Colour.bodyRecovery)
        /// Heart-rate variability and resting heart rate: a muted rose, never the status red.
        public static let heart = DesignColour.adaptive(DesignTokens.Colour.bodyHeart)
    }
    /// The three status tones (`NativePalette`), drawn only through `SystemsState.color`.
    public static let ok = DesignColour.adaptive(light: NativePalette.ok.light, dark: NativePalette.ok.dark)
    #if os(macOS)
    public static let warningNSColor = DesignColour.platform((NativePalette.warning.light << 8 | 0xFF, NativePalette.warning.dark << 8 | 0xFF))
    #endif
    public static let warning = DesignColour.adaptive(light: NativePalette.warning.light, dark: NativePalette.warning.dark)
    public static let failed = DesignColour.adaptive(light: NativePalette.failed.light, dark: NativePalette.failed.dark)
    /// The first `count` series colours, repeating past six, for a chart's style scale.
    public static func series(count: Int) -> [Color] { (0..<max(count, 0)).map(series) }
    public static func series(_ index: Int) -> Color { series[((index % series.count) + series.count) % series.count] }
    /// Between a page's open sections (a heading and its rows), as whitespace.
    public static let sectionGap = DesignTokens.Space.section
    /// Between rows inside a section or a card.
    public static let rowGap = DesignTokens.Space.row
    /// Between a symbol or reading and its neighbour in a row.
    public static let itemGap = DesignTokens.Space.item
    /// Above and below a group heading inside a list (Tasks' groups, a record table's years,
    /// a feed's days).
    public static let groupHeadingTop = DesignTokens.Space.item
    public static let groupHeadingBottom = DesignTokens.Space.tight
    /// Between a row's title and the caption under it (settings and agent rows, feed rows, choosers).
    public static let titleCaptionGap = DesignTokens.Space.hairline
    /// A state symbol's slot, so rows of different states line up.
    public static let symbolWidth: CGFloat = 16
    /// The narrowest device column and device chart before a grid wraps.
    public static let deviceColumnWidth: CGFloat = 260
    /// The narrowest column of rows ("Runs on this device") before it wraps.
    public static let rowColumnWidth: CGFloat = 300
    /// The widest a page of rows with trailing actions grows (Users), so a switch or
    /// button stays near the words it acts on in a wide window.
    public static let readingWidth = DesignTokens.Size.readingWidth
    /// A compact chart (device panels); page charts use `plotHeight`.
    public static let chartHeight = DesignTokens.Size.compactChartHeight
    /// Every page chart's plot height, so charts side by side line up.
    public static let plotHeight = DesignTokens.Size.chartHeight
    // The type scale (docs/research/design-system.md): hierarchy by size, weight and three text colours.
    public static let detailFont: Font = .system(size: 11)
    public static let disclosureFont: Font = .system(size: DesignTokens.FontSize.eyebrow, weight: .semibold)
    public static let badgeIconFont: Font = .system(size: 9, weight: .bold)
    public static let identityIconFont: Font = .system(size: 20, weight: .medium)
    public static let cardTitleFont: Font = .system(size: DesignTokens.FontSize.body, weight: .semibold)
    public static let compactCardTitleFont: Font = .system(size: DesignTokens.FontSize.body, weight: .medium)
    public static let sectionTitleFont: Font = .system(size: DesignTokens.FontSize.body, weight: .semibold)
    public static let bodyFont: Font = .system(size: DesignTokens.FontSize.body)
    public static let rowTitleFont: Font = .system(size: DesignTokens.FontSize.body, weight: .medium)
    public static let captionFont: Font = .system(size: DesignTokens.FontSize.caption)
    /// The small grey label over a figure.
    public static let figureLabelFont: Font = .system(size: DesignTokens.FontSize.caption, weight: .medium)
    /// A lead figure: the largest text on a page, light.
    public static let figureFont: Font = .system(size: DesignTokens.FontSize.figure, weight: .light)
    /// A workspace page's heading (Inbox, Meetings, Tasks…).
    public static let pageTitleFont: Font = .system(size: DesignTokens.FontSize.page, weight: .bold)
    /// A sheet's or panel's title.
    public static let titleFont: Font = .system(size: DesignTokens.FontSize.title, weight: .semibold)
    /// Tiny uppercase column headings and group labels.
    public static let eyebrowFont: Font = .system(size: DesignTokens.FontSize.eyebrow, weight: .medium, design: .monospaced)
    public static let metricFont: Font = .callout.monospacedDigit()
    public static let overviewMetricFont: Font = .system(size: 22, weight: .light).monospacedDigit()
    /// A Settings pane's or an identity's name: between a sheet title and a page title.
    public static let paneTitleFont: Font = .system(size: 20, weight: .semibold)
    /// A figure inside a card's meter or reading row (an AI limit, a device reading): smaller and
    /// calmer than a lead figure, so several sit side by side without shouting.
    public static let meterFont: Font = .system(size: DesignTokens.FontSize.title, weight: .regular).monospacedDigit()
}

/// Control measurements every product shares, built from tokens so a toolbar track, a quiet
/// button and a row action keep one height scale.
public enum ControlMetrics {
    /// The Mac target: a footer action, a toolbar track.
    public static let target = DesignTokens.Size.target
    /// A small quiet button or a row's icon action.
    public static let smallTarget = DesignTokens.Size.target - DesignTokens.Space.tight
    /// A toolbar track (`ToolbarSegments`, `PeriodStepper`, `toolbarPill`).
    public static let trackHeight = DesignTokens.Workspace.rowHeight
    /// Between a track's edge and the segments inside it.
    public static let trackInset = DesignTokens.Space.hairline
    /// One segment or step inside a track.
    public static let segmentHeight = trackHeight - trackInset * 2
    /// A segment's words from its own edge.
    public static let segmentPadding = DesignTokens.Space.row
    /// Half the gap between two tracks, so neighbours sit `rowGap` apart.
    public static let trackMargin = DesignTokens.Space.tight
    /// A toolbar pill's words from its edge: where "Today" sits inside a `PeriodStepper`.
    public static let pillPadding = trackInset + segmentPadding + DesignTokens.Space.tight
    /// A sheet's or panel's content from its side edges.
    public static let panelPadding = DesignTokens.Space.page
}

private struct SystemsCardSurface: ViewModifier {
    var interactive: Bool
    var accent: Color?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: SystemsDesign.cardRadius, style: .continuous)
        let dark = scheme == .dark
        content
            .background {
                // One flat colour (a gradient stretched over each card's height made tall and short cards differ).
                shape.fill(SystemsDesign.cardBackground)
                    .shadow(color: .black.opacity(dark ? 0.4 : 0.05), radius: dark ? 12 : 10, y: dark ? 4 : 3)
                    .shadow(color: .black.opacity(dark ? 0.3 : 0.04), radius: 1, y: 1)
            }
            .overlay {
                shape.fill(Color.primary.opacity(hovered && interactive ? 0.03 : 0))
                    .allowsHitTesting(false)
            }
            .overlay {
                // A hairline, firmer on hover; never an accent ring except where a card is chosen.
                shape.strokeBorder(accent?.opacity(contrast == .increased ? 1 : 0.35) ?? (contrast == .increased ? Self.separator : SystemsDesign.cardOutline.opacity(hovered && interactive ? 1.8 : 1)), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .overlay {
                // The lit top edge: a fixed 22 pt fade, so a tall card is lit like a short one.
                shape.strokeBorder(SystemsDesign.cardHighlight, lineWidth: 1)
                    .mask(alignment: .top) { LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom).frame(height: 22) }
                    .allowsHitTesting(false)
            }
            .onHover { hovered = $0 }
            .animation(DesignMotion.respecting(reduceMotion, DesignMotion.hover), value: hovered)
    }

    #if os(macOS)
    private static let separator = Color(nsColor: .separatorColor)
    #else
    private static let separator = Color(uiColor: .separator)
    #endif
}
public extension View {
    func systemsCard(interactive: Bool = false, accent: Color? = nil) -> some View { modifier(SystemsCardSurface(interactive: interactive, accent: accent)) }
}

public extension View {
    func systemsPageLayout() -> some View {
        scrollContentBackground(.hidden)
            .padding(.horizontal, SystemsDesign.pageInset)
            .padding(.vertical, SystemsDesign.pageInset)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
