import Foundation

enum Observation: Equatable { case waiting, ready, cancelled }
typealias Probe = () -> Observation

// The adapter owns the entire recording-specific snapshot. It never presses Enter.
protocol DictationAdapter {
    var id: String { get }
    var name: String { get }
    var available: Bool { get }
    var timeout: TimeInterval { get }
    var trigger: Trigger { get }
    func snapshot(for bundle: String) throws -> Probe
}

enum Trigger: Equatable {
    case fn
    case shortcut(key: UInt16, modifiers: UInt64)
}

extension DictationAdapter {
    var trigger: Trigger { .fn }
    var timeout: TimeInterval { 6 }
}

struct Session {
    enum Phase: Equatable {
        case idle, recording, waiting(queued: Bool), ready
    }
    enum Effect: Equatable {
        case none, start, stop, queue, cancel, deliver, timeout
    }

    private(set) var phase = Phase.idle
    private(set) var deadline = Double.infinity
    private var settledAt: Double?
    let wait: Double
    let review: Double

    init(wait: Double, review: Double) {
        self.wait = wait
        self.review = review
    }

    var consumesFn: Bool { phase != .idle && phase != .recording }

    mutating func reset() {
        phase = .idle
        deadline = .infinity
        settledAt = nil
    }

    mutating func press(_ now: Double) -> Effect {
        if now >= deadline { reset() }
        switch phase {
        case .idle:
            phase = .recording
            return .start
        case .recording:
            phase = .waiting(queued: false)
            deadline = now + wait
            return .stop
        case .waiting(false):
            phase = .waiting(queued: true)
            return .queue
        case .waiting(true):
            reset()
            return .cancel
        case .ready:
            reset()
            return .deliver
        }
    }

    mutating func tick(_ now: Double, _ observation: Observation) -> Effect {
        if now >= deadline { reset(); return .timeout }
        guard case .waiting(let queued) = phase else { return .none }
        switch observation {
        case .waiting: return .none
        case .cancelled: reset(); return .cancel
        case .ready:
            // The history file can land slightly before the application pastes.
            if settledAt == nil { settledAt = now + 0.06 }
            guard now >= (settledAt ?? now) else { return .none }
            if queued { reset(); return .deliver }
            phase = .ready
            deadline = now + review
            return .none
        }
    }

    var settling: Bool { settledAt != nil }
}
