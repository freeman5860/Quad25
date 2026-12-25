import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import Quad25Core

// MARK: - 板块 5：系统常驻/通知设置 与 原书16条黄金法则速查手册

struct SettingsAndGoldenRulesView: View {
    let coordinator: AppCoordinator
    @State private var notificationTestFeedback: String?
    @State private var launchAtLoginEnabled: Bool = (SMAppService.mainApp.status == .enabled)
    @State private var loginItemError: String?

    private static let goldenRules: [(num: Int, title: String, desc: String)] = [
        (1, "你的职业生涯为你提供了财富", "本金来自辛勤事业，投资的目标是让储蓄稳健增值，而非拿数年生命积蓄去豪赌暴富。"),
        (2, "不要假定你可以回本", "亏损50%需要上涨100%才能回本；永远把防止重大本金回撤放在第一位。"),
        (3, "辨认出投资和投机的区别", "投资是采用明确策略并按纪律长期持有；投机是押注热门标的与短期好运。"),
        (4, "没有人可以预测未来", "没有任何证书或头衔能赋予任何人预测市场下一步走势的超能力。"),
        (5, "没有人可以准确掌握市场时机", "择时交易长期注定徒劳，始终满仓持有四类资产才能不错过突如其来的大涨。"),
        (6, "没有哪个交易系统在将来可以跟过去一样有效", "资产间的统计相关性会随年代剧变，唯有基于四种经济状况的底层逻辑长期成立。"),
        (7, "不要使用杠杆", "保证金借款会在市场逆风时迅速清空你毕生的积蓄。"),
        (8, "不要让他人帮你决策", "没有人比你更关心你自己的钱，亲自掌握账户控制权。"),
        (9, "永远不要做任何你不理解的事情", "5分钟内搞不懂收益来源与风险机制的复杂金融产品，直接转身离开。"),
        (10, "不要把你的安全托付给任何一个投资机构或者个人", "百年机构也可能一夜破产，建议将资产分散存放在两家以上独立券商/银行。"),
        (11, "创造防弹投资组合保护资金", "用 25%股票 + 25%长债 + 25%现金 + 25%黄金 全天候应对繁荣、通缩、衰退与通胀。"),
        (12, "仅把那些你可以承受亏损的资金用来投机", "若想投机可单设“可变投资组合”，绝不允许从永久投资组合抽钱填补投机亏损（单向阀）。"),
        (13, "确保部分资产在国外", "条件允许时通过适度地域多元化（如异地/海外实物黄金托管）防范极端黑天鹅。"),
        (14, "小心避税计划规则", "善用合法免税/延税退休账户与低换手率指数基金节税，远离高风险激进避税陷阱。"),
        (15, "留一部分预算来享受生活", "在长期储蓄与享受当下人生果实之间保持从容平衡。"),
        (16, "当你怀疑一种做法时，安全第一", "存疑时宁可保守持有短期国债，也绝不拿本金冒险。")
    ]

