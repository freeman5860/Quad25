import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import Quad25Core

// MARK: - 板块 5：Things 3 极简质感设置面板 + 金融安全 16 条黄金法则 Bento 画廊

struct SettingsAndGoldenRulesView: View {
    let coordinator: AppCoordinator
    @Environment(\.colorScheme) private var scheme
    @AppStorage("quad25.appearanceMode") private var appearanceRaw: String = Quad25AppearanceMode.obsidianDark.rawValue

    @State private var notificationTestFeedback: String?
    @State private var launchAtLoginEnabled: Bool = (SMAppService.mainApp.status == .enabled)
    @State private var loginItemError: String?

    private var appearanceMode: Quad25AppearanceMode {
        Quad25AppearanceMode(rawValue: appearanceRaw) ?? .obsidianDark
    }

    private static let goldenRules: [(num: Int, title: String, desc: String)] = [
        (1, "你的职业生涯为你提供了财富", "本金来自辛勤事业，投资的目标是让储蓄稳健增值，而非拿数年生命积蓄去豪赌暴富。"),
        (2, "不要假定你可以回本", "亏损 50% 需要上涨 100% 才能回本；永远把防止重大本金回撤放在第一位。"),
        (3, "辨认出投资和投机的区别", "投资是采用明确策略并按纪律长期持有；投机是押注热门标的与短期好运。"),
        (4, "没有人可以预测未来", "没有任何证书或头衔能赋予任何人预测市场下一步走势的超能力。"),
        (5, "没有人可以准确掌握市场时机", "择时交易长期注定徒劳，始终满仓持有四类资产才能不错过突如其来的大涨。"),
        (6, "没有哪个交易系统在将来可以跟过去一样有效", "资产间的统计相关性会随年代剧变，唯有基于四种经济状况的底层逻辑长期成立。"),
        (7, "不要使用杠杆", "保证金借款会在市场逆风时迅速清空你毕生的积蓄。"),
        (8, "不要让他人帮你决策", "没有人比你更关心你自己的钱，亲自掌握账户控制权。"),
        (9, "永远不要做任何你不理解的事情", "5 分钟内搞不懂收益来源与风险机制的复杂金融产品，直接转身离开。"),
        (10, "不要把你的安全托付给任何一个机构或个人", "百年机构也可能一夜破产，建议将资产分散存放在两家以上独立券商/银行。"),
        (11, "创造防弹投资组合保护资金", "用 25%股票 + 25%长债 + 25%现金 + 25%黄金 全天候应对繁荣、通缩、衰退与通胀。"),
        (12, "仅把你可以承受亏损的资金用来投机", "若想投机可单设“可变投资组合”，绝不允许从永久投资组合抽钱填补投机亏损（单向阀）。"),
        (13, "确保部分资产在国外", "条件允许时通过适度地域多元化（如异地/海外实物黄金托管）防范极端黑天鹅。"),
        (14, "小心避税计划规则", "善用合法免税/延税退休账户与低换手率指数基金节税，远离高风险激进避税陷阱。"),
        (15, "留一部分预算来享受生活", "在长期储蓄与享受当下人生果实之间保持从容平衡。"),
        (16, "当你怀疑一种做法时，安全第一", "存疑时宁可保守持有短期国库券，也绝不拿本金冒险。")
    ]

