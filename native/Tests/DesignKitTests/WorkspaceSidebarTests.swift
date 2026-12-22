#if os(macOS)
import SwiftUI
import Testing
@testable import DesignKit

@MainActor struct WorkspaceSidebarTests {
    private enum Pane: String, SettingsPanelPane {
        case sample
        var title: String { rawValue }
        var identifier: String { rawValue }
        var symbol: String { "gear" }
    }

    @Test func panelFitsDuringResize() {
        typealias Shell = SettingsPanelShell<Pane, EmptyView, EmptyView>
        for width in [0, 320, 460, 760, 1100, 1600] {
            for height in [0, 240, 300, 480, 720, 1000] {
                let available = CGSize(width: width, height: height)
                let size = Shell.size(in: available)
                #expect(size.width >= 0 && size.height >= 0)
                #expect(size.width <= max(0, available.width - 48))
                #expect(size.height <= max(0, available.height - 28))
                #expect(size.width <= Shell.full.width && size.height <= Shell.full.height)
            }
        }
    }

    @Test func foldingIsTemporary() {
        var saved = [Bool]()
        let state = WorkspaceSidebarState { saved.append($0) }
        state.resize(width: 899)
        #expect(!state.shown)
        state.shown = true
        state.shown = false
        state.resize(width: 900)
        #expect(state.shown)
        #expect(saved.isEmpty)
        state.shown = false
        state.resize(width: 700)
        state.resize(width: 1000)
        #expect(!state.shown)
        #expect(saved == [false])
    }

    @Test func manualExpansionSurvivesNarrowResizing() {
        let state = WorkspaceSidebarState()
        state.resize(width: 940, threshold: 1050)
        #expect(!state.shown)
        state.shown = true
        state.resize(width: 850)
        #expect(state.shown)
        state.resize(width: 1050)
        state.resize(width: 800)
        #expect(!state.shown)
    }
}
#endif
