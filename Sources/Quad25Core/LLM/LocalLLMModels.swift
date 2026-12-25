import Foundation

/// 精选开源 GGUF 大模型规格（针对中文财务理解与推理优化）
public struct ManagedLLMModelSpec: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let parameterScale: String
    public let quantization: String
    public let estimatedSizeGB: Double
    public let recommendedRAM: String
    public let repoID: String
    public let fileName: String
    public let summary: String
    public let isRecommendedDefault: Bool

    public init(
        id: String,
        displayName: String,
        parameterScale: String,
        quantization: String,
        estimatedSizeGB: Double,
        recommendedRAM: String,
        repoID: String,
        fileName: String,
        summary: String,
        isRecommendedDefault: Bool = false
    ) {
        self.id = id
        self.displayName = displayName
        self.parameterScale = parameterScale
        self.quantization = quantization
        self.estimatedSizeGB = estimatedSizeGB
        self.recommendedRAM = recommendedRAM
        self.repoID = repoID
        self.fileName = fileName
        self.summary = summary
        self.isRecommendedDefault = isRecommendedDefault
    }

    public func downloadURL(using mirror: ModelDownloadMirror) -> URL? {
        URL(string: "\(mirror.baseHost)/\(repoID)/resolve/main/\(fileName)?download=true")
    }

    public static let curatedCatalog: [ManagedLLMModelSpec] = [
        ManagedLLMModelSpec(
            id: "qwen2.5-3b-instruct-q4_k_m",
            displayName: "Qwen 2.5 · 3B Instruct",
            parameterScale: "3B",
            quantization: "Q4_K_M",
            estimatedSizeGB: 2.10,
            recommendedRAM: "8 GB+ 统一内存",
            repoID: "Qwen/Qwen2.5-3B-Instruct-GGUF",
            fileName: "qwen2.5-3b-instruct-q4_k_m.gguf",
            summary: "推荐首选：中文金融指令遵循能力出色，约 2.1GB 体积，在 Apple Silicon 上秒级吐字且内存占用极低。",
            isRecommendedDefault: true
        ),
        ManagedLLMModelSpec(
            id: "qwen2.5-7b-instruct-q4_k_m",
            displayName: "Qwen 2.5 · 7B Instruct",
            parameterScale: "7B",
            quantization: "Q4_K_M",
            estimatedSizeGB: 4.68,
            recommendedRAM: "16 GB+ 统一内存",
            repoID: "Qwen/Qwen2.5-7B-Instruct-GGUF",
            fileName: "qwen2.5-7b-instruct-q4_k_m.gguf",
            summary: "均衡主力：深度掌握永久组合 16 条黄金法则与四周期分析，行文详实严谨。",
            isRecommendedDefault: false
        ),
        ManagedLLMModelSpec(
            id: "deepseek-r1-distill-qwen-7b-q4_k_m",
            displayName: "DeepSeek-R1 Distill Qwen · 7B",
            parameterScale: "7B (推理链)",
            quantization: "Q4_K_M",
            estimatedSizeGB: 4.68,
            recommendedRAM: "16 GB+ 统一内存",
            repoID: "bartowski/DeepSeek-R1-Distill-Qwen-7B-GGUF",
            fileName: "DeepSeek-R1-Distill-Qwen-7B-Q4_K_M.gguf",
            summary: "深度推理版：具备显式思维链（CoT）推演能力，适合跨币种调仓、节税与资金流入多方案对比。",
            isRecommendedDefault: false
        ),
        ManagedLLMModelSpec(
            id: "qwen2.5-1.5b-instruct-q4_k_m",
            displayName: "Qwen 2.5 · 1.5B Instruct",
            parameterScale: "1.5B",
            quantization: "Q4_K_M",
            estimatedSizeGB: 1.12,
            recommendedRAM: "8 GB 统一内存",
            repoID: "Qwen/Qwen2.5-1.5B-Instruct-GGUF",
            fileName: "qwen2.5-1.5b-instruct-q4_k_m.gguf",
            summary: "超轻常驻版：仅约 1.1GB，适合后台长期常驻菜单栏、随时快速生成调仓简报。",
            isRecommendedDefault: false
        ),
        ManagedLLMModelSpec(
            id: "qwen2.5-0.5b-instruct-q4_k_m",
            displayName: "Qwen 2.5 · 0.5B Instruct（极速体验）",
            parameterScale: "0.5B",
            quantization: "Q4_K_M",
            estimatedSizeGB: 0.49,
            recommendedRAM: "任意 Mac",
            repoID: "Qwen/Qwen2.5-0.5B-Instruct-GGUF",
            fileName: "qwen2.5-0.5b-instruct-q4_k_m.gguf",
            summary: "极速验证版：不到 500MB，数十秒即可下完并一键验证本地部署与对话全链路。",
            isRecommendedDefault: false
        )
    ]
}

/// 模型下载实时进度
public struct ModelDownloadProgress: Equatable, Sendable {
    public let modelID: String
    public let downloadedBytes: Int64
    public let totalBytes: Int64
    public let speedBytesPerSec: Double

    public var fractionCompleted: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(downloadedBytes) / Double(totalBytes)))
    }

    public var formattedProgressText: String {
        let downMB = Double(downloadedBytes) / (1024 * 1024)
        let totalMB = Double(totalBytes) / (1024 * 1024)
        let speedMB = speedBytesPerSec / (1024 * 1024)
        if totalBytes > 0 {
            return String(format: "%.0f / %.0f MB (%.1f%%) · %.1f MB/s", downMB, totalMB, fractionCompleted * 100, max(0, speedMB))
        } else {
            return String(format: "已下载 %.0f MB · %.1f MB/s", downMB, max(0, speedMB))
        }
    }
}

/// 本地推理引擎部署运行状态
public enum LocalServerDeploymentState: Equatable, Sendable {
    case stopped
    case installingRuntime(status: String)
    case starting(modelName: String)
    case running(modelName: String, modelPath: String, port: Int)
    case failed(message: String)

    public var isRunning: Bool {
        if case .running = self { return true }
        return false
    }

    public var badgeText: String {
        switch self {
        case .stopped:
            return "未启动"
        case .installingRuntime(let status):
            return status
        case .starting(let modelName):
            return "正在加载 \(modelName)..."
        case .running(let modelName, _, let port):
            return "运行中 · \(modelName) (:\(port))"
        case .failed(let message):
            return "异常：\(message)"
        }
    }
}
