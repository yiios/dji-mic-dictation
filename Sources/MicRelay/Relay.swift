import AppKit

enum Adapters {
    static let all: [DictationAdapter] = [Spokenly(), Typeless()]
    static func select(_ id: String?) -> DictationAdapter {
        all.first { $0.id == id } ?? all.first { $0.available } ?? all[0]
    }
}

struct Target: Equatable {
    let pid: pid_t
    let bundle: String

    static func current() -> Target? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let id = app.bundleIdentifier, app != NSRunningApplication.current else { return nil }
        return Target(pid: app.processIdentifier, bundle: id)
    }
}

// All transitions and external effects are serialized on the main run loop.
final class Relay {
    let adapter: DictationAdapter
    var trigger: Trigger
    private(set) var session: Session
    private var target: Target?
    private var probe: Probe?
    private var timer: Timer?
    private var inFlight: UUID?
    private let reader = DispatchQueue(label: "MicRelay.history", qos: .userInitiated)

    var now: () -> Double = { ProcessInfo.processInfo.systemUptime }
    var focus = Target.current
    var toggle = Keys.toggle
    var enter: (pid_t) -> Bool = { Keys.post(36, to: $0) }
    var feedback: () -> Void = {}
    var display: (Session.Phase, Double) -> Void = { _, _ in }
    var report: (String) -> Void = { _ in }

    init(_ adapter: DictationAdapter, review: Double = 3) {
        self.adapter = adapter
        trigger = adapter.trigger
        session = Session(wait: adapter.timeout, review: review)
    }

    var consumeFn: Bool { trigger != .fn || (session.consumesFn && now() < session.deadline) }

    func reset(_ message: String = "") {
        timer?.invalidate()
        timer = nil
        inFlight = nil
        target = nil
        probe = nil
        session.reset()
        display(.idle, 0)
        if !message.isEmpty { report(message) }
    }

    func press(_ origin: Inputs.Origin) {
        let time = now()
        if time >= session.deadline { reset() }
        let action = session.press(time)
        if action == .start {
            guard let app = focus() else { reset("找不到前台应用"); return }
            do { probe = try adapter.snapshot(for: app.bundle) }
            catch { reset("无法读取听写历史"); return }
            target = app
        }
        if action == .start || action == .stop {
            // The speech app already received the physical Fn in pass-through mode.
            if (origin == .dji || trigger != .fn) && !toggle(trigger) {
                reset("无法触发听写，请检查权限")
                return
            }
        }
        if action == .stop {
            guard target == focus() else { reset("前台应用已切换，已取消"); return }
            let watch = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in self?.poll() }
            timer = watch
            RunLoop.main.add(watch, forMode: .common)
        }
        if action == .queue || action == .deliver { feedback() }
        apply(action)
    }

    private func poll() {
        guard target == focus() else { reset("前台应用已切换，已取消"); return }
        if now() >= session.deadline || session.settling { observe(.ready); return }
        guard let probe, inFlight == nil else { return }
        let token = UUID()
        inFlight = token
        reader.async { [weak self] in
            let result = probe()
            DispatchQueue.main.async { [weak self] in
                guard let self, self.inFlight == token else { return }
                self.inFlight = nil
                self.observe(result)
            }
        }
    }

    func observe(_ observation: Observation) {
        apply(session.tick(now(), observation))
    }

    private func apply(_ action: Session.Effect) {
        switch action {
        case .deliver:
            guard let target, target == focus() else { reset("前台应用已切换，已取消"); return }
            reset(enter(target.pid) ? "已发出回车" : "回车未发出，请检查权限")
        case .cancel: reset("已取消")
        case .timeout: reset("已超时，未发送")
        default: display(session.phase, max(0, session.deadline - now()))
        }
    }
}
