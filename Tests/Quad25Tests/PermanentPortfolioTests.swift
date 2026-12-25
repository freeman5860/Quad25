import XCTest
@testable import Quad25Core

final class PermanentPortfolioTests: XCTestCase {

    /// 精确复刻《哈利·布朗的永久投资组合》第11章表11-5与表11-6（第245~246页）调仓算例
    func testBookChapter11Table11_5And11_6ExactRebalance() {
        let holdings: [HoldingItem] = [
            HoldingItem(name: "股票", category: .stocks, valuationMode: .manualAmount, currency: .usd, manualBalance: 21500),
            HoldingItem(name: "债券", category: .bonds, valuationMode: .manualAmount, currency: .usd, manualBalance: 29350),
            HoldingItem(name: "现金", category: .cash, valuationMode: .manualAmount, currency: .usd, manualBalance: 25650),
            HoldingItem(name: "黄金", category: .gold, valuationMode: .manualAmount, currency: .usd, manualBalance: 41800)
        ]
        var settings = AppSettings(baseCurrency: .usd, bandPreset: .standard35_15, rebalanceStyle: .fullResetTo25)
        settings.baseCurrency = .usd
        let rates = ExchangeRateTable()

        let eval = PermanentPortfolioCalculator.evaluate(holdings: holdings, settings: settings, rates: rates)

        XCTAssertEqual(eval.totalValue, 118300, accuracy: 0.01)
        XCTAssertEqual(eval.overallStatus, .rebalanceRequired)
        XCTAssertEqual(eval.breachedCategories.map(\.category), [.gold])

        // 表11-6：总价值 118,300 / 4 = 29,575 美元
        let tradesByCat = Dictionary(uniqueKeysWithValues: eval.rebalanceTrades.map { ($0.category, $0) })

        // 股票：买入 8,075 美元
        XCTAssertEqual(tradesByCat[.stocks]?.direction, .buy)
        XCTAssertEqual(tradesByCat[.stocks]?.amount ?? 0, 8075, accuracy: 0.01)
        XCTAssertEqual(tradesByCat[.stocks]?.afterValue ?? 0, 29575, accuracy: 0.01)

        // 债券：买入 225 美元
        XCTAssertEqual(tradesByCat[.bonds]?.direction, .buy)
        XCTAssertEqual(tradesByCat[.bonds]?.amount ?? 0, 225, accuracy: 0.01)

        // 现金：买入 3,925 美元
        XCTAssertEqual(tradesByCat[.cash]?.direction, .buy)
        XCTAssertEqual(tradesByCat[.cash]?.amount ?? 0, 3925, accuracy: 0.01)

        // 黄金：卖出 12,225 美元
        XCTAssertEqual(tradesByCat[.gold]?.direction, .sell)
        XCTAssertEqual(tradesByCat[.gold]?.amount ?? 0, 12225, accuracy: 0.01)
    }

    /// 测试第11章第250页应税账户节税模式（高于25%但未达35%的资产暂不卖出）
    func testTaxEfficientRebalanceSkipsNonBreachedOverweightAsset() {
        // 总计 100,000：股票 36,000 (36% 触线)，债券 28,000 (28% 未触线)，现金 18,000，黄金 18,000
        let holdings: [HoldingItem] = [
            HoldingItem(name: "股票", category: .stocks, valuationMode: .manualAmount, currency: .cny, manualBalance: 36000),
            HoldingItem(name: "长债", category: .bonds, valuationMode: .manualAmount, currency: .cny, manualBalance: 28000),
            HoldingItem(name: "现金", category: .cash, valuationMode: .manualAmount, currency: .cny, manualBalance: 18000),
            HoldingItem(name: "黄金", category: .gold, valuationMode: .manualAmount, currency: .cny, manualBalance: 18000)
        ]
        let settings = AppSettings(baseCurrency: .cny, bandPreset: .standard35_15, rebalanceStyle: .taxEfficientThresholdOnly)
        let eval = PermanentPortfolioCalculator.evaluate(holdings: holdings, settings: settings, rates: ExchangeRateTable())

        let tradesByCat = Dictionary(uniqueKeysWithValues: eval.rebalanceTrades.map { ($0.category, $0) })

        // 股票卖出 11,000 降至 25,000
        XCTAssertEqual(tradesByCat[.stocks]?.direction, .sell)
        XCTAssertEqual(tradesByCat[.stocks]?.amount ?? 0, 11000, accuracy: 0.01)

        // 债券 28% 未达 35%，节税模式下按兵不动！
        XCTAssertEqual(tradesByCat[.bonds]?.direction, .hold)
        XCTAssertEqual(tradesByCat[.bonds]?.afterValue ?? 0, 28000, accuracy: 0.01)

        // 卖股票所得 11,000 平分补给现金和黄金（各 +5,500 至 23,500）
        XCTAssertEqual(tradesByCat[.cash]?.direction, .buy)
        XCTAssertEqual(tradesByCat[.cash]?.amount ?? 0, 5500, accuracy: 0.01)
        XCTAssertEqual(tradesByCat[.gold]?.direction, .buy)
        XCTAssertEqual(tradesByCat[.gold]?.amount ?? 0, 5500, accuracy: 0.01)
    }

