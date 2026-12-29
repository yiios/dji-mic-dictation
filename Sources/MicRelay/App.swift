import AppKit
import IOKit.hid
import ServiceManagement

enum Checks {
    static var legacyActive: Bool {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier:
            "org.pqrs.Karabiner-Core-Service").isEmpty else { return false }
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/karabiner/karabiner.json")
        guard let data = try? Data(contentsOf: url) else { return false }
        return hasLegacyRule(data)
    }

    static func hasLegacyRule(_ data: Data) -> Bool {
        guard let config = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let profiles = config["profiles"] as? [[String: Any]] else { return false }
        return profiles.contains { profile in
            guard profile["selected"] as? Bool == true,
                  let complex = profile["complex_modifications"] as? [String: Any],
                  let rules = complex["rules"] as? [[String: Any]] else { return false }
            return rules.contains { rule in
                guard rule["enabled"] as? Bool != false, let actions = rule["manipulators"] else { return false }
                return String(describing: actions).contains("dictation-enter.sh")
            }
        }
    }

    static func diagnose() {
        let hid = IOHIDManagerCreate(nil, 0)
        IOHIDManagerSetDeviceMatching(hid, Inputs.matching as CFDictionary)
        let count = IOHIDManagerCopyDevices(hid).map { CFSetGetCount($0) } ?? 0
        print("DJI=\(count) legacy=\(legacyActive) post=\(Keys.permission) listen=\(CGPreflightListenEventAccess())")
        print("launchAtLogin=\(SMAppService.mainApp.status == .enabled)")
        for adapter in Adapters.all { print("\(adapter.id) history=\(adapter.available)") }
    }
}

