import SwiftUI
import Charts
import Quad25Core

// MARK: - 无边框沉浸式 Liquid Glass 主工作台

struct MainWorkspaceView: View {
    @Bindable var coordinator: AppCoordinator
    @Namespace private var sidebarNamespace
    @Environment(\.colorScheme) private var scheme
    @AppStorage("quad25.appearanceMode") private var appearanceRaw: String = Quad25AppearanceMode.obsidianDark.rawValue

    private var appearanceMode: Quad25AppearanceMode {
        Quad25AppearanceMode(rawValue: appearanceRaw) ?? .obsidianDark
    }

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation

        ZStack {
            // 全局氛围感极光画布
            AmbientCanvasBackground(status: eval.overallStatus)

            HStack(spacing: 0) {
                // 左侧：悬浮玻璃导航栏 (留出顶部 macOS 红黄绿交通灯呼吸空间)
                floatingSidebar(vm: vm, eval: eval)
                    .frame(width: 248)

                // 右侧：顶部悬浮命令栏 + 内容主舞台
                VStack(spacing: 0) {
                    topGlassHeaderBar(vm: vm, eval: eval)

                    if let banner = vm.statusBannerMessage {
                        floatingStatusToast(message: banner) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                vm.statusBannerMessage = nil
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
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
            }
        }
        .sheet(isPresented: $coordinator.showModelDeploymentSheet) {
            ModelDeploymentCenterSheet(coordinator: coordinator)
                .preferredColorScheme(appearanceMode.preferredColorScheme)
        }
    }

    // MARK: - 左侧悬浮玻璃侧边栏

    private func floatingSidebar(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // 预留 macOS 窗口左上角红黄绿控制按钮空间
            Spacer()
                .frame(height: 40)

            // 品牌徽章区
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.22, green: 0.52, blue: 0.98),
                                    Color(red: 0.12, green: 0.72, blue: 0.58)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 38, height: 38)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
                        )
                        .shadow(color: Color(red: 0.22, green: 0.52, blue: 0.98).opacity(0.35), radius: 8, y: 3)

                    Image(systemName: "shield.checkered")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Quad25")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("PERMANENT 4 × 25%")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)

            // 五大核心工作区胶囊导航
            VStack(spacing: 6) {
                ForEach(AppCoordinator.NavigationTab.allCases) { tab in
                    sidebarNavButton(tab: tab, vm: vm, eval: eval)
                }
            }
            .padding(.horizontal, 12)

            Spacer()

            // 侧边栏底部：防火墙实时微缩星环卡 + 一键退居通知栏
            VStack(spacing: 10) {
                GlassCard(cornerRadius: 16, padding: 13) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            QuadrantDonutChart(
                                evaluation: eval,
                                size: 44,
                                lineWidth: 6,
                                showCenterText: false
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(eval.baseCurrency.format(eval.totalValue, maximumFractionDigits: 0))
                                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                Text(eval.overallStatus.menuBarShortText)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Quad25Theme.firewallColor(for: eval.overallStatus, scheme: scheme))
                            }
                            Spacer(minLength: 0)
                        }

                        HStack {
                            Text("阈值 \(Int(round(eval.lowerBand * 100)))%~-\(Int(round(eval.upperBand * 100)))%")
                            Spacer()
                            Text(vm.settings.observationInterval.title)
                        }
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                    }
                }

                Button {
                    coordinator.hideToMenuBar()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "menubar.arrow.up.rectangle")
                        Text("收起至顶部通知栏常驻")
                        Spacer()
                        Text("⇧⌘W")
                            .font(.system(size: 10.5, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                .help("隐藏主窗口并在 macOS 右上角菜单栏持续后台观测")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
        .background {
            ZStack(alignment: .trailing) {
                Rectangle()
                    .fill(
                        scheme == .dark
                            ? Color.black.opacity(0.24)
                            : Color.white.opacity(0.55)
                    )
                Rectangle()
                    .fill(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.06))
                    .frame(width: 1)
            }
            .ignoresSafeArea()
        }
    }

    private func sidebarNavButton(
        tab: AppCoordinator.NavigationTab,
        vm: PortfolioViewModel,
        eval: PortfolioEvaluation
    ) -> some View {
        let isSelected = (coordinator.selectedTab == tab)

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                coordinator.selectedTab = tab
            }
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            isSelected
                                ? Quad25Theme.brandAccent.opacity(scheme == .dark ? 0.24 : 0.14)
                                : (scheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.035))
                        )
                        .frame(width: 30, height: 30)

                    Image(systemName: tab.icon)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(isSelected ? Quad25Theme.brandAccent : Color.secondary)
                }

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(tab.title)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.82))
                    Text(tab.subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if tab == .rebalanceTools && eval.overallStatus == .rebalanceRequired {
                    Text("调仓")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.red.opacity(0.20)))
                        .foregroundStyle(Color.red)
                } else if tab == .aiAdvisor && vm.llmManager.deploymentState.isRunning {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                        .shadow(color: Color.green.opacity(0.7), radius: 4)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(scheme == .dark ? Color.white.opacity(0.09) : Color.white.opacity(0.95))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(
                                    scheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.07),
                                    lineWidth: 0.9
                                )
                        )
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.22 : 0.05), radius: 6, y: 2)
                        .matchedGeometryEffect(id: "sidebarActiveTab", in: sidebarNamespace)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 顶部透明玻璃指令栏

    private func topGlassHeaderBar(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(coordinator.selectedTab.title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text(vm.exchangeRates.rateDescription(for: eval.baseCurrency))
                    .font(.system(size: 11, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // 外观主题一键切换菜单（深邃暗夜 / 纯净浅色 / 跟随系统）
            Menu {
                ForEach(Quad25AppearanceMode.allCases) { mode in
                    Button {
                        appearanceRaw = mode.rawValue
                    } label: {
                        Label(
                            mode.title + (appearanceMode == mode ? " ✓" : ""),
                            systemImage: mode.icon
                        )
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: appearanceMode.icon)
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(appearanceMode.title)
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(scheme == .dark ? Color.white.opacity(0.07) : Color.white.opacity(0.88))
                        .overlay(
                            Capsule()
                                .strokeBorder(scheme == .dark ? Color.white.opacity(0.13) : Color.black.opacity(0.08), lineWidth: 0.9)
                        )
                )
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("切换界面视觉主题")

            // 立即观测刷新
            Button {
                Task { await vm.observeNow(isManual: true) }
            } label: {
                HStack(spacing: 6) {
                    if vm.isRefreshingQuotes {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text("观测刷新")
                }
            }
            .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
            .help("同步实时证券/现货金价/汇率并记录快照")

            // 本地开源大模型中心
            Button {
                coordinator.showModelDeploymentSheet = true
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.llmManager.deploymentState.isRunning ? Color.green : Color.orange)
                        .frame(width: 6.5, height: 6.5)
                    Text(vm.llmManager.deploymentState.isRunning ? "本地模型已就绪" : "部署开源模型")
                }
            }
            .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
            .help("下载与一键部署本地 GGUF 开源大模型 (llama.cpp Metal)")

            // AI 调仓分析主按钮
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    coordinator.selectedTab = .aiAdvisor
                }
                if eval.totalValue > 0 && !vm.isAnalyzingWithLLM {
                    vm.startAIAnalysis(question: AIAnalysisTopic.fullPortfolioDiagnosis.defaultPromptQuestion)
                }
            } label: {
                Label("AI 调仓诊断", systemImage: "sparkles")
            }
            .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private func floatingStatusToast(message: String, onDismiss: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles.tv.fill")
                .foregroundStyle(Quad25Theme.brandAccent)
            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(scheme == .dark ? Color.white.opacity(0.09) : Color.white.opacity(0.92))
                .overlay(
                    Capsule()
                        .strokeBorder(Quad25Theme.brandAccent.opacity(0.35), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(scheme == .dark ? 0.25 : 0.06), radius: 10, y: 4)
        )
    }
}

// MARK: - 板块 1：沉浸式四象限总览看板 (Copilot Money + Tide Guide 视觉设计)

struct DashboardOverviewView: View {
    let coordinator: AppCoordinator
    @Environment(\.colorScheme) private var scheme

    @State private var chartMode: ChartDisplayMode = .categoryWeights
    @State private var hoveredCategory: AssetCategory? = nil
    @State private var inspectedSnapshot: PortfolioSnapshot? = nil

    enum ChartDisplayMode: String, CaseIterable, Identifiable {
        case categoryWeights = "四象限占比漂移 (%)"
        case totalNetWorth = "组合净值曲线"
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
                    // 1. 旗舰级资产净值与四象限星环主舞台
                    heroWealthAndRingStage(vm: vm, eval: eval)

                    // 2. 4×25% 全景流光比例带
                    panoramicAllocationRibbon(eval: eval)

                    // 3. 四象限 2×2 宝石级 Bento 矩阵（与顶部星环悬停联动）
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 18),
                            GridItem(.flexible(), spacing: 18)
                        ],
                        spacing: 18
                    ) {
                        ForEach(eval.allocations) { alloc in
                            QuadrantStatusCard(
                                allocation: alloc,
                                evaluation: eval,
                                isHovered: hoveredCategory == alloc.category,
                                onHoverChange: { hovering in
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        hoveredCategory = hovering ? alloc.category : nil
                                    }
                                },
                                onManageTap: {
                                    coordinator.selectedTab = .holdings
                                }
                            )
                        }
                    }

                    // 4. Tide Guide 风格交互式平滑观测图表（支持鼠标悬停游标读数）
                    interactiveObservationChartCard(vm: vm, eval: eval)

                    // 5. 原书合规与机构分散风险提醒
                    if !eval.complianceWarnings.isEmpty {
                        complianceWarningCard(warnings: eval.complianceWarnings)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
    }

    // MARK: - 1. 英雄净值与四象限星环主舞台

    private func heroWealthAndRingStage(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        let statusColor = Quad25Theme.firewallColor(for: eval.overallStatus, scheme: scheme)

        return GlassCard(
            cornerRadius: 24,
            padding: 26,
            accentTint: eval.overallStatus == .rebalanceRequired ? statusColor : Quad25Theme.brandAccent
        ) {
            HStack(alignment: .center, spacing: 28) {
                // 左侧：巨幅净值数字 + 关键防火墙指标 + 操作按钮
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        StatusPulseBadge(text: eval.overallStatus.title, color: statusColor)

                        if let last = vm.lastObservedAt {
                            Text("更新于 \(last.formatted(date: .abbreviated, time: .shortened))")
                                .font(.system(size: 11.5, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("永久投资组合总净值 (\(eval.baseCurrency.displayName))")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)

                        Text(eval.baseCurrency.format(eval.totalValue))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }

                    // 三枚核心指标微胶囊
                    HStack(spacing: 10) {
                        heroMetricPill(
                            icon: "target",
                            label: "25% 单象限靶心",
                            value: eval.baseCurrency.format(eval.totalValue * 0.25, maximumFractionDigits: 0)
                        )
                        heroMetricPill(
                            icon: "shield.lefthalf.filled",
                            label: "防火墙走廊",
                            value: "\(Int(round(eval.lowerBand * 100)))% — \(Int(round(eval.upperBand * 100)))%"
                        )
                        heroMetricPill(
                            icon: "waveform.path.ecg",
                            label: "最大偏离度",
                            value: String(format: "±%.2f%%", eval.maxAbsoluteDeviation * 100)
                        )
                    }

                    HStack(spacing: 14) {
                        if eval.overallStatus == .rebalanceRequired {
                            Button {
                                coordinator.selectedTab = .rebalanceTools
                            } label: {
                                Label("生成第 11 章再平衡指令单", systemImage: "arrow.triangle.2.circlepath")
                            }
                            .buttonStyle(GlassCapsuleButtonStyle(tint: statusColor, isProminent: true))
                        } else {
                            Button {
                                vm.markAnnualReviewCompleted()
                            } label: {
                                Label("打卡定期检视快照", systemImage: "checkmark.seal.fill")
                            }
                            .buttonStyle(GlassCapsuleButtonStyle())
                        }

                        if let reviewDate = vm.settings.lastAnnualReviewDate {
                            Text("上次年度检视：\(reviewDate.formatted(date: .numeric, time: .omitted))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        } else {
                            Text("“未触及 35%/15% 防火墙时，放任不管即是最优策略。”")
                                .font(.system(size: 11.5))
                                .italic()
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer(minLength: 12)

                // 右侧：交互式四象限星环 + 悬停图例
                HStack(spacing: 22) {
                    QuadrantDonutChart(
                        evaluation: eval,
                        highlightedCategory: hoveredCategory,
                        size: 176,
                        lineWidth: 20
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(eval.allocations) { alloc in
                            let cat = alloc.category
                            let color = Quad25Theme.color(for: cat, scheme: scheme)
                            let isActive = (hoveredCategory == cat)

                            HStack(spacing: 8) {
                                Circle()
                                    .fill(color)
                                    .frame(width: 8, height: 8)
                                    .shadow(color: color.opacity(isActive ? 0.8 : 0), radius: 4)

                                Text(cat.title)
                                    .font(.system(size: 12, weight: isActive ? .bold : .medium))
                                    .frame(width: 54, alignment: .leading)

                                Text(String(format: "%.1f%%", alloc.currentWeight * 100))
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(alloc.bandStatus.isBreached ? statusColor : Color.primary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(
                                        isActive
                                            ? color.opacity(scheme == .dark ? 0.18 : 0.12)
                                            : Color.clear
                                    )
                            )
                            .onHover { hovering in
                                withAnimation(.easeOut(duration: 0.16)) {
                                    hoveredCategory = hovering ? cat : nil
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func heroMetricPill(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Quad25Theme.brandAccent)

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.045) : Color.black.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05), lineWidth: 0.8)
                )
        )
    }

    // MARK: - 2. 4×25% 全景流光比例条

    private func panoramicAllocationRibbon(eval: PortfolioEvaluation) -> some View {
        GlassCard(cornerRadius: 18, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("4 × 25% 资产光谱分布")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("虚线刻度代表 25% · 50% · 75% 理想均分线")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                GeometryReader { geo in
                    let totalW = geo.size.width
                    let spacing: CGFloat = 4
                    let usableW = max(10, totalW - spacing * 3)

                    ZStack(alignment: .leading) {
                        HStack(spacing: spacing) {
                            ForEach(eval.allocations) { item in
                                let segW = max(4, usableW * CGFloat(item.currentWeight))
                                let isHovered = (hoveredCategory == item.category)

                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Quad25Theme.gradient(for: item.category, scheme: scheme))
                                    .frame(width: segW)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(Color.white.opacity(isHovered ? 0.55 : 0.18), lineWidth: isHovered ? 1.5 : 0.8)
                                    )
                                    .overlay {
                                        if item.currentWeight >= 0.10 {
                                            Text("\(item.category.title) \(String(format: "%.1f%%", item.currentWeight * 100))")
                                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                                .monospacedDigit()
                                                .foregroundStyle(.white)
                                                .shadow(color: Color.black.opacity(0.28), radius: 2, y: 1)
                                                .lineLimit(1)
                                        }
                                    }
                                    .scaleEffect(y: isHovered ? 1.08 : 1.0)
                                    .onHover { hovering in
                                        withAnimation(.easeOut(duration: 0.16)) {
                                            hoveredCategory = hovering ? item.category : nil
                                        }
                                    }
                            }
                        }

                        // 25% / 50% / 75% 基准锚点刻度
                        ForEach([0.25, 0.50, 0.75], id: \.self) { anchor in
                            Rectangle()
                                .fill(Color.white.opacity(0.55))
                                .frame(width: 1.5, height: 30)
                                .offset(x: totalW * anchor)
                                .allowsHitTesting(false)
                        }
                    }
                }
                .frame(height: 26)
            }
        }
    }

    // MARK: - 4. Tide Guide 风格交互式平滑观测图表

    private func interactiveObservationChartCard(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        GlassCard(cornerRadius: 22, padding: 22) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("定期观测历史轨迹")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Text("\(vm.snapshots.count) 个快照点")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Quad25Theme.brandAccent.opacity(0.14)))
                                .foregroundStyle(Quad25Theme.brandAccent)
                        }
                        Text("移动鼠标悬停于曲线上方，可逐帧检视任意时间节点的四象限精确权重与净值")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    GlassPillPicker(
                        options: ChartDisplayMode.allCases,
                        selection: $chartMode,
                        titleForOption: { $0.rawValue },
                        iconForOption: { mode in
                            mode == .categoryWeights ? "waveform.path.ecg" : "chart.line.uptrend.xyaxis"
                        }
                    )
                }

                // 悬停检视实时读数条
                if let snap = inspectedSnapshot ?? vm.snapshots.last, vm.snapshots.count >= 2 {
                    snapshotReadoutStrip(snap: snap, isHovering: inspectedSnapshot != nil)
                }

                if vm.snapshots.count < 2 {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Quad25Theme.brandAccent.opacity(0.14))
                                .frame(width: 44, height: 44)
                            Image(systemName: "chart.xyaxis.line")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Quad25Theme.brandAccent)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text("正在等待更多观测时间点")
                                .font(.system(size: 13.5, weight: .semibold))
                            Text("当前已记录 \(vm.snapshots.count) 条快照；累积至少 2 个时间节点后，将自动渲染平滑的四象限漂移曲线。")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button("立即打卡一条新观测点") {
                            vm.recordSnapshot(note: "手动打卡快照")
                            vm.persist()
                        }
                        .buttonStyle(GlassCapsuleButtonStyle())
                    }
                    .padding(.vertical, 22)
                } else {
                    switch chartMode {
                    case .categoryWeights:
                        weightsDriftChart(vm: vm, eval: eval)
                    case .totalNetWorth:
                        netWorthAreaChart(vm: vm, eval: eval)
                    }
                }
            }
        }
    }

    private func snapshotReadoutStrip(snap: PortfolioSnapshot, isHovering: Bool) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 5) {
                Image(systemName: isHovering ? "scope" : "clock")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isHovering ? Quad25Theme.brandAccent : Color.secondary)
                Text(snap.timestamp.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }

            if let note = snap.note, !note.isEmpty {
                Text(note)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            ForEach(AssetCategory.allCases) { cat in
                let pct = (snap.categoryWeights[cat] ?? 0) * 100
                HStack(spacing: 4) {
                    Circle()
                        .fill(Quad25Theme.color(for: cat, scheme: scheme))
                        .frame(width: 6.5, height: 6.5)
                    Text("\(cat.title) \(String(format: "%.1f%%", pct))")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
            }

            Text("总值 \(snap.baseCurrency.format(snap.totalValue, maximumFractionDigits: 0))")
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Quad25Theme.brandAccent)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.045) : Color.black.opacity(0.035))
        )
    }

    private func weightsDriftChart(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        let firstDate = vm.snapshots.first?.timestamp ?? Date()
        let lastDate = vm.snapshots.last?.timestamp ?? Date()

        return Chart {
            // 安全防火墙走廊底色带 (lowerBand ~ upperBand)
            RectangleMark(
                xStart: .value("起点", firstDate),
                xEnd: .value("终点", lastDate),
                yStart: .value("下限", eval.lowerBand * 100),
                yEnd: .value("上限", eval.upperBand * 100)
            )
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        Color.green.opacity(scheme == .dark ? 0.04 : 0.05),
                        Color.green.opacity(scheme == .dark ? 0.08 : 0.08),
                        Color.green.opacity(scheme == .dark ? 0.04 : 0.05)
                    ],
                    startPoint: .bottom,
                    endPoint: .top
                )
            )

            RuleMark(y: .value("上限带", eval.upperBand * 100))
                .foregroundStyle(Color.red.opacity(0.55))
                .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [5, 4]))
                .annotation(position: .top, alignment: .trailing) {
                    Text("上限防火墙 \(Int(round(eval.upperBand * 100)))%")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.red.opacity(0.85))
                }

            RuleMark(y: .value("25% 靶心", 25.0))
                .foregroundStyle(Color.secondary.opacity(0.45))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))

            RuleMark(y: .value("下限带", eval.lowerBand * 100))
                .foregroundStyle(Color.red.opacity(0.55))
                .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [5, 4]))
                .annotation(position: .bottom, alignment: .trailing) {
                    Text("下限防火墙 \(Int(round(eval.lowerBand * 100)))%")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.red.opacity(0.85))
                }

            ForEach(vm.snapshots) { snap in
                ForEach(AssetCategory.allCases) { cat in
                    let pct = (snap.categoryWeights[cat] ?? 0) * 100
                    LineMark(
                        x: .value("时间", snap.timestamp),
                        y: .value("占比(%)", pct),
                        series: .value("象限", cat.title)
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    .foregroundStyle(Quad25Theme.color(for: cat, scheme: scheme))

                    PointMark(
                        x: .value("时间", snap.timestamp),
                        y: .value("占比(%)", pct)
                    )
                    .symbolSize(inspectedSnapshot?.id == snap.id ? 64 : 22)
                    .foregroundStyle(Quad25Theme.color(for: cat, scheme: scheme))
                }
            }

            if let active = inspectedSnapshot {
                RuleMark(x: .value("悬停时刻", active.timestamp))
                    .foregroundStyle(scheme == .dark ? Color.white.opacity(0.45) : Color.black.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
            }
        }
        .chartYScale(domain: 8...44)
        .chartYAxis {
            AxisMarks(position: .leading) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color.secondary.opacity(0.15))
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text("\(Int(d))%")
                            .font(.system(size: 10.5, design: .rounded))
                            .monospacedDigit()
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { _ in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            if let hoveredDate: Date = proxy.value(atX: location.x) {
                                inspectedSnapshot = nearestSnapshot(to: hoveredDate, in: vm.snapshots)
                            }
                        case .ended:
                            inspectedSnapshot = nil
                        }
                    }
            }
        }
        .frame(height: 248)
    }

    private func netWorthAreaChart(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        let accent = Quad25Theme.brandAccent

        return Chart {
            ForEach(vm.snapshots) { snap in
                AreaMark(
                    x: .value("时间", snap.timestamp),
                    y: .value("总市值", snap.totalValue)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [accent.opacity(0.32), accent.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("时间", snap.timestamp),
                    y: .value("总市值", snap.totalValue)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round))
                .foregroundStyle(accent)

                PointMark(
                    x: .value("时间", snap.timestamp),
                    y: .value("总市值", snap.totalValue)
                )
                .symbolSize(inspectedSnapshot?.id == snap.id ? 70 : 26)
                .foregroundStyle(accent)
            }

            if let active = inspectedSnapshot {
                RuleMark(x: .value("悬停时刻", active.timestamp))
                    .foregroundStyle(scheme == .dark ? Color.white.opacity(0.45) : Color.black.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color.secondary.opacity(0.15))
                AxisValueLabel {
                    if let v = val.as(Double.self) {
                        Text(eval.baseCurrency.format(v, maximumFractionDigits: 0))
                            .font(.system(size: 10.5, design: .rounded))
                            .monospacedDigit()
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { _ in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            if let hoveredDate: Date = proxy.value(atX: location.x) {
                                inspectedSnapshot = nearestSnapshot(to: hoveredDate, in: vm.snapshots)
                            }
                        case .ended:
                            inspectedSnapshot = nil
                        }
                    }
            }
        }
        .frame(height: 248)
    }

    private func nearestSnapshot(to date: Date, in snapshots: [PortfolioSnapshot]) -> PortfolioSnapshot? {
        snapshots.min {
            abs($0.timestamp.timeIntervalSince(date)) < abs($1.timestamp.timeIntervalSince(date))
        }
    }

    // MARK: - 5. 原书策略合规提醒

    private func complianceWarningCard(warnings: [String]) -> some View {
        let warnColor = Color.orange
        return GlassCard(cornerRadius: 18, padding: 18, accentTint: warnColor) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(warnColor)
                    Text("原书第 14 章策略合规与机构分散建议")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(warnColor)
                }

                ForEach(warnings, id: \.self) { msg in
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(warnColor)
                            .frame(width: 5, height: 5)
                            .padding(.top, 6)
                        Text(msg)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.primary.opacity(0.9))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - 宝石级单象限 Bento 状态卡片

struct QuadrantStatusCard: View {
    let allocation: CategoryAllocationSummary
    let evaluation: PortfolioEvaluation
    var isHovered: Bool = false
    var onHoverChange: ((Bool) -> Void)? = nil
    let onManageTap: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let cat = allocation.category
        let accent = Quad25Theme.color(for: cat, scheme: scheme)
        let statusColor = Quad25Theme.bandStatusColor(for: allocation.bandStatus, scheme: scheme)
        let breached = allocation.bandStatus.isBreached

        GlassCard(
            cornerRadius: 20,
            padding: 20,
            accentTint: breached ? statusColor : accent,
            isHighlighted: isHovered || breached
        ) {
            VStack(alignment: .leading, spacing: 15) {
                // 顶部：宝石徽章 + 象限名与经济周期 + 防火墙状态胶囊
                HStack(alignment: .top) {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Quad25Theme.gradient(for: cat, scheme: scheme))
                                .frame(width: 40, height: 40)
                                .shadow(color: accent.opacity(0.32), radius: 6, y: 3)

                            Image(systemName: cat.systemIconName)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 7) {
                                Text(cat.title)
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                Text("25% 靶心")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                                    .foregroundStyle(.secondary)
                            }
                            Text(cat.economicCycle)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    StatusPulseBadge(text: allocation.bandStatus.label, color: statusColor, compact: true)
                }

                // 中部：巨幅实时权重 + 偏离度胶囊 + 当前市值
                HStack(alignment: .firstTextBaseline) {
                    Text(String(format: "%.2f%%", allocation.currentWeight * 100))
                        .font(.system(size: 31, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(breached ? statusColor : Color.primary)

                    let dev = allocation.weightDeviation * 100
                    Text(String(format: "%@%.2f%%", dev >= 0 ? "+" : "", dev))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule().fill(
                                abs(dev) < 0.5
                                    ? Color.secondary.opacity(0.12)
                                    : (dev > 0 ? Color.orange.opacity(0.16) : Quad25Theme.brandAccent.opacity(0.16))
                            )
                        )
                        .foregroundStyle(
                            abs(dev) < 0.5
                                ? Color.secondary
                                : (dev > 0 ? Color.orange : Quad25Theme.brandAccent)
                        )

                    Spacer()

                    VStack(alignment: .trailing, spacing: 3) {
                        Text(evaluation.baseCurrency.format(allocation.currentValue))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .monospacedDigit()

                        let delta = allocation.deltaToTargetValue
                        Text(
                            abs(delta) < 1
                                ? "精准对齐 25% 靶心"
                                : (delta > 0
                                    ? "距 25% 待补 +\(evaluation.baseCurrency.format(delta, maximumFractionDigits: 0))"
                                    : "超配 \(evaluation.baseCurrency.format(abs(delta), maximumFractionDigits: 0))")
                        )
                        .font(.system(size: 11, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    }
                }

                // 防火墙发光轨道标尺
                VStack(spacing: 5) {
                    FirewallBandGauge(
                        weight: allocation.currentWeight,
                        lowerBand: evaluation.lowerBand,
                        upperBand: evaluation.upperBand,
                        accentColor: breached ? statusColor : accent
                    )

                    HStack {
                        Text("\(Int(round(evaluation.lowerBand * 100)))% 下限")
                        Spacer()
                        Text("25% 均衡锚点")
                        Spacer()
                        Text("\(Int(round(evaluation.upperBand * 100)))% 上限")
                    }
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary.opacity(0.8))
                }

                // 底部持仓数量与快捷跳转
                HStack {
                    HStack(spacing: 5) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.system(size: 11))
                        Text("\(allocation.holdingCount) 项持仓标的")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(.secondary)

                    Spacer()

                    Button(action: onManageTap) {
                        HStack(spacing: 4) {
                            Text("管理标的")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(accent)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scaleEffect(isHovered ? 1.008 : 1.0)
        .animation(.spring(response: 0.26, dampingFraction: 0.82), value: isHovered)
        .onHover { hovering in
            onHoverChange?(hovering)
        }
    }
}

// MARK: - 获奖级空仓引导与一键体验舞台

struct EmptyPortfolioOnboardingCard: View {
    let coordinator: AppCoordinator
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            // 顶部展示横幅
            GlassCard(cornerRadius: 24, padding: 28, accentTint: Quad25Theme.brandAccent) {
                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 12) {
                        StatusPulseBadge(text: "HARRY BROWNE · 永久投资组合", color: Quad25Theme.brandAccent)

                        Text("构建无惧任何经济周期的 4 × 25% 防弹资产组合")
                            .font(.system(size: 26, weight: .bold, design: .rounded))

                        Text("用 25% 股票拥抱繁荣、25% 长期国债抵御通缩、25% 现金应对紧缩衰退、25% 黄金对冲恶性通胀。平时安心工作生活，仅当任一象限触及 35% / 15% 防火墙调整带时机械执行「高卖低买」。")
                            .font(.system(size: 13.5))
                            .lineSpacing(4)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            Button {
                                coordinator.selectedTab = .holdings
                            } label: {
                                Label("从零录入我的真实持仓", systemImage: "plus.circle.fill")
                            }
                            .buttonStyle(GlassCapsuleButtonStyle(isProminent: true))

                            Button {
                                coordinator.showModelDeploymentSheet = true
                            } label: {
                                Label("下载并部署本地开源大模型", systemImage: "cpu.fill")
                            }
                            .buttonStyle(GlassCapsuleButtonStyle())
                        }
                        .padding(.top, 4)
                    }

                    Spacer(minLength: 12)

                    QuadrantDonutChart(
                        evaluation: coordinator.viewModel.evaluation,
                        size: 154,
                        lineWidth: 18
                    )
                }
            }

            // 三张精选快速体验 Bento 模板卡
            Text("或者，一键载入预设组合立即体验完整功能")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            HStack(spacing: 18) {
                onboardingPresetBento(
                    badge: "A 股 / 人民币",
                    title: "人民币场内 ETF 4×25%",
                    subtitle: "自动配置沪深300 (510300) + 30年国债 (511090) + 现金池 + 黄金 ETF (518880) 并同步实时行情。",
                    tickers: ["510300", "511090", "CASH", "518880"],
                    accent: Quad25Theme.color(for: .stocks, scheme: scheme),
                    buttonTitle: "载入人民币模板"
                ) {
                    coordinator.viewModel.applyQuickSeed(.chinaETFsBalanced)
                }

                onboardingPresetBento(
                    badge: "美股 / 原书第 10 章",
                    title: "原书美元经典 ETF 4×25%",
                    subtitle: "完整载入原书作者首推的 VTI + TLT + SHV + IAU 全美低费率四象限组合并拉取最新美元报价。",
                    tickers: ["VTI", "TLT", "SHV", "IAU"],
                    accent: Quad25Theme.color(for: .bonds, scheme: scheme),
                    buttonTitle: "载入美元原书模板"
                ) {
                    coordinator.viewModel.applyQuickSeed(.usClassicBrowne)
                }

                onboardingPresetBento(
                    badge: "原书第 11 章表 11-5",
                    title: "黄金突破 35% 触发调仓演示",
                    subtitle: "1:1 复刻原书黄金大涨至 35.33% 的失衡案例与 18 个月漂移轨迹，立即体验防火墙报警与 AI 调仓推演。",
                    tickers: ["18.2%", "24.8%", "21.7%", "35.3% 🔥"],
                    accent: Quad25Theme.color(for: .gold, scheme: scheme),
                    buttonTitle: "体验失衡调仓案例"
                ) {
                    coordinator.viewModel.applyQuickSeed(.bookChapter11BreachDemo)
                }
            }
        }
    }

    private func onboardingPresetBento(
        badge: String,
        title: String,
        subtitle: String,
        tickers: [String],
        accent: Color,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        GlassCard(cornerRadius: 20, padding: 20, accentTint: accent) {
            VStack(alignment: .leading, spacing: 12) {
                Text(badge)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(accent.opacity(0.15)))

                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))

                Text(subtitle)
                    .font(.system(size: 12))
                    .lineSpacing(3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    ForEach(tickers, id: \.self) { t in
                        Text(t)
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.primary.opacity(0.06))
                            )
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 6)

                Button(action: action) {
                    HStack {
                        Text(buttonTitle)
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(GlassCapsuleButtonStyle(tint: accent))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