    /// 测试第11章新资金注入：滞后资产优先补齐法 vs 布朗现金池法
    func testChapter11NewCapitalContributionMethods() {
        // 当前总值 100,000：现金 22,000，股票 18,000（最落后），长债 28,000，黄金 32,000
        let holdings: [HoldingItem] = [
            HoldingItem(name: "股票", category: .stocks, valuationMode: .manualAmount, currency: .cny, manualBalance: 18000),
            HoldingItem(name: "长债", category: .bonds, valuationMode: .manualAmount, currency: .cny, manualBalance: 28000),
            HoldingItem(name: "现金", category: .cash, valuationMode: .manualAmount, currency: .cny, manualBalance: 22000),
            HoldingItem(name: "黄金", category: .gold, valuationMode: .manualAmount, currency: .cny, manualBalance: 32000)
        ]
        let eval = PermanentPortfolioCalculator.evaluate(
            holdings: holdings,
            settings: AppSettings(baseCurrency: .cny),
            rates: ExchangeRateTable()
        )

        // 注入 10,000 新资金 -> 新总值 110,000 -> 25% 靶心 = 27,500
        // 滞后资产补齐法：先把现金从 22,000 补到 27,500 (+5,500)，剩余 4,500 全部补给最落后的股票 (18,000 -> 22,500)
        let laggingSim = PermanentPortfolioCalculator.simulateNewCapital(
            evaluation: eval,
            contributionAmount: 10000,
            method: .laggingAssetPriority
        )
        let stepMap = Dictionary(uniqueKeysWithValues: laggingSim.steps.map { ($0.category, $0) })
        XCTAssertFalse(laggingSim.triggeredGlobalRebalance)
        XCTAssertEqual(stepMap[.cash]?.deltaAmount ?? 0, 5500, accuracy: 0.01)
        XCTAssertEqual(stepMap[.cash]?.afterWeight ?? 0, 0.25, accuracy: 0.0001)
        XCTAssertEqual(stepMap[.stocks]?.deltaAmount ?? 0, 4500, accuracy: 0.01)
        XCTAssertEqual(stepMap[.bonds]?.deltaAmount ?? 0, 0, accuracy: 0.01)
        XCTAssertEqual(stepMap[.gold]?.deltaAmount ?? 0, 0, accuracy: 0.01)

        // 布朗现金池法：若注入 25,000 新资金，现金从 22,000 升至 47,000 / 125,000 = 37.6% (>=35%) -> 触发全局再平衡至各 31,250！
        let poolBreachSim = PermanentPortfolioCalculator.simulateNewCapital(
            evaluation: eval,
            contributionAmount: 25000,
            method: .browneCashPool
        )
        XCTAssertTrue(poolBreachSim.triggeredGlobalRebalance)
        for step in poolBreachSim.steps {
            XCTAssertEqual(step.afterValue, 31250, accuracy: 0.01)
            XCTAssertEqual(step.afterWeight, 0.25, accuracy: 0.0001)
        }
    }

