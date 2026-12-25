import SwiftUI
import AppKit
import Quad25Core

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
            case .holdings: return "持仓配置"
            case .rebalanceTools: return "调仓与试算工具"
            case .aiAdvisor: return "本地 AI 顾问"
            case .settingsAndRules: return "策略法则与设置"
            }
        }

        var icon: String {
            switch self {
            case .dashboard: return "square.grid.2x2.fill"
            case .holdings: return "briefcase.fill"
            case .rebalanceTools: return "slider.horizontal.3"
            case .aiAdvisor: return "cpu.fill"
            case .settingsAndRules: return "gearshape.fill"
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
        for window in NSApp.windows where window.identifier?.rawValue.contains("main-window") == true || window.title.contains("Quad25") {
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

/// AppKit 生命周期代理：确保关闭主窗口或按 ⌘Q 时可优雅退居 macOS 顶部通知栏（菜单栏）长驻运行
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
                // 若当前仍有主窗口可见，则将其收起到顶部菜单栏后台常驻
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

    var body: some Scene {
        Window("Quad25 — 哈利·布朗永久投资组合", id: "main-window") {
            MainWorkspaceView(coordinator: coordinator)
                .frame(minWidth: 1020, minHeight: 680)
        }
        .defaultSize(width: 1160, height: 780)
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

        // macOS 右上角菜单栏（状态通知栏）常驻入口
        MenuBarExtra {
            MenuBarResidentView(coordinator: coordinator)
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
        HStack(spacing: 4) {
            Image(systemName: iconName(for: eval.overallStatus))
            if viewModel.settings.showStatusTextInMenuBar {
                Text("Q25 · \(eval.overallStatus.menuBarShortText)")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
            }
        }
    }

    private func iconName(for status: PortfolioFirewallStatus) -> String {
        switch status {
        case .empty:
            return "chart.pie"
        case .healthy:
            return "shield.checkered"
        case .approachingBand:
            return "exclamationmark.shield"
        case .rebalanceRequired:
            return "exclamationmark.triangle.fill"
        }
    }
}
