import SwiftUI
import Quad25Core

// MARK: - 板块 3：第 11 章调整带防火墙指令单与新资金/提款实操推演舱

struct RebalanceAndChapter11ToolsView: View {
    let coordinator: AppCoordinator
    @Environment(\.colorScheme) private var scheme

    enum ToolSubTab: String, CaseIterable, Identifiable {
        case rebalanceSheet = "再平衡指令单"
        case newCapital = "新资金补仓推演"
        case withdrawal = "退休/现金提款推演"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .rebalanceSheet: return "arrow.triangle.2.circlepath"
            case .newCapital: return "plus.circle.fill"
            case .withdrawal: return "banknote.fill"
            }
        }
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
                // 顶部标题与胶囊切换器
                GlassCard(cornerRadius: 22, padding: 22) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("第 11 章：防火墙调整带与现金流推演中心")
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                Text("精确复刻原书 35%/15% 与 30%/20% 调整带防火墙、应税账户节税重置、滞后资产补仓与现金池提款算法")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            GlassPillPicker(
                                options: ToolSubTab.allCases,
                                selection: $activeSubTab,
                                titleForOption: { $0.rawValue },
                                iconForOption: { $0.icon }
                            )
                        }

                        Divider()
                            .opacity(0.4)

                        // 调整带方案与执行方式实时切换栏
                        bandPolicyControlRow(vm: vm)
                    }
                }

                switch activeSubTab {
                case .rebalanceSheet:
                    rebalanceInstructionStage(vm: vm, eval: eval)
                case .newCapital:
                    newCapitalSimulatorStage(eval: eval)
                case .withdrawal:
                    withdrawalSimulatorStage(eval: eval)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
    }

    // MARK: - 防火墙策略胶囊控制条

    private func bandPolicyControlRow(vm: PortfolioViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("防火墙调整带方案")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)

                    GlassPillPicker(
                        options: RebalanceBandPreset.allCases,
                        selection: Binding(
                            get: { vm.settings.bandPreset },
                            set: { newVal in vm.updateSettings { $0.bandPreset = newVal } }
                        ),
                        titleForOption: { preset in
                            switch preset {
                            case .standard35_15: return "标准 35% / 15%"
                            case .tight30_20: return "收紧 30% / 20%"
                            case .custom: return "自定义阈值"
                            }
                        }
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("调仓执行策略")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)

                    GlassPillPicker(
                        options: RebalanceExecutionStyle.allCases,
                        selection: Binding(
                            get: { vm.settings.rebalanceStyle },
                            set: { newVal in vm.updateSettings { $0.rebalanceStyle = newVal } }
                        ),
                        titleForOption: { style in
                            switch style {
                            case .fullResetTo25: return "标准全量归位 25%"
                            case .taxEfficientThresholdOnly: return "应税账户节税法"
                            }
                        }
                    )
                }

                Spacer()
            }

            if vm.settings.bandPreset == .custom {
                HStack(spacing: 28) {
                    HStack(spacing: 10) {
                        Text("下限触发线 \(Int(round(vm.settings.effectiveLowerBand * 100)))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Slider(
                            value: Binding(
                                get: { vm.settings.customLowerBand },
                                set: { v in vm.updateSettings { $0.customLowerBand = v } }
                            ),
                            in: 0.10...0.23,
                            step: 0.01
                        )
                        .frame(width: 160)
                    }

                    HStack(spacing: 10) {
                        Text("上限触发线 \(Int(round(vm.settings.effectiveUpperBand * 100)))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Slider(
                            value: Binding(
                                get: { vm.settings.customUpperBand },
                                set: { v in vm.updateSettings { $0.customUpperBand = v } }
                            ),
                            in: 0.27...0.45,
                            step: 0.01
                        )
                        .frame(width: 160)
                    }
                }
                .padding(.top, 4)
            }

            HStack(spacing: 6) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Quad25Theme.brandAccent)
                Text("\(vm.settings.bandPreset.descriptionText) \(vm.settings.rebalanceStyle.subtitle)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 子面板 1：可视化前后对比再平衡指令单

    private func rebalanceInstructionStage(vm: PortfolioViewModel, eval: PortfolioEvaluation) -> some View {
        let statusColor = Quad25Theme.firewallColor(for: eval.overallStatus, scheme: scheme)
        let breached = (eval.overallStatus == .rebalanceRequired)

        return GlassCard(cornerRadius: 22, padding: 24, accentTint: statusColor) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(statusColor.opacity(0.16))
                            .frame(width: 46, height: 46)
                        Image(systemName: breached ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(statusColor)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(
                            breached
                                ? "已触及调整带防火墙：请机械执行以下「高卖低买」再平衡指令"
                                : "防火墙稳固：四象限均在 \(Int(round(eval.lowerBand * 100)))% — \(Int(round(eval.upperBand * 100)))% 安全走廊内，当前无需调仓"
                        )
                        .font(.system(size: 16, weight: .bold, design: .rounded))

                        Text(
                            breached
                                ? "原书第 11 章：哪怕仅有一类资产突破临界线，也应果断兑现强势资产浮盈并补入低估滞后项。"
                                : "原书第 4、11 章：切勿在未触线时手痒微调，耐心让强势资产奔跑可显著减少换手摩擦与税负（下方列出若此时强制归位 25% 的参考差额）。"
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        coordinator.selectedTab = .aiAdvisor
                        vm.startAIAnalysis(question: AIAnalysisTopic.rebalanceExecutionPlan.defaultPromptQuestion)
                    } label: {
                        Label("请本地 AI 生成分步执行方案", systemImage: "sparkles")
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isProminent: true))
                    .disabled(eval.totalValue <= 0)
                }

                if eval.totalValue > 0 {
                    VStack(spacing: 10) {
                        ForEach(eval.rebalanceTrades) { trade in
                            rebalanceTradeCard(trade: trade, currency: eval.baseCurrency)
                        }
                    }
                } else {
                    Text("请先在「四象限总览」或「资产配置」中添加持仓标的。")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 12)
                }
            }
        }
    }

    private func rebalanceTradeCard(trade: RebalanceTradeInstruction, currency: CurrencyCode) -> some View {
        let accent = Quad25Theme.color(for: trade.category, scheme: scheme)
        let dirColor: Color = {
            switch trade.direction {
            case .buy: return Quad25Theme.brandAccent
            case .sell: return Color.orange
            case .hold: return Color.secondary
            }
        }()

        return HStack(spacing: 16) {
            // 1. 象限徽标
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Quad25Theme.gradient(for: trade.category, scheme: scheme))
                        .frame(width: 34, height: 34)
                    Image(systemName: trade.category.systemIconName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Text(trade.category.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .frame(width: 120, alignment: .leading)

            // 2. 前 → 后双轨对比进度条
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(String(format: "%.2f%%", trade.beforeWeight * 100))
                        .foregroundStyle(.secondary)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(dirColor)
                    Text(String(format: "%.2f%%", trade.afterWeight * 100))
                        .foregroundStyle(Color.primary)
                        .fontWeight(.bold)
                }
                .font(.system(size: 12, design: .rounded))
                .monospacedDigit()

                GeometryReader { geo in
                    let w = geo.size.width
                    let maxScale = 0.50
                    let beforeW = w * min(1, max(0.02, trade.beforeWeight / maxScale))
                    let afterW = w * min(1, max(0.02, trade.afterWeight / maxScale))

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.07))
                            .frame(height: 6)
                        Capsule()
                            .fill(accent.opacity(0.28))
                            .frame(width: beforeW, height: 6)
                        Capsule()
                            .fill(accent)
                            .frame(width: afterW, height: 3.5)
                        // 25% 中心线
                        Rectangle()
                            .fill(Color.primary.opacity(0.45))
                            .frame(width: 1.5, height: 10)
                            .offset(x: w * 0.5)
                    }
                }
                .frame(height: 10)
            }
            .frame(width: 180)

            // 3. 买卖方向徽标
            Text(trade.direction.title)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(dirColor.opacity(0.15)))
                .foregroundStyle(dirColor)
                .frame(width: 92, alignment: .center)

            // 4. 精确操作金额
            Text(trade.direction == .hold ? "—" : currency.format(trade.amount))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(dirColor)
                .frame(width: 138, alignment: .trailing)

            // 5. 原书规则说明
            Text(trade.reason)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.025))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.045), lineWidth: 0.8)
                )
        )
    }

    // MARK: - 子面板 2：新资金定投 / 补仓推演

    private func newCapitalSimulatorStage(eval: PortfolioEvaluation) -> some View {
        let result = PermanentPortfolioCalculator.simulateNewCapital(
            evaluation: eval,
            contributionAmount: contributionInput,
            method: contributionMethod
        )

        return GlassCard(cornerRadius: 22, padding: 24) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("向永久投资组合注入新资金（原书第 11 章第 247 页）")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        Text(contributionMethod.bookReference)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlassPillPicker(
                        options: NewCapitalMethod.allCases,
                        selection: $contributionMethod,
                        titleForOption: { method in
                            switch method {
                            case .laggingAssetPriority: return "优先补足滞后资产"
                            case .browneCashPool: return "布朗现金池缓冲法"
                            }
                        }
                    )
                }

                // 金额输入与快捷筹码按钮
                HStack(spacing: 12) {
                    Text("拟投入新资金 (\(eval.baseCurrency.symbol))")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    TextField("金额", value: $contributionInput, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .frame(width: 150)

                    ForEach([10_000.0, 20_000.0, 50_000.0, 100_000.0], id: \.self) { chip in
                        Button("+\(eval.baseCurrency.format(chip, maximumFractionDigits: 0))") {
                            contributionInput = chip
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(
                            tint: abs(contributionInput - chip) < 1 ? Quad25Theme.brandAccent : nil,
                            isCompact: true
                        ))
                    }

                    Spacer()
                }

                cashFlowSimulationCards(result: result, currency: eval.baseCurrency)
            }
        }
    }

    // MARK: - 子面板 3：退休 / 日常现金池提款推演

    private func withdrawalSimulatorStage(eval: PortfolioEvaluation) -> some View {
        let result = PermanentPortfolioCalculator.simulateWithdrawal(
            evaluation: eval,
            withdrawalAmount: withdrawalInput
        )

        return GlassCard(cornerRadius: 22, padding: 24) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("日常支取与退休提款推演（原书第 11 章第 246~247 页）")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Text("原书铁律：始终优先从「现金」象限提款，绝不在市场回调时被迫贱卖股票、长债或黄金；仅当现金占比跌破 \(Int(round(eval.lowerBand * 100)))% 下限防火墙时，才一次性全局再平衡回 4×25%。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    Text("拟提取金额 (\(eval.baseCurrency.symbol))")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)

                    TextField("提款金额", value: $withdrawalInput, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .frame(width: 150)

                    ForEach([5_000.0, 15_000.0, 30_000.0, 80_000.0], id: \.self) { chip in
                        Button(eval.baseCurrency.format(chip, maximumFractionDigits: 0)) {
                            withdrawalInput = chip
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(
                            tint: abs(withdrawalInput - chip) < 1 ? Color.orange : nil,
                            isCompact: true
                        ))
                    }

                    Spacer()
                }

                cashFlowSimulationCards(result: result, currency: eval.baseCurrency)
            }
        }
    }

    private func cashFlowSimulationCards(result: CashFlowSimulationResult, currency: CurrencyCode) -> some View {
        let bannerTint = result.triggeredGlobalRebalance ? Color.orange : Color.green

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: result.triggeredGlobalRebalance ? "arrow.triangle.2.circlepath.circle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(bannerTint)
                Text(result.summaryExplanation)
                    .font(.system(size: 12.5, weight: .medium))
                Spacer()
                Text("操作后总净值：\(currency.format(result.newTotalValue))")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(bannerTint.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(bannerTint.opacity(0.28), lineWidth: 0.9)
                    )
            )

            VStack(spacing: 8) {
                ForEach(result.steps) { step in
                    let accent = Quad25Theme.color(for: step.category, scheme: scheme)
                    let sign = step.deltaAmount >= 0 ? "+" : ""
                    let deltaColor: Color = abs(step.deltaAmount) < 0.01
                        ? Color.secondary
                        : (step.deltaAmount > 0 ? Quad25Theme.brandAccent : Color.orange)

                    HStack(spacing: 14) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(accent)
                                .frame(width: 8, height: 8)
                            Text(step.category.title)
                                .font(.system(size: 13.5, weight: .bold))
                        }
                        .frame(width: 110, alignment: .leading)

                        Text("当前 \(currency.format(step.beforeValue, maximumFractionDigits: 0)) (\(String(format: "%.1f%%", step.beforeWeight * 100)))")
                            .font(.system(size: 12, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 200, alignment: .leading)

                        Text(abs(step.deltaAmount) < 0.01 ? "按兵不动" : "\(sign)\(currency.format(step.deltaAmount))")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(deltaColor)
                            .frame(width: 155, alignment: .trailing)

                        Spacer()

                        HStack(spacing: 8) {
                            Text("操作后")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Text("\(currency.format(step.afterValue, maximumFractionDigits: 0))")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                            Text(String(format: "%.2f%%", step.afterWeight * 100))
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(accent.opacity(0.15)))
                                .foregroundStyle(accent)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(scheme == .dark ? Color.white.opacity(0.038) : Color.black.opacity(0.025))
                    )
                }
            }
        }
    }
}
