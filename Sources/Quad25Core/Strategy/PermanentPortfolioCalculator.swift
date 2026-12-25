import Foundation

/// 单个象限相对于调整带的健康状态
public enum BandHealthStatus: String, Codable, Equatable, Sendable {
    case normal
    case approachingLower
    case approachingUpper
    case breachedLower
    case breachedUpper

    public var isBreached: Bool {
        self == .breachedLower || self == .breachedUpper
    }

    public var isApproaching: Bool {
        self == .approachingLower || self == .approachingUpper
    }

    public var label: String {
        switch self {
        case .normal: return "安全区间"
        case .approachingLower: return "接近下限带"
        case .approachingUpper: return "接近上限带"
        case .breachedLower: return "跌破下限 · 需补仓"
        case .breachedUpper: return "突破上限 · 需止盈"
        }
    }
}

/// 整体组合防火墙状态
public enum PortfolioFirewallStatus: String, Codable, Equatable, Sendable {
    case empty
    case healthy
    case approachingBand
    case rebalanceRequired

    public var title: String {
        switch self {
        case .empty: return "待建仓配置"
        case .healthy: return "防火墙稳固 · 放任不管"
        case .approachingBand: return "接近调整带 · 保持关注"
        case .rebalanceRequired: return "触及调整带 · 需执行再平衡"
        }
    }

    public var menuBarShortText: String {
        switch self {
        case .empty: return "待配置"
        case .healthy: return "平衡"
        case .approachingBand: return "临近阈值"
        case .rebalanceRequired: return "需调仓"
        }
    }
}

/// 单个资产象限评估明细
public struct CategoryAllocationSummary: Identifiable, Equatable, Sendable {
    public var id: String { category.id }
    public let category: AssetCategory
    public let currentValue: Double
    public let currentWeight: Double
    public let targetValue: Double
    public let targetWeight: Double
    public let bandStatus: BandHealthStatus
    public let holdingCount: Int

    /// 距离 25% 目标权重的偏差（例如 +0.08 表示高出 8 个百分点）
    public var weightDeviation: Double {
        currentWeight - targetWeight
    }

    /// 回归 25% 所需买卖金额（正数为买入，负数为卖出）
    public var deltaToTargetValue: Double {
        targetValue - currentValue
    }
}

/// 调仓交易指令
public enum TradeDirection: String, Codable, Equatable, Sendable {
    case buy
    case sell
    case hold

    public var title: String {
        switch self {
        case .buy: return "买入补齐"
        case .sell: return "卖出止盈"
        case .hold: return "按兵不动"
        }
    }
}

public struct RebalanceTradeInstruction: Identifiable, Equatable, Sendable {
    public var id: String { category.id }
    public let category: AssetCategory
    public let direction: TradeDirection
    public let amount: Double
    public let beforeValue: Double
    public let afterValue: Double
    public let beforeWeight: Double
    public let afterWeight: Double
    public let reason: String
}

/// 机构分散度条目（第14章机构多元化）
public struct InstitutionConcentration: Identifiable, Equatable, Sendable {
    public var id: String { institutionName }
    public let institutionName: String
    public let value: Double
    public let weight: Double
}

/// 组合全局策略评估快照
public struct PortfolioEvaluation: Equatable, Sendable {
    public let baseCurrency: CurrencyCode
    public let totalValue: Double
    public let lowerBand: Double
    public let upperBand: Double
    public let rebalanceStyle: RebalanceExecutionStyle
    public let allocations: [CategoryAllocationSummary]
    public let overallStatus: PortfolioFirewallStatus
    public let rebalanceTrades: [RebalanceTradeInstruction]
    public let institutions: [InstitutionConcentration]
    public let complianceWarnings: [String]

    public var breachedCategories: [CategoryAllocationSummary] {
        allocations.filter { $0.bandStatus.isBreached }
    }

    public var approachingCategories: [CategoryAllocationSummary] {
        allocations.filter { $0.bandStatus.isApproaching }
    }