@main
final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static func main() {
        if CommandLine.arguments.contains("--diagnose") { Checks.diagnose(); return }
        let app = NSApplication.shared
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 { return }
        let delegate = App()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    private let defaults = UserDefaults.standard
    private let loginItem = LoginItem(service: SMAppService.mainApp)
    private let icon = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let inputs = Inputs()
    private let hud = HUD()
    private var guide: PermissionGuide?
    private var relay = Relay(Adapters.select(UserDefaults.standard.string(forKey: "adapter")))
    private var status = "尚未启用"
    private var shortcutKey: String { "shortcut." + relay.adapter.id }
    private let alternate = Trigger.shortcut(key: 2, modifiers: CGEventFlags([.maskControl, .maskAlternate]).rawValue)

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["hud": true, "sound": true])
        let menu = NSMenu()
        menu.delegate = self
        icon.menu = menu
        inputs.reviewing = { [unowned self] in relay.session.consumesFn }
        inputs.consumeFn = { [unowned self] in relay.consumeFn }
        inputs.press = { [unowned self] origin in relay.press(origin) }
        inputs.cancel = { [unowned self] in relay.reset() }
        configure()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(reset), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(reset), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(appOpened), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        if defaults.bool(forKey: "enabled") { enable() }
        else if defaults.object(forKey: "enabled") == nil && PermissionStatus.current().missing != nil {
            updateIcon()
            showGuide(resume: false)
        } else {
            updateIcon()
            DispatchQueue.main.async { self.icon.button?.performClick(nil) }
        }
    }

    private func configure() {
        relay.trigger = defaults.bool(forKey: shortcutKey) ? alternate : relay.adapter.trigger
        relay.feedback = { [weak self] in
            if self?.defaults.bool(forKey: "sound") == true { NSSound(named: "Sosumi")?.play() }
        }
        relay.report = { [weak self] in self?.status = $0 }
        relay.display = { [weak self] phase, left in
            guard let self else { return }
            self.updateIcon()
            if self.defaults.bool(forKey: "hud") { self.hud.show(phase, remaining: left) }
        }
    }

    private func menuBarImage(asset: String, fallbackSymbol: String) -> NSImage? {
        if let url = Bundle.main.url(forResource: asset, withExtension: "pdf", subdirectory: "MenuBar"),
           let image = NSImage(contentsOf: url) {
            image.isTemplate = true
            image.size = NSSize(width: 18, height: 18)
            image.accessibilityDescription = "MicRelay"
            return image
        }
        return NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: "MicRelay")
    }

    private func updateIcon() {
        let asset: String
        let fallback: String
        switch relay.session.phase {
        case .idle:
            asset = inputs.running ? "micrelay-idle" : "micrelay-paused"
            fallback = inputs.running ? "mic" : "mic.slash"
        case .recording:
            asset = "micrelay-recording"
            fallback = "mic.fill"
        case .waiting(let queued):
            asset = queued ? "micrelay-queued" : "micrelay-waiting"
            fallback = queued ? "clock.badge.checkmark" : "ellipsis.circle"
        case .ready:
            asset = "micrelay-ready"
            fallback = "return"
        }
        icon.button?.image = menuBarImage(asset: asset, fallbackSymbol: fallback)
        icon.button?.toolTip = "MicRelay · " + relay.adapter.name
    }

    @objc private func appOpened(_ note: Notification) {
        if inputs.running, let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
           app.bundleIdentifier == "org.pqrs.Karabiner-Core-Service", Checks.legacyActive {
            pause()
            status = "旧听写规则已启动，已暂停"
        }
    }

    @objc private func reset() { relay.reset() }

    @objc private func enable() {
        if Checks.legacyActive { status = "请先退出 Karabiner-Elements" }
        else if !relay.adapter.available { status = "请先在语音软件中完成一次听写" }
        else if PermissionStatus.current().missing != nil {
            // menuNeedsUpdate reads live access, even if the user closed the guide.
            status = "等待启用"
            updateIcon()
            showGuide(resume: true)
            return
        } else if !inputs.start() { status = "监听失败，请授权后重新打开" }
        else {
            guide?.dismiss()
            defaults.set(true, forKey: "enabled")
            status = "已启用 · 等待按键"
        }
        updateIcon()
        if !inputs.running { icon.button?.performClick(nil) }
    }

    @objc private func pause() {
        guide?.dismiss()
        inputs.stop()
        relay.reset()
        defaults.set(false, forKey: "enabled")
        status = "已暂停"
    }

    @objc private func reconnect() { pause(); enable() }
    @objc private func selectAdapter(_ item: NSMenuItem) {
        let id = item.representedObject as? String
        defaults.set(id, forKey: "adapter")
        relay.reset()
        relay = Relay(Adapters.select(id))
        configure()
        status = relay.adapter.name
    }

    @objc private func option(_ item: NSMenuItem) {
        guard let key = item.representedObject as? String else { return }
        defaults.set(!defaults.bool(forKey: key), forKey: key)
        configure()
    }

    @objc private func toggleLoginItem() {
        do {
            try loginItem.toggle(openSettings: SMAppService.openSystemSettingsLoginItems)
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法更改登录时启动设置"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: "打开登录项设置")
            alert.addButton(withTitle: "取消")
            if alert.runModal() == .alertFirstButtonReturn {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
    }

    @objc private func openGuide() { showGuide(resume: false) }

    private func showGuide(resume: Bool) {
        if guide == nil {
            guide = PermissionGuide(onEnable: { [weak self] in self?.enable() },
                                    request: { [weak self] in self?.requestPermission($0) },
                                    running: { [weak self] in self?.inputs.running == true })
        }
        guide?.show(resume: resume)
    }

    private func requestPermission(_ pane: String) {
        if pane == "Accessibility" && !Keys.permission {
            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            _ = AXIsProcessTrustedWithOptions(opts as CFDictionary)
        } else if pane == "ListenEvent" && !CGPreflightListenEventAccess() {
            _ = CGRequestListenEventAccess()
        }
        let url = "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane
        if let settings = URL(string: url) { NSWorkspace.shared.open(settings) }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        let idle = relay.session.phase == .idle
        func add(_ title: String, _ action: Selector? = nil, _ value: String? = nil,
                 checked: Bool = false, enabled: Bool = true) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.representedObject = value
            item.isEnabled = enabled && action != nil
            item.state = checked ? .on : .off
        }
        let conflict = Checks.legacyActive
        let permissions = PermissionStatus.current()
        let summary = permissions.missing ?? status
        add("MicRelay  ·  " + (conflict ? "请先退出 Karabiner-Elements" : summary))
        if inputs.running {
            add("DJI  ·  " + inputs.djiStatus)
            add("暂停并释放设备", #selector(pause))
            add("重新连接", #selector(reconnect))
            if !idle { add("重置本次听写", #selector(reset)) }
        } else {
            add("启用 Fn 和 DJI", #selector(enable), enabled: !conflict)
        }
        menu.addItem(.separator())
        for adapter in Adapters.all {
            add(adapter.name + (adapter.available ? "" : "  ·  无历史记录"), #selector(selectAdapter(_:)),
                adapter.id, checked: adapter.id == relay.adapter.id, enabled: idle && adapter.available)
        }
        add("用 ⌃⌥D 触发听写（需在语音软件绑定）", #selector(option(_:)), shortcutKey,
            checked: defaults.bool(forKey: shortcutKey), enabled: idle)
        add("显示倒计时", #selector(option(_:)), "hud", checked: defaults.bool(forKey: "hud"), enabled: idle)
        add("确认提示音", #selector(option(_:)), "sound", checked: defaults.bool(forKey: "sound"), enabled: idle)
        menu.addItem(.separator())
        add(loginItem.title, #selector(toggleLoginItem), checked: loginItem.enabled, enabled: idle)
        add("权限设置…", #selector(openGuide), checked: permissions.missing == nil, enabled: idle)
        menu.addItem(.separator())
        add("退出 MicRelay", #selector(quit))
    }

    @objc private func quit() { NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) { inputs.stop(); relay.reset() }
}
