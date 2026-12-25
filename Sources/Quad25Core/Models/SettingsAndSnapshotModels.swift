import Foundation

/// 第11章调整带方案
public enum RebalanceBandPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard35_15
    case tight30_20
    case custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .standard35_15:
            return "标准 35% / 15% 调整带（原书默认推荐）"
        case .tight30_20:
            return "收紧 30% / 20% 调整带（情绪安稳模式）"
        case .custom:
            return "自定义调整带"
        }
    }

    public var descriptionText: String {
        switch self {
        case .standard35_15:
            return "任一资产涨至 ≥35% 或跌至 ≤15% 时重置回 25%。历史长期复利最高，且大幅降低交易摩擦与税费。"
        case .tight30_20:
            return "任一资产涨至 ≥30% 或跌至 ≤20% 时提前重置。适合难以忍受单一资产大幅偏离的投资者，代价是换手与税费略增。"
        case .custom:
            return "自定义上下触发阈值，始终围绕 25% 目标中心建立防火墙。"
        }
    }
}

/// 调仓执行模式（全量重置 vs 第11章第250页应税账户节税法）
public enum RebalanceExecutionStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case fullResetTo25
    case taxEfficientThresholdOnly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .fullResetTo25:
            return "标准全量重置（四类全部回归 25%）"
        case .taxEfficientThresholdOnly:
            return "应税账户节税法（仅减持触及上限资产补足滞后项）"
        }
    }

    public var subtitle: String {
        switch self {
        case .fullResetTo25:
            return "严格将股票、长债、现金、黄金四象限统一恢复至总资产的 25%。"
        case .taxEfficientThresholdOnly:
            return "原书第11章节税技巧：若某资产处于 25%~上限之间未触线，暂不卖出以省税，仅用 ≥上限资产的卖出所得补齐 <25% 的滞后资产。"
        }
    }
}

/// 定时观测频率
public enum ObservationInterval: Int, Codable, CaseIterable, Identifiable, Sendable {
    case manualOnly = 0
    case minutes15 = 15
    case hourly = 60
    case hours4 = 240
    case daily = 1440

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .manualOnly: return "仅手动观测"
        case .minutes15: return "每 15 分钟"
        case .hourly: return "每 1 小时"
        case .hours4: return "每 4 小时"
        case .daily: return "每日自动巡检"
        }
    }

    public var timeIntervalSeconds: TimeInterval? {
        guard rawValue > 0 else { return nil }
        return TimeInterval(rawValue * 60)
    }
}

/// 开源大模型下载镜像源
public enum ModelDownloadMirror: String, Codable, CaseIterable, Identifiable, Sendable {
    case hfMirror
    case huggingFaceOfficial

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .hfMirror: return "国内高速镜像 (hf-mirror.com)"
        case .huggingFaceOfficial: return "Hugging Face 官方源 (huggingface.co)"
        }
    }

    public var baseHost: String {
        switch self {
        case .hfMirror: return "https://hf-mirror.com"
        case .huggingFaceOfficial: return "https://huggingface.co"
        }
    }
}

/// 本地 LLM 后端工作模式
public enum LLMBackendMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case managedLocalModel
    case externalOpenAICompatible

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .managedLocalModel:
            return "App 内置模型下载与一键本地部署 (llama.cpp Metal)"
        case .externalOpenAICompatible:
            return "连接外部本地服务 (Ollama / LM Studio / OpenAI 兼容接口)"
        }
    }
}

/// 全局应用配置
public struct AppSettings: Codable, Equatable, Sendable {
    public var baseCurrency: CurrencyCode
    public var bandPreset: RebalanceBandPreset
    public var customLowerBand: Double
    public var customUpperBand: Double
    public var rebalanceStyle: RebalanceExecutionStyle
    public var observationInterval: ObservationInterval

    // 通知设置
    public var notificationsEnabled: Bool
    public var notifyOnApproachingBand: Bool
    public var notifyPeriodicDigest: Bool

    // 菜单栏常驻与窗口行为设置
    public var keepInMenuBarOnClose: Bool
    public var interceptQuitToMenuBar: Bool
    public var hideDockIconWhenClosed: Bool
    public var showStatusTextInMenuBar: Bool

    // 本地 LLM 设置
    public var llmBackendMode: LLMBackendMode
    public var preferredMirrorForModels: ModelDownloadMirror
    public var localServerPort: Int
    public var selectedManagedModelID: String
    public var customGGUFPath: String
    public var externalLLMEndpoint: String
    public var externalLLMModelName: String

    // 年度检查打卡时间
    public var lastAnnualReviewDate: Date?

