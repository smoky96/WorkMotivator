import Foundation
import ServiceManagement

@MainActor
enum LaunchAtLoginManager {
    enum LoginStatus: Equatable {
        case enabled
        case requiresApproval
        case disabled
        case unavailable

        var label: String {
            switch self {
            case .enabled: return "已开启"
            case .requiresApproval: return "需在系统设置中允许"
            case .disabled: return "未开启"
            case .unavailable: return "需安装为 .app 后可用"
            }
        }
    }

    private static var isAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    static func currentStatus() -> LoginStatus {
        guard isAppBundle else { return .unavailable }
        switch SMAppService.mainApp.status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notRegistered, .notFound:
            return .disabled
        @unknown default:
            return .disabled
        }
    }

    static func setEnabled(_ enable: Bool) -> Result<LoginStatus, Error> {
        guard isAppBundle else {
            return .success(.unavailable)
        }
        do {
            if enable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return .success(currentStatus())
        } catch {
            return .failure(error)
        }
    }
}