    public var laggingCategory: CategoryAllocationSummary? {
        guard totalValue > 0 else { return nil }
        return allocations.min(by: { $0.currentWeight < $1.currentWeight })
    }

    public var leadingCategory: CategoryAllocationSummary? {
        guard totalValue > 0 else { return nil }
        return allocations.max(by: { $0.currentWeight < $1.currentWeight })
    }

    /// 最大绝对偏离百分点
    public var maxAbsoluteDeviation: Double {
        allocations.map { abs($0.weightDeviation) }.max() ?? 0
    }
}

/// 第11章新资金注入策略模式（第247页）
public enum NewCapitalMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case laggingAssetPriority
    case browneCashPool

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .laggingAssetPriority:
            return "滞后资产补齐法（优先补现金至25%，再买表现最差资产）"
        case .browneCashPool:
            return "布朗现金池法（先全部存入现金，满35%再全局调仓）"
        }
    }

    public var bookReference: String {
        switch self {
        case .laggingAssetPriority:
            return "原书第11章替代优选法：无需卖出盈利资产即可逢低买入便宜的滞后资产，省去资本利得税与双边交易费。"
        case .browneCashPool:
            return "原书第11章哈利·布朗标准法：新资金全部归入现金池，避免小额频繁买入ETF产生高比例佣金，直到现金触及上限带再一次性重置。"
        }
    }
}

/// 资金流入/流出试算结果
public struct CashFlowCategoryStep: Identifiable, Equatable, Sendable {
    public var id: String { category.id }
    public let category: AssetCategory
    public let beforeValue: Double
    public let beforeWeight: Double
    public let deltaAmount: Double
    public let afterValue: Double
    public let afterWeight: Double
}

public struct CashFlowSimulationResult: Equatable, Sendable {
    public let isWithdrawal: Bool
    public let cashFlowAmount: Double
    public let newTotalValue: Double
    public let triggeredGlobalRebalance: Bool
    public let steps: [CashFlowCategoryStep]
    public let summaryExplanation: String
}

/// 哈利·布朗永久投资组合核心计算器（100% 确定性数学引擎）
public enum PermanentPortfolioCalculator {