    public init(
        baseCurrency: CurrencyCode = .cny,
        bandPreset: RebalanceBandPreset = .standard35_15,
        customLowerBand: Double = 0.15,
        customUpperBand: Double = 0.35,
        rebalanceStyle: RebalanceExecutionStyle = .fullResetTo25,
        observationInterval: ObservationInterval = .hourly,
        notificationsEnabled: Bool = true,
        notifyOnApproachingBand: Bool = true,
        notifyPeriodicDigest: Bool = false,
        keepInMenuBarOnClose: Bool = true,
        interceptQuitToMenuBar: Bool = true,
        hideDockIconWhenClosed: Bool = false,
        showStatusTextInMenuBar: Bool = true,
        llmBackendMode: LLMBackendMode = .managedLocalModel,
        preferredMirrorForModels: ModelDownloadMirror = .hfMirror,
        localServerPort: Int = 18425,
        selectedManagedModelID: String = "qwen2.5-3b-instruct-q4_k_m",
        customGGUFPath: String = "",
        externalLLMEndpoint: String = "http://127.0.0.1:11434/v1",
        externalLLMModelName: String = "qwen2.5:7b",
        lastAnnualReviewDate: Date? = nil
    ) {
        self.baseCurrency = baseCurrency
        self.bandPreset = bandPreset
        self.customLowerBand = customLowerBand
        self.customUpperBand = customUpperBand
        self.rebalanceStyle = rebalanceStyle
        self.observationInterval = observationInterval
        self.notificationsEnabled = notificationsEnabled
        self.notifyOnApproachingBand = notifyOnApproachingBand
        self.notifyPeriodicDigest = notifyPeriodicDigest
        self.keepInMenuBarOnClose = keepInMenuBarOnClose
        self.interceptQuitToMenuBar = interceptQuitToMenuBar
        self.hideDockIconWhenClosed = hideDockIconWhenClosed
        self.showStatusTextInMenuBar = showStatusTextInMenuBar
        self.llmBackendMode = llmBackendMode
        self.preferredMirrorForModels = preferredMirrorForModels
        self.localServerPort = localServerPort
        self.selectedManagedModelID = selectedManagedModelID
        self.customGGUFPath = customGGUFPath
        self.externalLLMEndpoint = externalLLMEndpoint
        self.externalLLMModelName = externalLLMModelName
        self.lastAnnualReviewDate = lastAnnualReviewDate
    }

    public var effectiveLowerBand: Double {
        switch bandPreset {
        case .standard35_15: return 0.15
        case .tight30_20: return 0.20
        case .custom: return min(max(customLowerBand, 0.05), 0.24)
        }
    }

    public var effectiveUpperBand: Double {
        switch bandPreset {
        case .standard35_15: return 0.35
        case .tight30_20: return 0.30
        case .custom: return max(min(customUpperBand, 0.60), 0.26)
        }
    }

    public var approachingMargin: Double {
        switch bandPreset {
        case .standard35_15: return 0.02
        case .tight30_20: return 0.015
        case .custom: return 0.02
        }
    }
}

/// 历史定期观测快照
public struct PortfolioSnapshot: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var timestamp: Date
    public var baseCurrency: CurrencyCode
    public var totalValue: Double
    public var categoryValues: [AssetCategory: Double]
    public var categoryWeights: [AssetCategory: Double]
    public var triggeredRebalance: Bool
    public var note: String?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        baseCurrency: CurrencyCode,
        totalValue: Double,
        categoryValues: [AssetCategory: Double],
        categoryWeights: [AssetCategory: Double],
        triggeredRebalance: Bool,
        note: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.baseCurrency = baseCurrency
        self.totalValue = totalValue
        self.categoryValues = categoryValues
        self.categoryWeights = categoryWeights
        self.triggeredRebalance = triggeredRebalance
        self.note = note
    }
}

/// 本地 LLM 调仓分析历史记录
public struct AIAnalysisRecord: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var createdAt: Date
    public var modelName: String
    public var promptFocus: String
    public var responseMarkdown: String
    public var snapshotTotalValue: Double
    public var baseCurrency: CurrencyCode

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        modelName: String,
        promptFocus: String,
        responseMarkdown: String,
        snapshotTotalValue: Double,
        baseCurrency: CurrencyCode
    ) {
        self.id = id
        self.createdAt = createdAt
        self.modelName = modelName
        self.promptFocus = promptFocus
        self.responseMarkdown = responseMarkdown
        self.snapshotTotalValue = snapshotTotalValue
        self.baseCurrency = baseCurrency
    }
}
