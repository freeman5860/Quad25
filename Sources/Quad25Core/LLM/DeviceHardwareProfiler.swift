import Foundation
import Metal

/// 当前 Mac 桌面端硬件配置画像（实时读取芯片型号、核心数、统一内存、Metal 显存上限与磁盘余量）
public struct DeviceHardwareProfile: Equatable, Sendable {
    public let chipName: String
    public let isAppleSilicon: Bool
    public let totalCPUCores: Int
    public let performanceCPUCores: Int
    public let totalRAMGB: Double
    public let metalGPUName: String
    /// macOS Metal 实际建议最大可分配显存上限（例如 64GB Mac 通常约为 48GB，而非完整 64GB）
    public let metalMaxWorkingSetGB: Double
    public let availableDiskGB: Double
    /// 估算内存带宽（GB/s），用于推算本地推理速度等级
    public let estimatedMemoryBandwidthGBs: Double

    public init(
        chipName: String,
        isAppleSilicon: Bool,
        totalCPUCores: Int,
        performanceCPUCores: Int,
        totalRAMGB: Double,
        metalGPUName: String,
        metalMaxWorkingSetGB: Double,
        availableDiskGB: Double,
        estimatedMemoryBandwidthGBs: Double
    ) {
        self.chipName = chipName
        self.isAppleSilicon = isAppleSilicon
        self.totalCPUCores = totalCPUCores
        self.performanceCPUCores = performanceCPUCores
        self.totalRAMGB = totalRAMGB
        self.metalGPUName = metalGPUName
        self.metalMaxWorkingSetGB = metalMaxWorkingSetGB
        self.availableDiskGB = availableDiskGB
        self.estimatedMemoryBandwidthGBs = estimatedMemoryBandwidthGBs
    }

    public var totalRAMRoundedGB: Int {
        max(8, Int(round(totalRAMGB)))
    }

    /// 实时探测当前运行的 Mac 硬件配置
    public static func detectCurrentMac(modelsDirectoryURL: URL? = nil) -> DeviceHardwareProfile {
        let chip = sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
        let totalCores = max(1, ProcessInfo.processInfo.processorCount)
        let perfCores = sysctlInt("hw.perflevel0.physicalcpu") ?? totalCores
        let ramGB = Double(ProcessInfo.processInfo.physicalMemory) / (1024 * 1024 * 1024)

        #if arch(arm64)
        let isArm = true
        #else
        let isArm = chip.localizedCaseInsensitiveContains("Apple")
        #endif

        var gpuName = chip
        var metalMaxGB = ramGB * (isArm ? 0.72 : 0.45)
        if let device = MTLCreateSystemDefaultDevice() {
            gpuName = device.name
            let workingSetBytes = device.recommendedMaxWorkingSetSize
            if workingSetBytes > 0 {
                metalMaxGB = Double(workingSetBytes) / (1024 * 1024 * 1024)
            }
        }

        let probeURL = modelsDirectoryURL ?? FileManager.default.homeDirectoryForCurrentUser
        var diskGB: Double = 100
        if let values = try? probeURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]) {
            if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
                diskGB = Double(important) / (1024 * 1024 * 1024)
            } else if let regular = values.volumeAvailableCapacity, regular > 0 {
                diskGB = Double(regular) / (1024 * 1024 * 1024)
            }
        }

        let bandwidth = estimateBandwidthGBs(chipName: chip, isAppleSilicon: isArm)

        return DeviceHardwareProfile(
            chipName: chip,
            isAppleSilicon: isArm,
            totalCPUCores: totalCores,
            performanceCPUCores: perfCores,
            totalRAMGB: ramGB,
            metalGPUName: gpuName,
            metalMaxWorkingSetGB: metalMaxGB,
            availableDiskGB: diskGB,
            estimatedMemoryBandwidthGBs: bandwidth
        )
    }

    private static func estimateBandwidthGBs(chipName: String, isAppleSilicon: Bool) -> Double {
        guard isAppleSilicon else { return 55 }
        let up = chipName.uppercased()
        if up.contains("ULTRA") { return 800 }
        if up.contains("MAX") {
            if up.contains("M4") || up.contains("M5") { return 546 }
            return 400
        }
        if up.contains("PRO") {
            if up.contains("M4") || up.contains("M5") { return 273 }
            if up.contains("M3") { return 150 }
            return 200
        }
        if up.contains("M4") || up.contains("M5") { return 120 }
        return 100
    }

    private static func sysctlString(_ name: String) -> String? {
        var size: Int = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var val: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &val, &size, nil, 0) == 0 else { return nil }
        return Int(val)
    }

    /// 面向用户的硬件等级总结
    public var hardwareTierSummary: String {
        if metalMaxWorkingSetGB >= 40 {
            return "工作站级统一内存，可全速运行 Qwen4-35B-A3B、Muse Glimmer 1.5 30B 等 2026 旗舰模型"
        } else if metalMaxWorkingSetGB >= 20 {
            return "高性能专业级内存，可流畅运行 26B~35B MoE 及 9B~14B 稠密模型"
        } else if metalMaxWorkingSetGB >= 10.5 {
            return "主流 16GB 级内存，推荐 Qwen3.5 9B 或 4B 系列作为日常主力"
        } else {
            return "轻量级内存配置，推荐 Qwen3.5 4B 或 Gemma 4 E4B 以保持系统流畅"
        }
    }
}

