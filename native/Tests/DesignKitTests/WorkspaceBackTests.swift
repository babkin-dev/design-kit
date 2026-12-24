#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import DesignKit

/// A window toolbar lies over the first rows of a full-height workspace, and AppKit stretches
/// scroll views under it. The controls pinned there still have to answer a click.
@MainActor @Suite(.serialized) struct WorkspaceBackTests {
    @Observable final class Screen {
        var showsDetail: Bool
        var refreshed = false
        init(showsDetail: Bool) { self.showsDetail = showsDetail }
    }

    private struct Page: View {
        let screen: Screen
        var body: some View {
            HStack(spacing: 0) {
                WorkspaceSidebarFrame { Text("Library") } footer: { Text("Footer") }
                VStack(spacing: 0) {
                    WorkspacePageHeading(title: "Library", subtitle: nil) {
                        Button("Refresh") { screen.refreshed = true }.buttonStyle(.quiet)
                    }
                    rows
                }
                .workspaceDetail(isPresented: screen.showsDetail, backTitle: "Library", close: { screen.showsDetail = false }) { rows }
                .workspacePanel(sidebarShown: true)
            }
            .workspaceWindow(sidebarShown: true)
            .modifier(PageToolbarEdge())
            .modifier(MainWindowChrome())
        }

        private var rows: some View { ScrollView { Text("Row").frame(maxWidth: .infinity, minHeight: 900) } }
    }

    private static let size = NSSize(width: 900, height: 600)

    private func window(_ screen: Screen) async throws -> NSWindow {
        let controller = NSHostingController(rootView: Page(screen: screen))
        controller.sizingOptions = []
        controller.sceneBridgingOptions = []
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .closable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.toolbar = NSToolbar(identifier: "WorkspaceBackTests")
        window.isReleasedWhenClosed = false
        window.setContentSize(Self.size)
        window.orderBack(nil)
        try await Task.sleep(for: .milliseconds(300))
        return window
    }

    /// Clicks down a column until something answers; where the heading sits differs by macOS version.
    private func click(_ window: NSWindow, x: CGFloat, until answered: () -> Bool) async throws {
        for y in stride(from: 20.0, through: 120, by: 4) where !answered() {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: Self.size.height - y), modifierFlags: [],
                                                            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                            context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test func backAnswersAClickUnderAWindowToolbar() async throws {
        let screen = Screen(showsDetail: true), window = try await window(screen)
        defer { window.close() }
        try await click(window, x: DesignTokens.Workspace.sidebarWidth + 60) { !screen.showsDetail }
        #expect(!screen.showsDetail)
    }

    @Test func aHeadingControlAnswersAClickUnderAWindowToolbar() async throws {
        let screen = Screen(showsDetail: false), window = try await window(screen)
        defer { window.close() }
        for inset in [70.0, 50, 90] { try await click(window, x: Self.size.width - inset) { screen.refreshed } }
        #expect(screen.refreshed)
    }
}
#endif