    /// 评估当前持仓组合的 4×25% 占比、防火墙状态、调仓指令与合规提示
    public static func evaluate(
        holdings: [HoldingItem],
        settings: AppSettings,
        rates: ExchangeRateTable
    ) -> PortfolioEvaluation {
        let baseCurrency = settings.baseCurrency
        let lowerBand = settings.effectiveLowerBand
        let upperBand = settings.effectiveUpperBand
        let margin = settings.approachingMargin

        var sums: [AssetCategory: Double] = [:]
        var counts: [AssetCategory: Int] = [:]
        for category in AssetCategory.allCases {
            sums[category] = 0
            counts[category] = 0
        }

        var institutionSums: [String: Double] = [:]
        for item in holdings {
            let val = item.marketValue(in: baseCurrency, rates: rates)
            sums[item.category, default: 0] += val
            if val > 0 {
                counts[item.category, default: 0] += 1
                let instKey = item.institution.isEmpty ? "未标注机构/本地" : item.institution
                institutionSums[instKey, default: 0] += val
            }
        }

        let totalValue = AssetCategory.allCases.reduce(0.0) { $0 + (sums[$1] ?? 0) }
        let targetPerCategory = totalValue * AssetCategory.targetWeight

        let allocations: [CategoryAllocationSummary] = AssetCategory.allCases.map { category in
            let val = sums[category] ?? 0
            let weight = totalValue > 0 ? (val / totalValue) : 0
            let status: BandHealthStatus
            if totalValue <= 0 {
                status = .normal
            } else if weight >= upperBand - 1e-9 {
                status = .breachedUpper
            } else if weight <= lowerBand + 1e-9 {
                status = .breachedLower
            } else if weight >= (upperBand - margin) {
                status = .approachingUpper
            } else if weight <= (lowerBand + margin) {
                status = .approachingLower
            } else {
                status = .normal
            }

            return CategoryAllocationSummary(
                category: category,
                currentValue: val,
                currentWeight: weight,
                targetValue: targetPerCategory,
                targetWeight: AssetCategory.targetWeight,
                bandStatus: status,
                holdingCount: counts[category] ?? 0
            )
        }

        let overallStatus: PortfolioFirewallStatus
        if totalValue <= 0 {
            overallStatus = .empty
        } else if allocations.contains(where: { $0.bandStatus.isBreached }) {
            overallStatus = .rebalanceRequired
        } else if allocations.contains(where: { $0.bandStatus.isApproaching }) {
            overallStatus = .approachingBand
        } else {
            overallStatus = .healthy
        }

        let trades = computeRebalanceTrades(
            allocations: allocations,
            totalValue: totalValue,
            upperBand: upperBand,
            lowerBand: lowerBand,
            style: settings.rebalanceStyle,
            overallStatus: overallStatus
        )

        let institutions: [InstitutionConcentration] = institutionSums
            .map { key, val in
                InstitutionConcentration(
                    institutionName: key,
                    value: val,
                    weight: totalValue > 0 ? (val / totalValue) : 0
                )
            }
            .sorted(by: { $0.value > $1.value })

        let warnings = detectComplianceWarnings(
            holdings: holdings,
            allocations: allocations,
            institutions: institutions,
            totalValue: totalValue,
            baseCurrency: baseCurrency,
            rates: rates
        )

        return PortfolioEvaluation(
            baseCurrency: baseCurrency,
            totalValue: totalValue,
            lowerBand: lowerBand,
            upperBand: upperBand,
            rebalanceStyle: settings.rebalanceStyle,
            allocations: allocations,
            overallStatus: overallStatus,
            rebalanceTrades: trades,
            institutions: institutions,
            complianceWarnings: warnings
        )
    }

