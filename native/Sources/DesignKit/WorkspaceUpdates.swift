#if os(macOS)
import SwiftUI
import AppKit
import Observation

/// Sparkle's verified download stays pending until the user makes a choice.
/// Clearing before invoking a callback also makes a second click harmless.
@Observable @MainActor public final class WorkspaceInstall {
    public private(set) var version: String?
    @ObservationIgnored private var decision: ((Bool) -> Void)?
    @ObservationIgnored private var cancelling = false
    @ObservationIgnored private var unsettled = false
    @ObservationIgnored private var preparation: Task<Void, Never>?
    @ObservationIgnored private var prepare: (@MainActor () async throws -> Void)?
    @ObservationIgnored private var failure: (@MainActor () -> Void)?

    public init() {}

    public func stage(version: String, prepare: (@MainActor () async throws -> Void)? = nil,
                      failed: (@MainActor () -> Void)? = nil, reply: @escaping (Bool) -> Void) {
        guard decision == nil else { reply(false); return }
        self.version = version
        self.prepare = prepare
        self.failure = failed
        decision = reply
    }

    /// Sparkle needs the host process alive until its installer receives cancellation.
    public func cancelForQuit(sessionActive: @escaping @MainActor () -> Bool,
                              finish: @escaping @MainActor (Bool) -> Void) -> NSApplication.TerminateReply {
        guard !cancelling else { return .terminateCancel }
        guard decision != nil || (unsettled && sessionActive()) else { return .terminateNow }
        // A system quit event needs a deferred reply to keep logout and shutdown in progress.
        let systemQuit = NSAppleEventManager.shared().currentAppleEvent?.eventID == kAEQuitApplication
        cancelling = true
        unsettled = true
        respond(install: false)
        Task { @MainActor in
            let deadline = ContinuousClock.now.advanced(by: .seconds(5))
            repeat {
                try? await Task.sleep(for: .milliseconds(100))
            } while sessionActive() && ContinuousClock.now < deadline
            // Allow the installer process to finish receiving Sparkle's cancellation message.
            try? await Task.sleep(for: .milliseconds(300))
            cancelling = false
            unsettled = sessionActive()
            let allowed = !unsettled && decision == nil
            if systemQuit { NSApp.reply(toApplicationShouldTerminate: allowed) }
            else { finish(allowed) }
        }
        // A nested termination loop entered from a main-actor task blocks Sparkle's callbacks.
        return systemQuit ? .terminateLater : .terminateCancel
    }

    public func respond(install: Bool) {
        if install, let prepare {
            guard preparation == nil, let current = version else { return }
            version = nil
            preparation = Task {
                do {
                    try await prepare()
                    guard !Task.isCancelled else { return }
                    self.prepare = nil
                    respond(install: true)
                } catch {
                    guard !Task.isCancelled else { return }
                    preparation = nil
                    version = current
                    failure?()
                }
            }
            return
        }
        let reply = decision
        clear()
        reply?(install)
    }

    public func clear() {
        version = nil
        decision = nil
        preparation?.cancel()
        preparation = nil
        prepare = nil
        failure = nil
    }
}

public struct WorkspaceUpdateSettings: View {
    private let app: String
    @Binding private var automatic: Bool
    private let enabled: Bool
    private let status: String?
    private let canCheck: Bool
    private let check: () -> Void
    private let ready: String?
    private let install: () -> Void

    public init(app: String, automatic: Binding<Bool>, enabled: Bool, status: String?,
                canCheck: Bool, check: @escaping () -> Void, ready: String?, install: @escaping () -> Void) {
        self.app = app
        _automatic = automatic
        self.enabled = enabled
        self.status = status
        self.canCheck = canCheck
        self.check = check
        self.ready = ready
        self.install = install
    }

    private var previous: URL {
        URL.applicationSupportDirectory.appending(path: "\(app)/Previous/\(app).app.previous")
    }

    public var body: some View {
        SettingsGroup(title: "Updates") {
            SettingsRow("Check for updates automatically", detail: enabled
                ? "Download updates in the background. Choose Install when you’re ready."
                : "Updates are unavailable in this build.") {
                Toggle("Check for updates automatically", isOn: $automatic).toggleStyle(.accentSwitch).labelsHidden().disabled(!enabled)
            }
            if enabled {
                SettingsRow(ready.map { "\(app) \($0) is ready" } ?? "Check for updates", detail: status) {
                    if ready != nil {
                        Button("Install", action: install)
                    } else {
                        Button("Check Now", action: check).disabled(!canCheck)
                    }
                }
                if FileManager.default.fileExists(atPath: previous.path) {
                    SettingsRow("Previous version", detail: "Quit \(app), copy the backup to Applications, then remove .previous from the copy to restore it.") {
                        Button("Show in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([previous])
                        }
                    }
                }
            }
        }
    }
}
#endif
