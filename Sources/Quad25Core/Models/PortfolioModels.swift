import Foundation

/// 哈利·布朗永久投资组合四大核心资产象限（4 × 25%）
public enum AssetCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case stocks
    case bonds
    case cash
    case gold

    public var id: String { rawValue }

    public static let targetWeight: Double = 0.25

    public var title: String {
        switch self {
        case .stocks: return "股票"
        case .bonds: return "长期国债"
        case .cash: return "现金"
        case .gold: return "黄金"
        }
    }

    public var englishTitle: String {
        switch self {
        case .stocks: return "Stocks"
        case .bonds: return "Long-Term Bonds"
        case .cash: return "Cash"
        case .gold: return "Gold"
        }
    }

    public var economicCycle: String {
        switch self {
        case .stocks: return "繁荣期（经济扩张、低通胀）"
        case .bonds: return "通货紧缩期（利率下行、兼顾繁荣）"
        case .cash: return "银根紧缩衰退期（流动性锚点与干粉）"
        case .gold: return "通货膨胀期（货币贬值与极端危机保险）"
        }
    }

    public var systemIconName: String {
        switch self {
        case .stocks: return "chart.line.uptrend.xyaxis"
        case .bonds: return "building.columns.fill"
        case .cash: return "banknote.fill"
        case .gold: return "shield.lefthalf.filled"
        }
    }

    public var bookStandardSummary: String {
        switch self {
        case .stocks:
            return "持有低费率（<0.5%）、低换手率的宽基指数基金（如沪深300/全市场指数、标普500/VTI），始终100%满仓暴露，避免主动基金与雇主个股。"
        case .bonds:
            return "持有20~30年期本国政府名义长期国债或纯长债ETF（如30年国债ETF、TLT），无违约与赎回风险；避免TIPS、公司债、垃圾债。"
        case .cash:
            return "持有12个月内短期国库券、国债货币基金或安全现金储备（如短融/货基、SHV/BIL），不追逐高息信用风险，兼作应急金与调仓干粉。"
        case .gold:
            return "持有标准实物金币/金条、银行分配黄金或低费率实物黄金ETF（如黄金ETF 518880、IAU/GLD/SGOL），避免黄金矿业股、商品期货或纪念币。"
        }
    }
}

/// 支持的计价币种
public enum CurrencyCode: String, Codable, CaseIterable, Identifiable, Sendable {
    case cny = "CNY"
    case usd = "USD"
    case hkd = "HKD"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .cny: return "人民币 (CNY)"
        case .usd: return "美元 (USD)"
        case .hkd: return "港币 (HKD)"
        }
    }

    public var symbol: String {
        switch self {
        case .cny: return "¥"
        case .usd: return "$"
        case .hkd: return "HK$"
        }
    }

    public func format(_ amount: Double, maximumFractionDigits: Int = 2) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = maximumFractionDigits == 0 ? 0 : min(2, maximumFractionDigits)
        formatter.maximumFractionDigits = maximumFractionDigits
        let numberText = formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.\(maximumFractionDigits)f", amount)
        if amount < 0 {
            let positiveText = formatter.string(from: NSNumber(value: abs(amount))) ?? String(format: "%.\(maximumFractionDigits)f", abs(amount))
            return "-\(symbol)\(positiveText)"
        }
        return "\(symbol)\(numberText)"
    }
}

/// 多币种折算汇率表（内部以 1 单位外币兑人民币为中介基准）
public struct ExchangeRateTable: Codable, Equatable, Sendable {
    public var ratesToCNY: [CurrencyCode: Double]
    public var updatedAt: Date
    public var isLive: Bool

    public init(
        ratesToCNY: [CurrencyCode: Double] = [
            .cny: 1.0,
            .usd: 7.20,
            .hkd: 0.925
        ],
        updatedAt: Date = Date(),
        isLive: Bool = false
    ) {
        var normalized = ratesToCNY
        normalized[.cny] = 1.0
        self.ratesToCNY = normalized
        self.updatedAt = updatedAt
        self.isLive = isLive
    }

    public func convert(_ amount: Double, from source: CurrencyCode, to target: CurrencyCode) -> Double {
        guard source != target else { return amount }
        let sourceToCNY = ratesToCNY[source] ?? 1.0
        let targetToCNY = ratesToCNY[target] ?? 1.0
        guard targetToCNY > 0 else { return amount }
        return (amount * sourceToCNY) / targetToCNY
    }