    /// 计算再平衡交易指令（支持标准全量重置 & 第11章第250页应税账户节税法）
    private static func computeRebalanceTrades(
        allocations: [CategoryAllocationSummary],
        totalValue: Double,
        upperBand: Double,
        lowerBand: Double,
        style: RebalanceExecutionStyle,
        overallStatus: PortfolioFirewallStatus
    ) -> [RebalanceTradeInstruction] {
        guard totalValue > 0 else { return [] }
        let target = totalValue * 0.25

        // 检查是否适用第11章第250页“应税账户节税法”：
        // 仅当由上限突破触发（且没有任何资产跌破下限需强制兜底至25%），同时存在另一类 >25% 但 <upperBand 的未触线超配资产时生效
        let hasUpperBreach = allocations.contains(where: { $0.currentWeight >= upperBand - 1e-9 })
        let hasLowerBreach = allocations.contains(where: { $0.currentWeight <= lowerBand + 1e-9 })

        if style == .taxEfficientThresholdOnly && hasUpperBreach && !hasLowerBreach {
            // 仅卖出 >= upperBand 的资产至 25%，不动 (25%, upperBand) 之间的资产
            var proceedsToDeploy = 0.0
            var afterValues: [AssetCategory: Double] = [:]

            for item in allocations {
                if item.currentWeight >= upperBand - 1e-9 {
                    let sellAmount = max(0, item.currentValue - target)
                    proceedsToDeploy += sellAmount
                    afterValues[item.category] = target
                } else {
                    afterValues[item.category] = item.currentValue
                }
            }

            let underweightItems = allocations.filter { $0.currentValue < target - 1e-6 }
            let totalDeficit = underweightItems.reduce(0.0) { $0 + (target - $1.currentValue) }

            if totalDeficit > 0 && proceedsToDeploy > 0 {
                for item in underweightItems {
                    let share = (target - item.currentValue) / totalDeficit
                    let buyAmount = proceedsToDeploy * share
                    afterValues[item.category] = item.currentValue + buyAmount
                }
            }

            return allocations.map { item in
                let newVal = afterValues[item.category] ?? item.currentValue
                let diff = newVal - item.currentValue
                let direction: TradeDirection
                let reason: String
                if abs(diff) < 0.01 {
                    direction = .hold
                    if item.currentValue > target {
                        reason = "高于25%但未触及\(Int(round(upperBand * 100)))%上限，节税模式下暂不卖出以省税费"
                    } else {
                        reason = "保持现有配置不变"
                    }
                } else if diff > 0 {
                    direction = .buy
                    reason = "承接超配资产止盈资金，逢低增持滞后资产"
                } else {
                    direction = .sell
                    reason = "已突破\(Int(round(upperBand * 100)))%调整带上限，卖出超配部分回归25%防火墙"
                }
                return RebalanceTradeInstruction(
                    category: item.category,
                    direction: direction,
                    amount: abs(diff),
                    beforeValue: item.currentValue,
                    afterValue: newVal,
                    beforeWeight: item.currentWeight,
                    afterWeight: newVal / totalValue,
                    reason: reason
                )
            }
        }

        // 默认全量重置法：四类全部回到 25%
        return allocations.map { item in
            let diff = target - item.currentValue
            let direction: TradeDirection
            let reason: String
            if abs(diff) < 0.01 {
                direction = .hold
                reason = "当前正好处于 25% 目标配比"
            } else if diff > 0 {
                direction = .buy
                reason = overallStatus == .rebalanceRequired
                    ? "用高收益资产盈利补仓低位滞后资产，回归 25%"
                    : "若强制重置至 25%，需补入差额（当前未触线建议观望）"
            } else {
                direction = .sell
                reason = overallStatus == .rebalanceRequired
                    ? "锁定高涨资产利润并压降风险敞口，回归 25%"
                    : "若强制重置至 25%，需减持差额（当前未触线建议观望）"
            }
            return RebalanceTradeInstruction(
                category: item.category,
                direction: direction,
                amount: abs(diff),
                beforeValue: item.currentValue,
                afterValue: target,
                beforeWeight: item.currentWeight,
                afterWeight: 0.25,
                reason: reason
            )
        }
    }

