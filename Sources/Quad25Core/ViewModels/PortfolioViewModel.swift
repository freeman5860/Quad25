import Foundation
import Observation

/// 快速建仓预设方案
public enum QuickPortfolioSeed: String, CaseIterable, Identifiable, Sendable {
    case chinaETFsBalanced
    case usClassicBrowne
    case bookChapter11BreachDemo

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .chinaETFsBalanced:
            return "人民币场内 ETF 标准 4×25% 模板"
        case .usClassicBrowne:
            return "美股原书经典 ETF (VTI/TLT/SHV/IAU) 模板"
        case .bookChapter11BreachDemo:
            return "原书第11章「黄金突破35%触发调仓」演示组合（含历史走势）"
        }
    }
}

/// 全局核心状态协调器（主窗口与顶部菜单栏共享同一实例）
@MainActor
@Observable
public final class PortfolioViewModel {
    public var holdings: [HoldingItem]
    public var settings: AppSettings
    public var exchangeRates: ExchangeRateTable
    public var snapshots: [PortfolioSnapshot]
    public var analysisHistory: [AIAnalysisRecord]

    // 运行时交互状态
    public var isRefreshingQuotes: Bool = false
    public var lastObservedAt: Date?
    public var statusBannerMessage: String?

    // 本地 LLM 与 AI 分析状态
    public let llmManager: LocalLLMDeploymentManager
    public var isAnalyzingWithLLM: Bool = false
    public var streamingAIResponse: String = ""
    public var activeAIModelLabel: String = ""
    public var aiErrorMessage: String?

    private let store: PortfolioPersistenceStore
    private let quoteService: MarketQuoteService
    private let aiAdvisor: PermanentPortfolioAIAdvisor
    private var observationTimerTask: Task<Void, Never>?
    private var activeAnalysisTask: Task<Void, Never>?

    public init(
        store: PortfolioPersistenceStore = PortfolioPersistenceStore(),
        quoteService: MarketQuoteService = MarketQuoteService(),
        llmManager: LocalLLMDeploymentManager? = nil
    ) {
        self.store = store
        self.quoteService = quoteService
        self.aiAdvisor = PermanentPortfolioAIAdvisor()
        self.llmManager = llmManager ?? LocalLLMDeploymentManager(baseAppSupportURL: store.baseDirectoryURL)

        let loaded = store.load()
        self.holdings = loaded.holdings
        self.settings = loaded.settings
        self.exchangeRates = loaded.exchangeRates
        self.snapshots = loaded.snapshots
        self.analysisHistory = loaded.analysisHistory
        self.lastObservedAt = loaded.snapshots.last?.timestamp

        restartObservationScheduler()
    }

    // MARK: - 实时评估计算属性

    public var evaluation: PortfolioEvaluation {
        PermanentPortfolioCalculator.evaluate(
            holdings: holdings,
            settings: settings,
            rates: exchangeRates
        )
    }

    // MARK: - 持久化辅助

    public func persist() {
        let state = PersistedPortfolioState(
            holdings: holdings,
            settings: settings,
            exchangeRates: exchangeRates,
            snapshots: snapshots,
            analysisHistory: analysisHistory
        )
        try? store.save(state)
    }

