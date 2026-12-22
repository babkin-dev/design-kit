import SwiftUI
#if os(macOS)
import AppKit
#endif
import Testing
@testable import DesignKit

struct CompositionTests {
    @Test func roundedValuesAndGaps() {
        let reading = MetricReading(id: "a", label: "A", value: "n/a", fraction: .nan,
                                    samples: [-2, nil, .infinity, 0.5, 2])
        #expect(reading.value == "n/a")
        #expect(reading.fraction == nil)
        #expect(reading.samples == [0, nil, nil, 0.5, 1])
        #expect(MetricReading.normalized(.infinity) == nil)
        #expect(MetricReading.normalized(-1) == 0)
    }

    @MainActor @Test func chartBounds() {
        let bars = DotBars(values: [.infinity, .nan, -1, 0.2, 0.4], labels: [:])
        #expect(bars.values == [0, 0, 0, 0.2, 0.4])
        #expect(DotBars.scale(bars.values) == 0.4)
        #expect(DotBars.scale([]) == 1)
        let bar = ProportionBar(shares: [.greatestFiniteMagnitude, .greatestFiniteMagnitude, .infinity, -1], colors: [])
        #expect(bar.shares == [1, 1, 0, 0])
    }

    #if os(macOS)
    @MainActor @Test func modalSettingsBlocksBack() throws {
        _ = NSApplication.shared
        func observer(in view: NSView) -> BackMouseButton.Observer? {
            if let match = view as? BackMouseButton.Observer { return match }
            for subview in view.subviews {
                if let match = observer(in: subview) { return match }
            }
            return nil
        }
        for presented in [false, true] {
            let page = Text("Root")
                .workspaceDetail(isPresented: true, backTitle: "Root", close: {}) { Text("Detail") }
                .workspaceSettings(isPresented: .constant(presented)) { _ in Text("Preferences") }
            let hosting = NSHostingView(rootView: page)
            hosting.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
            hosting.layoutSubtreeIfNeeded()
            let hook = try #require(observer(in: hosting))
            #expect((hook.action == nil) == presented)
        }
    }
    #endif

    @Test func optionOrderIsStable() {
        #expect(distinctOptions([3, 1, 2, 1, 3]) == [3, 1, 2])
    }

    @Test func constrainedInspector() {
        let sizing = InspectorSizing(minimum: 220, contentMinimum: 400, hideBelow: 100)
        #expect(sizing.width(300, available: 619) == nil)
        #expect(sizing.width(300, available: 620) == 220)
        #expect(sizing.width(.infinity, available: 900) == 220)
        #expect(sizing.width(600, available: 900) == 500)
        #expect(sizing.shouldDismiss(draggedWidth: 99))
        #expect(!sizing.shouldDismiss(draggedWidth: 100))
        #expect(WorkspacePane.collapses(width: 799, below: 800))
        #expect(!WorkspacePane.collapses(width: 800, below: 800))
    }

    @Test func independentThemes() {
        var theme = KitTheme.standard
        theme.colors.series = [.green, .purple]
        #expect(theme.colors.seriesColor(-1) == .purple)
        #expect(theme.colors.seriesColor(.min) == .green)
        theme.colors.series = []
        theme.accent = .mint
        #expect(theme.colors.seriesColor(0) == .mint)
        #expect(theme.colors.warning == KitTheme.standard.colors.warning)
        #expect(theme.colors.control == KitTheme.standard.colors.control)
        theme.metrics.pageInset = .nan
        theme.metrics.rowGap = -1
        theme.metrics.shadowOpacity = 2
        #expect(theme.metrics.pageInset == SystemsDesign.pageInset)
        #expect(theme.metrics.rowGap == 0)
        #expect(theme.metrics.shadowOpacity == 1)
        #expect(KitTheme.standard.metrics.rowGap > 0)
    }

    @Test func onlyHostKeysGroupReleases() {
        let notes = WhatsNew(entries: [
            .init(id: "a", title: "A", date: "2025-01-01", versions: ["addon": "2"]),
            .init(id: "b", title: "B", date: "2025-01-01", versions: ["addon": "2"])
        ])
        #expect(notes.releases(for: "main").count == 2)
        let grouped = notes.releases(for: "main", fallback: ("addon", "Extra"))
        #expect(grouped.map(\.version) == ["Extra 2"])
    }
}
