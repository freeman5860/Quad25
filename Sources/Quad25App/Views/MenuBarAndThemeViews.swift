import SwiftUI
import Quad25Core

/// 视觉配色与通用组件样式辅助
enum Quad25Theme {
    static func color(for category: AssetCategory) -> Color {
        switch category {
        case .stocks:
            return Color(red: 0.18, green: 0.48, blue: 0.92)
        case .bonds:
            return Color(red: 0.10, green: 0.65, blue: 0.54)
        case .cash:
            return Color(red: 0.42, green: 0.47, blue: 0.62)
        case .gold:
            return Color(red: 0.85, green: 0.60, blue: 0.12)
        }
    }

    static func firewallColor(for status: PortfolioFirewallStatus) -> Color {
        switch status {
        case .empty:
            return .secondary
        case .healthy:
            return Color(red: 0.12, green: 0.66, blue: 0.42)
        case .approachingBand:
            return .orange
        case .rebalanceRequired:
            return .red
        }
    }

    static func bandStatusColor(for status: BandHealthStatus) -> Color {
        switch status {
        case .normal:
            return Color(red: 0.12, green: 0.66, blue: 0.42)
        case .approachingLower, .approachingUpper:
            return .orange
        case .breachedLower, .breachedUpper:
            return .red
        }
    }
}

/// 调整带标尺微件（可视化展示 15% 下限 — 25% 靶心 — 35% 上限 与当前落点）
struct FirewallBandGauge: View {
    let weight: Double
    let lowerBand: Double
    let upperBand: Double
    let accentColor: Color

    private let maxScale: Double = 0.50

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let lowerX = width * min(1, max(0, lowerBand / maxScale))
            let targetX = width * (0.25 / maxScale)
            let upperX = width * min(1, max(0, upperBand / maxScale))
            let clampedWeight = min(maxScale, max(0, weight))
            let dotX = width * (clampedWeight / maxScale)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 8)

                // 安全防火墙区间高亮带
                RoundedRectangle(cornerRadius: 4)
                    .fill(accentColor.opacity(0.22))
                    .frame(width: max(4, upperX - lowerX), height: 8)
                    .offset(x: lowerX)

                // 下限警戒线
                Rectangle()
                    .fill(Color.red.opacity(0.65))
                    .frame(width: 1.5, height: 14)
                    .offset(x: lowerX)

                // 25% 中心线
                Rectangle()
                    .fill(Color.primary.opacity(0.45))
                    .frame(width: 1.5, height: 14)
                    .offset(x: targetX)

                // 上限警戒线
                Rectangle()
                    .fill(Color.red.opacity(0.65))
                    .frame(width: 1.5, height: 14)
                    .offset(x: upperX)

                // 当前权重指针圆点
                Circle()
                    .fill(accentColor)
                    .overlay(Circle().stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 2))
                    .frame(width: 13, height: 13)
                    .shadow(color: accentColor.opacity(0.35), radius: 2, y: 1)
                    .offset(x: max(0, min(width - 13, dotX - 6.5)))
            }
        }
        .frame(height: 16)
    }
}

/// 驻留在 macOS 顶部菜单栏（通知栏）的常驻控制面板
struct MenuBarResidentView: View {
    let coordinator: AppCoordinator
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation

        VStack(alignment: .leading, spacing: 14) {
            // 顶部状态栏
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Quad25 永久投资组合")
                            .font(.headline)
                        Circle()
                            .fill(Quad25Theme.firewallColor(for: eval.overallStatus))
                            .frame(width: 8, height: 8)
                    }
                    Text(eval.overallStatus.title)
                        .font(.caption)
                        .foregroundStyle(Quad25Theme.firewallColor(for: eval.overallStatus))
                }
                Spacer()
                Button {
                    Task { await vm.observeNow(isManual: true) }
                } label: {
                    if vm.isRefreshingQuotes {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("立即刷新行情与配置比例")
            }

            // 总市值卡片
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("组合总资产 (\(eval.baseCurrency.rawValue))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(eval.baseCurrency.format(eval.totalValue))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("调整带阈值")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(Int(round(eval.lowerBand * 100)))% ~ 25% ~ \(Int(round(eval.upperBand * 100)))%")
                        .font(.caption.monospacedDigit())
                        .fontWeight(.medium)
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))

            // 四象限实时权重迷你条
            if eval.totalValue > 0 {
                VStack(spacing: 9) {
                    ForEach(eval.allocations) { item in
                        VStack(spacing: 4) {
                            HStack {
                                Label(item.category.title, systemImage: item.category.systemIconName)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Quad25Theme.color(for: item.category))
                                Spacer()
                                Text(eval.baseCurrency.format(item.currentValue, maximumFractionDigits: 0))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.1f%%", item.currentWeight * 100))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(item.bandStatus.isBreached ? Color.red : Color.primary)
                                    .frame(width: 48, alignment: .trailing)
                            }
                            FirewallBandGauge(
                                weight: item.currentWeight,
                                lowerBand: eval.lowerBand,
                                upperBand: eval.upperBand,
                                accentColor: item.bandStatus.isBreached ? .red : Quad25Theme.color(for: item.category)
                            )
                        }
                    }
                }
            } else {
                Text("尚未配置资产，点击下方按钮打开主窗口即可按 4×25% 快速建仓。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }

            // 本地 LLM 与定期观测摘要
            HStack(spacing: 8) {
                Image(systemName: "cpu")
                    .font(.caption2)
                    .foregroundStyle(vm.llmManager.deploymentState.isRunning ? Color.green : Color.secondary)
                Text("本地模型：\(vm.llmManager.deploymentState.badgeText)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                if let lastObs = vm.lastObservedAt {
                    Text(lastObs, style: .time)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }

            Divider()

            // 快捷操作按钮组
            HStack(spacing: 8) {
                Button {
                    coordinator.activateMainWindow(openWindow: openWindow, targetTab: .dashboard)
                } label: {
                    Label("打开主面板", systemImage: "macwindow")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)

                Button {
                    coordinator.activateMainWindow(openWindow: openWindow, targetTab: .aiAdvisor)
                    if eval.totalValue > 0 && !vm.isAnalyzingWithLLM {
                        vm.startAIAnalysis(question: AIAnalysisTopic.fullPortfolioDiagnosis.defaultPromptQuestion)
                    }
                } label: {
                    Label("AI 调仓分析", systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
            }

            HStack {
                Text("观测频率：\(vm.settings.observationInterval.title)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    coordinator.performExplicitQuit()
                } label: {
                    Text("彻底退出 Quad25")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red.opacity(0.85))
            }
        }
        .padding(16)
        .frame(width: 340)
    }
}