    /// 测试第11章提款试算：优先扣减现金，跌破15%下限带时触发全局再平衡
    func testChapter11WithdrawalRules() {
        let holdings: [HoldingItem] = [
            HoldingItem(name: "股票", category: .stocks, valuationMode: .manualAmount, currency: .cny, manualBalance: 25000),
            HoldingItem(name: "长债", category: .bonds, valuationMode: .manualAmount, currency: .cny, manualBalance: 25000),
            HoldingItem(name: "现金", category: .cash, valuationMode: .manualAmount, currency: .cny, manualBalance: 25000),
            HoldingItem(name: "黄金", category: .gold, valuationMode: .manualAmount, currency: .cny, manualBalance: 25000)
        ]
        let eval = PermanentPortfolioCalculator.evaluate(
            holdings: holdings,
            settings: AppSettings(baseCurrency: .cny, bandPreset: .standard35_15),
            rates: ExchangeRateTable()
        )

        // 1. 提款 5,000 -> 剩余现金 20,000 / 95,000 = 21.05% (>15%)，不动其他资产
        let smallWithdraw = PermanentPortfolioCalculator.simulateWithdrawal(evaluation: eval, withdrawalAmount: 5000)
        XCTAssertFalse(smallWithdraw.triggeredGlobalRebalance)
        let smallMap = Dictionary(uniqueKeysWithValues: smallWithdraw.steps.map { ($0.category, $0) })
        XCTAssertEqual(smallMap[.cash]?.afterValue ?? 0, 20000, accuracy: 0.01)
        XCTAssertEqual(smallMap[.stocks]?.deltaAmount ?? 0, 0, accuracy: 0.01)

        // 2. 提款 13,000 -> 剩余现金 12,000 / 87,000 = 13.79% (<=15%)，自动触发全局再平衡至 87,000 * 25% = 21,750
        let largeWithdraw = PermanentPortfolioCalculator.simulateWithdrawal(evaluation: eval, withdrawalAmount: 13000)
        XCTAssertTrue(largeWithdraw.triggeredGlobalRebalance)
        for step in largeWithdraw.steps {
            XCTAssertEqual(step.afterValue, 21750, accuracy: 0.01)
        }
    }

