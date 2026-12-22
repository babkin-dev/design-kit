#if os(macOS)
import SwiftUI

public struct WorkspaceUpdateSettings: View {
    public struct Recovery {
        public let title: String
        public let detail: String
        public let actionTitle: String
        public let action: () -> Void

        public init(title: String, detail: String, actionTitle: String, action: @escaping () -> Void) {
            self.title = title
            self.detail = detail
            self.actionTitle = actionTitle
            self.action = action
        }
    }

    private let recovery: Recovery?
    private let app: String
    @Binding private var automatic: Bool
    private let enabled: Bool
    private let status: String?
    private let canCheck: Bool
    private let check: () -> Void
    private let ready: String?
    private let install: () -> Void

    public init(app: String, automatic: Binding<Bool>, enabled: Bool, status: String?,
                canCheck: Bool, check: @escaping () -> Void, ready: String?, recovery: Recovery? = nil, install: @escaping () -> Void) {
        self.recovery = recovery
        self.app = app
        _automatic = automatic
        self.enabled = enabled
        self.status = status
        self.canCheck = canCheck
        self.check = check
        self.ready = ready
        self.install = install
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
                if let recovery {
                    SettingsRow(recovery.title, detail: recovery.detail) {
                        Button(recovery.actionTitle, action: recovery.action)
                    }
                }
            }
        }
    }
}
#endif
