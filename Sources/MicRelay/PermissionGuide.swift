import AppKit

struct PermissionStatus: Equatable {
    let control: Bool
    let monitoring: Bool

    static func current() -> Self {
        Self(control: Keys.permission, monitoring: CGPreflightListenEventAccess())
    }

    var missing: String? {
        switch (control, monitoring) {
        case (true, true): return nil
        case (true, false): return "请允许输入监控"
        case (false, true): return "请允许按键控制"
        case (false, false): return "请允许输入监控和按键控制"
        }
    }

    static var controlPane: String {
        if #available(macOS 27, *) { return "System & App Protection Override" }
        return "辅助功能"
    }
}

// Only an explicit enable request or a previously enabled installation can resume listening.
struct PermissionRecovery {
    private(set) var pending = false

    mutating func begin() { pending = true }
    mutating func cancel() { pending = false }

    mutating func shouldResume(_ status: PermissionStatus) -> Bool {
        guard pending, status.missing == nil else { return false }
        pending = false
        return true
    }
}

final class PermissionGuide: NSObject, NSWindowDelegate {
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 380),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
    private let listen = NSButton()
    private let control = NSButton()
    private let summary = NSTextField(labelWithString: "")
    private let check = NSButton()
    private let hint = NSTextField(wrappingLabelWithString: "")
    private var timer: Timer?
    private var lastStatus: PermissionStatus?
    private var recovery = PermissionRecovery()
    private let onEnable: () -> Void
    private let request: (String) -> Void
    private let running: () -> Bool

    init(onEnable: @escaping () -> Void, request: @escaping (String) -> Void,
         running: @escaping () -> Bool) {
        self.onEnable = onEnable
        self.request = request
        self.running = running
        super.init()
        window.title = "MicRelay · 权限设置"
        window.isReleasedWhenClosed = false
        window.delegate = self
        let width: CGFloat = 462
        func note(_ text: String) -> NSTextField {
            let label = NSTextField(wrappingLabelWithString: text)
            label.font = .systemFont(ofSize: 13)
            label.textColor = .secondaryLabelColor
            label.preferredMaxLayoutWidth = width
            label.widthAnchor.constraint(equalToConstant: width).isActive = true
            return label
        }
        func row(_ title: String, _ action: NSButton, _ selector: Selector) -> NSStackView {
            let label = NSTextField(labelWithString: title)
            label.font = .systemFont(ofSize: 14, weight: .semibold)
            action.bezelStyle = .rounded
            action.target = self
            action.action = selector
            let row = NSStackView(views: [label, NSView(), action])
            row.widthAnchor.constraint(equalToConstant: width).isActive = true
            return row
        }
        summary.font = .systemFont(ofSize: 20, weight: .semibold)
        let reveal = NSButton(title: "在访达中显示应用", target: self, action: #selector(revealApp))
        check.bezelStyle = .rounded
        check.target = self
        check.action = #selector(recheck)
        let footer = NSStackView(views: [reveal, NSView(), check])
        footer.widthAnchor.constraint(equalToConstant: width).isActive = true
        hint.font = .systemFont(ofSize: 13)
        hint.textColor = .secondaryLabelColor
        hint.preferredMaxLayoutWidth = width
        hint.widthAnchor.constraint(equalToConstant: width).isActive = true
        let separator = NSBox()
        separator.boxType = .separator
        separator.widthAnchor.constraint(equalToConstant: width).isActive = true
        let stack = NSStackView(views: [
            summary,
            row("输入监控", listen, #selector(openMonitoring)),
            note("识别 Fn 和 DJI 按钮。请在「隐私与安全 → 输入监控」中允许 MicRelay。"),
            row("按键控制", control, #selector(openControl)),
            note("用于触发听写和发送回车。请在「隐私与安全 → \(PermissionStatus.controlPane)」中允许 MicRelay 控制整台 Mac。此权限也能访问其他应用的数据。"),
            separator,
            hint,
            footer
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 22, left: 24, bottom: 22, right: 24)
        window.contentView = stack
        render(.current())
        window.center()
    }

    func show(resume: Bool) {
        if resume { recovery.begin() }
        render(.current())
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                self?.refresh()
            }
        }
    }

    private func render(_ status: PermissionStatus) {
        lastStatus = status
        summary.stringValue = status.missing ?? "两项权限均已就绪"
        for (button, granted) in [(listen, status.monitoring), (control, status.control)] {
            button.title = granted ? "✓ 已授权" : "去授权…"
            button.isEnabled = !granted
        }
        check.title = status.missing != nil ? "重新检测" : (running() ? "完成" : "启用 Fn 和 DJI")
        if status.missing == nil {
            hint.stringValue = running() ? "按键监听已启用。可从菜单栏暂停并释放设备。" : "点击「启用 Fn 和 DJI」开始监听按键。"
        } else {
            let next = recovery.pending ? "授权后将自动尝试启用。" : "授权后请点「启用 Fn 和 DJI」。"
            hint.stringValue = next + "若已打开开关，先按系统提示重开 MicRelay。若更新后仍无效，请在对应列表中移除旧条目，再用「+」添加访达中显示的这个版本。"
        }
        if let content = window.contentView, content.frame.size != content.fittingSize {
            window.setContentSize(content.fittingSize)
        }
    }

    private func refresh() {
        let status = PermissionStatus.current()
        if status != lastStatus { render(status) }
        if recovery.shouldResume(status) {
            window.close()
            onEnable()
        }
    }

    func dismiss() { if window.isVisible { window.close() } }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
        recovery.cancel()
    }

    @objc private func recheck() {
        let status = PermissionStatus.current()
        if status.missing != nil { render(status); return }
        window.close()
        if !running() { onEnable() }
    }

    @objc private func openMonitoring() { request("ListenEvent") }
    @objc private func openControl() { request("Accessibility") }
    @objc private func revealApp() { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
}
