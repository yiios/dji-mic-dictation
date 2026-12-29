import XCTest
@testable import MicRelay

final class PermissionTests: XCTestCase {
    private let all = PermissionStatus(control: true, monitoring: true)
    private let neither = PermissionStatus(control: false, monitoring: false)
    private let controlOnly = PermissionStatus(control: true, monitoring: false)
    private let monitoringOnly = PermissionStatus(control: false, monitoring: true)

    func testShowsOnlyOutstandingPermissions() {
        XCTAssertEqual(controlOnly.missing, "请允许输入监控")
        XCTAssertEqual(monitoringOnly.missing, "请允许按键控制")
        XCTAssertEqual(neither.missing, "请允许输入监控和按键控制")
        XCTAssertNil(all.missing)
    }

    func testEnableAfterEitherGrantOrderRunsOnce() {
        for partial in [controlOnly, monitoringOnly] {
            var recovery = PermissionRecovery()
            recovery.begin()
            XCTAssertFalse(recovery.shouldResume(neither))
            XCTAssertFalse(recovery.shouldResume(partial))
            XCTAssertTrue(recovery.shouldResume(all))
            XCTAssertFalse(recovery.shouldResume(all))
        }
    }

    func testInspectionAndDismissalNeverEnable() {
        var recovery = PermissionRecovery()
        XCTAssertFalse(recovery.shouldResume(all))
        recovery.begin()
        recovery.cancel()
        XCTAssertFalse(recovery.shouldResume(all))
    }
}
