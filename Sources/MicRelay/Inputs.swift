import AppKit
import IOKit.hid

struct FnKey {
    private var down: Double?
    private var blocked = false
    private var chord = false

    mutating func otherKey() { chord = true }

    mutating func change(pressed: Bool, consume: Bool, at time: Double) -> (block: Bool, fire: Bool) {
        if pressed {
            if down == nil { down = time; blocked = consume; chord = false }
            return (blocked, false)
        }
        guard let start = down else { return (false, false) }
        down = nil
        return (blocked, !chord && time - start < 0.8)
    }
}

struct Button {
    private var held = false
    mutating func rising(_ pressed: Bool) -> Bool {
        defer { held = pressed }
        return pressed && !held
    }
}

enum Keys {
    static let tag: Int64 = 0x4d696352656c6179
    static var permission: Bool { AXIsProcessTrusted() && CGPreflightPostEventAccess() }
    static func post(_ code: CGKeyCode, flags: CGEventFlags = [], to pid: pid_t? = nil) -> Bool {
        guard permission, let source = CGEventSource(stateID: .privateState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false)
        else { return false }
        if code == 63 { down.type = .flagsChanged; up.type = .flagsChanged }
        down.flags = flags
        up.flags = code == 63 ? [] : flags
        for event in [down, up] {
            event.setIntegerValueField(.eventSourceUserData, value: tag)
            if let pid { event.postToPid(pid) } else { event.post(tap: .cghidEventTap) }
        }
        return true
    }

    static func toggle(_ trigger: Trigger) -> Bool {
        switch trigger {
        case .fn: return post(63, flags: .maskSecondaryFn)
        case .shortcut(let key, let modifiers):
            return post(key, flags: CGEventFlags(rawValue: modifiers))
        }
    }
}

final class Inputs {
    enum Origin { case fn, dji }
    var press: (Origin) -> Void = { _ in }
    var cancel: () -> Void = {}
    var reviewing: () -> Bool = { false }
    var consumeFn: () -> Bool = { false }
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var fn = FnKey()
    private var manager: IOHIDManager?
    private var receiver: IOHIDDevice?
    private var button = Button()
    private(set) var djiStatus = "未连接"
    var running: Bool { tap != nil }
    static let matching = ["VendorID": 11427, "ProductID": 16401,
                           "PrimaryUsagePage": 12, "PrimaryUsage": 1]

    func start() -> Bool {
        guard !running else { return true }
        let context = Unmanaged.passUnretained(self).toOpaque()
        let mask = (1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.keyDown.rawValue)
        guard let port = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap,
               options: .defaultTap, eventsOfInterest: CGEventMask(mask), callback: { _, type, event, ctx in
            let input = Unmanaged<Inputs>.fromOpaque(ctx!).takeUnretainedValue()
            return input.filter(type, event) ? nil : Unmanaged.passUnretained(event)
        }, userInfo: context) else { return false }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)

        let hid = IOHIDManagerCreate(kCFAllocatorDefault, IOHIDManagerOptions.independentDevices.rawValue)
        manager = hid
        IOHIDManagerSetDeviceMatching(hid, Self.matching as CFDictionary)
        IOHIDManagerRegisterDeviceMatchingCallback(hid, { ctx, _, _, device in
            Unmanaged<Inputs>.fromOpaque(ctx!).takeUnretainedValue().attach(device)
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(hid, { ctx, _, _, device in
            let input = Unmanaged<Inputs>.fromOpaque(ctx!).takeUnretainedValue()
            if input.receiver == nil || input.receiver === device { input.detach(); input.cancel() }
        }, context)
        IOHIDManagerScheduleWithRunLoop(hid, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        return true
    }

    private func enqueue(_ origin: Origin) {
        let port = tap
        DispatchQueue.main.async { [weak self] in
            guard let self, self.running, self.tap === port else { return }
            self.press(origin)
        }
    }

    private func filter(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            fn = FnKey()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            cancel()
            return false
        }
        guard event.getIntegerValueField(.eventSourceUserData) != Keys.tag else { return false }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyDown {
            fn.otherKey()
            if code == 53 || ((code == 36 || code == 76) && reviewing()) { cancel() }
            return false
        }
        guard type == .flagsChanged, code == 63 else { fn.otherKey(); return false }
        let pressed = event.flags.contains(.maskSecondaryFn)
        let modified = !event.flags.intersection([.maskControl, .maskAlternate, .maskCommand, .maskShift]).isEmpty
        let changed = fn.change(pressed: pressed,
                                consume: !modified && consumeFn(), at: ProcessInfo.processInfo.systemUptime)
        if pressed && modified { fn.otherKey() }
        if changed.fire && changed.block == consumeFn() { enqueue(.fn) }
        return changed.block
    }

    private func attach(_ device: IOHIDDevice) {
        guard receiver == nil, running else { return }
        let result = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        guard result == kIOReturnSuccess else {
            djiStatus = "接管失败 · 请检查输入监控或设备占用"
            return
        }
        receiver = device
        djiStatus = "已接管"
        IOHIDDeviceRegisterInputValueCallback(device, { ctx, _, _, value in
            let element = IOHIDValueGetElement(value)
            guard IOHIDElementGetUsagePage(element) == 0x0c,
                  IOHIDElementGetUsage(element) == 0xe9 else { return }
            let input = Unmanaged<Inputs>.fromOpaque(ctx!).takeUnretainedValue()
            let pressed = IOHIDValueGetIntegerValue(value) != 0
            if input.button.rising(pressed) { input.enqueue(.dji) }
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    }

    private func detach() {
        if let receiver {
            IOHIDDeviceUnscheduleFromRunLoop(receiver, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDDeviceClose(receiver, 0)
        }
        receiver = nil
        button = Button()
        djiStatus = "未连接"
    }

    func stop() {
        if let tap { CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
        fn = FnKey()
        if let manager {
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        }
        detach()
        manager = nil
    }
}
