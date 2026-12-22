#if os(macOS)
import AppKit
import SwiftUI

/// The shared presentation of a sidebar update. The app's updater owns the
/// transition to each state and supplies the corresponding actions.
public struct SidebarUpdateCard: View {
    @Environment(\.kitTheme) private var theme
    public enum State {
        case offered(version: String, notes: String?, detail: String, canInstall: Bool,
                     install: () -> Void, skip: () -> Void)
        case downloading(Double?, cancel: () -> Void)
        case working(String)
        case message(String)
        case relaunch(() -> Void)
        case failed(String, retry: () -> Void, dismiss: (() -> Void)?)
        case setup(title: String, detail: String, button: String, open: () -> Void)
    }

    private let appName: String
    private let version: String?
    private let state: State
    @Environment(\.neutralActions) private var neutral
    @SwiftUI.State private var showingNotes = false

    public init(appName: String, version: String?, state: State) {
        self.appName = appName
        self.version = version
        self.state = state
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            contents
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.colors.well, in: RoundedRectangle(cornerRadius: theme.metrics.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: theme.metrics.cardRadius, style: .continuous).strokeBorder(theme.colors.cardOutline, lineWidth: 1))
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .transition(.opacity)
    }

    private var title: String {
        guard let version, !version.isEmpty else { return appName }
        let short = version.hasSuffix(".0") && version.split(separator: ".").count == 3
            ? String(version.dropLast(2)) : version
        return "\(appName) \(short)"
    }

    @ViewBuilder private var contents: some View {
        switch state {
        case let .offered(fullVersion, notes, detail, canInstall, install, skip):
            header(title: title, detail: detail) {
                if let notes {
                    Group {
                        if neutral {
                            Button { showingNotes = true } label: {
                                Text("What’s New").underline().foregroundStyle(theme.colors.neutralTint)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button("What’s New") { showingNotes = true }.buttonStyle(.link)
                        }
                    }
                        .font(.caption)
                        .help("What’s New in \(appName) \(fullVersion)")
                        .workspacePopover(isPresented: $showingNotes, arrowEdge: .trailing) {
                            releaseNotes(notes, version: fullVersion)
                        }
                }
            }
            HStack(spacing: 8) {
                Button("Update", action: install)
                    .buttonStyle(QuietButtonStyle(.prominent))
                    .disabled(!canInstall)
                    .help("Download \(appName) \(fullVersion) and relaunch")
                Button("Skip", action: skip)
                    .buttonStyle(.quiet)
                    .help("Skip This Version. \(appName) tells you again when a newer version is available.")
            }
            .controlSize(.small)
        case let .downloading(raw, cancel):
            let fraction = MetricReading.normalized(raw)
            header(title: title, detail: fraction.map { "Downloading · \(Int(($0 * 100).rounded()))%" } ?? "Downloading…")
            HStack(spacing: 8) {
                ProgressView(value: fraction).progressViewStyle(.linear)
                Button("Cancel", systemImage: "xmark.circle.fill", action: cancel)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(theme.secondaryStyle)
                    .help("Cancel the download. Your installed app is unchanged.")
            }
            .controlSize(.small)
        case .working(let detail):
            header(title: title, detail: detail)
            ProgressView().progressViewStyle(.linear).controlSize(.small)
        case .message(let detail):
            header(title: title, detail: detail)
        case .relaunch(let action):
            header(title: title, detail: "Quit \(appName) to finish installing.")
            Button("Relaunch Now", action: action).buttonStyle(QuietButtonStyle(.prominent))
        case let .failed(message, retry, dismiss):
            failure(message, retry: retry, dismiss: dismiss)
        case let .setup(title, detail, button, open):
            header(title: title, detail: detail)
            Button(button, action: open).buttonStyle(QuietButtonStyle(.prominent))
        }
    }

    private func failure(_ message: String, retry: @escaping () -> Void, dismiss: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
                    .font(.title3)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Update didn’t finish").font(.callout.weight(.semibold)).lineLimit(1)
                    Text(message).font(.caption).foregroundStyle(theme.secondaryStyle).lineLimit(5)
                        .help(message)
                }
            }
            HStack(spacing: 8) {
                Button("Try Again", action: retry).buttonStyle(QuietButtonStyle(.prominent))
                if let dismiss {
                    Button("Dismiss", action: dismiss).buttonStyle(.quiet)
                }
            }
            .controlSize(.small)
        }
    }

    private func header(title: String, detail: String, @ViewBuilder accessory: () -> some View = { EmptyView() }) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.callout.weight(.semibold)).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(theme.secondaryStyle).lineLimit(2)
                accessory()
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func releaseNotes(_ notes: String, version: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What’s New in \(appName) \(version)").font(.headline)
            ScrollView { Text(notes).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled) }
        }
        .padding()
        .frame(width: 320, height: 260)
    }

    /// Convert an updater's waiting reason into the sentence shown on the card.
    public static func installsAfter(_ reason: String) -> String {
        reason.hasPrefix("Updates ") ? "Installs " + reason.dropFirst("Updates ".count) : reason
    }
}
#endif
