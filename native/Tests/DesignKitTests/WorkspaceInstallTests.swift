#if os(macOS)
import AppKit
import XCTest
@testable import DesignKit

final class WorkspaceInstallTests: XCTestCase {
    @MainActor func testQuittingDeclinesUnapprovedInstallOnce() async {
        let pending = WorkspaceInstall()
        var replies: [Bool] = []
        pending.stage(version: "2.0") { replies.append($0) }
        let quit = expectation(description: "Installer cancelled")
        XCTAssertEqual(pending.cancelForQuit(sessionActive: { false }) { allowed in
            XCTAssertTrue(allowed)
            quit.fulfill()
        }, .terminateCancel)
        XCTAssertEqual(pending.cancelForQuit(sessionActive: { false }) { _ in XCTFail() }, .terminateCancel)
        await fulfillment(of: [quit], timeout: 2)
        XCTAssertEqual(pending.cancelForQuit(sessionActive: { false }) { _ in XCTFail() }, .terminateNow)
        pending.respond(install: true)
        XCTAssertEqual(replies, [false])
        XCTAssertNil(pending.version)
    }

    @MainActor func testBackupFailureLeavesTheInstallerCancellable() async {
        let pending = WorkspaceInstall()
        var replies: [Bool] = []
        let failed = expectation(description: "Backup refused")
        pending.stage(version: "2.0", prepare: { throw CocoaError(.fileWriteOutOfSpace) },
                      failed: { failed.fulfill() }) { replies.append($0) }
        pending.respond(install: true)
        await fulfillment(of: [failed], timeout: 2)
        XCTAssertTrue(replies.isEmpty)
        XCTAssertEqual(pending.version, "2.0")
        pending.respond(install: false)
        XCTAssertEqual(replies, [false])
    }

    @MainActor func testOnlyAnExplicitChoiceReleasesOneVerifiedDownload() async {
        let pending = WorkspaceInstall()
        var replies: [Bool] = []
        pending.stage(version: "2.0") { replies.append($0) }
        XCTAssertTrue(replies.isEmpty)
        pending.stage(version: "3.0") { replies.append($0) }
        XCTAssertEqual(pending.version, "2.0")
        XCTAssertEqual(replies, [false])
        pending.respond(install: true)
        pending.respond(install: true)
        XCTAssertNil(pending.version)
        XCTAssertEqual(replies, [false, true])
        pending.stage(version: "4.0") { replies.append($0) }
        pending.clear()
        pending.respond(install: true)
        XCTAssertEqual(replies, [false, true])
    }
}
#endif
