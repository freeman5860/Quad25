import SwiftUI
import Charts
import Quad25Core

/// 桌面端主工作区（侧边栏 + 五大功能板块）
struct MainWorkspaceView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation

        NavigationSplitView {
            List(selection: $coordinator.selectedTab) {
                Section("永久投资组合 (4 × 25%)") {
                    ForEach(AppCoordinator.NavigationTab.allCases) { tab in
                        NavigationLink(value: tab) {
                            HStack {
                                Label(tab.title, systemImage: tab.icon)
                                Spacer()
                                if tab == .rebalanceTools && eval.overallStatus == .rebalanceRequired {
                                    Text("需调仓")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(Color.red.opacity(0.18)))
                                        .foregroundStyle(.red)
                                }
                                if tab == .aiAdvisor && vm.llmManager.deploymentState.isRunning {
                                    Circle()
                                        .fill(.green)
                                        .frame(width: 7, height: 7)
                                }
                            }
                        }
                    }
                }

                Section("防火墙实时摘要") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(eval.baseCurrency.format(eval.totalValue))
                            .font(.system(.headline, design: .rounded))
                            .monospacedDigit()
                        Text(eval.overallStatus.title)
                            .font(.caption)
                            .foregroundStyle(Quad25Theme.firewallColor(for: eval.overallStatus))
                        Text("调整带：\(Int(round(eval.lowerBand * 100)))% / \(Int(round(eval.upperBand * 100)))%")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("定期观测：\(vm.settings.observationInterval.title)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 230, max: 260)
            .toolbar {
                ToolbarItem {
                    Button {
                        coordinator.hideToMenuBar()
                    } label: {
                        Label("收起至通知栏", systemImage: "menubar.arrow.up.rectangle")
                    }
                    .help("关闭窗口并长挂在右上角菜单栏持续监控")
                }
            }
        } detail: {
            VStack(spacing: 0) {
                if let banner = vm.statusBannerMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.blue)
                        Text(banner)
                            .font(.callout)
                        Spacer()
                        Button {
                            vm.statusBannerMessage = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Color.blue.opacity(0.08))
                    Divider()
                }

                Group {
                    switch coordinator.selectedTab {
                    case .dashboard:
                        DashboardOverviewView(coordinator: coordinator)
                    case .holdings:
                        HoldingsConfigurationView(coordinator: coordinator)
                    case .rebalanceTools:
                        RebalanceAndChapter11ToolsView(coordinator: coordinator)
                    case .aiAdvisor:
                        AIAdvisorWorkspaceView(coordinator: coordinator)
                    case .settingsAndRules:
                        SettingsAndGoldenRulesView(coordinator: coordinator)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        Task { await vm.observeNow(isManual: true) }
                    } label: {
                        if vm.isRefreshingQuotes {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("立即观测刷新", systemImage: "arrow.clockwise")
                        }
                    }
                    .help("拉取最新证券/金价/汇率并记录观测快照")

                    Button {
                        coordinator.showModelDeploymentSheet = true
                    } label: {
                        Label(
                            vm.llmManager.deploymentState.isRunning ? "本地模型运行中" : "部署开源大模型",
                            systemImage: vm.llmManager.deploymentState.isRunning ? "checkmark.circle.fill" : "arrow.down.circle"
                        )
                    }
                    .help("下载并一键在本地部署开源大模型 (GGUF / Metal)")

                    Button {
                        coordinator.selectedTab = .aiAdvisor
                        if eval.totalValue > 0 && !vm.isAnalyzingWithLLM {
                            vm.startAIAnalysis(question: AIAnalysisTopic.fullPortfolioDiagnosis.defaultPromptQuestion)
                        }
                    } label: {
                        Label("AI 调仓分析", systemImage: "sparkles")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .sheet(isPresented: $coordinator.showModelDeploymentSheet) {
            ModelDeploymentCenterSheet(coordinator: coordinator)
        }
    }
}

// MARK: - 板块 1：四象限总览看板与定期观测历史图表

struct DashboardOverviewView: View {
    let coordinator: AppCoordinator
    @State private var chartMode: ChartDisplayMode = .categoryWeights

    enum ChartDisplayMode: String, CaseIterable, Identifiable {
        case categoryWeights = "四象限占比漂移 (%)"
        case totalNetWorth = "组合总市值曲线"
        var id: String { rawValue }
    }

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if eval.totalValue <= 0 {
                    EmptyPortfolioOnboardingCard(coordinator: coordinator)
                } else {
                    // 1. 顶部防火墙英雄卡片
                    heroStatusCard(vm: vm, eval: eval)

                    // 2. 4×25% 全景横向比例条
                    proportionStripCard(eval: eval)

                    // 3. 四象限 2×2 详情网格
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                        ForEach(eval.allocations) { alloc in
                            QuadrantStatusCard(allocation: alloc, evaluation: eval) {
                                coordinator.selectedTab = .holdings
                            }
                        }
                    }

                    // 4. 定期观测历史走势图（Swift Charts）
                    observationHistoryChartCard(vm: vm, eval: eval)

                    // 5. 原书合规体检与机构分散提示
                    if !eval.complianceWarnings.isEmpty {
                        complianceWarningCard(warnings: eval.complianceWarnings)
                    }
                }
            }
            .padding(24)
        }
    }

    private func heroStatusCard(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("永久投资组合总资产")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(eval.overallStatus.title)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Quad25Theme.firewallColor(for: eval.overallStatus).opacity(0.15)))
                        .foregroundStyle(Quad25Theme.firewallColor(for: eval.overallStatus))
                }

                Text(eval.baseCurrency.format(eval.totalValue))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()

                HStack(spacing: 16) {
                    Label(
                        "每象限 25% 靶心：\(eval.baseCurrency.format(eval.totalValue * 0.25))",
                        systemImage: "target"
                    )
                    Label(
                        "防火墙调整带：\(Int(round(eval.lowerBand * 100)))% ~ \(Int(round(eval.upperBand * 100)))%",
                        systemImage: "shield.lefthalf.filled"
                    )
                    if let last = vm.lastObservedAt {
                        Label("最近观测：\(last.formatted(date: .abbreviated, time: .shortened))", systemImage: "clock")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 10) {
                if eval.overallStatus == .rebalanceRequired {
                    Button {
                        coordinator.selectedTab = .rebalanceTools
                    } label: {
                        Label("查看再平衡指令单", systemImage: "arrow.triangle.2.circlepath")
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
                } else {
                    Button {
                        vm.markAnnualReviewCompleted()
                    } label: {
                        Label("记录定期检视快照", systemImage: "checkmark.seal")
                    }
                    .buttonStyle(.bordered)
                }

                if let reviewDate = vm.settings.lastAnnualReviewDate {
                    Text("上次年度检视：\(reviewDate.formatted(date: .numeric, time: .omitted))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                } else {
                    Text("原书哲学：未触及调整带时，放任不管即是最优解")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Quad25Theme.firewallColor(for: eval.overallStatus).opacity(0.35), lineWidth: 1.5)
                )
        )
    }

    private func proportionStripCard(eval: PortfolioEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("4 × 25% 实时资产分布全景")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(String(format: "最大偏离度：%.2f 个百分点", eval.maxAbsoluteDeviation * 100))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                let totalW = geo.size.width
                HStack(spacing: 2) {
                    ForEach(eval.allocations) { item in
                        let segW = max(2, totalW * CGFloat(item.currentWeight))
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Quad25Theme.color(for: item.category))
                            .frame(width: segW)
                            .overlay {
                                if item.currentWeight >= 0.09 {
                                    Text("\(item.category.title) \(String(format: "%.1f%%", item.currentWeight * 100))")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                }
                            }
                    }
                }
            }
            .frame(height: 28)

            HStack {
                ForEach(eval.allocations) { item in
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Quad25Theme.color(for: item.category))
                            .frame(width: 8, height: 8)
                        Text("\(item.category.title)：\(String(format: "%.2f%%", item.currentWeight * 100))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    if item.category != .gold {
                        Spacer()
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func observationHistoryChartCard(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("定期观测历史曲线")
                        .font(.headline)
                    Text("每次定时或手动刷新行情后自动记录快照（已累计 \(vm.snapshots.count) 条观测点）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("视图", selection: $chartMode) {
                    ForEach(ChartDisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 280)
            }

            if vm.snapshots.count < 2 {
                HStack(spacing: 12) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("当前已有 \(vm.snapshots.count) 条快照；随着定时自动观测或手动刷新累积至少 2 个时间点后，此处将绘制完整的四象限漂移轨迹。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("追加一条当前观测点") {
                        vm.recordSnapshot(note: "手动打卡快照")
                        vm.persist()
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.vertical, 28)
            } else {
                switch chartMode {
                case .categoryWeights:
                    Chart {
                        RuleMark(y: .value("上限带", eval.upperBand * 100))
                            .foregroundStyle(.red.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("上限 \(Int(round(eval.upperBand * 100)))%")
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }

                        RuleMark(y: .value("目标", 25.0))
                            .foregroundStyle(.secondary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))

                        RuleMark(y: .value("下限带", eval.lowerBand * 100))
                            .foregroundStyle(.red.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            .annotation(position: .bottom, alignment: .trailing) {
                                Text("下限 \(Int(round(eval.lowerBand * 100)))%")
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                            }

                        ForEach(vm.snapshots) { snap in
                            ForEach(AssetCategory.allCases) { cat in
                                let pct = (snap.categoryWeights[cat] ?? 0) * 100
                                LineMark(
                                    x: .value("时间", snap.timestamp),
                                    y: .value("占比(%)", pct),
                                    series: .value("象限", cat.title)
                                )
                                .foregroundStyle(Quad25Theme.color(for: cat))
                                .symbol(Circle())
                            }
                        }
                    }
                    .chartYScale(domain: 5...45)
                    .frame(height: 230)

                case .totalNetWorth:
                    Chart(vm.snapshots) { snap in
                        AreaMark(
                            x: .value("时间", snap.timestamp),
                            y: .value("总市值", snap.totalValue)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.25), Color.blue.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("时间", snap.timestamp),
                            y: .value("总市值", snap.totalValue)
                        )
                        .foregroundStyle(Color.blue)
                        .symbol(Circle())
                    }
                    .frame(height: 230)
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func complianceWarningCard(warnings: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("原书策略合规与风险分散提醒", systemImage: "exclamationmark.shield.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)

            ForEach(warnings, id: \.self) { msg in
                HStack(alignment: .top, spacing: 8) {
                    Text("•")
                        .foregroundStyle(.orange)
                    Text(msg)
                        .font(.callout)
                        .foregroundStyle(.primary.opacity(0.9))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.orange.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.3), lineWidth: 1))
        )
    }
}

/// 单个资产象限卡片
struct QuadrantStatusCard: View {
    let allocation: CategoryAllocationSummary
    let evaluation: PortfolioEvaluation
    let onManageTap: () -> Void

    var body: some View {
        let cat = allocation.category
        let accent = Quad25Theme.color(for: cat)
        let statusColor = Quad25Theme.bandStatusColor(for: allocation.bandStatus)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    Image(systemName: cat.systemIconName)
                        .font(.title3)
                        .foregroundStyle(accent)
                        .frame(width: 36, height: 36)
                        .background(RoundedRectangle(cornerRadius: 10).fill(accent.opacity(0.14)))

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(cat.title)
                                .font(.headline)
                            Text("目标 25%")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(Color.primary.opacity(0.06)))
                                .foregroundStyle(.secondary)
                        }
                        Text(cat.economicCycle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Text(allocation.bandStatus.label)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(statusColor.opacity(0.15)))
                    .foregroundStyle(statusColor)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(String(format: "%.2f%%", allocation.currentWeight * 100))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(allocation.bandStatus.isBreached ? Color.red : Color.primary)

                let dev = allocation.weightDeviation * 100
                Text(String(format: "%@%.2f%%", dev >= 0 ? "+" : "", dev))
                    .font(.callout.monospacedDigit().weight(.medium))
                    .foregroundStyle(abs(dev) < 0.5 ? Color.secondary : (dev > 0 ? Color.orange : Color.blue))

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(evaluation.baseCurrency.format(allocation.currentValue))
                        .font(.callout.monospacedDigit().weight(.semibold))
                    let delta = allocation.deltaToTargetValue
                    Text(abs(delta) < 1 ? "已对齐 25% 靶心" : (delta > 0 ? "距25%缺口 +\(evaluation.baseCurrency.format(delta, maximumFractionDigits: 0))" : "超配 \(evaluation.baseCurrency.format(abs(delta), maximumFractionDigits: 0))"))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            VStack(spacing: 4) {
                FirewallBandGauge(
                    weight: allocation.currentWeight,
                    lowerBand: evaluation.lowerBand,
                    upperBand: evaluation.upperBand,
                    accentColor: allocation.bandStatus.isBreached ? .red : accent
                )
                HStack {
                    Text("\(Int(round(evaluation.lowerBand * 100)))% 下限")
                    Spacer()
                    Text("25% 靶心")
                    Spacer()
                    Text("\(Int(round(evaluation.upperBand * 100)))% 上限")
                }
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(.tertiary)
            }

            HStack {
                Text("\(allocation.holdingCount) 项持仓标的")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("管理持仓 →") {
                    onManageTap()
                }
                .buttonStyle(.link)
                .font(.caption)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 15)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 15)
                        .stroke(allocation.bandStatus.isBreached ? Color.red.opacity(0.6) : Color.primary.opacity(0.06), lineWidth: allocation.bandStatus.isBreached ? 1.5 : 1)
                )
        )
    }
}