    public func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        let oldInterval = settings.observationInterval
        mutate(&settings)
        persist()
        if settings.observationInterval != oldInterval {
            restartObservationScheduler()
        }
    }

    // MARK: - 持仓增删改

    public func addHolding(_ item: HoldingItem) {
        holdings.append(item)
        recordSnapshot(note: "新增持仓：\(item.name)")
        persist()
    }

    public func updateHolding(_ item: HoldingItem) {
        guard let idx = holdings.firstIndex(where: { $0.id == item.id }) else { return }
        holdings[idx] = item
        persist()
    }

    public func deleteHolding(id: UUID) {
        holdings.removeAll { $0.id == id }
        persist()
    }

    public func clearAllHoldingsAndSnapshots() {
        holdings.removeAll()
        snapshots.removeAll()
        lastObservedAt = nil
        statusBannerMessage = "已清空持仓与历史观测快照，可开始录入您的真实永久投资组合。"
        persist()
    }

    /// 第10/11章：记录股息/利息直接归入现金配置（避免 DRIP 红利自动再投资）
    public func recordDividendSweepToCash(amount: Double, currency: CurrencyCode, sourceDescription: String) {
        guard amount > 0 else { return }
        if let idx = holdings.firstIndex(where: { $0.category == .cash && $0.valuationMode == .manualAmount && $0.currency == currency }) {
            holdings[idx].manualBalance += amount
            let dateStr = Self.shortDateString(Date())
            let appendNote = "[\(dateStr)] 归集分红/利息 +\(currency.format(amount))（\(sourceDescription)）"
            holdings[idx].notes = holdings[idx].notes.isEmpty ? appendNote : "\(holdings[idx].notes)\n\(appendNote)"
        } else {
            let cashItem = HoldingItem(
                name: "分红与现金储备池 (\(currency.rawValue))",
                category: .cash,
                valuationMode: .manualAmount,
                currency: currency,
                manualBalance: amount,
                institution: "现金储备账户",
                autoRefreshQuote: false,
                notes: "归集自：\(sourceDescription)（遵循原书关闭红利自动再投资原则）"
            )
            holdings.append(cashItem)
        }
        recordSnapshot(note: "分红归集至现金：\(currency.format(amount))")
        statusBannerMessage = "已将 \(currency.format(amount)) 分红/利息归入「现金」象限，积攒为后续调仓干粉。"
        persist()
    }

    /// 记录年度检查打卡（原书提倡一年检查一次即可）
    public func markAnnualReviewCompleted() {
        settings.lastAnnualReviewDate = Date()
        recordSnapshot(note: "完成年度定期组合检视")
        statusBannerMessage = "已记录本次定期组合检视快照。"
        persist()
    }

    // MARK: - 快速预设模板

    public func applyQuickSeed(_ seed: QuickPortfolioSeed) {
        switch seed {
        case .chinaETFsBalanced:
            settings.baseCurrency = .cny
            settings.bandPreset = .standard35_15
            holdings = [
                HoldingItem(name: "华泰柏瑞沪深300 ETF", category: .stocks, valuationMode: .marketQuote, currency: .cny, symbol: "sh510300", quantity: 6200, latestUnitPrice: 4.03, costBasisPerUnit: 3.95, institution: "招商证券"),
                HoldingItem(name: "鹏扬中债-30年期国债 ETF", category: .bonds, valuationMode: .marketQuote, currency: .cny, symbol: "sh511090", quantity: 215, latestUnitPrice: 116.20, costBasisPerUnit: 112.00, institution: "招商证券"),
                HoldingItem(name: "国债逆回购与货币现金池", category: .cash, valuationMode: .manualAmount, currency: .cny, manualBalance: 25000, institution: "华泰证券", autoRefreshQuote: false, notes: "保留应急备用金与调仓干粉"),
                HoldingItem(name: "华安黄金 ETF", category: .gold, valuationMode: .marketQuote, currency: .cny, symbol: "sh518880", quantity: 4000, latestUnitPrice: 6.25, costBasisPerUnit: 5.80, institution: "华泰证券")
            ]
            snapshots.removeAll()
            recordSnapshot(note: "初始化人民币 4×25% 标准组合")
            persist()
            Task { await observeNow(isManual: true) }

        case .usClassicBrowne:
            settings.baseCurrency = .usd
            settings.bandPreset = .standard35_15
            holdings = [
                HoldingItem(name: "Vanguard Total Stock Market (VTI)", category: .stocks, valuationMode: .marketQuote, currency: .usd, symbol: "usVTI", quantity: 88, latestUnitPrice: 284.0, costBasisPerUnit: 260.0, institution: "Interactive Brokers"),
                HoldingItem(name: "iShares 20+ Year Treasury Bond (TLT)", category: .bonds, valuationMode: .marketQuote, currency: .usd, symbol: "usTLT", quantity: 275, latestUnitPrice: 91.0, costBasisPerUnit: 94.0, institution: "Interactive Brokers"),
                HoldingItem(name: "iShares Short Treasury Bond (SHV)", category: .cash, valuationMode: .marketQuote, currency: .usd, symbol: "usSHV", quantity: 227, latestUnitPrice: 110.2, costBasisPerUnit: 110.0, institution: "Charles Schwab"),
                HoldingItem(name: "iShares Gold Trust (IAU)", category: .gold, valuationMode: .marketQuote, currency: .usd, symbol: "usIAU", quantity: 490, latestUnitPrice: 51.0, costBasisPerUnit: 44.0, institution: "Charles Schwab")
            ]
            snapshots.removeAll()
            recordSnapshot(note: "初始化美股原书经典 4×25% 组合")
            persist()
            Task { await observeNow(isManual: true) }

        case .bookChapter11BreachDemo:
            // 完整复刻原书第11章表11-5（第245页）失衡调仓案例（按人民币等比放大：总值 118,300）
            settings.baseCurrency = .cny
            settings.bandPreset = .standard35_15
            holdings = [
                HoldingItem(name: "沪深300宽基指数基金", category: .stocks, valuationMode: .manualAmount, currency: .cny, manualBalance: 21500, institution: "券商账户 A", autoRefreshQuote: false, notes: "对应原书表11-5：股市回调后占比降至 18.17%"),
                HoldingItem(name: "30年期长期国债", category: .bonds, valuationMode: .manualAmount, currency: .cny, manualBalance: 29350, institution: "券商账户 A", autoRefreshQuote: false, notes: "对应原书表11-5：长债稳步上涨至 24.80%"),
                HoldingItem(name: "短期国库券与现金储备", category: .cash, valuationMode: .manualAmount, currency: .cny, manualBalance: 25650, institution: "券商账户 B", autoRefreshQuote: false, notes: "对应原书表11-5：现金含利息 21.68%"),
                HoldingItem(name: "实物黄金与黄金ETF", category: .gold, valuationMode: .manualAmount, currency: .cny, manualBalance: 41800, institution: "银行托管金库", autoRefreshQuote: false, notes: "对应原书表11-5：黄金大涨至 35.33%，正式突破 35% 调整带上限！")
            ]

            // 生成过去 6 个月的模拟演进快照，直观呈现四象限偏离过程
            let now = Date()
            let cal = Calendar.current
            let timeline: [(monthsAgo: Int, s: Double, b: Double, c: Double, g: Double, note: String)] = [
                (18, 25000, 25000, 25000, 25000, "初始 4×25% 建仓"),
                (15, 24200, 25800, 25150, 27500, "季度例行观测"),
                (12, 23600, 26900, 25300, 31200, "黄金温和走强"),
                (9,  22800, 27800, 25420, 34900, "黄金升至 31.5%"),
                (4,  22100, 28600, 25540, 38400, "接近 35% 调整带预警"),
                (0,  21500, 29350, 25650, 41800, "黄金达 35.33% 触发再平衡！")
            ]
            snapshots = timeline.map { pt in
                let dt = cal.date(byAdding: .month, value: -pt.monthsAgo, to: now) ?? now
                let tot = pt.s + pt.b + pt.c + pt.g
                return PortfolioSnapshot(
                    timestamp: dt,
                    baseCurrency: .cny,
                    totalValue: tot,
                    categoryValues: [.stocks: pt.s, .bonds: pt.b, .cash: pt.c, .gold: pt.g],
                    categoryWeights: [.stocks: pt.s / tot, .bonds: pt.b / tot, .cash: pt.c / tot, .gold: pt.g / tot],
                    triggeredRebalance: (pt.g / tot) >= 0.35,
                    note: pt.note
                )
            }
            lastObservedAt = now
            statusBannerMessage = "已加载原书第11章表11-5经典案例：黄金占比达 35.33% 触发防火墙，可立即体验再平衡方案与本地 AI 分析！"
            persist()
            Task {
                await NotificationService.shared.evaluateAndNotifyIfNeeded(
                    evaluation: evaluation,
                    settings: settings,
                    isManualTrigger: true
                )
            }
        }
    }

    // MARK: - 定期自动观测与行情刷新

    public func restartObservationScheduler() {
        observationTimerTask?.cancel()
        observationTimerTask = nil

        guard let intervalSec = settings.observationInterval.timeIntervalSeconds else {
            return
        }

        observationTimerTask = Task { [weak self] in
            // 启动后若已有持仓，先做一次静默首轮观测
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if !Task.isCancelled {
                await self?.observeNow(isManual: false)
            }

            while !Task.isCancelled {
                let ns = UInt64(max(60, intervalSec) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ns)
                if Task.isCancelled { break }
                await self?.observeNow(isManual: false)
            }
        }
    }

    public func observeNow(isManual: Bool = true) async {
        guard !isRefreshingQuotes else { return }
        guard !holdings.isEmpty else {
            if isManual {
                statusBannerMessage = "当前尚无持仓项，请先添加资产或选择快捷模板。"
            }
            return
        }

        isRefreshingQuotes = true
        defer { isRefreshingQuotes = false }

        let summary = await quoteService.refreshPortfolio(
            holdings: holdings,
            currentRates: exchangeRates
        )

        holdings = summary.updatedHoldings
        exchangeRates = summary.updatedRates
        lastObservedAt = summary.refreshedAt

        recordSnapshotIfAppropriate(isManual: isManual)
        persist()

        let currentEval = evaluation
        await NotificationService.shared.evaluateAndNotifyIfNeeded(
            evaluation: currentEval,
            settings: settings,
            isManualTrigger: isManual
        )

        if isManual {
            if summary.failedSymbols.isEmpty {
                statusBannerMessage = summary.updatedCount > 0
                    ? "已完成观测刷新（更新 \(summary.updatedCount) 项实时行情与汇率）。"
                    : "已完成组合比例观测快照（当前均为手动估值资产）。"
            } else {
                statusBannerMessage = "已更新 \(summary.updatedCount) 项行情；部分代码暂用缓存价：\(summary.failedSymbols.joined(separator: ", "))"
            }
        }
    }

    public func recordSnapshot(note: String? = nil) {
        let eval = evaluation
        guard eval.totalValue > 0 else { return }

        var values: [AssetCategory: Double] = [:]
        var weights: [AssetCategory: Double] = [:]
        for item in eval.allocations {
            values[item.category] = item.currentValue
            weights[item.category] = item.currentWeight
        }

        let snapshot = PortfolioSnapshot(
            timestamp: Date(),
            baseCurrency: eval.baseCurrency,
            totalValue: eval.totalValue,
            categoryValues: values,
            categoryWeights: weights,
            triggeredRebalance: eval.overallStatus == .rebalanceRequired,
            note: note
        )
        snapshots.append(snapshot)
        if snapshots.count > 365 {
            snapshots.removeFirst(snapshots.count - 365)
        }
        lastObservedAt = snapshot.timestamp
    }

    private func recordSnapshotIfAppropriate(isManual: Bool) {
        let eval = evaluation
        guard eval.totalValue > 0 else { return }
        if let last = snapshots.last {
            let elapsed = Date().timeIntervalSince(last.timestamp)
            let valueDiffRatio = last.totalValue > 0 ? abs(eval.totalValue - last.totalValue) / last.totalValue : 1.0
            // 避免短时间内重复写入完全相同的自动快照
            if !isManual && elapsed < 1800 && valueDiffRatio < 0.0005 {
                return
            }
            if isManual && elapsed < 30 && valueDiffRatio < 0.0001 {
                return
            }
        }
        recordSnapshot(note: isManual ? "手动观测刷新" : "定时自动观测")
    }

    // MARK: - 本地 LLM 调仓分析执行

    public func startAIAnalysis(question: String) {
        activeAnalysisTask?.cancel()
        aiErrorMessage = nil
        streamingAIResponse = ""
        isAnalyzingWithLLM = true

        let eval = evaluation
        let prompt = PermanentPortfolioAIAdvisor.buildUserPrompt(
            evaluation: eval,
            holdings: holdings,
            rates: exchangeRates,
            recentSnapshots: snapshots,
            userQuestion: question
        )

        activeAnalysisTask = Task { [weak self] in
            guard let self else { return }
            do {
                let (endpoint, modelLabel) = try await self.resolveActiveLLMEndpoint()
                self.activeAIModelLabel = modelLabel

                let fullMarkdown = try await self.aiAdvisor.streamAnalysis(
                    endpointBaseURL: endpoint,
                    modelName: modelLabel,
                    userPrompt: prompt
                ) { chunk in
                    await MainActor.run {
                        self.streamingAIResponse += chunk
                    }
                }

                if !Task.isCancelled && !fullMarkdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let record = AIAnalysisRecord(
                        modelName: modelLabel,
                        promptFocus: question,
                        responseMarkdown: fullMarkdown,
                        snapshotTotalValue: eval.totalValue,
                        baseCurrency: eval.baseCurrency
                    )
                    self.analysisHistory.insert(record, at: 0)
                    if self.analysisHistory.count > 30 {
                        self.analysisHistory = Array(self.analysisHistory.prefix(30))
                    }
                    self.persist()
                }
            } catch is CancellationError {
                // 用户主动停止
            } catch {
                self.aiErrorMessage = error.localizedDescription
            }
            self.isAnalyzingWithLLM = false
        }
    }

    public func cancelAIAnalysis() {
        activeAnalysisTask?.cancel()
        activeAnalysisTask = nil
        isAnalyzingWithLLM = false
    }

    private func resolveActiveLLMEndpoint() async throws -> (endpoint: String, modelLabel: String) {
        switch settings.llmBackendMode {
        case .managedLocalModel:
            // 1. 若已在运行，直接使用
            if case .running(let modelName, _, let port) = llmManager.deploymentState {
                return ("http://127.0.0.1:\(port)/v1", modelName)
            }

            // 2. 自动寻找已下载的模型并按需一键拉起部署！
            llmManager.refreshEnvironmentAndModels()
            var targetURL: URL?
            var targetName: String = ""

            if !settings.customGGUFPath.isEmpty,
               FileManager.default.fileExists(atPath: settings.customGGUFPath) {
                let url = URL(fileURLWithPath: settings.customGGUFPath)
                targetURL = url
                targetName = url.deletingPathExtension().lastPathComponent
            } else if let spec = ManagedLLMModelSpec.curatedCatalog.first(where: { $0.id == settings.selectedManagedModelID }),
                      llmManager.isModelDownloaded(spec) {
                targetURL = llmManager.localModelURL(for: spec)
                targetName = spec.displayName
            } else if let anySpec = ManagedLLMModelSpec.curatedCatalog.first(where: { llmManager.isModelDownloaded($0) }) {
                targetURL = llmManager.localModelURL(for: anySpec)
                targetName = anySpec.displayName
            } else if let anyGGUF = llmManager.allLocalGGUFFiles().first {
                targetURL = anyGGUF
                targetName = anyGGUF.deletingPathExtension().lastPathComponent
            }

            guard let modelURL = targetURL else {
                throw NSError(
                    domain: "Quad25LLM",
                    code: 404,
                    userInfo: [
                        NSLocalizedDescriptionKey: "尚未下载本地开源大模型。请先在「模型下载与部署中心」一键下载任一 2026 开源前沿模型（如 Qwen4 35B-A3B、Muse Glimmer 1.5 30B、Qwen3.5 9B 或在线检索其它 GGUF），或切换至外部 Ollama/LM Studio 接口。"
                    ]
                )
            }

            await llmManager.deployAndStartModel(
                modelURL: modelURL,
                displayName: targetName,
                port: settings.localServerPort
            )

            if case .running(let modelName, _, let port) = llmManager.deploymentState {
                return ("http://127.0.0.1:\(port)/v1", modelName)
            } else if case .failed(let msg) = llmManager.deploymentState {
                throw NSError(domain: "Quad25LLM", code: 500, userInfo: [NSLocalizedDescriptionKey: msg])
            } else {
                throw NSError(domain: "Quad25LLM", code: 500, userInfo: [NSLocalizedDescriptionKey: "本地模型服务未能成功启动。"])
            }

        case .externalOpenAICompatible:
            let ep = settings.externalLLMEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
            let model = settings.externalLLMModelName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ep.isEmpty else {
                throw NSError(domain: "Quad25LLM", code: 400, userInfo: [NSLocalizedDescriptionKey: "请先在设置中填写本地 Ollama / LM Studio 接口地址。"])
            }
            return (ep, model.isEmpty ? "external-local-llm" : model)
        }
    }

    private static func shortDateString(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: date)
    }
}
