import XCTest
@testable import MicRelay

private final class Third: DictationAdapter {
    let id = "third"
    let name = "Test app"
    let timeout = 2.0
    let available = true
    let trigger = Trigger.shortcut(key: 42, modifiers: 5)
    var snapshotBundles = [String]()
    var result: Observation = .ready
    func snapshot(for bundle: String) throws -> Probe {
        snapshotBundles.append(bundle)
        return { self.result }
    }
}

final class RelayTests: XCTestCase {
    private var third = Third()
    private var relay: Relay!
    private var time = 0.0
    private var front = Target(pid: 41, bundle: "editor")
    private var triggers = [Trigger]()
    private var sent = [pid_t]()
    private var sounds = 0

    override func setUp() {
        relay = Relay(third)
        relay.now = { self.time }
        relay.focus = { self.front }
        relay.toggle = { self.triggers.append($0); return true }
        relay.enter = { self.sent.append($0); return true }
        relay.feedback = { self.sounds += 1 }
    }

    override func tearDown() {
        relay.reset()
        relay = nil
    }

    private func stop() {
        relay.press(.fn)
        relay.press(.dji)
        XCTAssertEqual(relay.session.phase, .waiting(queued: false))
    }

    private func ready() {
        relay.observe(.ready)
        time += 0.1
        relay.observe(.ready)
    }

    func testThirdAdapterThroughActualTimer() {
        stop()
        XCTAssertEqual(triggers, [third.trigger, third.trigger])
        XCTAssertEqual(third.snapshotBundles, ["editor"])
        XCTAssertEqual(relay.session.deadline, 2)
        relay.press(.dji)
        let delivered = expectation(description: "one Enter after history settles")
        relay.enter = { pid in XCTAssertEqual(pid, 41); delivered.fulfill(); return true }
        let clock = ProcessInfo.processInfo.systemUptime
        relay.now = { ProcessInfo.processInfo.systemUptime - clock }
        wait(for: [delivered], timeout: 1.5)
        XCTAssertEqual(relay.session.phase, .idle)
        XCTAssertEqual(sounds, 1)
    }

    func testPassThroughFnAndSyntheticDJI() {
        relay.trigger = .fn
        XCTAssertFalse(relay.consumeFn)
        stop()
        XCTAssertEqual(triggers, [.fn])
        XCTAssertTrue(relay.consumeFn)
        ready()
        XCTAssertEqual(relay.session.phase, .ready)
        XCTAssertEqual(relay.session.deadline, 3.1, accuracy: 0.001)
        relay.press(.fn)
        XCTAssertEqual(sent, [41])
        XCTAssertEqual(sounds, 1)
        XCTAssertEqual(triggers, [.fn])
        XCTAssertFalse(relay.consumeFn)
    }

    func testPreconfirmOnceAfterSettle() {
        stop()
        relay.press(.fn)
        relay.observe(.ready)
        XCTAssertTrue(sent.isEmpty)
        time = 0.07
        relay.observe(.ready)
        relay.observe(.ready)
        XCTAssertEqual(sent, [41])
        XCTAssertEqual(sounds, 1)
    }

    func testCancelQueuedDuringSettle() {
        stop()
        relay.press(.fn)
        relay.observe(.ready)
        relay.press(.dji)
        ready()
        XCTAssertEqual(relay.session.phase, .idle)
        XCTAssertTrue(sent.isEmpty)
    }

    func testEscapeAndDismissed() {
        stop()
        relay.press(.fn)
        relay.reset()
        ready()
        stop()
        relay.press(.dji)
        relay.observe(.cancelled)
        ready()
        XCTAssertTrue(sent.isEmpty)
    }

    func testNoEnterWhenSameBundleRestarts() {
        stop()
        ready()
        front = Target(pid: 42, bundle: "editor")
        relay.press(.fn)
        XCTAssertTrue(sent.isEmpty)
        XCTAssertEqual(relay.session.phase, .idle)
    }

    func testNoQueuedEnterAfterSwitch() {
        stop()
        relay.press(.dji)
        front = Target(pid: 55, bundle: "other")
        ready()
        XCTAssertTrue(sent.isEmpty)
    }

    func testExpiredQueueAndReview() {
        relay.trigger = .fn
        stop()
        relay.press(.dji)
        time = 2
        ready()
        XCTAssertTrue(sent.isEmpty)
        stop()
        ready()
        time = relay.session.deadline
        XCTAssertFalse(relay.consumeFn)
        relay.press(.fn)
        XCTAssertEqual(relay.session.phase, .recording)
        XCTAssertTrue(sent.isEmpty)
    }

    func testFailedTriggerDoesNotArm() {
        relay.toggle = { _ in false }
        relay.press(.dji)
        XCTAssertEqual(relay.session.phase, .idle)
    }

    func testFnChordHoldAndRelease() {
        var key = FnKey()
        XCTAssertTrue(key.change(pressed: true, consume: true, at: 0).block)
        key.otherKey()
        let up = key.change(pressed: false, consume: false, at: 0.2)
        XCTAssertTrue(up.block)
        XCTAssertFalse(up.fire)
        XCTAssertFalse(key.change(pressed: true, consume: false, at: 1).block)
        XCTAssertFalse(key.change(pressed: false, consume: false, at: 2).fire)
        _ = key.change(pressed: true, consume: false, at: 3)
        XCTAssertTrue(key.change(pressed: false, consume: false, at: 3.1).fire)
        XCTAssertFalse(key.change(pressed: false, consume: false, at: 3.2).fire)
    }

    func testHeldDJIButtonOnlyTriggersOnce() {
        var key = Button()
        XCTAssertEqual([true,true,false,false,true].map { key.rising($0) }, [true,false,false,false,true])
    }
}
