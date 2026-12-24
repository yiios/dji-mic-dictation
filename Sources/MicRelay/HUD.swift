import AppKit

final class HUD {
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 252, height: 44),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let label = NSTextField(labelWithString: "")

    init() {
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        let view = NSVisualEffectView(frame: panel.frame)
        view.material = .hudWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        view.wantsLayer = true
        view.layer?.cornerRadius = 16
        view.layer?.masksToBounds = true
        label.frame = NSRect(x: 6, y: 12, width: 240, height: 20)
        label.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        label.alignment = .center
        view.addSubview(label)
        panel.contentView = view
    }

    func show(_ phase: Session.Phase, remaining: Double) {
        switch phase {
        case .idle, .recording: panel.orderOut(nil); return
        case .waiting(let queued):
            label.stringValue = queued ? "已预确认  ·  再按取消" : "正在转写  ·  按键预确认"
        case .ready:
            label.stringValue = String(format: "按键发送  ·  %.1f 秒", remaining)
        }
        if !panel.isVisible, let frame = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.minY + 88))
            panel.orderFrontRegardless()
        }
    }
}
