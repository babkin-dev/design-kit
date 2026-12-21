#if DEBUG && os(macOS)
import AppKit
import SwiftUI

@MainActor @Observable
final class CaptureAppearance {
    static let shared = CaptureAppearance()
    var scheme: ColorScheme?
}

/// The unattended runner never activates an app or switches the user's Space.
@MainActor public enum WorkspaceSnapshot {
    public static var offscreen: Bool {
        ProcessInfo.processInfo.environment["WORKSPACE_OFFSCREEN"] == "1" &&
        ProcessInfo.processInfo.environment["WORKSPACE_VISUAL_RUN"] != nil
    }

    public static func run<Content: View>(@ViewBuilder content: () -> Content) -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let controller = NSHostingController(rootView: content())
        controller.sizingOptions = []
        controller.sceneBridgingOptions = []
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.isRestorable = false
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.toolbarStyle = .unified
        window.toolbar = NSToolbar(identifier: "WorkspaceSnapshot")
        window.toolbar?.showsBaselineSeparator = false
        window.setContentSize(NSSize(width: 1100, height: 720))
        window.orderBack(nil)
        withExtendedLifetime(window) { app.run() }
        exit(0)
    }
}


struct WorkspaceCapture<Page: View>: View {
    static var folder: URL? {
        let flag = Bundle.main.object(forInfoDictionaryKey: "DesignKitPreviewArgument") as? String ?? "-design-kit-preview"
        guard CommandLine.arguments.contains(flag),
              let path = ProcessInfo.processInfo.environment["WORKSPACE_VISUAL_RUN"] else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    let folder: URL
    let sidebar: Bool
    let page: Page
    @State private var state = "populated"

    var body: some View {
        page.opacity(state == "populated" ? 1 : 0).overlay {
            switch state {
            case "empty": PageStatus(kind: .empty, title: "Nothing here yet", detail: "Add an item to get started.")
            case "loading": PageStatus(kind: .loading, title: "Loading…")
            case "error": PageStatus(kind: .failed, title: "Couldn’t load items", detail: "Check your connection.", retry: {})
            default: EmptyView()
            }
        }.task {
            do { try await capture() }
            catch { try? String(describing: error).write(to: folder.appendingPathComponent("error"), atomically: true, encoding: .utf8) }
        }
    }

    private enum Failure: Error { case missingWindow, transition, timeout, bitmap, toolbarVisible }

    private func capture() async throws {
        let offscreen = WorkspaceSnapshot.offscreen
        try await Task.sleep(for: .seconds(offscreen ? 1.0 : 2.6))
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.styleMask.contains(.titled) && $0.frame.width > 500 })
        else { throw Failure.missingWindow }
        if !offscreen {
            NSApp.setActivationPolicy(.regular)
            window.collectionBehavior = [.fullScreenPrimary]
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
        let mode = sidebar ? "open" : "closed"
        for (size, width, height) in [("narrow", 860, 560), ("regular", 1100, 720), ("fullscreen", 0, 0)] {
            let full = size == "fullscreen"
            if offscreen && full {
                window.setContentSize(NSSize(width: 1512, height: 982))
                NotificationCenter.default.post(name: NSWindow.didEnterFullScreenNotification, object: window)
            } else if window.styleMask.contains(.fullScreen) != full {
                window.toggleFullScreen(nil)
                for _ in 0..<60 where window.styleMask.contains(.fullScreen) != full {
                    try await Task.sleep(for: .milliseconds(100))
                }
                try await Task.sleep(for: .seconds(1))
                guard window.styleMask.contains(.fullScreen) == full else { throw Failure.transition }
            }
            if !full {
                window.setContentSize(NSSize(width: width, height: height))
                window.center()
            }
            for theme in ["light", "dark"] {
                CaptureAppearance.shared.scheme = theme == "dark" ? .dark : .light
                NSApp.appearance = NSAppearance(named: theme == "dark" ? .darkAqua : .aqua)
                window.appearance = NSApp.appearance
                window.makeFirstResponder(nil)
                window.selectNextKeyView(nil)
                for variant in ["populated", "empty", "loading", "error"] {
                    state = variant
                    try await Task.sleep(for: .milliseconds(offscreen ? 180 : 380))
                    if full && window.toolbar?.isVisible == true { throw Failure.toolbarVisible }
                    if offscreen {
                        guard let content = window.contentView, let frame = content.superview else { throw Failure.bitmap }
                        let view = full ? content : frame
                        frame.layoutSubtreeIfNeeded()
                        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw Failure.bitmap }
                        view.cacheDisplay(in: view.bounds, to: bitmap)
                        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw Failure.bitmap }
                        try png.write(to: folder.appendingPathComponent("frame.png"), options: .atomic)
                    }
                    let name = [mode, size, theme, variant].joined(separator: "-")
                    let request = folder.appendingPathComponent("request")
                    try "\(window.windowNumber) \(name)".write(to: request, atomically: true, encoding: .utf8)
                    for _ in 0..<1500 {
                        if !FileManager.default.fileExists(atPath: request.path) { break }
                        try await Task.sleep(for: .milliseconds(20))
                    }
                    guard !FileManager.default.fileExists(atPath: request.path) else { throw Failure.timeout }
                }
            }
        }
        if offscreen {
            NotificationCenter.default.post(name: NSWindow.willExitFullScreenNotification, object: window)
            NotificationCenter.default.post(name: NSWindow.didExitFullScreenNotification, object: window)
        } else {
            window.toggleFullScreen(nil)
            try await Task.sleep(for: .seconds(1.4))
        }
        guard window.toolbar?.isVisible != false else { throw Failure.transition }
        try "done".write(to: folder.appendingPathComponent("done"), atomically: true, encoding: .utf8)
    }
}
#endif
