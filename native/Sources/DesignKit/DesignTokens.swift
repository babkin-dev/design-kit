// Generated from tokens/tokens.json by scripts/build.py in the design repository. Do not edit.
import CoreGraphics

/// Every value of the look, the same in every app. Colours are 0xRRGGBBAA (light, dark).
public enum DesignTokens {
    public enum Colour {
        public static let surfaceChrome: (light: UInt32, dark: UInt32) = (0xE9E9ECFF, 0x050506FF)
        public static let surfacePage: (light: UInt32, dark: UInt32) = (0xF6F6F7FF, 0x0B0B0DFF)
        public static let surfaceCard: (light: UInt32, dark: UInt32) = (0xFFFFFFFF, 0x141417FF)
        public static let surfaceRaised: (light: UInt32, dark: UInt32) = (0xFFFFFFFF, 0x1A1A1DFF)
        public static let textPrimary: (light: UInt32, dark: UInt32) = (0x171719FF, 0xF4F4F6FF)
        public static let textSecondary: (light: UInt32, dark: UInt32) = (0x57575FFF, 0xA4A4ADFF)
        public static let textTertiary: (light: UInt32, dark: UInt32) = (0x8C8C94FF, 0x6E6E78FF)
        public static let lineHairline: (light: UInt32, dark: UInt32) = (0x00000014, 0xFFFFFF13)
        public static let lineStrong: (light: UInt32, dark: UInt32) = (0x0000001F, 0xFFFFFF24)
        public static let lineField: (light: UInt32, dark: UInt32) = (0x8C8C94FF, 0x73737EFF)
        public static let lineHighlight: (light: UInt32, dark: UInt32) = (0xFFFFFF00, 0xFFFFFF17)
        public static let fillWell: (light: UInt32, dark: UInt32) = (0x00000008, 0xFFFFFF09)
        public static let fillHover: (light: UInt32, dark: UInt32) = (0x1717190D, 0xF4F4F60D)
        public static let fillSelected: (light: UInt32, dark: UInt32) = (0x1717191A, 0xF4F4F61A)
        public static let fillEmpty: (light: UInt32, dark: UInt32) = (0x17171912, 0xF4F4F612)
        public static let accentApps: (light: UInt32, dark: UInt32) = (0x1F6FEBFF, 0x3D8BFFFF)
        public static let accentNeutral: (light: UInt32, dark: UInt32) = (0x34343AFF, 0xD4D4DAFF)
        public static let onAccentApps: (light: UInt32, dark: UInt32) = (0xFFFFFFFF, 0xFFFFFFFF)
        public static let onAccentNeutral: (light: UInt32, dark: UInt32) = (0xFFFFFFFF, 0x0B0B0DFF)
        public static let statusOk: (light: UInt32, dark: UInt32) = (0x18995AFF, 0x3FCF8EFF)
        public static let statusWarning: (light: UInt32, dark: UInt32) = (0xC07800FF, 0xF0B14AFF)
        public static let statusFailed: (light: UInt32, dark: UInt32) = (0xD7392FFF, 0xFF6B5EFF)
        public static let seriesSlate: (light: UInt32, dark: UInt32) = (0x4F6D9AFF, 0x8AA6CFFF)
        public static let seriesSage: (light: UInt32, dark: UInt32) = (0x5E8C7AFF, 0x8CB8A6FF)
        public static let seriesSand: (light: UInt32, dark: UInt32) = (0xB08A5AFF, 0xD2B184FF)
        public static let seriesPlum: (light: UInt32, dark: UInt32) = (0x876C9EFF, 0xB09BC6FF)
        public static let seriesSteel: (light: UInt32, dark: UInt32) = (0x6B7A89FF, 0x9DABB8FF)
        public static let seriesClay: (light: UInt32, dark: UInt32) = (0xA86F62FF, 0xCC9D90FF)
        public static let bodySleep: (light: UInt32, dark: UInt32) = (0x1F6FEBFF, 0x3D8BFFFF)
        public static let bodyRecovery: (light: UInt32, dark: UInt32) = (0x5E8C7AFF, 0x8CB8A6FF)
        public static let bodyHeart: (light: UInt32, dark: UInt32) = (0xB3566DFF, 0xDC8FA2FF)
        public static let agentClaude: (light: UInt32, dark: UInt32) = (0xCC7C5EFF, 0xCC7C5EFF)
        public static let agentCodex: (light: UInt32, dark: UInt32) = (0x49A3B0FF, 0x49A3B0FF)
        public static let agentGemini: (light: UInt32, dark: UInt32) = (0xAB87EAFF, 0xAB87EAFF)
        /// The six chart series in order.
        public static let series: [(light: UInt32, dark: UInt32)] = [seriesSlate, seriesSage, seriesSand, seriesPlum, seriesSteel, seriesClay]
    }
    public enum Space {
        public static let hairline: CGFloat = 2
        public static let tight: CGFloat = 4
        public static let row: CGFloat = 8
        public static let item: CGFloat = 16
        public static let card: CGFloat = 16
        public static let page: CGFloat = 24
        public static let section: CGFloat = 32
        public static let block: CGFloat = 48
    }
    public enum Radius {
        public static let card: CGFloat = 12
        public static let control: CGFloat = 6
        public static let small: CGFloat = 4
        public static let bar: CGFloat = 2
        public static let wideBar: CGFloat = 3
        public static let mark: CGFloat = 14
        public static let viewfinder: CGFloat = 16
    }
    public enum Size {
        public static let target: CGFloat = 28
        public static let rowAction: CGFloat = 24
        public static let symbolTile: CGFloat = 28
        public static let readingWidth: CGFloat = 720
        public static let sheetWidth: CGFloat = 480
        public static let sheetMaxHeight: CGFloat = 680
        public static let menuWidth: CGFloat = 300
        public static let chartHeight: CGFloat = 180
        public static let compactChartHeight: CGFloat = 130
        public static let sparklineHeight: CGFloat = 24
        public static let sparklineLine: CGFloat = 1.5
    }
    public enum Workspace {
        public static let sidebarWidth: CGFloat = 220
        public static let toolbarHeight: CGFloat = 52
        public static let trafficLightInset: CGFloat = 72
        public static let rowHeight: CGFloat = 30
        public static let compactRowHeight: CGFloat = 26
        public static let symbolWidth: CGFloat = 20
        public static let footerIcon: CGFloat = 22
        public static let footerHeight: CGFloat = 34
    }
    public enum FontSize {
        public static let blockSymbol: CGFloat = 9
        public static let eyebrow: CGFloat = 10
        public static let caption: CGFloat = 12
        public static let body: CGFloat = 13
        public static let title: CGFloat = 15
        public static let figure: CGFloat = 28
        public static let page: CGFloat = 26
    }
    /// Durations in seconds. Reduce Motion removes every animation.
    public enum Duration {
        public static let hover: Double = 0.12
        public static let quick: Double = 0.2
        public static let standard: Double = 0.25
        public static let slow: Double = 0.55
        public static let calendarScroll: Double = 0.35
        public static let calendarZoom: Double = 0.4
    }
}