    public func rateDescription(for base: CurrencyCode) -> String {
        let usdRate = convert(1.0, from: .usd, to: .cny)
        let hkdRate = convert(1.0, from: .hkd, to: .cny)
        return String(format: "1 USD ≈ ¥%.3f · 1 HKD ≈ ¥%.3f", usdRate, hkdRate)
    }
}

/// 持仓估值更新模式
public enum ValuationMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case marketQuote
    case physicalGold
    case manualAmount

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .marketQuote: return "证券/ETF 行情联动"
        case .physicalGold: return "实物黄金按重计价"
        case .manualAmount: return "手动金额/现金余额"
        }
    }
}

/// 实物黄金计重单位
public enum GoldWeightUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case gram
    case troyOunce

    public var id: String { rawValue }

    public static let gramsPerTroyOunce: Double = 31.1034768

    public var title: String {
        switch self {
        case .gram: return "克 (g)"
        case .troyOunce: return "金衡盎司 (oz)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .gram: return "g"
        case .troyOunce: return "oz"
        }
    }
}

/// 单笔资产持仓项
public struct HoldingItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var category: AssetCategory
    public var valuationMode: ValuationMode
    public var currency: CurrencyCode
    public var symbol: String
    public var quantity: Double
    public var goldWeightUnit: GoldWeightUnit
    public var latestUnitPrice: Double
    public var costBasisPerUnit: Double?
    public var manualBalance: Double
    public var institution: String
    public var autoRefreshQuote: Bool
    public var lastQuoteUpdatedAt: Date?
    public var dailyChangePercent: Double?
    public var notes: String

    public init(
        id: UUID = UUID(),
        name: String,
        category: AssetCategory,
        valuationMode: ValuationMode,
        currency: CurrencyCode = .cny,
        symbol: String = "",
        quantity: Double = 0,
        goldWeightUnit: GoldWeightUnit = .gram,
        latestUnitPrice: Double = 0,
        costBasisPerUnit: Double? = nil,
        manualBalance: Double = 0,
        institution: String = "",
        autoRefreshQuote: Bool = true,
        lastQuoteUpdatedAt: Date? = nil,
        dailyChangePercent: Double? = nil,
        notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.valuationMode = valuationMode
        self.currency = currency
        self.symbol = symbol.trimmingCharacters(in: .whitespacesAndNewlines)
        self.quantity = quantity
        self.goldWeightUnit = goldWeightUnit
        self.latestUnitPrice = latestUnitPrice
        self.costBasisPerUnit = costBasisPerUnit
        self.manualBalance = manualBalance
        self.institution = institution.trimmingCharacters(in: .whitespacesAndNewlines)
        self.autoRefreshQuote = autoRefreshQuote
        self.lastQuoteUpdatedAt = lastQuoteUpdatedAt
        self.dailyChangePercent = dailyChangePercent
        self.notes = notes
    }

    /// 原币种当前市值
    public var marketValueInOriginalCurrency: Double {
        switch valuationMode {
        case .marketQuote, .physicalGold:
            return max(0, quantity * latestUnitPrice)
        case .manualAmount:
            return max(0, manualBalance)
        }
    }

    /// 折算到组合主币种后的市值
    public func marketValue(in baseCurrency: CurrencyCode, rates: ExchangeRateTable) -> Double {
        rates.convert(marketValueInOriginalCurrency, from: currency, to: baseCurrency)
    }

    /// 原币种浮动盈亏（若填写了成本单价）
    public var unrealizedPnLInOriginalCurrency: Double? {
        guard valuationMode != .manualAmount,
              let cost = costBasisPerUnit,
              cost > 0,
              quantity > 0 else {
            return nil
        }
        return (latestUnitPrice - cost) * quantity
    }
}