    var body: some View {
        let vm = coordinator.viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("系统监控设置与《哈利·布朗的永久投资组合》黄金法则")
                    .font(.title2.weight(.bold))

                HStack(alignment: .top, spacing: 20) {
                    // 左列：观测、通知与菜单栏长驻设置
                    VStack(alignment: .leading, spacing: 16) {
                        GroupBox("⏱ 定期观测与多币种基准") {
                            VStack(alignment: .leading, spacing: 12) {
                                Picker("组合计价主币种", selection: Binding(
                                    get: { vm.settings.baseCurrency },
                                    set: { c in vm.updateSettings { $0.baseCurrency = c } }
                                )) {
                                    ForEach(CurrencyCode.allCases) { cur in
                                        Text(cur.displayName).tag(cur)
                                    }
                                }

                                Picker("后台自动观测频率", selection: Binding(
                                    get: { vm.settings.observationInterval },
                                    set: { iv in vm.updateSettings { $0.observationInterval = iv } }
                                )) {
                                    ForEach(ObservationInterval.allCases) { iv in
                                        Text(iv.title).tag(iv)
                                    }
                                }

                                Text("当前汇率：\(vm.exchangeRates.rateDescription(for: vm.settings.baseCurrency))（\(vm.exchangeRates.isLive ? "实时汇率已同步" : "内置参考汇率，点击刷新后自动更新")）")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(8)
                        }

                        GroupBox("🔔 macOS 通知提醒") {
                            VStack(alignment: .leading, spacing: 10) {
                                Toggle("启用触及调整带（如 ≥35% 或 ≤15%）系统通知告警", isOn: Binding(
                                    get: { vm.settings.notificationsEnabled },
                                    set: { on in
                                        vm.updateSettings { $0.notificationsEnabled = on }
                                        if on {
                                            Task { _ = await NotificationService.shared.requestAuthorizationIfNeeded() }
                                        }
                                    }
                                ))

                                Toggle("当资产接近调整带（距阈值 2% 以内）时提前温和预警", isOn: Binding(
                                    get: { vm.settings.notifyOnApproachingBand },
                                    set: { v in vm.updateSettings { $0.notifyOnApproachingBand = v } }
                                ))
                                .disabled(!vm.settings.notificationsEnabled)

                                Toggle("每日首次自动巡检正常时发送“防火墙稳固”安心简报", isOn: Binding(
                                    get: { vm.settings.notifyPeriodicDigest },
                                    set: { v in vm.updateSettings { $0.notifyPeriodicDigest = v } }
                                ))
                                .disabled(!vm.settings.notificationsEnabled)

                                HStack {
                                    Text("权限状态：\(NotificationService.shared.authorizationStatusDescription)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("发送测试通知") {
                                        Task {
                                            notificationTestFeedback = await NotificationService.shared.sendTestNotification(evaluation: vm.evaluation)
                                        }
                                    }
                                    .controlSize(.small)
                                }

                                if let feedback = notificationTestFeedback {
                                    Text(feedback)
                                        .font(.caption)
                                        .foregroundStyle(.blue)
                                }
                            }
                            .padding(8)
                        }

                        GroupBox("📌 顶部菜单栏（通知栏）长驻设置") {
                            VStack(alignment: .leading, spacing: 10) {
                                Toggle("关闭主窗口后保持在右上角菜单栏长驻监控", isOn: Binding(
                                    get: { vm.settings.keepInMenuBarOnClose },
                                    set: { v in vm.updateSettings { $0.keepInMenuBarOnClose = v } }
                                ))

                                Toggle("按 ⌘Q 退出时自动收起至顶部菜单栏（防止误关后台巡检）", isOn: Binding(
                                    get: { vm.settings.interceptQuitToMenuBar },
                                    set: { v in vm.updateSettings { $0.interceptQuitToMenuBar = v } }
                                ))

                                Toggle("收起窗口时同时隐藏底部 Dock 图标（纯净菜单栏模式）", isOn: Binding(
                                    get: { vm.settings.hideDockIconWhenClosed },
                                    set: { v in vm.updateSettings { $0.hideDockIconWhenClosed = v } }
                                ))

                                Toggle("在菜单栏图标旁显示实时状态文字（如 Q25 · 平衡 / 需调仓）", isOn: Binding(
                                    get: { vm.settings.showStatusTextInMenuBar },
                                    set: { v in vm.updateSettings { $0.showStatusTextInMenuBar = v } }
                                ))

                                Toggle("登录 macOS 时自动启动并驻留通知栏", isOn: Binding(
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
                                            loginItemError = "设置开机自启需将 Quad25.app 放入 /Applications 目录后启用（\(error.localizedDescription)）"
                                        }
                                    }
                                ))

                                if let err = loginItemError {
                                    Text(err)
                                        .font(.caption2)
                                        .foregroundStyle(.orange)
                                }

                                HStack {
                                    Button("立即体验收起到顶部通知栏") {
                                        coordinator.hideToMenuBar()
                                    }
                                    .controlSize(.small)
                                    Spacer()
                                }
                            }
                            .padding(8)
                        }

                        GroupBox("💾 本地数据备份与恢复") {
                            HStack(spacing: 12) {
                                Button {
                                    exportBackupJSON(vm: vm)
                                } label: {
                                    Label("导出组合备份 (.json)", systemImage: "square.and.arrow.up")
                                }

                                Button {
                                    importBackupJSON(vm: vm)
                                } label: {
                                    Label("导入组合备份", systemImage: "square.and.arrow.down")
                                }
                                Spacer()
                            }
                            .padding(8)
                        }
                    }
                    .frame(maxWidth: .infinity)

                    // 右列：原书第2章 金融安全16条黄金法则速查
                    GroupBox("📖 原书第 2 章：金融安全的 16 条黄金法则") {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Self.goldenRules, id: \.num) { rule in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("法则 \(rule.num)：\(rule.title)")
                                        .font(.callout.weight(.semibold))
                                    Text(rule.desc)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                if rule.num < 16 {
                                    Divider()
                                }
                            }
                        }
                        .padding(8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(24)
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
