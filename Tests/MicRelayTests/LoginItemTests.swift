import ServiceManagement
import XCTest
@testable import MicRelay

final class LoginItemTests: XCTestCase {
    private final class Service: LoginItemService {
        var status: SMAppService.Status = .notRegistered
        var registrationResult: SMAppService.Status = .enabled
        var error: Error?
        var actions: [String] = []

        func register() throws {
            actions.append("register")
            status = registrationResult
            if let error { throw error }
        }

        func unregister() throws {
            actions.append("unregister")
            if let error { throw error }
            status = .notRegistered
        }
    }

    private let service = Service()
    private var item: LoginItem { LoginItem(service: service) }

    func testToggleAndReflectSystemChanges() throws {
        let option = item
        XCTAssertFalse(option.enabled)
        try option.toggle { XCTFail() }
        XCTAssertTrue(option.enabled)
        try option.toggle { XCTFail() }
        XCTAssertFalse(option.enabled)
        XCTAssertEqual(service.actions, ["register", "unregister"])
        service.status = .enabled
        XCTAssertTrue(option.enabled)
    }

    func testFirstRegistrationWhenServiceNotFound() throws {
        service.status = .notFound
        try item.toggle { XCTFail() }
        XCTAssertTrue(item.enabled)
        XCTAssertEqual(service.actions, ["register"])
    }

    func testPendingApprovalOpensSettingsWithoutRegisteringAgain() throws {
        service.status = .requiresApproval
        var opened = false
        try item.toggle { opened = true }
        XCTAssertTrue(opened)
        XCTAssertFalse(item.enabled)
        XCTAssertTrue(service.actions.isEmpty)
    }

    func testApprovalDuringRegistration() throws {
        service.registrationResult = .requiresApproval
        for error in [nil, CocoaError(.userCancelled)] {
            service.status = .notRegistered
            service.error = error
            var opened = false
            try item.toggle { opened = true }
            XCTAssertTrue(opened)
            XCTAssertFalse(item.enabled)
        }
    }

    func testErrorsDoNotChangeCheckmark() {
        service.error = CocoaError(.fileWriteNoPermission)
        service.registrationResult = .notRegistered
        XCTAssertThrowsError(try item.toggle { XCTFail() })
        XCTAssertFalse(item.enabled)
        service.status = .enabled
        XCTAssertThrowsError(try item.toggle { XCTFail() })
        XCTAssertTrue(item.enabled)
    }
}
