import SwiftUI
import AppKit
import Quad25Core

/// 界面外观主题模式（默认采用获奖金融应用标志性的深邃暗夜玻璃质感，可一键切换浅色或跟随系统）
enum Quad25AppearanceMode: String, CaseIterable, Identifiable {
    case obsidianDark = "obsidianDark"
    case alabasterLight = "alabasterLight"
    case system = "system"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .obsidianDark: return "深邃暗夜"
        case .alabasterLight: return "纯净浅色"
        case .system: return "跟随系统"
        }
    }

    var icon: String {
        switch self {
        case .obsidianDark: return "moon.stars.fill"
        case .alabasterLight: return "sun.max.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .obsidianDark: return .dark
        case .alabasterLight: return .light
        case .system: return nil
        }
    }
}

/// 跨窗口与菜单栏的导航与生命周期协调器
@MainActor
@Observable
final class AppCoordinator {
    static let shared = AppCoordinator()

    enum NavigationTab: String, CaseIterable, Identifiable {
        case dashboard
        case holdings
        case rebalanceTools
        case aiAdvisor
        case settingsAndRules

        var id: String { rawValue }

        var title: String {
            switch self {
            case .dashboard: return "四象限总览"
            case .holdings: return "资产配置"
            case .rebalanceTools: return "调仓与试算"
            case .aiAdvisor: return "AI 投研室"
            case .settingsAndRules: return "法则与设置"
            }
        }

        var subtitle: String {
            switch self {
            case .dashboard: return "全景监控与漂移轨迹"
            case .holdings: return "4 × 25% 多币种标的"
            case .rebalanceTools: return "第 11 章防火墙实操"
            case .aiAdvisor: return "本地开源模型推理"
            case .settingsAndRules: return "巡检通知与 16 条铁律"
            }
        }

        var icon: String {
            switch self {
            case .dashboard: return "square.grid.2x2.fill"
            case .holdings: return "briefcase.fill"
            case .rebalanceTools: return "slider.horizontal.3"
            case .aiAdvisor: return "sparkles.rectangle.stack.fill"
            case .settingsAndRules: return "shield.lefthalf.filled.badge.checkmark"
            }
        }
    }

    let viewModel = PortfolioViewModel()
    var selectedTab: NavigationTab = .dashboard
    var showModelDeploymentSheet: Bool = false
    var isExplicitQuitRequested: Bool = false

    private init() {}

    func activateMainWindow(openWindow: OpenWindowAction, targetTab: NavigationTab? = nil) {
        if let targetTab {
            selectedTab = targetTab
        }
        NSApp.setActivationPolicy(.regular)
        openWindow(id: "main-window")
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows where window.identifier?.rawValue.contains("main-window") == true || window.title.contains("Quad25") || window.canBecomeMain {
            window.makeKeyAndOrderFront(nil)
        }
    }

    func hideToMenuBar() {
        for window in NSApp.windows where window.canBecomeMain {
            window.orderOut(nil)
        }
        if viewModel.settings.hideDockIconWhenClosed || viewModel.settings.interceptQuitToMenuBar {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func performExplicitQuit() {
        isExplicitQuitRequested = true
        viewModel.llmManager.stopServer()
        viewModel.persist()
        NSApp.terminate(nil)
    }
}

/// AppKit 生命周期代理：优雅实现无边框沉浸式玻璃窗口与右上角菜单栏长驻
final class Quad25AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWindowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: nil
        )
        Task { @MainActor in
            if AppCoordinator.shared.viewModel.settings.notificationsEnabled {
                _ = await NotificationService.shared.requestAuthorizationIfNeeded()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        let keepAlive = MainActor.assumeIsolated {
            AppCoordinator.shared.viewModel.settings.keepInMenuBarOnClose
        }
        return !keepAlive
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        return MainActor.assumeIsolated {
            let coordinator = AppCoordinator.shared
            if coordinator.isExplicitQuitRequested {
                coordinator.viewModel.llmManager.stopServer()
                coordinator.viewModel.persist()
                return .terminateNow
            }
            if coordinator.viewModel.settings.interceptQuitToMenuBar {
                let visibleMainWindows = NSApp.windows.filter { $0.isVisible && $0.canBecomeMain }
                if !visibleMainWindows.isEmpty || NSApp.activationPolicy() == .regular {
                    coordinator.hideToMenuBar()
                    coordinator.viewModel.statusBannerMessage = "Quad25 已退居右上角菜单栏持续后台观测；如需彻底退出，请在菜单栏弹窗点击「彻底退出 Quad25」。"
                    return .terminateCancel
                }
            }
            coordinator.viewModel.llmManager.stopServer()
            coordinator.viewModel.persist()
            return .terminateNow
        }
    }

    @objc private func handleWindowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow,
              closingWindow.canBecomeMain else {
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            let anyMainVisible = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
            if !anyMainVisible && AppCoordinator.shared.viewModel.settings.hideDockIconWhenClosed {
                NSApp.setActivationPolicy(.accessory)
            }
        }
    }
}

@main
struct Quad25MacApp: App {
    @NSApplicationDelegateAdaptor(Quad25AppDelegate.self) private var appDelegate
    @State private var coordinator = AppCoordinator.shared
    @AppStorage("quad25.appearanceMode") private var appearanceRaw: String = Quad25AppearanceMode.obsidianDark.rawValue

    private var appearanceMode: Quad25AppearanceMode {
        Quad25AppearanceMode(rawValue: appearanceRaw) ?? .obsidianDark
    }

    var body: some Scene {
        Window("Quad25 — 哈利·布朗永久投资组合", id: "main-window") {
            MainWorkspaceView(coordinator: coordinator)
                .frame(minWidth: 1080, minHeight: 720)
                .preferredColorScheme(appearanceMode.preferredColorScheme)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 820)
        .commands {
            CommandGroup(replacing: .appTermination) {
                Button("收起到顶部通知栏常驻") {
                    coordinator.hideToMenuBar()
                }
                .keyboardShortcut("w", modifiers: [.command, .shift])

                Divider()

                Button("彻底退出 Quad25") {
                    coordinator.performExplicitQuit()
                }
                .keyboardShortcut("q", modifiers: [.command, .option])
            }
        }

        // macOS 右上角菜单栏（状态通知栏）常驻微件
        MenuBarExtra {
            MenuBarResidentView(coordinator: coordinator)
                .preferredColorScheme(appearanceMode.preferredColorScheme)
        } label: {
            MenuBarLabelView(viewModel: coordinator.viewModel)
        }
        .menuBarExtraStyle(.window)
    }
}

/// 顶部菜单栏图标与精简状态徽标
struct MenuBarLabelView: View {
    let viewModel: PortfolioViewModel

    var body: some View {
        let eval = viewModel.evaluation
        HStack(spacing: 5) {
            Image(systemName: iconName(for: eval.overallStatus))
            if viewModel.settings.showStatusTextInMenuBar {
                Text("Q25 · \(eval.overallStatus.menuBarShortText)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
        }
    }

    private func iconName(for status: PortfolioFirewallStatus) -> String {
        switch status {
        case .empty:
            return "circle.grid.2x2"
        case .healthy:
            return "shield.checkered"
        case .approachingBand:
            return "exclamationmark.shield"
        case .rebalanceRequired:
            return "exclamationmark.triangle.fill"
        }
    }
}
