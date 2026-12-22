#if os(macOS)
import Testing
@testable import DesignKit

@MainActor struct WorkspaceUpdateProgressTests {
    @Test func progressAndCancellationAreBoundToTheCurrentTransfer() throws {
        let progress = WorkspaceUpdateProgress()
        progress.begin(manual: true)
        progress.found("2.0", notes: "<p>Faster search</p>")
        #expect(progress.notes == "Faster search")
        var cancellations = 0
        progress.download { cancellations += 1 }
        progress.expect(bytes: 100)
        progress.receive(bytes: 50)
        guard case .downloading(let value, let stop) = progress.state else {
            Issue.record("No download in progress")
            return
        }
        #expect(value == 0.5)
        stop()
        stop()
        progress.receive(bytes: 50)
        progress.failed("Cancelled") {}
        #expect(cancellations == 1 && progress.cancelled && progress.state == nil)
        progress.begin(manual: false)
        #expect(!progress.cancelled && progress.notes == nil && progress.version == nil)
        progress.upToDate()
        #expect(progress.state == nil)
    }

    @Test func userFeedbackAndRecovery() {
        let progress = WorkspaceUpdateProgress()
        progress.begin(manual: true)
        progress.upToDate()
        guard case .message = progress.state else {
            Issue.record("Missing result")
            return
        }
        var retried = false
        progress.failed("Try again") { retried = true }
        guard case .failed(_, let retry, let dismiss) = progress.state else {
            Issue.record("Missing recovery")
            return
        }
        retry()
        dismiss?()
        #expect(retried && progress.state == nil)
    }
}
#endif
