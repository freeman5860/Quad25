import Foundation

/// 精选开源 GGUF 大模型规格（2026 前沿开源模型阵营，覆盖 8GB~64GB+ Apple Silicon Mac）
public struct ManagedLLMModelSpec: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let architectureTag: String
    public let parameterScale: String
    public let quantization: String
    public let estimatedSizeGB: Double
    public let recommendedRAM: String
    public let minRecommendedRAMGB: Int
    public let repoID: String
    public let fallbackRepoIDs: [String]
    public let fileName: String
    public let summary: String
    public let isRecommendedDefault: Bool

    public init(
        id: String,
        displayName: String,
        architectureTag: String = "2026 开源前沿",
        parameterScale: String,
        quantization: String,
        estimatedSizeGB: Double,
        recommendedRAM: String,
        minRecommendedRAMGB: Int = 8,
        repoID: String,
        fallbackRepoIDs: [String] = [],
        fileName: String,
        summary: String,
        isRecommendedDefault: Bool = false
    ) {
        self.id = id
        self.displayName = displayName
        self.architectureTag = architectureTag
        self.parameterScale = parameterScale
        self.quantization = quantization
        self.estimatedSizeGB = estimatedSizeGB
        self.recommendedRAM = recommendedRAM
        self.minRecommendedRAMGB = minRecommendedRAMGB
        self.repoID = repoID
        self.fallbackRepoIDs = fallbackRepoIDs
        self.fileName = fileName
        self.summary = summary
        self.isRecommendedDefault = isRecommendedDefault
    }

    public func downloadURL(using mirror: ModelDownloadMirror, overrideRepoID: String? = nil, overrideFileName: String? = nil) -> URL? {
        let repo = overrideRepoID ?? repoID
        let file = overrideFileName ?? fileName
        let encodedFile = file.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? file
        return URL(string: "\(mirror.baseHost)/\(repo)/resolve/main/\(encodedFile)?download=true")
    }

    /// 2026 最新开源前沿模型精选列表（支持下载时自动从仓库解析精确文件名以防上游改名）
    public static let curatedCatalog: [ManagedLLMModelSpec] = [
        ManagedLLMModelSpec(
            id: "qwen4-35b-a3b-q4_k_m",
            displayName: "Qwen4 · 35B-A3B (MoE)",
            architectureTag: "2026 旗舰 MoE",
            parameterScale: "35B 总参 / 3B 激活",
            quantization: "Q4_K_M",
            estimatedSizeGB: 21.5,
            recommendedRAM: "32 GB+ 统一内存",
            minRecommendedRAMGB: 32,
            repoID: "bartowski/Qwen4-35B-A3B-GGUF",
            fallbackRepoIDs: [
                "HeptaPsyche/Qwen4-35B-A3B-EPS-Q4_K_M-GGUF",
                "unsloth/Qwen4-35B-A3B-GGUF",
                "Chungulus/Qwen4-35B-A3B-Q4_K_M-GGUF"
            ],
            fileName: "Qwen4-35B-A3B-Q4_K_M.gguf",
            summary: "2026 旗舰首选：阿里最新 Qwen4 稀疏混合专家架构，仅激活 3B 参数即可输出旗舰级中文金融与调仓推演，支持超长上下文，在 32GB/64GB Mac 上吐字极快。",
            isRecommendedDefault: true
        ),
        ManagedLLMModelSpec(
            id: "muse-glimmer-1.5-30b-q4_k_m",
            displayName: "Muse Glimmer 1.5 · 30B",
            architectureTag: "Meta 2026 旗舰",
            parameterScale: "30B 稠密",
            quantization: "Q4_K_M",
            estimatedSizeGB: 18.5,
            recommendedRAM: "32 GB+ 统一内存",
            minRecommendedRAMGB: 32,
            repoID: "ggml-org/Muse-Glimmer-1.5-30B-GGUF",
            fallbackRepoIDs: [
                "unsloth/Muse-Glimmer-1.5-30B-GGUF",
                "meta-models/Muse-Glimmer-1.5-30B-GGUF",
                "lmstudio-community/Muse-Glimmer-1.5-30B-GGUF"
            ],
            fileName: "Muse-Glimmer-1.5-30B-Q4_K_M.gguf",
            summary: "Meta 2026 年 12 月最新开源 30B 稠密强推理模型，原生 1M 上下文窗口，擅长多步骤逻辑分析、压力测试与跨市场资产组合深度复盘。",
            isRecommendedDefault: false
        ),
        ManagedLLMModelSpec(
            id: "qwen3.5-9b-q4_k_m",
            displayName: "Qwen3.5 · 9B",
            architectureTag: "2026 均衡主力",
            parameterScale: "9B 稠密",
            quantization: "Q4_K_M",
            estimatedSizeGB: 5.68,
            recommendedRAM: "16 GB+ 统一内存",
            minRecommendedRAMGB: 16,
            repoID: "unsloth/Qwen3.5-9B-GGUF",
            fallbackRepoIDs: [
                "lmstudio-community/Qwen3.5-9B-GGUF",
                "ggml-org/Qwen3.5-9B-GGUF"
            ],
            fileName: "Qwen3.5-9B-Q4_K_M.gguf",
            summary: "16GB Mac 甜点主力：新一代混合 Gated DeltaNet 架构，仅约 5.7GB 体积即大幅超越上代 14B/32B 模型，中文金融指令遵循极其稳健。",
            isRecommendedDefault: true
        ),
        ManagedLLMModelSpec(
            id: "gemma-4-26b-a4b-it-q4_k_m",
            displayName: "Gemma 4 · 26B-A4B (MoE)",
            architectureTag: "Google 2026 MoE",
            parameterScale: "26B 总参 / 4B 激活",
            quantization: "Q4_K_M",
            estimatedSizeGB: 16.2,
            recommendedRAM: "24 GB+ 统一内存",
            minRecommendedRAMGB: 24,
            repoID: "unsloth/gemma-4-26B-A4B-it-GGUF",
            fallbackRepoIDs: [
                "unsloth/gemma-4-26B-A4B-it-qat-GGUF",
                "ggml-org/gemma-4-26B-A4B-it-GGUF"
            ],
            fileName: "gemma-4-26B-A4B-it-Q4_K_M.gguf",
            summary: "Google 2026 混合思考 MoE 模型，每 Token 仅激活 4B 参数，兼顾细腻的英文/中文投资逻辑剖析与极高的本地生成速度。",
            isRecommendedDefault: false
        ),
        ManagedLLMModelSpec(
            id: "qwen3.5-4b-q4_k_m",
            displayName: "Qwen3.5 · 4B",
            architectureTag: "2026 轻量常驻",
            parameterScale: "4B 稠密",
            quantization: "Q4_K_M",
            estimatedSizeGB: 2.74,
            recommendedRAM: "8 GB+ 统一内存",
            minRecommendedRAMGB: 8,
            repoID: "unsloth/Qwen3.5-4B-GGUF",
            fallbackRepoIDs: [
                "ggml-org/Qwen3.5-4B-GGUF",
                "lmstudio-community/Qwen3.5-4B-GGUF"
            ],
            fileName: "Qwen3.5-4B-Q4_K_M.gguf",
            summary: "轻量秒启版：约 2.7GB 极低内存占用，适合长期常驻后台或 8GB/16GB 轻薄本随时生成 4×25% 防火墙巡检简报。",
            isRecommendedDefault: false
        ),
        ManagedLLMModelSpec(
            id: "gemma-4-e4b-it-q4_k_m",
            displayName: "Gemma 4 · E4B",
            architectureTag: "Google 2026 端侧",
            parameterScale: "4B 端侧混合思考",
            quantization: "Q4_K_M",
            estimatedSizeGB: 2.95,
            recommendedRAM: "8 GB+ 统一内存",
            minRecommendedRAMGB: 8,
            repoID: "unsloth/gemma-4-E4B-it-GGUF",
            fallbackRepoIDs: [
                "ggml-org/gemma-4-E4B-it-GGUF"
            ],
            fileName: "gemma-4-E4B-it-Q4_K_M.gguf",
            summary: "Google 2026 端侧高效模型，下载快、发热低，适合快速验证本地 Metal 推理或日常轻量策略问答。",
            isRecommendedDefault: false
        )
    ]
}

