#if os(macOS)
import Observation
import SwiftUI

/// Tracks the visible part of an update. The host owns the check, installation
/// and retry policy. Only an explicit user check shows a transient success.
@MainActor @Observable public final class WorkspaceUpdateProgress {
    public private(set) var state: SidebarUpdateCard.State?
    public private(set) var version: String?
    public private(set) var notes: String?
    public private(set) var manual = false
    public private(set) var cancelled = false
    @ObservationIgnored private var received: UInt64 = 0
    @ObservationIgnored private var expected: UInt64 = 0
    @ObservationIgnored private var cancel: (() -> Void)?
    @ObservationIgnored private var timeout: Task<Void, Never>?

    public init() {}

    public func begin(manual: Bool) {
        clear()
        self.manual = manual
        cancelled = false
        version = nil
        notes = nil
        if manual { state = .working("Checking for updates…") }
    }

    public func found(_ version: String, notes: String?) {
        self.version = version
        releaseNotes(notes)
        working("Downloading…")
    }

    public func releaseNotes(_ text: String?) {
        // Render only text. A remote release description must not load embedded resources.
        guard let plain = text?.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .trimmingCharacters(in: .whitespacesAndNewlines), !plain.isEmpty else { return }
        notes = plain
    }

    public func download(cancel: @escaping () -> Void) {
        received = 0
        expected = 0
        self.cancel = cancel
        showProgress()
    }

    public func expect(bytes: UInt64) {
        expected = bytes
        showProgress()
    }

    public func receive(bytes: UInt64) {
        received += min(UInt64.max - received, bytes)
        showProgress()
    }

    private func showProgress() {
        guard cancel != nil else { return }
        let fraction = expected > 0 ? min(1, Double(received) / Double(expected)) : nil
        state = .downloading(fraction) { [weak self] in
            guard let self, let cancel = self.cancel else { return }
            self.cancelled = true
            self.clear()
            cancel()
        }
    }

    public func clear() {
        timeout?.cancel()
        timeout = nil
        state = nil
        cancel = nil
    }

    public func working(_ message: String) {
        clear()
        state = .working(message)
    }

    public func upToDate() {
        clear()
        guard manual, !cancelled else { return }
        state = .message("Up to date")
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { self?.clear() }
        }
    }

    public func failed(_ message: String, retry: @escaping () -> Void) {
        clear()
        guard !cancelled else { return }
        state = .failed(message, retry: retry, dismiss: { [weak self] in self?.clear() })
    }
}
#endif
