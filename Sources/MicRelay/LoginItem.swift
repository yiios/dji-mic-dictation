import ServiceManagement

protocol LoginItemService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItemService {}

struct LoginItem {
    let service: LoginItemService

    var title: String {
        switch service.status {
        case .requiresApproval: return "登录时启动（需要系统批准）…"
        case .enabled, .notRegistered, .notFound: return "登录时启动"
        default: return "登录时启动（检查系统设置）…"
        }
    }

    var enabled: Bool { service.status == .enabled }

    func toggle(openSettings: () -> Void) throws {
        switch service.status {
        case .enabled:
            try service.unregister()
        // macOS can report notFound for a fresh, signed app before its first registration.
        case .notRegistered, .notFound:
            do {
                try service.register()
            } catch {
                guard service.status == .requiresApproval else { throw error }
            }
            if !enabled { openSettings() }
        default:
            openSettings()
        }
    }
}