/// 单个模型针对当前 Mac 硬件的适配等级
public enum ModelCompatibilityTier: String, Codable, Equatable, Sendable, Comparable {
    case optimal      // 完美适配（≤65% Metal 显存占用，空间充裕）
    case recommended  // 流畅可跑（≤85% Metal 显存占用）
    case tight        // 内存偏紧（85%~102% Metal 显存占用，建议关闭大型应用）
    case incompatible // 超出显存上限或磁盘空间不足

    private var sortRank: Int {
        switch self {
        case .optimal: return 3
        case .recommended: return 2
        case .tight: return 1
        case .incompatible: return 0
        }
    }

    public static func < (lhs: ModelCompatibilityTier, rhs: ModelCompatibilityTier) -> Bool {
        lhs.sortRank < rhs.sortRank
    }

    public var isSmoothlyRunnable: Bool {
        self == .optimal || self == .recommended
    }

    public var badgeTitle: String {
        switch self {
        case .optimal: return "完美适配"
        case .recommended: return "流畅可跑"
        case .tight: return "内存偏紧"
        case .incompatible: return "硬件不兼容"
        }
    }
}

/// 针对特定模型文件生成的动态硬件适配评估结果
public struct ModelCompatibilityAssessment: Equatable, Sendable {
    public let tier: ModelCompatibilityTier
    /// 估算总运行显存占用（权重体积 × 1.15 + KV Cache / Metal 缓冲）
    public let estimatedRuntimeVRAMGB: Double
    /// 占本机 Metal 可用显存池的百分比 (0...2+)
    public let vramUtilizationRatio: Double
    /// 估算生成速度标签（例如 "极速 · ~60+ tok/s" 或 "流畅 · ~14 tok/s"）
    public let estimatedSpeedLabel: String
    /// 一句话中文诊断说明
    public let reasonSummary: String
    /// 磁盘空间是否充足
    public let hasEnoughDiskSpace: Bool
}

public extension DeviceHardwareProfile {

    /// 评估精选模型与当前 Mac 的适配程度
    func assess(spec: ManagedLLMModelSpec, isAlreadyDownloaded: Bool = false) -> ModelCompatibilityAssessment {
        let activeGB = estimateActiveWeightGB(fileSizeGB: spec.estimatedSizeGB, parameterHint: spec.parameterScale)
        return assess(
            fileSizeGB: spec.estimatedSizeGB,
            activeWeightGB: activeGB,
            isAlreadyDownloaded: isAlreadyDownloaded
        )
    }

    /// 评估在线搜索到的任意 `.gguf` 文件与当前 Mac 的适配程度
    func assess(hubFile: HubGGUFFileItem, isAlreadyDownloaded: Bool = false) -> ModelCompatibilityAssessment {
        let sizeGB = hubFile.sizeBytes > 0
            ? Double(hubFile.sizeBytes) / (1024 * 1024 * 1024)
            : 4.5
        let activeGB = estimateActiveWeightGB(fileSizeGB: sizeGB, parameterHint: hubFile.fileName)
        return assess(
            fileSizeGB: sizeGB,
            activeWeightGB: activeGB,
            isAlreadyDownloaded: isAlreadyDownloaded
        )
    }