/// 空仓引导与一键建仓体验卡片
struct EmptyPortfolioOnboardingCard: View {
    let coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: "shield.checkered")
                    .font(.system(size: 36))
                    .foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 4) {
                    Text("欢迎使用 Quad25 —— 哈利·布朗永久投资组合桌面管家")
                        .font(.title2.weight(.bold))
                    Text("按 25% 股票 · 25% 长期国债 · 25% 现金 · 25% 黄金 构建全天候防弹资产组合，平时放任不管，触及 35%/15% 防火墙时机械再平衡。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Text("您可以选择以下任一方式立即开始：")
                .font(.subheadline.weight(.semibold))

            HStack(spacing: 14) {
                onboardingOptionCard(
                    title: "🇨🇳 人民币场内 ETF 4×25% 模板",
                    subtitle: "一键载入沪深300(510300) + 30年国债(511090) + 现金池 + 黄金ETF(518880) 并自动拉取实时行情。",
                    buttonTitle: "使用人民币模板"
                ) {
                    coordinator.viewModel.applyQuickSeed(.chinaETFsBalanced)
                }

                onboardingOptionCard(
                    title: "🇺🇸 原书美元经典 ETF 4×25% 模板",
                    subtitle: "载入原书第10章推荐的 VTI + TLT + SHV + IAU 四象限组合并自动同步最新美元行情。",
                    buttonTitle: "使用美元原书模板"
                ) {
                    coordinator.viewModel.applyQuickSeed(.usClassicBrowne)
                }

                onboardingOptionCard(
                    title: "🔥 原书第11章「黄金超35%」调仓演示",
                    subtitle: "复刻原书表11-5失衡案例与18个月漂移曲线，立即体验阈值通知报警与本地 AI 调仓分析。",
                    buttonTitle: "加载调仓演示场景"
                ) {
                    coordinator.viewModel.applyQuickSeed(.bookChapter11BreachDemo)
                }
            }

            HStack {
                Button {
                    coordinator.selectedTab = .holdings
                } label: {
                    Label("或者：从零手动录入我的真实持仓", systemImage: "plus.circle")
                }
                .buttonStyle(.bordered)

                Spacer()

                Button {
                    coordinator.showModelDeploymentSheet = true
                } label: {
                    Label("先去下载并部署本地开源大模型", systemImage: "cpu")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func onboardingOptionCard(
        title: String,
        subtitle: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button(buttonTitle, action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.04)))
    }
}
