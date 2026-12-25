import SwiftUI
import Quad25Core

// MARK: - 板块 3：第11章调整带防火墙指令单与新资金/提款实操试算工具箱

struct RebalanceAndChapter11ToolsView: View {
    let coordinator: AppCoordinator

    enum ToolSubTab: String, CaseIterable, Identifiable {
        case rebalanceSheet = "调整带再平衡指令单"
        case newCapital = "新资金定投/补仓试算"
        case withdrawal = "退休/日常现金提款试算"
        var id: String { rawValue }
    }

    @State private var activeSubTab: ToolSubTab = .rebalanceSheet
    @State private var contributionInput: Double = 20000
    @State private var contributionMethod: NewCapitalMethod = .laggingAssetPriority
    @State private var withdrawalInput: Double = 15000

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("第 11 章：投资组合的调整与维护工具箱")
                            .font(.title2.weight(.bold))
                        Text("完整实现原书 35%/15% 与 30%/20% 调整带防火墙、应税账户节税重置、新资金补仓以及现金池提款算法。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Picker("功能切换", selection: $activeSubTab) {
                        ForEach(ToolSubTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 460)
                }

                // 调整带策略实时切换条
                bandPolicyControlBar(vm: vm)

                switch activeSubTab {
                case .rebalanceSheet:
                    rebalanceInstructionCard(vm: vm, eval: eval)
                case .newCapital:
                    newCapitalSimulatorCard(eval: eval)
                case .withdrawal:
                    withdrawalSimulatorCard(eval: eval)
                }
            }
            .padding(24)
        }
    }

    private func bandPolicyControlBar(vm: PortfolioViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 20) {
                Picker("调整带方案", selection: Binding(
                    get: { vm.settings.bandPreset },
                    set: { newVal in vm.updateSettings { $0.bandPreset = newVal } }
                )) {
                    ForEach(RebalanceBandPreset.allCases) { preset in
                        Text(preset.title).tag(preset)
                    }
                }
                .frame(maxWidth: 420)

                Picker("调仓计算方式", selection: Binding(
                    get: { vm.settings.rebalanceStyle },
                    set: { newVal in vm.updateSettings { $0.rebalanceStyle = newVal } }
                )) {
                    ForEach(RebalanceExecutionStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .frame(maxWidth: 430)

                Spacer()
            }

            if vm.settings.bandPreset == .custom {
                HStack(spacing: 24) {
                    HStack {
                        Text("下限触发线：\(Int(round(vm.settings.effectiveLowerBand * 100)))%")
                            .font(.caption.monospacedDigit())
                        Slider(
                            value: Binding(
                                get: { vm.settings.customLowerBand },
                                set: { v in vm.updateSettings { $0.customLowerBand = v } }
                            ),
                            in: 0.10...0.23,
                            step: 0.01
                        )
                        .frame(width: 150)
                    }
                    HStack {
                        Text("上限触发线：\(Int(round(vm.settings.effectiveUpperBand * 100)))%")
                            .font(.caption.monospacedDigit())
                        Slider(
                            value: Binding(
                                get: { vm.settings.customUpperBand },
                                set: { v in vm.updateSettings { $0.customUpperBand = v } }
                            ),
                            in: 0.27...0.45,
                            step: 0.01
                        )
                        .frame(width: 150)
                    }
                }
            }

            Text("📖 \(vm.settings.bandPreset.descriptionText) \(vm.settings.rebalanceStyle.subtitle)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func rebalanceInstructionCard(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: eval.overallStatus == .rebalanceRequired ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                    .font(.title2)
                    .foregroundStyle(Quad25Theme.firewallColor(for: eval.overallStatus))
                VStack(alignment: .leading, spacing: 3) {
                    Text(eval.overallStatus == .rebalanceRequired
                         ? "已触及调整带防火墙：请机械执行以下“高卖低买”再平衡操作"
                         : "当前无需调仓：四类资产均在 \(Int(round(eval.lowerBand * 100)))%~-\(Int(round(eval.upperBand * 100)))% 防火墙保护带内")
                        .font(.headline)
                    Text(eval.overallStatus == .rebalanceRequired
                         ? "原书第11章：哪怕只有一类资产触及临界值，也应对组合执行再平衡，锁定盈利并买入便宜的滞后资产。"
                         : "原书第4、11章：市场震荡期间切勿手痒频繁微调，耐心等待调整带被自然触发即可省下可观交易费与税单（下方仅供参考若强制归位25%的差额）。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    coordinator.selectedTab = .aiAdvisor
                    vm.startAIAnalysis(question: AIAnalysisTopic.rebalanceExecutionPlan.defaultPromptQuestion)
                } label: {
                    Label("请本地 AI 解读调仓步骤", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .disabled(eval.totalValue <= 0)
            }

            if eval.totalValue > 0 {
                Divider()
                ForEach(eval.rebalanceTrades) { trade in
                    HStack(spacing: 14) {
                        Label(trade.category.title, systemImage: trade.category.systemIconName)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Quad25Theme.color(for: trade.category))
                            .frame(width: 110, alignment: .leading)

                        Text(String(format: "%.2f%% → %.2f%%", trade.beforeWeight * 100, trade.afterWeight * 100))
                            .font(.callout.monospacedDigit())
                            .frame(width: 145, alignment: .leading)

                        tradeBadge(direction: trade.direction)
                            .frame(width: 90, alignment: .leading)

                        Text(trade.direction == .hold ? "—" : eval.baseCurrency.format(trade.amount))
                            .font(.callout.monospacedDigit().weight(.bold))
                            .foregroundStyle(trade.direction == .sell ? Color.orange : (trade.direction == .buy ? Color.blue : Color.secondary))
                            .frame(width: 140, alignment: .trailing)

                        Text(trade.reason)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)

                        Spacer()
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func newCapitalSimulatorCard(eval: PortfolioEvaluation) -> some View {
        let result = PermanentPortfolioCalculator.simulateNewCapital(
            evaluation: eval,
            contributionAmount: contributionInput,
            method: contributionMethod
        )

        return VStack(alignment: .leading, spacing: 16) {
            Text("向投资组合中加入新的资金（原书第 11 章第 247 页）")
                .font(.headline)

            HStack(spacing: 20) {
                HStack {
                    Text("拟投入新资金 (\(eval.baseCurrency.symbol))：")
                        .font(.callout)
                    TextField("金额", value: $contributionInput, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 140)
                }

                Picker("分配策略", selection: $contributionMethod) {
                    ForEach(NewCapitalMethod.allCases) { m in
                        Text(m.title).tag(m)
                    }
                }
                .frame(maxWidth: 520)

                Spacer()
            }

            Text("💡 \(contributionMethod.bookReference)")
                .font(.caption)
                .foregroundStyle(.secondary)

            simulationResultTable(result: result, currency: eval.baseCurrency)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func withdrawalSimulatorCard(eval: PortfolioEvaluation) -> some View {
        let result = PermanentPortfolioCalculator.simulateWithdrawal(
            evaluation: eval,
            withdrawalAmount: withdrawalInput
        )

        return VStack(alignment: .leading, spacing: 16) {
            Text("取款与退休生活费支取试算（原书第 11 章第 246~247 页）")
                .font(.headline)

            HStack(spacing: 20) {
                HStack {
                    Text("拟支取资金 (\(eval.baseCurrency.symbol))：")
                        .font(.callout)
                    TextField("提款金额", value: $withdrawalInput, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)
                }
                Text("原书准则：优先从「现金」部分提款，远离股票/长债/黄金，直至现金触及 \(Int(round(eval.lowerBand * 100)))% 下限带再一次性全局补回 4×25%。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }

            simulationResultTable(result: result, currency: eval.baseCurrency)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func simulationResultTable(result: CashFlowSimulationResult, currency: CurrencyCode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: result.triggeredGlobalRebalance ? "arrow.triangle.2.circlepath.circle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(result.triggeredGlobalRebalance ? .orange : .green)
                Text(result.summaryExplanation)
                    .font(.callout)
                Spacer()
                Text("操作后总资产：\(currency.format(result.newTotalValue))")
                    .font(.callout.monospacedDigit().weight(.semibold))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))

            ForEach(result.steps) { step in
                HStack {
                    Label(step.category.title, systemImage: step.category.systemIconName)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Quad25Theme.color(for: step.category))
                        .frame(width: 115, alignment: .leading)

                    Text("当前 \(currency.format(step.beforeValue)) (\(String(format: "%.1f%%", step.beforeWeight * 100)))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 210, alignment: .leading)

                    let sign = step.deltaAmount >= 0 ? "+" : ""
                    Text(abs(step.deltaAmount) < 0.01 ? "不变" : "\(sign)\(currency.format(step.deltaAmount))")
                        .font(.callout.monospacedDigit().weight(.bold))
                        .foregroundStyle(abs(step.deltaAmount) < 0.01 ? Color.secondary : (step.deltaAmount > 0 ? Color.blue : Color.orange))
                        .frame(width: 160, alignment: .trailing)

                    Spacer()

                    Text("操作后 \(currency.format(step.afterValue)) (\(String(format: "%.2f%%", step.afterWeight * 100)))")
                        .font(.callout.monospacedDigit().weight(.medium))
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func tradeBadge(direction: TradeDirection) -> some View {
        let color: Color = {
            switch direction {
            case .buy: return .blue
            case .sell: return .orange
            case .hold: return .secondary
            }
        }()
        return Text(direction.title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.15)))
            .foregroundStyle(color)
    }
}
