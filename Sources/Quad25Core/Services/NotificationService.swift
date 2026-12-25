import Foundation
import UserNotifications

/// macOS 原生通知提醒管理器（含非 .app 裸进程安全保护与每日防抖冷却）
@MainActor
public final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    public static let shared = NotificationService()

    public private(set) var authorizationStatusDescription: String = "未请求"
    public private(set) var isAuthorized: Bool = false

    private var lastAlertDaySignature: String?

    private override init() {
        super.init()
        if Self.canUseUserNotificationCenter {
            UNUserNotificationCenter.current().delegate = self
            Task { await refreshAuthorizationStatus() }
        } else {
            authorizationStatusDescription = "开发终端模式（打包为 Quad25.app 后启用系统通知横幅）"
        }
    }

    /// 裸 SwiftPM CLI 可执行文件无 CFBundleIdentifier 时访问 UNUserNotificationCenter 会触发异常，必须先校验
    public static var canUseUserNotificationCenter: Bool {
        let bundleURL = Bundle.main.bundleURL
        return bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    public func requestAuthorizationIfNeeded() async -> Bool {
        guard Self.canUseUserNotificationCenter else {
            return false
        }
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
            return granted
        } catch {
            authorizationStatusDescription = "权限请求失败：\(error.localizedDescription)"
            return false
        }
    }

    public func refreshAuthorizationStatus() async {
        guard Self.canUseUserNotificationCenter else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            isAuthorized = true
            authorizationStatusDescription = "已授权开启系统通知"
        case .denied:
            isAuthorized = false
            authorizationStatusDescription = "已在系统设置中关闭通知"
        case .notDetermined:
            isAuthorized = false
            authorizationStatusDescription = "尚未授权通知权限"
        @unknown default:
            isAuthorized = false
            authorizationStatusDescription = "未知状态"
        }
    }

    /// 根据组合观测结果评估是否推送调整带告警通知
    public func evaluateAndNotifyIfNeeded(
        evaluation: PortfolioEvaluation,
        settings: AppSettings,
        isManualTrigger: Bool = false
    ) async {
        guard settings.notificationsEnabled, evaluation.totalValue > 0 else { return }

        let dayKey = Self.dayString(from: Date())

        switch evaluation.overallStatus {
        case .rebalanceRequired:
            let breachedDesc = evaluation.breachedCategories
                .map { "\( $0.category.title ) \(String(format: "%.1f%%", $0.currentWeight * 100))" }
                .joined(separator: "、")
            let signature = "BREACH-\(dayKey)-\(evaluation.breachedCategories.map(\.id).joined(separator: "_"))"
            guard lastAlertDaySignature != signature else { return }
            lastAlertDaySignature = signature

            await postNotification(
                identifier: "quad25.rebalance.breach",
                title: "⚠️ 永久组合触及调整带防火墙",
                body: "检测到 \(breachedDesc) 已触及 \(Int(round(evaluation.upperBand * 100)))%/\(Int(round(evaluation.lowerBand * 100)))% 调整带。建议打开 Quad25 查看再平衡方案与本地 AI 调仓分析。"
            )

        case .approachingBand:
            guard settings.notifyOnApproachingBand else { return }
            let nearDesc = evaluation.approachingCategories
                .map { "\($0.category.title) \(String(format: "%.1f%%", $0.currentWeight * 100))" }
                .joined(separator: "、")
            let signature = "NEAR-\(dayKey)-\(evaluation.approachingCategories.map(\.id).joined(separator: "_"))"
            guard lastAlertDaySignature != signature else { return }
            lastAlertDaySignature = signature

            await postNotification(
                identifier: "quad25.rebalance.approaching",
                title: "📊 永久组合接近调整带提示",
                body: "\(nearDesc) 正在接近调整阈值，请留意资金干粉储备，未正式触线前无需提前操作。"
            )

        case .healthy:
            guard settings.notifyPeriodicDigest && !isManualTrigger else { return }
            let signature = "HEALTHY-\(dayKey)"
            guard lastAlertDaySignature != signature else { return }
            lastAlertDaySignature = signature

            await postNotification(
                identifier: "quad25.periodic.digest",
                title: "🛡️ Quad25 定期巡检：防火墙稳固",
                body: "当前总资产 \(evaluation.baseCurrency.format(evaluation.totalValue))，四象限均处于安全区间，继续放任不管即可。"
            )

        case .empty:
            break
        }
    }

    /// 发送测试系统通知
    public func sendTestNotification(evaluation: PortfolioEvaluation) async -> String {
        guard Self.canUseUserNotificationCenter else {
            return "当前以命令行进程运行；使用 Quad25.app 启动时将调用 macOS 原生通知中心。"
        }
        let granted = await requestAuthorizationIfNeeded()
        guard granted else {
            return "未获得 macOS 通知权限，请在「系统设置 → 通知 → Quad25」中开启允许通知。"
        }
        let summary = evaluation.totalValue > 0
            ? "当前组合总值 \(evaluation.baseCurrency.format(evaluation.totalValue))，状态：\(evaluation.overallStatus.title)。"
            : "通知通道连接正常！当四象限资产触及 35%/15% 调整带时将第一时间提醒您。"
        await postNotification(
            identifier: "quad25.test.\(UUID().uuidString)",
            title: "🔔 Quad25 调仓监控通知测试",
            body: summary
        )
        return "测试通知已发送至 macOS 通知中心。"
    }

    private func postNotification(identifier: String, title: String, body: String) async {
        guard Self.canUseUserNotificationCenter else { return }
        if !isAuthorized {
            _ = await requestAuthorizationIfNeeded()
        }
        guard isAuthorized else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }

    private static func dayString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    // 前台运行时同样弹出横幅通知
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
