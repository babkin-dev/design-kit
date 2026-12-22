#if os(macOS)
import AppKit
import DesignKit
import SwiftUI
import Testing

@MainActor
struct RenderedThemeTests {
    private func render(_ view: some View, _ scheme: ColorScheme = .light) throws -> [UInt8] {
        _ = NSApplication.shared
        let surface = view.padding(20).frame(width: 480, height: 180)
            .background(scheme == .light ? Color.white : Color.black)
            .environment(\.colorScheme, scheme)
        // Draw into a CPU bitmap so headless test hosts need no Metal device.
        let context = try #require(CGContext(data: nil, width: 480, height: 180,
                                             bitsPerComponent: 8, bytesPerRow: 480 * 4,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        var rendered: CGSize?
        ImageRenderer(content: surface).render { size, draw in
            rendered = size
            draw(context)
        }
        try #require(rendered == CGSize(width: context.width, height: context.height))
        let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        return Array(UnsafeBufferPointer(start: pixels, count: context.bytesPerRow * context.height))
    }

    // The renderer can round antialiased edges by one channel step across otherwise identical draws.
    private func matches(_ lhs: [UInt8], _ rhs: [UInt8]) -> Bool {
        guard lhs.count == rhs.count else { return false }
        for i in lhs.indices where abs(Int(lhs[i]) - Int(rhs[i])) > 1 { return false }
        return true
    }

    @Test func settingsRespectThemeWithoutChangingDefaults() throws {
        let settings = SettingsGroup(title: "Layout") { SettingsRow("Size", value: "Medium") }
        for scheme in [ColorScheme.light, .dark] {
            let original = try render(settings, scheme)
            let standard = try render(settings.kitTheme(.standard), scheme)
            let sage = try render(settings.kitTheme(.sage), scheme)
            let amber = try render(settings.kitTheme(.amber), scheme)
            #expect(matches(original, standard))
            #expect(!matches(sage, amber))
        }
    }

    @Test func inheritedAndExplicitColor() throws {
        let selected = Text("Week").kitSurface(.outline, selected: true)
        let red = KitTheme(accent: .red)
        let blue = KitTheme(accent: .blue)
        let a = try render(selected.kitTheme(red))
        let b = try render(selected.kitTheme(blue))
        #expect(!matches(a, b))
        let fixed = LevelBar(fraction: 0.5, tint: .purple)
        let left = try render(fixed.kitTheme(red))
        let right = try render(fixed.kitTheme(blue))
        #expect(matches(left, right))
        let inherited = try render(LevelBar(fraction: 0.5).kitTheme(red))
        let override = try render(LevelBar(fraction: 0.5).kitThemeOverride { $0.colors.chart = .red }.kitTheme(blue))
        #expect(matches(inherited, override))
        #expect(!matches(inherited, left))
    }

    @Test func standardResetsTheParentColorAndHonorsExplicitTextColor() throws {
        let title = Text("Index")
        var outer = KitTheme.standard
        outer.colors.primary = .red
        for scheme in [ColorScheme.light, .dark] {
            let baseline = try render(title, scheme)
            let tinted = try render(title.kitTheme(outer), scheme)
            let reset = try render(title.kitTheme(.standard).kitTheme(outer), scheme)
            let explicit = try render(title.foregroundStyle(Color.red).kitTheme(.standard), scheme)
            #expect(!matches(baseline, tinted))
            #expect(matches(baseline, reset))
            #expect(matches(tinted, explicit))
        }
    }

    @Test func sectionSymbolsAreOptIn() throws {
        let plain = CardSection(title: "Paper") { Text("A4") }
        let named = CardSection(title: "Paper", icon: "doc") { Text("A4") }
        let original = try render(plain)
        let standard = try render(named)
        let symbols = try render(named.kitThemeOverride { $0.showsSectionSymbols = true })
        #expect(matches(original, standard))
        #expect(!matches(standard, symbols))
    }

    @Test func checkboxRespectsLabelVisibility() throws {
        let a = Toggle("Sample", isOn: .constant(true)).toggleStyle(CircleCheckboxStyle())
        let b = Toggle("Different", isOn: .constant(true)).toggleStyle(CircleCheckboxStyle())
        let labeled = try render(Toggle("Sample", isOn: .constant(true)).toggleStyle(CircleCheckboxStyle(showsLabel: true)))
        let hidden = try render(a)
        let other = try render(b)
        #expect(!matches(labeled, hidden))
        #expect(matches(hidden, other))
    }

    @Test func controlsComposeAcrossThemes() throws {
        let fields = VStack {
            MultiChoiceGroup("Size", selection: .constant(Set(["S"])), options: ["S", "L"], name: { $0 }) {
                Text($0).kitSurface(.filled, selected: $1)
            }
            FieldGroup("Name", problem: "Required") { Text("—") }
            ActionButton(working: false, progressLabel: "Saving", action: {}) { Text("Save") }
        }
        let regular = try render(fields.kitTheme(.standard))
        let contrast = try render(fields.kitTheme(.highContrast))
        #expect(!matches(regular, contrast))
    }
}
#endif