    /// 核心显存 / 磁盘 / 带宽吞吐适配评估算法
    func assess(
        fileSizeGB: Double,
        activeWeightGB: Double? = nil,
        isAlreadyDownloaded: Bool = false
    ) -> ModelCompatibilityAssessment {
        let safeFileGB = max(0.3, fileSizeGB)
        // 16K 上下文 Flash Attention KV Cache + Metal 计算图开销估算
        let kvOverheadGB = min(3.2, max(0.8, safeFileGB * 0.10 + 0.6))
        let runtimeVRAMGB = safeFileGB * 1.12 + kvOverheadGB
        let ratio = metalMaxWorkingSetGB > 0 ? (runtimeVRAMGB / metalMaxWorkingSetGB) : 2.0

        // 下载需预留文件体积 + 2GB 系统安全缓冲
        let requiredDiskGB = isAlreadyDownloaded ? 0.0 : (safeFileGB + 2.0)
        let hasDisk = availableDiskGB >= requiredDiskGB

        // 估算 Apple Silicon 解码吞吐速度（受内存带宽与每 token 激活权重体积主导）
        let effectiveActiveGB = max(0.8, activeWeightGB ?? safeFileGB)
        let rawTokPerSec = (estimatedMemoryBandwidthGBs * (isAppleSilicon ? 0.68 : 0.35)) / effectiveActiveGB
        let speedLabel: String = {
            if !isAppleSilicon {
                return "CPU 模式 · ~\(max(2, Int(rawTokPerSec))) tok/s"
            }
            if rawTokPerSec >= 55 {
                return String(format: "极速 · ~%d+ tok/s", min(140, Int(rawTokPerSec)))
            } else if rawTokPerSec >= 22 {
                return String(format: "流畅 · ~%d tok/s", Int(rawTokPerSec))
            } else if rawTokPerSec >= 9 {
                return String(format: "稳健 · ~%d tok/s", Int(rawTokPerSec))
            } else {
                return String(format: "偏慢 · ~%d tok/s", max(2, Int(rawTokPerSec)))
            }
        }()

        if !hasDisk {
            return ModelCompatibilityAssessment(
                tier: .incompatible,
                estimatedRuntimeVRAMGB: runtimeVRAMGB,
                vramUtilizationRatio: ratio,
                estimatedSpeedLabel: speedLabel,
                reasonSummary: String(format: "磁盘剩余 %.0f GB，下载此模型至少需预留 %.1f GB 空间", availableDiskGB, requiredDiskGB),
                hasEnoughDiskSpace: false
            )
        }

        if ratio <= 0.65 {
            return ModelCompatibilityAssessment(
                tier: .optimal,
                estimatedRuntimeVRAMGB: runtimeVRAMGB,
                vramUtilizationRatio: ratio,
                estimatedSpeedLabel: speedLabel,
                reasonSummary: String(format: "预计占用 %.1f GB / %.0f GB Metal 显存池，%@，与其它应用并行零压力", runtimeVRAMGB, metalMaxWorkingSetGB, speedLabel),
                hasEnoughDiskSpace: true
            )
        } else if ratio <= 0.85 {
            return ModelCompatibilityAssessment(
                tier: .recommended,
                estimatedRuntimeVRAMGB: runtimeVRAMGB,
                vramUtilizationRatio: ratio,
                estimatedSpeedLabel: speedLabel,
                reasonSummary: String(format: "预计占用 %.1f GB / %.0f GB Metal 显存池，%@，可稳定流畅运行", runtimeVRAMGB, metalMaxWorkingSetGB, speedLabel),
                hasEnoughDiskSpace: true
            )
        } else if ratio <= 1.02 {
            return ModelCompatibilityAssessment(
                tier: .tight,
                estimatedRuntimeVRAMGB: runtimeVRAMGB,
                vramUtilizationRatio: ratio,
                estimatedSpeedLabel: speedLabel,
                reasonSummary: String(format: "预计占用 %.1f GB，接近本机 %.0f GB 显存上限；建议关闭高内存应用或改选更小量化版", runtimeVRAMGB, metalMaxWorkingSetGB),
                hasEnoughDiskSpace: true
            )
        } else {
            return ModelCompatibilityAssessment(
                tier: .incompatible,
                estimatedRuntimeVRAMGB: runtimeVRAMGB,
                vramUtilizationRatio: ratio,
                estimatedSpeedLabel: speedLabel,
                reasonSummary: String(format: "预计需 %.1f GB 运行显存，已超出本机 %.0f GB Metal 显存上限（易卡死或 OOM）", runtimeVRAMGB, metalMaxWorkingSetGB),
                hasEnoughDiskSpace: true
            )
        }
    }

    /// 识别 MoE 稀疏激活参数（如 A3B / A4B / 3B 激活），避免将 MoE 模型误判为稠密模型速度
    private func estimateActiveWeightGB(fileSizeGB: Double, parameterHint: String) -> Double {
        let up = parameterHint.uppercased()
        if up.contains("A3B") || up.contains("3B 激活") {
            return min(fileSizeGB, 2.8)
        }
        if up.contains("A4B") || up.contains("4B 激活") {
            return min(fileSizeGB, 3.6)
        }
        if up.contains("A2B") || up.contains("2B 激活") {
            return min(fileSizeGB, 2.0)
        }
        return fileSizeGB
    }
}