    var body: some View {
        let vm = coordinator.viewModel
        let goldColor = Quad25Theme.color(for: .gold, scheme: scheme)

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // 第一部分：双列玻璃设置舱（彻底告别老旧系统灰色 GroupBox）
                HStack(alignment: .top, spacing: 18) {
                    // 左列：外观、观测频率与系统通知
                    VStack(spacing: 18) {
                        // 1. 外观、主币种与自动巡检
                        GlassCard(cornerRadius: 20, padding: 20) {
                            VStack(alignment: .leading, spacing: 14) {
                                sectionHeader(
                                    icon: "timer",
                                    title: "定期观测、多币种与视觉主题",
                                    tint: Quad25Theme.brandAccent
                                )

                                settingControlRow(title: "界面视觉风格", subtitle: "支持获奖级暗夜黑曜石或纯净浅色玻璃质感") {
                                    GlassPillPicker(
                                        options: Quad25AppearanceMode.allCases,
                                        selection: Binding(
                                            get: { appearanceMode },
                                            set: { appearanceRaw = $0.rawValue }
                                        ),
                                        titleForOption: { $0.title }
                                    )
                                }

                                Divider().opacity(0.35)

                                settingControlRow(title: "组合计价主币种", subtitle: "跨市场持仓将按实时汇率自动折算") {
                                    GlassPillPicker(
                                        options: CurrencyCode.allCases,
                                        selection: Binding(
                                            get: { vm.settings.baseCurrency },
                                            set: { c in vm.updateSettings { $0.baseCurrency = c } }
                                        ),
                                        titleForOption: { $0.rawValue }
                                    )
                                }

                                Divider().opacity(0.35)

                                settingControlRow(title: "后台自动观测频率", subtitle: vm.exchangeRates.isLive ? "实时汇率与行情链路已连接" : "刷新后自动同步最新汇率") {
                                    Picker("", selection: Binding(
                                        get: { vm.settings.observationInterval },
                                        set: { iv in vm.updateSettings { $0.observationInterval = iv } }
                                    )) {
                                        ForEach(ObservationInterval.allCases) { iv in
                                            Text(iv.title).tag(iv)
                                        }
                                    }
                                    .labelsHidden()
                                    .frame(width: 148)
                                }
                            }
                        }

                        // 2. macOS 系统通知提醒
                        GlassCard(cornerRadius: 20, padding: 20) {
                            VStack(alignment: .leading, spacing: 13) {
                                HStack {
                                    sectionHeader(
                                        icon: "bell.badge.fill",
                                        title: "macOS 防火墙通知告警",
                                        tint: Color.orange
                                    )
                                    Spacer()
                                    Button("发送测试通知") {
                                        Task {
                                            notificationTestFeedback = await NotificationService.shared.sendTestNotification(evaluation: vm.evaluation)
                                        }
                                    }
                                    .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                                }

                                settingToggleRow(
                                    title: "触及调整带（≥35% 或 ≤15%）时发送系统通知",
                                    subtitle: "第一时间提醒执行第 11 章高卖低买再平衡",
                                    isOn: Binding(
                                        get: { vm.settings.notificationsEnabled },
                                        set: { on in
                                            vm.updateSettings { $0.notificationsEnabled = on }
                                            if on {
                                                Task { _ = await NotificationService.shared.requestAuthorizationIfNeeded() }
                                            }
                                        }
                                    )
                                )

                                settingToggleRow(
                                    title: "接近调整带（距阈值 2% 内）时提前温和预警",
                                    subtitle: "便于提前规划分红干粉或新资金补仓",
                                    isOn: Binding(
                                        get: { vm.settings.notifyOnApproachingBand },
                                        set: { v in vm.updateSettings { $0.notifyOnApproachingBand = v } }
                                    ),
                                    disabled: !vm.settings.notificationsEnabled
                                )

                                settingToggleRow(
                                    title: "每日首次巡检正常时推送「防火墙稳固」安心简报",
                                    subtitle: "权限状态：\(NotificationService.shared.authorizationStatusDescription)",
                                    isOn: Binding(
                                        get: { vm.settings.notifyPeriodicDigest },
                                        set: { v in vm.updateSettings { $0.notifyPeriodicDigest = v } }
                                    ),
                                    disabled: !vm.settings.notificationsEnabled
                                )

                                if let feedback = notificationTestFeedback {
                                    Text(feedback)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(Quad25Theme.brandAccent)
                                }
                            }
                        }
                    }

                    // 右列：菜单栏长驻守护与离线数据备份
                    VStack(spacing: 18) {
                        // 3. 顶部通知栏（菜单栏）长驻守护
                        GlassCard(cornerRadius: 20, padding: 20) {
                            VStack(alignment: .leading, spacing: 13) {
                                HStack {
                                    sectionHeader(
                                        icon: "menubar.rectangle",
                                        title: "顶部菜单栏（通知栏）长驻守护",
                                        tint: Color.green
                                    )
                                    Spacer()
                                    Button("立即收起体验") {
                                        coordinator.hideToMenuBar()
                                    }
                                    .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                                }

                                settingToggleRow(
                                    title: "关闭主窗口后继续在右上角菜单栏后台观测",
                                    subtitle: "关闭窗口不会中断定时行情刷新与阈值报警",
                                    isOn: Binding(
                                        get: { vm.settings.keepInMenuBarOnClose },
                                        set: { v in vm.updateSettings { $0.keepInMenuBarOnClose = v } }
                                    )
                                )

                                settingToggleRow(
                                    title: "按 ⌘Q 时自动退居菜单栏（防误关守护）",
                                    subtitle: "如需彻底退出进程，请按 ⌥⌘Q 或在菜单栏弹窗点击退出",
                                    isOn: Binding(
                                        get: { vm.settings.interceptQuitToMenuBar },
                                        set: { v in vm.updateSettings { $0.interceptQuitToMenuBar = v } }
                                    )
                                )

                                settingToggleRow(
                                    title: "收起窗口时隐藏底部 Dock 图标（纯净菜单栏模式）",
                                    subtitle: "像原生系统微件一样安静驻留在屏幕右上角",
                                    isOn: Binding(
                                        get: { vm.settings.hideDockIconWhenClosed },
                                        set: { v in vm.updateSettings { $0.hideDockIconWhenClosed = v } }
                                    )
                                )

                                settingToggleRow(
                                    title: "在菜单栏图标旁显示实时短状态（如 Q25 · 平衡）",
                                    subtitle: "一瞥即可确认永久组合健康度",
                                    isOn: Binding(
                                        get: { vm.settings.showStatusTextInMenuBar },
                                        set: { v in vm.updateSettings { $0.showStatusTextInMenuBar = v } }
                                    )
                                )

                                settingToggleRow(
                                    title: "登录 macOS 时自动启动并驻留通知栏",
                                    subtitle: "开机自动开启全天候资产防火墙监控",
                                    isOn: Binding(
                                        get: { launchAtLoginEnabled },
                                        set: { enable in
                                            do {
                                                if enable {
                                                    try SMAppService.mainApp.register()
                                                } else {
                                                    try SMAppService.mainApp.unregister()
                                                }
                                                launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
                                                loginItemError = nil
                                            } catch {
                                                loginItemError = "提示：将 Quad25.app 移入 /Applications 应用程序目录后即可激活开机自启。"
                                            }
                                        }
                                    )
                                )

                                if let err = loginItemError {
                                    Text(err)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Color.orange)
                                }
                            }
                        }

                        // 4. 本地 JSON 离线备份与恢复
                        GlassCard(cornerRadius: 20, padding: 20) {
                            VStack(alignment: .leading, spacing: 12) {
                                sectionHeader(
                                    icon: "externaldrive.fill.badge.checkmark",
                                    title: "纯本地离线备份与迁移",
                                    tint: Quad25Theme.color(for: .cash, scheme: scheme)
                                )

                                Text("所有持仓、历史快照与本地 AI 投研归档均存储在您的 Mac 本地沙盒中，可随时导出标准 JSON 备份。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)

                                HStack(spacing: 10) {
                                    Button {
                                        exportBackupJSON(vm: vm)
                                    } label: {
                                        Label("导出组合备份 (.json)", systemImage: "square.and.arrow.up")
                                    }
                                    .buttonStyle(GlassCapsuleButtonStyle())

                                    Button {
                                        importBackupJSON(vm: vm)
                                    } label: {
                                        Label("从备份文件恢复", systemImage: "square.and.arrow.down")
                                    }
                                    .buttonStyle(GlassCapsuleButtonStyle())
                                }
                            }
                        }
                    }
                }

                // 第二部分：原书第 2 章《金融安全的 16 条黄金法则》双列典藏 Bento 画廊
                GlassCard(cornerRadius: 22, padding: 24, accentTint: goldColor) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                StatusPulseBadge(text: "HARRY BROWNE · 1987 经典铁律", color: goldColor, compact: true)
                                Text("《哈利·布朗的永久投资组合》第 2 章：金融安全的 16 条黄金法则")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                            }
                            Spacer()
                        }

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: 14),
                                GridItem(.flexible(), spacing: 14)
                            ],
                            spacing: 14
                        ) {
                            ForEach(Self.goldenRules, id: \.num) { rule in
                                HStack(alignment: .top, spacing: 12) {
                                    Text(String(format: "%02d", rule.num))
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(goldColor)
                                        .frame(width: 30, height: 30)
                                        .background(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .fill(goldColor.opacity(0.14))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                        .strokeBorder(goldColor.opacity(0.30), lineWidth: 0.8)
                                                )
                                        )

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(rule.title)
                                            .font(.system(size: 13.5, weight: .bold))
                                        Text(rule.desc)
                                            .font(.system(size: 12))
                                            .lineSpacing(3)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer(minLength: 0)
                                }
                                .padding(13)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(scheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.025))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(scheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045), lineWidth: 0.8)
                                        )
                                )
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
    }

    private func sectionHeader(icon: String, title: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tint.opacity(0.16))
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
        }
    }

    private func settingControlRow<Control: View>(
        title: String,
        subtitle: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            control()
        }
    }

    private func settingToggleRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        disabled: Bool = false
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(disabled ? Color.secondary : Color.primary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(disabled)
        }
    }

    private func exportBackupJSON(vm: PortfolioViewModel) {
        let store = PortfolioPersistenceStore()
        let state = PersistedPortfolioState(
            holdings: vm.holdings,
            settings: vm.settings,
            exchangeRates: vm.exchangeRates,
            snapshots: vm.snapshots,
            analysisHistory: vm.analysisHistory
        )
        guard let data = try? store.exportData(state) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Quad25-Portfolio-Backup.json"
        if panel.runModal() == .OK, let url = panel.url {
            try? data.write(to: url, options: .atomic)
            vm.statusBannerMessage = "组合备份已导出至 \(url.lastPathComponent)"
        }
    }

    private func importBackupJSON(vm: PortfolioViewModel) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url,
           let data = try? Data(contentsOf: url),
           let imported = try? PortfolioPersistenceStore().decodeImportedData(data) {
            vm.holdings = imported.holdings
            vm.settings = imported.settings
            vm.exchangeRates = imported.exchangeRates
            vm.snapshots = imported.snapshots
            vm.analysisHistory = imported.analysisHistory
            vm.persist()
            vm.statusBannerMessage = "已成功恢复备份数据（共 \(imported.holdings.count) 项持仓，\(imported.snapshots.count) 条历史快照）。"
        }
    }
}