    /// 第11章新资金注入试算（第247页两种正统方法）
    public static func simulateNewCapital(
        evaluation: PortfolioEvaluation,
        contributionAmount: Double,
        method: NewCapitalMethod
    ) -> CashFlowSimulationResult {
        let addAmount = max(0, contributionAmount)
        let oldTotal = evaluation.totalValue
        let newTotal = oldTotal + addAmount

        guard newTotal > 0 else {
            return CashFlowSimulationResult(
                isWithdrawal: false,
                cashFlowAmount: 0,
                newTotalValue: 0,
                triggeredGlobalRebalance: false,
                steps: [],
                summaryExplanation: "请输入大于 0 的投入金额。"
            )
        }

        // 若原本为空仓，直接按 4 × 25% 建仓（呼应第10章“全部购买，不要择时等待”）
        if oldTotal <= 0 {
            let quarter = newTotal * 0.25
            let steps = AssetCategory.allCases.map { cat in
                CashFlowCategoryStep(
                    category: cat,
                    beforeValue: 0,
                    beforeWeight: 0,
                    deltaAmount: quarter,
                    afterValue: quarter,
                    afterWeight: 0.25
                )
            }
            return CashFlowSimulationResult(
                isWithdrawal: false,
                cashFlowAmount: addAmount,
                newTotalValue: newTotal,
                triggeredGlobalRebalance: false,
                steps: steps,
                summaryExplanation: "原书第10章建议首次建仓直接按 4×25% 一次性买入全部四类资产，立即建立完整全天候保护，不做分批择时。"
            )
        }

        var currentMap: [AssetCategory: Double] = [:]
        for item in evaluation.allocations {
            currentMap[item.category] = item.currentValue
        }

        switch method {
        case .browneCashPool:
            let tentativeCash = (currentMap[.cash] ?? 0) + addAmount
            let tentativeCashWeight = tentativeCash / newTotal

            if tentativeCashWeight >= evaluation.upperBand - 1e-9 {
                let target = newTotal * 0.25
                let steps = AssetCategory.allCases.map { cat in
                    let before = currentMap[cat] ?? 0
                    return CashFlowCategoryStep(
                        category: cat,
                        beforeValue: before,
                        beforeWeight: before / oldTotal,
                        deltaAmount: target - before,
                        afterValue: target,
                        afterWeight: 0.25
                    )
                }
                return CashFlowSimulationResult(
                    isWithdrawal: false,
                    cashFlowAmount: addAmount,
                    newTotalValue: newTotal,
                    triggeredGlobalRebalance: true,
                    steps: steps,
                    summaryExplanation: String(
                        format: "新资金先归入现金后，现金占比将升至 %.1f%%（触及 %.0f%% 上限带），立即触发一次全局再平衡，将四类资产统一重置至新总资产的 25%%。",
                        tentativeCashWeight * 100,
                        evaluation.upperBand * 100
                    )
                )
            } else {
                let steps = AssetCategory.allCases.map { cat in
                    let before = currentMap[cat] ?? 0
                    let delta = (cat == .cash) ? addAmount : 0
                    let after = before + delta
                    return CashFlowCategoryStep(
                        category: cat,
                        beforeValue: before,
                        beforeWeight: before / oldTotal,
                        deltaAmount: delta,
                        afterValue: after,
                        afterWeight: after / newTotal
                    )
                }
                return CashFlowSimulationResult(
                    isWithdrawal: false,
                    cashFlowAmount: addAmount,
                    newTotalValue: newTotal,
                    triggeredGlobalRebalance: false,
                    steps: steps,
                    summaryExplanation: String(
                        format: "按布朗现金池法，新资金先全部存入「现金」储备（存入后现金占比 %.1f%%，未达 %.0f%% 上限），暂不交易其他资产以节省佣金。",
                        tentativeCashWeight * 100,
                        evaluation.upperBand * 100
                    )
                )
            }

        case .laggingAssetPriority:
            let target = newTotal * 0.25
            var remaining = addAmount
            var additions: [AssetCategory: Double] = [.stocks: 0, .bonds: 0, .cash: 0, .gold: 0]

            // 第1步：先把现金补到新总值的 25%（若当前现金不足 25%）
            let cashBefore = currentMap[.cash] ?? 0
            if cashBefore < target && remaining > 0 {
                let toCash = min(remaining, target - cashBefore)
                additions[.cash] = toCash
                remaining -= toCash
            }

            // 第2步：其余三类按当前市值升序（表现最差/占比最低优先），依次补向 25%
            let nonCashSorted: [AssetCategory] = [.stocks, .bonds, .gold].sorted {
                (currentMap[$0] ?? 0) < (currentMap[$1] ?? 0)
            }

            for cat in nonCashSorted where remaining > 1e-9 {
                let before = currentMap[cat] ?? 0
                if before < target {
                    let alloc = min(remaining, target - before)
                    additions[cat, default: 0] += alloc
                    remaining -= alloc
                }
            }

            // 浮点兜底（数学上不会有剩余，除非精度误差）
            if remaining > 1e-6 {
                let quarterRem = remaining / 4.0
                for cat in AssetCategory.allCases {
                    additions[cat, default: 0] += quarterRem
                }
            }

            let steps = AssetCategory.allCases.map { cat in
                let before = currentMap[cat] ?? 0
                let delta = additions[cat] ?? 0
                let after = before + delta
                return CashFlowCategoryStep(
                    category: cat,
                    beforeValue: before,
                    beforeWeight: before / oldTotal,
                    deltaAmount: delta,
                    afterValue: after,
                    afterWeight: after / newTotal
                )
            }

            let boughtNames = steps
                .filter { $0.deltaAmount > 0.01 }
                .map { "\($0.category.title)" }
                .joined(separator: "、")

            return CashFlowSimulationResult(
                isWithdrawal: false,
                cashFlowAmount: addAmount,
                newTotalValue: newTotal,
                triggeredGlobalRebalance: false,
                steps: steps,
                summaryExplanation: "按第11章滞后资产优先补齐法，新资金依次补入「\(boughtNames)」，在不卖出任何存量资产（零利得税）的前提下逢低拉平组合配比。"
            )
        }
    }