/// Hugging Face / hf-mirror 在线检索到的 GGUF 仓库摘要
public struct HubModelSearchResult: Identifiable, Equatable, Sendable {
    public let id: String        // repoID, e.g. "unsloth/Qwen4-35B-A3B-GGUF"
    public let downloads: Int
    public let likes: Int
    public let lastModified: String?

    public init(id: String, downloads: Int, likes: Int, lastModified: String? = nil) {
        self.id = id
        self.downloads = downloads
        self.likes = likes
        self.lastModified = lastModified
    }

    public var shortName: String {
        id.components(separatedBy: "/").last ?? id
    }

    public var authorName: String {
        let parts = id.components(separatedBy: "/")
        return parts.count > 1 ? parts[0] : ""
    }
}

/// 单个远端仓库中的具体 .gguf 量化文件条目
public struct HubGGUFFileItem: Identifiable, Equatable, Sendable {
    public let repoID: String
    public let path: String
    public let sizeBytes: Int64

    public var id: String { "\(repoID)/\(path)" }

    public var fileName: String {
        URL(fileURLWithPath: path).lastPathComponent
    }

    public var formattedSize: String {
        guard sizeBytes > 0 else { return "大小未知" }
        let gb = Double(sizeBytes) / (1024 * 1024 * 1024)
        if gb >= 1.0 {
            return String(format: "%.2f GB", gb)
        }
        let mb = Double(sizeBytes) / (1024 * 1024)
        return String(format: "%.0f MB", mb)
    }

    public init(repoID: String, path: String, sizeBytes: Int64) {
        self.repoID = repoID
        self.path = path
        self.sizeBytes = sizeBytes
    }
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