    /// 测试多币种折算、代码标准化、腾讯行情报文解析与合规检查
    func testMultiCurrencyAndQuoteParserAndCompliance() throws {
        let rates = ExchangeRateTable(ratesToCNY: [.cny: 1.0, .usd: 7.20, .hkd: 0.92], isLive: true)
        let usItem = HoldingItem(name: "TIPS通胀保值基金", category: .bonds, valuationMode: .marketQuote, currency: .usd, symbol: "TIP", quantity: 10, latestUnitPrice: 100, institution: "IBKR")
        XCTAssertEqual(usItem.marketValue(in: .cny, rates: rates), 7200, accuracy: 0.01)

        let eval = PermanentPortfolioCalculator.evaluate(
            holdings: [usItem],
            settings: AppSettings(baseCurrency: .cny),
            rates: rates
        )
        XCTAssertTrue(eval.complianceWarnings.contains(where: { $0.contains("TIPS") }))
        XCTAssertTrue(eval.complianceWarnings.contains(where: { $0.contains("缺失核心资产象限") }))

        // 行情代码标准化测试
        XCTAssertEqual(MarketQuoteService.normalizeToTencentCode("510300", hintCurrency: .cny), "sh510300")
        XCTAssertEqual(MarketQuoteService.normalizeToTencentCode("159937.SZ", hintCurrency: .cny), "sz159937")
        XCTAssertEqual(MarketQuoteService.normalizeToTencentCode("2800.HK", hintCurrency: .hkd), "hk02800")
        XCTAssertEqual(MarketQuoteService.normalizeToTencentCode("VTI", hintCurrency: .usd), "usVTI")

        // 腾讯报文解析测试
        let mockPacket = """
        v_sh510300="1~沪深300ETF~510300~4.120~4.000~4.010~1000~";
        v_usVTI="200~Vanguard全市场~VTI.N~285.00~280.00~281.00~";
        """
        let parsed = MarketQuoteService.parseTencentResponse(mockPacket)
        XCTAssertEqual(parsed["sh510300"]?.price ?? 0, 4.12, accuracy: 0.001)
        XCTAssertEqual(parsed["sh510300"]?.dailyChangePercent ?? 0, 3.0, accuracy: 0.01)
        XCTAssertEqual(parsed["usVTI"]?.price ?? 0, 285.0, accuracy: 0.001)

        // 本地持久化读写与 AI Prompt 生成校验
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("Quad25Tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let store = PortfolioPersistenceStore(customDirectoryURL: tempDir)
        let savedState = PersistedPortfolioState(holdings: [usItem])
        try store.save(savedState)
        let loadedState = store.load()
        XCTAssertEqual(loadedState.holdings.count, 1)
        XCTAssertEqual(loadedState.holdings.first?.name, "TIPS通胀保值基金")

        let prompt = PermanentPortfolioAIAdvisor.buildUserPrompt(
            evaluation: eval,
            holdings: [usItem],
            rates: rates,
            recentSnapshots: [],
            userQuestion: "我现在的组合合规吗？"
        )
        XCTAssertTrue(prompt.contains("TIPS"))
        XCTAssertTrue(prompt.contains("¥7,200.00"))
    }

    /// 测试桌面端硬件画像对不同内存规格 Mac 的大模型适配等级判断（8GB / 16GB / 64GB）
    func testDeviceHardwareCompatibilityAssessment() {
        let qwen4Spec = ManagedLLMModelSpec.curatedCatalog.first(where: { $0.id == "qwen4-35b-a3b-q4_k_m" })!
        let qwen35_4B = ManagedLLMModelSpec.curatedCatalog.first(where: { $0.id == "qwen3.5-4b-q4_k_m" })!

        // 1. 64 GB Apple M4 Pro (Metal 可用显存约 48 GB，剩余磁盘 400 GB)
        let m4Pro64 = DeviceHardwareProfile(
            chipName: "Apple M4 Pro",
            isAppleSilicon: true,
            totalCPUCores: 12,
            performanceCPUCores: 8,
            totalRAMGB: 64,
            metalGPUName: "Apple M4 Pro",
            metalMaxWorkingSetGB: 48,
            availableDiskGB: 400,
            estimatedMemoryBandwidthGBs: 273
        )
        let qwen4On64 = m4Pro64.assess(spec: qwen4Spec)
        XCTAssertEqual(qwen4On64.tier, .optimal)
        XCTAssertTrue(qwen4On64.tier.isSmoothlyRunnable)
        XCTAssertTrue(qwen4On64.estimatedSpeedLabel.contains("极速"))

        // 2. 8 GB Apple M1 (Metal 可用显存约 5.6 GB)
        let m1_8 = DeviceHardwareProfile(
            chipName: "Apple M1",
            isAppleSilicon: true,
            totalCPUCores: 8,
            performanceCPUCores: 4,
            totalRAMGB: 8,
            metalGPUName: "Apple M1",
            metalMaxWorkingSetGB: 5.6,
            availableDiskGB: 120,
            estimatedMemoryBandwidthGBs: 100
        )
        // 21.5 GB 的 Qwen4-35B-A3B 在 8GB Mac 上必须判为硬件不兼容
        XCTAssertEqual(m1_8.assess(spec: qwen4Spec).tier, .incompatible)
        // 2.74 GB 的 Qwen3.5-4B 在 8GB Mac 上可流畅运行
        XCTAssertTrue(m1_8.assess(spec: qwen35_4B).tier.isSmoothlyRunnable)

        // 3. 磁盘空间不足拦截测试（仅剩 5 GB 磁盘时下载 21.5 GB 模型）
        let lowDiskMac = DeviceHardwareProfile(
            chipName: "Apple M4 Pro",
            isAppleSilicon: true,
            totalCPUCores: 12,
            performanceCPUCores: 8,
            totalRAMGB: 64,
            metalGPUName: "Apple M4 Pro",
            metalMaxWorkingSetGB: 48,
            availableDiskGB: 5,
            estimatedMemoryBandwidthGBs: 273
        )
        let lowDiskEval = lowDiskMac.assess(spec: qwen4Spec, isAlreadyDownloaded: false)
        XCTAssertEqual(lowDiskEval.tier, .incompatible)
        XCTAssertFalse(lowDiskEval.hasEnoughDiskSpace)
    }
}
