#if os(macOS)
import Testing
@testable import DesignKit

@MainActor struct WorkspaceSidebarTests {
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