    /// 第11章取款与退休支取试算（第246~247页）
    public static func simulateWithdrawal(
        evaluation: PortfolioEvaluation,
        withdrawalAmount: Double
    ) -> CashFlowSimulationResult {
        let oldTotal = evaluation.totalValue
        let withdraw = min(oldTotal, max(0, withdrawalAmount))
        let newTotal = max(0, oldTotal - withdraw)

        guard oldTotal > 0, withdraw > 0 else {
            return CashFlowSimulationResult(
                isWithdrawal: true,
                cashFlowAmount: 0,
                newTotalValue: oldTotal,
                triggeredGlobalRebalance: false,
                steps: [],
                summaryExplanation: "请输入大于 0 的有效提款金额。"
            )
        }

        var currentMap: [AssetCategory: Double] = [:]
        for item in evaluation.allocations {
            currentMap[item.category] = item.currentValue
        }

        let cashBefore = currentMap[.cash] ?? 0

        if newTotal <= 1e-6 {
            let steps = AssetCategory.allCases.map { cat in
                let before = currentMap[cat] ?? 0
                return CashFlowCategoryStep(
                    category: cat,
                    beforeValue: before,
                    beforeWeight: before / oldTotal,
                    deltaAmount: -before,
                    afterValue: 0,
                    afterWeight: 0
                )
            }
            return CashFlowSimulationResult(
                isWithdrawal: true,
                cashFlowAmount: withdraw,
                newTotalValue: 0,
                triggeredGlobalRebalance: true,
                steps: steps,
                summaryExplanation: "全部资产清仓支取。"
            )
        }

        let canCoverWithCash = cashBefore >= withdraw
        let postWithdrawCashWeight = canCoverWithCash ? ((cashBefore - withdraw) / newTotal) : -1.0

        if canCoverWithCash && postWithdrawCashWeight > evaluation.lowerBand + 1e-9 {
            let steps = AssetCategory.allCases.map { cat in
                let before = currentMap[cat] ?? 0
                let delta = (cat == .cash) ? -withdraw : 0
                let after = before + delta
                return CashFlowCategoryStep(
                    category: cat,
                    beforeValue: before,
                    beforeWeight: before / oldTotal,
                    deltaAmount: delta,
                    afterValue: after,
                    afterWeight: after / newTotal
                )
            }
            return CashFlowSimulationResult(
                isWithdrawal: true,
                cashFlowAmount: withdraw,
                newTotalValue: newTotal,
                triggeredGlobalRebalance: false,
                steps: steps,
                summaryExplanation: String(
                    format: "原书第11章提款规则：直接从「现金」部分支取即可（支取后现金占比 %.1f%%，仍高于 %.0f%% 下限带），股票、长债与黄金继续无干扰复利增长。",
                    postWithdrawCashWeight * 100,
                    evaluation.lowerBand * 100
                )
            )
        } else {
            // 现金不足或提款后现金跌破下限带（如 ≤15%），触发全局再平衡至新总资产的 4×25%
            let target = newTotal * 0.25
            let steps = AssetCategory.allCases.map { cat in
                let before = currentMap[cat] ?? 0
                return CashFlowCategoryStep(
                    category: cat,
                    beforeValue: before,
                    beforeWeight: before / oldTotal,
                    deltaAmount: target - before,
                    afterValue: target,
                    afterWeight: 0.25
                )
            }
            let reasonText = canCoverWithCash
                ? String(format: "从现金支取后现金占比将降至 %.1f%%（触及 %.0f%% 下限带）", max(0, postWithdrawCashWeight * 100), evaluation.lowerBand * 100)
                : "当前现金余额不足以单独覆盖本次提款"
            return CashFlowSimulationResult(
                isWithdrawal: true,
                cashFlowAmount: withdraw,
                newTotalValue: newTotal,
                triggeredGlobalRebalance: true,
                steps: steps,
                summaryExplanation: "\(reasonText)，按原书第11章规则立即对剩余总资产执行一次 4×25% 全局再平衡，卖出领先资产以完成提款并重新补满 25% 现金缓冲池。"
            )
        }
    }

