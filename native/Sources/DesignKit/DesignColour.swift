import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Light/dark colours from `DesignTokens`, resolved by the system as the appearance changes.
/// Build each colour once (a `static let`): a colour made in `body` is a new value every redraw.
public enum DesignColour {
    /// A 0xRRGGBBAA pair from `DesignTokens.Colour`.
    public static func adaptive(_ pair: (light: UInt32, dark: UInt32)) -> Color {
        #if os(macOS)
        Color(nsColor: platform(pair))
        #else
        Color(uiColor: platform(pair))
        #endif
    }

    /// A 0xRRGGBB pair (`NativePalette`).
    public static func adaptive(light: UInt32, dark: UInt32) -> Color {
        adaptive((light << 8 | 0xFF, dark << 8 | 0xFF))
    }

    /// A colour a person chose, from its stored "#RRGGBB": data, not a design value, so it is the same in
    /// both appearances. The first character is dropped unread, and text that is not hex after it is black.
    public static func stored(hex: String) -> Color {
        fixed(rgb: UInt32(hex.dropFirst(), radix: 16) ?? 0)
    }

    /// One 0xRRGGBB colour, the same in both appearances.
    public static func fixed(rgb value: UInt32) -> Color {
        Color(.sRGB, red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }

    #if os(macOS)
    /// One 0xRRGGBB colour for AppKit drawing, the same in both appearances.
    public static func platform(rgb value: UInt32) -> NSColor { rgba(value << 8 | 0xFF) }

    public static func platform(_ pair: (light: UInt32, dark: UInt32)) -> NSColor {
        NSColor(name: nil) { appearance in
            rgba(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? pair.dark : pair.light)
        }
    }

    static func rgba(_ value: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat(value >> 24 & 0xFF) / 255, green: CGFloat(value >> 16 & 0xFF) / 255,
                blue: CGFloat(value >> 8 & 0xFF) / 255, alpha: CGFloat(value & 0xFF) / 255)
    }
    #else
    /// One 0xRRGGBB colour for UIKit drawing, the same in both appearances.
    public static func platform(rgb value: UInt32) -> UIColor { rgba(value << 8 | 0xFF) }

    public static func platform(_ pair: (light: UInt32, dark: UInt32)) -> UIColor {
        UIColor { traits in rgba(traits.userInterfaceStyle == .dark ? pair.dark : pair.light) }
    }

    static func rgba(_ value: UInt32) -> UIColor {
        UIColor(red: CGFloat(value >> 24 & 0xFF) / 255, green: CGFloat(value >> 16 & 0xFF) / 255,
                blue: CGFloat(value >> 8 & 0xFF) / 255, alpha: CGFloat(value & 0xFF) / 255)
    }
    #endif
}

/// One animation per kind of change, from the motion tokens, and none under Reduce Motion.
public enum DesignMotion {
    /// Hover and press feedback.
    public static let hover = Animation.easeOut(duration: DesignTokens.Duration.hover)
    /// A popover, a menu, a row appearing.
    public static let quick = Animation.easeOut(duration: DesignTokens.Duration.quick)
    /// A panel or sheet sliding, content changing.
    public static let standard = Animation.smooth(duration: DesignTokens.Duration.standard)
    /// The sidebar collapsing.
    public static let slow = Animation.smooth(duration: DesignTokens.Duration.slow)
    /// The iPhone calendar gliding to another day.
    public static let calendarScroll = Animation.smooth(duration: DesignTokens.Duration.calendarScroll)
    /// The iPhone calendar changing how many days it shows.
    public static let calendarZoom = Animation.smooth(duration: DesignTokens.Duration.calendarZoom)

    /// The animation, or nil when the person asked for reduced motion.
    public static func respecting(_ reduceMotion: Bool, _ animation: Animation) -> Animation? {
        reduceMotion ? nil : animation
    }
}
