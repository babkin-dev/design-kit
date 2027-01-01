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
        /// Where the heading control is, from the window's top left.
        @ObservationIgnored var control = CGRect.zero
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
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { screen.control = $0 }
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

    private func window(_ screen: Screen, toolbar: NSToolbar? = NSToolbar(identifier: "WorkspaceBackTests")) async throws -> NSWindow {
        let controller = NSHostingController(rootView: Page(screen: screen))
        controller.sizingOptions = []
        controller.sceneBridgingOptions = []
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled], backing: .buffered, defer: false)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        if let toolbar {
            window.toolbarStyle = .unified
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.toolbar = toolbar
        }
        window.contentViewController = controller
        window.isReleasedWhenClosed = false
        window.setContentSize(Self.size)
        window.orderBack(nil)
        try await Task.sleep(for: .milliseconds(300))
        return window
    }

    /// Clicks down a column until something answers.
    private func click(_ window: NSWindow, x: CGFloat, from top: CGFloat = 20, to bottom: CGFloat = 64, until answered: () -> Bool) async throws {
        for y in stride(from: top, through: bottom, by: 4) where !answered() {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: Self.size.height - y), modifierFlags: [],
                                                            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                            context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    /// What AppKit gives a click at this point, for a failure's message.
    private func target(_ window: NSWindow, _ point: CGPoint) -> String {
        guard let frame = window.contentView?.superview else { return "no window frame" }
        let hit = frame.hitTest(NSPoint(x: point.x, y: Self.size.height - point.y))
        return sequence(first: hit, next: { $0?.superview }).prefix(6).compactMap { $0.map { String(describing: type(of: $0)).prefix(60) + " \($0.convert($0.bounds, to: nil))" } }.joined(separator: " < ")
    }

    @Test func anEmptyWorkspaceMatchesNativeUnifiedWindowButtons() async throws {
        let toolbar = NSToolbar(identifier: "Reference")
        let reference = try await window(Screen(showsDetail: false), toolbar: toolbar)
        defer { reference.close() }
        let empty = try await window(Screen(showsDetail: false), toolbar: nil)
        defer { empty.close() }
        #expect(reference.toolbar === toolbar)
        #expect(empty.toolbar?.isVisible == true)
        #expect(empty.toolbarStyle == .unified)
        if #unavailable(macOS 15) { #expect(empty.toolbar?.showsBaselineSeparator == false) }
        func origin(_ window: NSWindow, _ kind: NSWindow.ButtonType) throws -> CGPoint {
            let button = try #require(window.standardWindowButton(kind))
            let rect = button.convert(button.bounds, to: nil)
            return CGPoint(x: rect.minX, y: window.frame.height - rect.maxY)
        }
        for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            let expected = try origin(reference, kind)
            let actual = try origin(empty, kind)
            #expect(actual == expected)
        }
    }

    @Test func backAnswersAClickUnderAWindowToolbar() async throws {
        let screen = Screen(showsDetail: true), window = try await window(screen)
        defer { window.close() }
        try await click(window, x: DesignTokens.Workspace.sidebarWidth + 60) { !screen.showsDetail }
        #expect(!screen.showsDetail)
    }

    /// Before macOS 26 the toolbar's own view covers its whole band and takes these clicks,
    /// whatever the content's order.
    private nonisolated static var toolbarPassesClicks: Bool { if #available(macOS 26, *) { true } else { false } }

    @Test(.enabled(if: toolbarPassesClicks, "the system toolbar takes the click before macOS 26"))
    func aHeadingControlAnswersAClickUnderAWindowToolbar() async throws {
        let screen = Screen(showsDetail: false), window = try await window(screen)
        defer { window.close() }
        try #require(!screen.control.isEmpty)
        let center = CGPoint(x: screen.control.midX, y: screen.control.midY)
        try await click(window, x: center.x, from: center.y - 4, to: center.y + 4) { screen.refreshed }
        #expect(screen.refreshed, "\(screen.control) in \(window.frame.size): \(target(window, center))")
    }
}
#endif