/// 常用永久投资组合合规标的快捷模板
public struct PresetAssetTemplate: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let symbol: String
    public let category: AssetCategory
    public let currency: CurrencyCode
    public let valuationMode: ValuationMode
    public let marketLabel: String
    public let note: String

    public static let catalog: [PresetAssetTemplate] = [
        // A股 / 人民币标的
        PresetAssetTemplate(id: "cn-510300", name: "华泰柏瑞沪深300 ETF", symbol: "sh510300", category: .stocks, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "国内大盘宽基核心代表"),
        PresetAssetTemplate(id: "cn-159338", name: "中证A500 ETF", symbol: "sz159338", category: .stocks, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "均衡覆盖各行业龙头宽基"),
        PresetAssetTemplate(id: "cn-511090", name: "鹏扬中债-30年期国债 ETF", symbol: "sh511090", category: .bonds, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "契合原书20~30年超长久期国债要求"),
        PresetAssetTemplate(id: "cn-511130", name: "博时上证30年期国债 ETF", symbol: "sh511130", category: .bonds, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "30年期超长国债工具"),
        PresetAssetTemplate(id: "cn-511990", name: "华宝添益货币 ETF", symbol: "sh511990", category: .cash, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "场内高流动性现金管理工具"),
        PresetAssetTemplate(id: "cn-511360", name: "海富通中证短融 ETF", symbol: "sh511360", category: .cash, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "场内短期固收现金替代"),
        PresetAssetTemplate(id: "cn-cash-manual", name: "国债逆回购 / 货币基金 / 银行现金", symbol: "", category: .cash, currency: .cny, valuationMode: .manualAmount, marketLabel: "人民币账户", note: "作为应急资金与调仓干粉"),
        PresetAssetTemplate(id: "cn-518880", name: "华安黄金 ETF", symbol: "sh518880", category: .gold, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "上海金交所实物黄金支撑"),
        PresetAssetTemplate(id: "cn-159937", name: "博时黄金 ETF", symbol: "sz159937", category: .gold, currency: .cny, valuationMode: .marketQuote, marketLabel: "A股场内", note: "实物黄金ETF"),
        PresetAssetTemplate(id: "cn-gold-gram", name: "实物金币/金条或银行积存金（克）", symbol: "AU9999", category: .gold, currency: .cny, valuationMode: .physicalGold, marketLabel: "实物黄金", note: "按人民币/克实时金价估值"),

        // 美股 / 美元原书推荐标的（第6-10章）
        PresetAssetTemplate(id: "us-vti", name: "Vanguard 全美股票市场 ETF (VTI)", symbol: "usVTI", category: .stocks, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第6章首选极低费率全市场宽基"),
        PresetAssetTemplate(id: "us-spy", name: "SPDR 标普500 ETF (SPY)", symbol: "usSPY", category: .stocks, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "标普500大盘宽基"),
        PresetAssetTemplate(id: "us-vt", name: "Vanguard 全球股票指数 ETF (VT)", symbol: "usVT", category: .stocks, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第6/12章推荐一站式全球股票指数"),
        PresetAssetTemplate(id: "us-tlt", name: "iShares 20年期以上美国国债 ETF (TLT)", symbol: "usTLT", category: .bonds, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第7/10章推荐长期名义美国国债ETF"),
        PresetAssetTemplate(id: "us-shv", name: "iShares 短期国债 ETF (SHV)", symbol: "usSHV", category: .cash, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第8/10章推荐12个月内美国短期国债"),
        PresetAssetTemplate(id: "us-bil", name: "SPDR 1-3月美国国库券 ETF (BIL)", symbol: "usBIL", category: .cash, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第8/10章推荐超短期国库券"),
        PresetAssetTemplate(id: "us-shy", name: "iShares 1-3年美国国债 ETF (SHY)", symbol: "usSHY", category: .cash, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第8章可选短期的中期国债增强"),
        PresetAssetTemplate(id: "us-iau", name: "iShares 黄金信托 ETF (IAU)", symbol: "usIAU", category: .gold, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第9/10章推荐低费率黄金ETF"),
        PresetAssetTemplate(id: "us-sgol", name: "abrdn 瑞士实物黄金 ETF (SGOL)", symbol: "usSGOL", category: .gold, currency: .usd, valuationMode: .marketQuote, marketLabel: "美股原书推荐", note: "原书第9/10章提及瑞士金库存储ETF"),
        PresetAssetTemplate(id: "us-gold-oz", name: "1盎司标准实物金币（鹰扬/枫叶金币）", symbol: "XAUUSD", category: .gold, currency: .usd, valuationMode: .physicalGold, marketLabel: "实物黄金", note: "按美元/盎司国际现货金价估值"),

        // 港股 / 港币标的
        PresetAssetTemplate(id: "hk-2800", name: "盈富基金 (02800.HK)", symbol: "hk02800", category: .stocks, currency: .hkd, valuationMode: .marketQuote, marketLabel: "港股场内", note: "追踪恒生指数大盘宽基"),
        PresetAssetTemplate(id: "hk-3081", name: "价值黄金 ETF (03081.HK)", symbol: "hk03081", category: .gold, currency: .hkd, valuationMode: .marketQuote, marketLabel: "港股场内", note: "香港金库实物黄金支撑")
    ]
}