    /// 检测原书重点提醒的标的合规性与机构集中度隐患（第6-10、14章）
    private static func detectComplianceWarnings(
        holdings: [HoldingItem],
        allocations: [CategoryAllocationSummary],
        institutions: [InstitutionConcentration],
        totalValue: Double,
        baseCurrency: CurrencyCode,
        rates: ExchangeRateTable
    ) -> [String] {
        guard totalValue > 0 else { return [] }
        var warnings: [String] = []

        // 1. 缺失某一象限检查（第10章：必须同时持有全部4类资产）
        let emptyCategories = allocations.filter { $0.currentValue <= 0.01 }.map(\.category.title)
        if !emptyCategories.isEmpty {
            warnings.append("缺失核心资产象限（\(emptyCategories.joined(separator: "、"))）：原书第10章强调四类资产缺一不可，缺失任一象限都会在特定经济周期下失去保护。")
        }

        // 2. 常见违背原书准则的标的关键词预警（第7/9章：TIPS、白银、矿业股、垃圾债等）
        let bannedKeywords: [(keyword: String, message: String)] = [
            ("TIPS", "检测到可能包含 TIPS（通胀保值债券）：原书第7章与第9章多次强调切勿用 TIPS 替代长期名义国债或黄金。"),
            ("通胀保值", "检测到通胀保值债券字样：原书指出其在通缩危机时缺乏名义长债的暴涨保护力，在恶性通胀时受限于官方CPI口径。"),
            ("高收益债", "检测到高收益债/垃圾债字样：原书第7章警告垃圾债在股市崩盘时会同步大跌（如2008年跌超30%），债券部分必须零信用风险。"),
            ("垃圾债", "检测到垃圾债字样：永久组合债券部分只应追求最高信用安全性，严禁追逐高息信用风险。"),
            ("矿业", "检测到贵金属/黄金矿业股字样：原书第9章（图9-3）指出金融危机时金价上涨但黄金矿业指数曾暴跌60%以上，矿业股不能替代实物黄金/黄金ETF。"),
            ("白银", "检测到白银资产：原书第9章指出白银偏工业金属属性，危机保护力不及黄金，不可取代黄金成为首要硬资产。"),
            ("杠杆", "检测到杠杆产品字样：违反金融安全黄金法则第7条“不要使用杠杆”。")
        ]

        for item in holdings where item.marketValue(in: baseCurrency, rates: rates) > 0 {
            let combined = "\(item.name.uppercased()) \(item.symbol.uppercased()) \(item.notes.uppercased())"
            for rule in bannedKeywords where combined.contains(rule.keyword.uppercased()) {
                if !warnings.contains(rule.message) {
                    warnings.append(rule.message)
                }
            }
        }

        // 3. 机构集中度提醒（第14章：机构多元化，建议至少分置于两家机构）
        let namedInstitutions = institutions.filter { $0.institutionName != "未标注机构/本地" }
        if namedInstitutions.count == 1, let sole = namedInstitutions.first, sole.weight > 0.85 {
            warnings.append("机构集中度提示：当前 \(Int(round(sole.weight * 100)))% 资产集中于「\(sole.institutionName)」，原书第14章建议至少分散于两家独立券商/托管机构或搭配部分本地实物黄金。")
        }

        return warnings
    }
}
