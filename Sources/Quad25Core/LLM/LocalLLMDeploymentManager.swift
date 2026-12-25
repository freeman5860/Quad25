import Foundation
import Observation

/// 开源大模型下载（支持断点续传、镜像切换、HuggingFace Hub 实时搜索与精确文件名自动解析）与本地 llama.cpp Metal 一键部署管理器
@MainActor
@Observable
public final class LocalLLMDeploymentManager {
    public let modelsDirectoryURL: URL
    public let runtimeDirectoryURL: URL

    public private(set) var detectedServerBinaryPath: String?
    public private(set) var detectedBrewPath: String?
    public private(set) var hardwareProfile: DeviceHardwareProfile
    public var hostUnifiedMemoryGB: Int { hardwareProfile.totalRAMRoundedGB }
    public private(set) var downloadedFileNames: Set<String> = []
    public private(set) var activeDownloads: [String: ModelDownloadProgress] = [:]
    public private(set) var downloadErrors: [String: String] = [:]
    public private(set) var deploymentState: LocalServerDeploymentState = .stopped
    public private(set) var serverLogs: [String] = []

    // 在线 Hugging Face / hf-mirror GGUF 模型实时检索状态
    public private(set) var isSearchingHub: Bool = false
    public private(set) var hubSearchResults: [HubModelSearchResult] = []
    public private(set) var hubSearchError: String?
    public private(set) var loadingFilesForRepoIDs: Set<String> = []
    public private(set) var hubRepoFiles: [String: [HubGGUFFileItem]] = [:]

    private var downloadTasks: [String: Task<Void, Never>] = [:]
    private var serverProcess: Process?
    private var outputPipe: Pipe?

    public init(baseAppSupportURL: URL? = nil) {
        let root: URL
        if let baseAppSupportURL {
            root = baseAppSupportURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            root = appSupport.appendingPathComponent("Quad25", isDirectory: true)
        }
        self.modelsDirectoryURL = root.appendingPathComponent("Models", isDirectory: true)
        self.runtimeDirectoryURL = root.appendingPathComponent("Runtime", isDirectory: true)
        try? FileManager.default.createDirectory(at: modelsDirectoryURL, withIntermediateDirectories: true)
        self.hardwareProfile = DeviceHardwareProfile.detectCurrentMac(modelsDirectoryURL: modelsDirectoryURL)
        refreshEnvironmentAndModels()
    }

    // MARK: - 环境与模型扫描

    public func refreshEnvironmentAndModels() {
        detectedServerBinaryPath = Self.locateLlamaServerBinary(runtimeDirectoryURL: runtimeDirectoryURL)
        detectedBrewPath = Self.locateHomebrewBinary()
        hardwareProfile = DeviceHardwareProfile.detectCurrentMac(modelsDirectoryURL: modelsDirectoryURL)

        var files: Set<String> = []
        if let items = try? FileManager.default.contentsOfDirectory(atPath: modelsDirectoryURL.path) {
            for item in items where item.lowercased().hasSuffix(".gguf") {
                files.insert(item)
            }
        }
        downloadedFileNames = files
    }

    public static func locateLlamaServerBinary(runtimeDirectoryURL: URL) -> String? {
        var candidates: [String] = []
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("bin/llama-server").path {
            candidates.append(bundled)
        }
        candidates.append(runtimeDirectoryURL.appendingPathComponent("bin/llama-server").path)
        candidates.append("/opt/homebrew/bin/llama-server")
        candidates.append("/usr/local/bin/llama-server")

        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    public static func locateHomebrewBinary() -> String? {
        for path in ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"] {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    /// 匹配已下载的本地模型文件（兼容原文件名或自动解析后的同系列量化变体名）
    public func resolvedLocalModelURL(for spec: ManagedLLMModelSpec) -> URL? {
        let exact = modelsDirectoryURL.appendingPathComponent(spec.fileName)
        if FileManager.default.fileExists(atPath: exact.path) {
            return exact
        }
        let stemPrefix = spec.fileName
            .replacingOccurrences(of: "-Q4_K_M.gguf", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: ".gguf", with: "", options: .caseInsensitive)
            .lowercased()
        if let matched = downloadedFileNames.first(where: { name in
            let lower = name.lowercased()
            return lower.hasPrefix(stemPrefix) && !lower.contains("mmproj") && !lower.contains("dflash")
        }) {
            let url = modelsDirectoryURL.appendingPathComponent(matched)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    public func localModelURL(for spec: ManagedLLMModelSpec) -> URL {
        resolvedLocalModelURL(for: spec) ?? modelsDirectoryURL.appendingPathComponent(spec.fileName)
    }

    public func isModelDownloaded(_ spec: ManagedLLMModelSpec) -> Bool {
        resolvedLocalModelURL(for: spec) != nil
    }

    public func isFileDownloaded(fileName: String) -> Bool {
        downloadedFileNames.contains(fileName) &&
        FileManager.default.fileExists(atPath: modelsDirectoryURL.appendingPathComponent(fileName).path)
    }

    /// 评估精选模型与当前 Mac 硬件（芯片 / Metal 显存上限 / 磁盘空间）的适配等级
    public func assessCompatibility(for spec: ManagedLLMModelSpec) -> ModelCompatibilityAssessment {
        hardwareProfile.assess(spec: spec, isAlreadyDownloaded: isModelDownloaded(spec))
    }

    /// 评估全网搜索到的任意 .gguf 文件与当前 Mac 硬件的适配等级
    public func assessCompatibility(for hubFile: HubGGUFFileItem) -> ModelCompatibilityAssessment {
        hardwareProfile.assess(hubFile: hubFile, isAlreadyDownloaded: isFileDownloaded(fileName: hubFile.fileName))
    }

    /// 获取目录下全部可用 .gguf 文件列表（含精选、在线检索下载及本地导入的模型）
    public func allLocalGGUFFiles() -> [URL] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: modelsDirectoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return urls
            .filter { url in
                let lower = url.lastPathComponent.lowercased()
                return lower.hasSuffix(".gguf") && !lower.contains("mmproj") && !lower.contains("dflash")
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public func partialBytesOnDisk(for spec: ManagedLLMModelSpec) -> Int64 {
        let partURL = modelsDirectoryURL.appendingPathComponent("\(spec.fileName).part")
        if let attrs = try? FileManager.default.attributesOfItem(atPath: partURL.path),
           let size = attrs[.size] as? Int64 {
            return size
        }
        return 0
    }

    // MARK: - Hugging Face / hf-mirror 在线模型库实时搜索

    public func searchHubModels(query: String, mirror: ModelDownloadMirror) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isSearchingHub = true
        hubSearchError = nil
        defer { isSearchingHub = false }

        let fallbackMirror: ModelDownloadMirror = (mirror == .hfMirror) ? .huggingFaceOfficial : .hfMirror
        do {
            let results = try await Self.fetchHubSearchResults(query: trimmed, mirror: mirror)
            hubSearchResults = results
            if results.isEmpty {
                hubSearchError = "未检索到包含「\(trimmed)」的 GGUF 开源仓库，可尝试更换关键词（如 Qwen4、Muse-Glimmer、Qwen3.5、Gemma-4）。"
            }
        } catch {
            do {
                let results = try await Self.fetchHubSearchResults(query: trimmed, mirror: fallbackMirror)
                hubSearchResults = results
                if results.isEmpty {
                    hubSearchError = "未检索到包含「\(trimmed)」的 GGUF 开源仓库。"
                }
            } catch {
                hubSearchError = "在线检索失败：\(error.localizedDescription)"
            }
        }
    }

    public func loadHubGGUFFiles(for repoID: String, mirror: ModelDownloadMirror) async {
        guard !loadingFilesForRepoIDs.contains(repoID) else { return }
        loadingFilesForRepoIDs.insert(repoID)
        defer { loadingFilesForRepoIDs.remove(repoID) }

        let fallbackMirror: ModelDownloadMirror = (mirror == .hfMirror) ? .huggingFaceOfficial : .hfMirror
        if let files = try? await Self.fetchRepoGGUFFiles(repoID: repoID, mirror: mirror), !files.isEmpty {
            hubRepoFiles[repoID] = files
            return
        }
        if let files = try? await Self.fetchRepoGGUFFiles(repoID: repoID, mirror: fallbackMirror) {
            hubRepoFiles[repoID] = files
        }
    }

    public func startHubFileDownload(file: HubGGUFFileItem, mirror: ModelDownloadMirror) {
        let taskID = "hub:\(file.fileName)"
        guard downloadTasks[taskID] == nil else { return }

        let encodedPath = file.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? file.path
        let fallbackMirror: ModelDownloadMirror = (mirror == .hfMirror) ? .huggingFaceOfficial : .hfMirror
        guard let primaryURL = URL(string: "\(mirror.baseHost)/\(file.repoID)/resolve/main/\(encodedPath)?download=true") else {
            downloadErrors[taskID] = "无效的远端文件路径"
            return
        }
        let fallbackURL = URL(string: "\(fallbackMirror.baseHost)/\(file.repoID)/resolve/main/\(encodedPath)?download=true")
        startFileDownload(
            taskID: taskID,
            remoteURL: primaryURL,
            destinationFileName: file.fileName,
            fallbackURL: fallbackURL
        )
    }

    nonisolated private static func fetchHubSearchResults(query: String, mirror: ModelDownloadMirror) async throws -> [HubModelSearchResult] {
        var components = URLComponents(string: "\(mirror.baseHost)/api/models")!
        components.queryItems = [
            URLQueryItem(name: "search", value: query),
            URLQueryItem(name: "filter", value: "gguf"),
            URLQueryItem(name: "sort", value: "downloads"),
            URLQueryItem(name: "direction", value: "-1"),
            URLQueryItem(name: "limit", value: "12")
        ]
        guard let url = components.url else { return [] }

        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("Quad25/1.0 (macOS; Apple Silicon)", forHTTPHeaderField: "User-Agent")

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw DownloadFailure(message: "Hub 搜索接口暂不可达")
        }

        guard let array = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }

        return array.compactMap { item in
            guard let id = item["id"] as? String else { return nil }
            let downloads = item["downloads"] as? Int ?? 0
            let likes = item["likes"] as? Int ?? 0
            let lastMod = item["lastModified"] as? String
            return HubModelSearchResult(id: id, downloads: downloads, likes: likes, lastModified: lastMod)
        }
    }

    nonisolated private static func fetchRepoGGUFFiles(repoID: String, mirror: ModelDownloadMirror) async throws -> [HubGGUFFileItem] {
        guard let url = URL(string: "\(mirror.baseHost)/api/models/\(repoID)/tree/main?recursive=true") else {
            return []
        }

        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("Quad25/1.0 (macOS; Apple Silicon)", forHTTPHeaderField: "User-Agent")

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw DownloadFailure(message: "读取仓库文件树失败")
        }

        guard let array = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }

        var items: [HubGGUFFileItem] = []
        for entry in array {
            guard let path = entry["path"] as? String else { continue }
            let lower = path.lowercased()
            guard lower.hasSuffix(".gguf") else { continue }
            // 过滤视觉 projector、投机解码草稿头以及多分片权重（当前单文件一键部署优先单文件 .gguf）
            if lower.contains("mmproj") || lower.contains("dflash") || lower.contains("-of-000") {
                continue
            }
            var sizeBytes: Int64 = 0
            if let lfs = entry["lfs"] as? [String: Any], let lfsSize = lfs["size"] as? Int64 {
                sizeBytes = lfsSize
            } else if let lfs = entry["lfs"] as? [String: Any], let lfsNum = lfs["size"] as? NSNumber {
                sizeBytes = lfsNum.int64Value
            } else if let s = entry["size"] as? Int64 {
                sizeBytes = s
            } else if let sNum = entry["size"] as? NSNumber {
                sizeBytes = sNum.int64Value
            }
            items.append(HubGGUFFileItem(repoID: repoID, path: path, sizeBytes: sizeBytes))
        }

        // 将 Q4_K_M / UD-Q4_K_M 排在最前面，其余按体积升序
        return items.sorted { a, b in
            let scoreA = Self.quantPreferenceScore(fileName: a.fileName)
            let scoreB = Self.quantPreferenceScore(fileName: b.fileName)
            if scoreA != scoreB { return scoreA > scoreB }
            return a.sizeBytes < b.sizeBytes
        }
    }

    nonisolated private static func quantPreferenceScore(fileName: String) -> Int {
        let up = fileName.uppercased()
        if up.contains("UD-Q4_K_M") { return 100 }
        if up.contains("Q4_K_M") { return 95 }
        if up.contains("UD-Q4_K_XL") { return 90 }
        if up.contains("Q4_K_S") || up.contains("IQ4_XS") || up.contains("INT4") { return 80 }
        if up.contains("Q5_K_M") { return 70 }
        if up.contains("Q8_0") { return 60 }
        return 30
    }

    // MARK: - 一键安装 / 升级本地推理引擎 (llama.cpp)

    public func installLlamaCppRuntimeViaHomebrew() async {
        refreshEnvironmentAndModels()
        if detectedServerBinaryPath != nil {
            appendLog("✅ 已检测到本地 llama-server 引擎：\(detectedServerBinaryPath!)")
            return
        }
        guard let brewPath = detectedBrewPath else {
            deploymentState = .failed(message: "未检测到 Homebrew，请先安装 Homebrew (brew.sh) 或配置外部 Ollama/LM Studio 接口。")
            return
        }

        deploymentState = .installingRuntime(status: "正在通过 Homebrew 安装最新版 llama.cpp 引擎...")
        appendLog("▶ 开始执行：\(brewPath) install llama.cpp")

        let exitCode = await runBrewCommand(brewPath: brewPath, args: ["install", "llama.cpp"])
        refreshEnvironmentAndModels()
        if exitCode == 0, let bin = detectedServerBinaryPath {
            deploymentState = .stopped
            appendLog("✅ llama.cpp Metal 推理引擎安装成功：\(bin)")
        } else {
            deploymentState = .failed(message: "llama.cpp 自动安装未完成（退出码 \(exitCode)），请查看日志面板。")
        }
    }

    /// 升级本地 llama.cpp 到最新版以支持最新发布的 2026 模型架构（如 Qwen4 / Muse / Gemma 4）
    public func upgradeLlamaCppRuntimeViaHomebrew() async {
        guard let brewPath = detectedBrewPath else {
            appendLog("⚠️ 未检测到 Homebrew，无法自动升级 llama.cpp。")
            return
        }
        stopServer()
        deploymentState = .installingRuntime(status: "正在通过 Homebrew 升级 llama.cpp 至最新版...")
        appendLog("▶ 开始执行：\(brewPath) upgrade llama.cpp")
        let exitCode = await runBrewCommand(brewPath: brewPath, args: ["upgrade", "llama.cpp"])
        refreshEnvironmentAndModels()
        deploymentState = .stopped
        if exitCode == 0 {
            appendLog("✅ llama.cpp 已更新至最新版本！")
        } else {
            appendLog("ℹ️ brew upgrade 结束（退出码 \(exitCode)），若已是最新则无需操作。")
        }
    }

    private func runBrewCommand(brewPath: String, args: [String]) async -> Int32 {
        await Task.detached { () -> Int32 in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: brewPath)
            proc.arguments = args
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = pipe
            do {
                try proc.run()
                let handle = pipe.fileHandleForReading
                while proc.isRunning {
                    let data = handle.availableData
                    if !data.isEmpty, let line = String(data: data, encoding: .utf8) {
                        await MainActor.run {
                            self.appendRawChunkToLogs(line)
                        }
                    } else {
                        try? await Task.sleep(nanoseconds: 200_000_000)
                    }
                }
                proc.waitUntilExit()
                return proc.terminationStatus
            } catch {
                await MainActor.run {
                    self.appendLog("❌ 执行 brew 命令失败：\(error.localizedDescription)")
                }
                return -1
            }
        }.value
    }

    // MARK: - 开源 GGUF 模型智能解析 + 断点续传下载器

    public func startDownload(spec: ManagedLLMModelSpec, mirror: ModelDownloadMirror) {
        guard downloadTasks[spec.id] == nil else { return }
        downloadErrors.removeValue(forKey: spec.id)

        // 预先占位进度条，避免在解析仓库文件树期间界面无反馈
        activeDownloads[spec.id] = ModelDownloadProgress(
            modelID: spec.id,
            downloadedBytes: partialBytesOnDisk(for: spec),
            totalBytes: 0,
            speedBytesPerSec: 0
        )

        let task = Task { [weak self] in
            guard let self else { return }
            self.appendLog("🔍 正在校验 \(spec.displayName) 在线仓库精确 GGUF 文件名...")

            let fallbackMirror: ModelDownloadMirror = (mirror == .hfMirror) ? .huggingFaceOfficial : .hfMirror
            var resolvedRepo = spec.repoID
            var resolvedPath = spec.fileName
            var resolvedFileName = spec.fileName

            let candidateRepos = [spec.repoID] + spec.fallbackRepoIDs
            var foundExactOnHub = false
            for repo in candidateRepos {
                if Task.isCancelled { return }
                var files = (try? await Self.fetchRepoGGUFFiles(repoID: repo, mirror: mirror)) ?? []
                if files.isEmpty {
                    files = (try? await Self.fetchRepoGGUFFiles(repoID: repo, mirror: fallbackMirror)) ?? []
                }
                if let exactMatch = files.first(where: { $0.fileName.caseInsensitiveCompare(spec.fileName) == .orderedSame }) {
                    resolvedRepo = repo
                    resolvedPath = exactMatch.path
                    resolvedFileName = exactMatch.fileName
                    foundExactOnHub = true
                    break
                } else if let bestQuant = files.first {
                    resolvedRepo = repo
                    resolvedPath = bestQuant.path
                    resolvedFileName = bestQuant.fileName
                    foundExactOnHub = true
                    break
                }
            }

            if Task.isCancelled { return }

            if foundExactOnHub {
                self.appendLog("📦 已自动锁定最新可用权重：\(resolvedRepo) / \(resolvedFileName)")
            }

            guard let primaryURL = spec.downloadURL(using: mirror, overrideRepoID: resolvedRepo, overrideFileName: resolvedPath) else {
                self.downloadErrors[spec.id] = "无效的模型下载链接"
                self.downloadTasks.removeValue(forKey: spec.id)
                self.activeDownloads.removeValue(forKey: spec.id)
                return
            }
            let fallbackURL = spec.downloadURL(using: fallbackMirror, overrideRepoID: resolvedRepo, overrideFileName: resolvedPath)

            await self.runDownloadPipeline(
                taskID: spec.id,
                remoteURL: primaryURL,
                destinationFileName: resolvedFileName,
                fallbackURL: fallbackURL
            )
        }
        downloadTasks[spec.id] = task
    }

    /// 支持用户粘贴任意自定义开源 GGUF 直链下载
    public func startCustomURLDownload(urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else {
            downloadErrors["custom"] = "请输入合法的 https:// 模型 GGUF 下载链接"
            return
        }
        var fileName = url.lastPathComponent
        if !fileName.lowercased().hasSuffix(".gguf") {
            fileName = "custom-model-\(Int(Date().timeIntervalSince1970)).gguf"
        }
        let taskID = "custom:\(fileName)"
        startFileDownload(taskID: taskID, remoteURL: url, destinationFileName: fileName, fallbackURL: nil)
    }

    public func cancelDownload(modelID: String) {
        downloadTasks[modelID]?.cancel()
        downloadTasks.removeValue(forKey: modelID)
        activeDownloads.removeValue(forKey: modelID)
        appendLog("⏸ 已暂停模型下载（已下载分片保留在本地，随时可断点续传）：\(modelID)")
    }

    public func deleteDownloadedModel(fileName: String) throws {
        if case .running(_, let runningPath, _) = deploymentState,
           URL(fileURLWithPath: runningPath).lastPathComponent == fileName {
            stopServer()
        }
        let targetURL = modelsDirectoryURL.appendingPathComponent(fileName)
        let partURL = modelsDirectoryURL.appendingPathComponent("\(fileName).part")
        if FileManager.default.fileExists(atPath: targetURL.path) {
            try FileManager.default.removeItem(at: targetURL)
        }
        if FileManager.default.fileExists(atPath: partURL.path) {
            try FileManager.default.removeItem(at: partURL)
        }
        refreshEnvironmentAndModels()
    }

    /// 导入本地已有 .gguf 模型（优先符号链接避免双倍占用磁盘空间）
    public func importExistingGGUF(from externalURL: URL) throws -> URL {
        try FileManager.default.createDirectory(at: modelsDirectoryURL, withIntermediateDirectories: true)
        let destURL = modelsDirectoryURL.appendingPathComponent(externalURL.lastPathComponent)
        if destURL.standardizedFileURL == externalURL.standardizedFileURL {
            refreshEnvironmentAndModels()
            return destURL
        }
        if FileManager.default.fileExists(atPath: destURL.path) {
            try FileManager.default.removeItem(at: destURL)
        }
        do {
            try FileManager.default.createSymbolicLink(at: destURL, withDestinationURL: externalURL)
        } catch {
            try FileManager.default.copyItem(at: externalURL, to: destURL)
        }
        refreshEnvironmentAndModels()
        return destURL
    }

    private func startFileDownload(
        taskID: String,
        remoteURL: URL,
        destinationFileName: String,
        fallbackURL: URL?
    ) {
        downloadErrors.removeValue(forKey: taskID)
        let partURL = modelsDirectoryURL.appendingPathComponent("\(destinationFileName).part")
        let existingBytes: Int64 = {
            if let attrs = try? FileManager.default.attributesOfItem(atPath: partURL.path),
               let size = attrs[.size] as? Int64 {
                return size
            }
            return 0
        }()

        activeDownloads[taskID] = ModelDownloadProgress(
            modelID: taskID,
            downloadedBytes: existingBytes,
            totalBytes: 0,
            speedBytesPerSec: 0
        )

        let task = Task { [weak self] in
            guard let self else { return }
            await self.runDownloadPipeline(
                taskID: taskID,
                remoteURL: remoteURL,
                destinationFileName: destinationFileName,
                fallbackURL: fallbackURL
            )
        }
        downloadTasks[taskID] = task
    }

    private func runDownloadPipeline(
        taskID: String,
        remoteURL: URL,
        destinationFileName: String,
        fallbackURL: URL?
    ) async {
        let destURL = modelsDirectoryURL.appendingPathComponent(destinationFileName)
        let partURL = modelsDirectoryURL.appendingPathComponent("\(destinationFileName).part")
        try? FileManager.default.createDirectory(at: modelsDirectoryURL, withIntermediateDirectories: true)

        appendLog("⬇️ 开始下载模型 \(destinationFileName)（源：\(remoteURL.host ?? "")）")

        let primaryOutcome = await Self.performResumableDownload(
            taskID: taskID,
            url: remoteURL,
            partURL: partURL,
            destURL: destURL
        ) { progress in
            await MainActor.run {
                self.activeDownloads[taskID] = progress
            }
        }

        if Task.isCancelled { return }

        switch primaryOutcome {
        case .success:
            downloadTasks.removeValue(forKey: taskID)
            activeDownloads.removeValue(forKey: taskID)
            refreshEnvironmentAndModels()
            appendLog("✅ 模型下载完成：\(destinationFileName)")

        case .failure(let primaryErr):
            if let fallbackURL, !Task.isCancelled {
                appendLog("⚠️ 主镜像源下载受阻（\(primaryErr.localizedDescription)），自动切换备用源重试...")
                let fallbackOutcome = await Self.performResumableDownload(
                    taskID: taskID,
                    url: fallbackURL,
                    partURL: partURL,
                    destURL: destURL
                ) { progress in
                    await MainActor.run {
                        self.activeDownloads[taskID] = progress
                    }
                }
                if Task.isCancelled { return }
                switch fallbackOutcome {
                case .success:
                    downloadTasks.removeValue(forKey: taskID)
                    activeDownloads.removeValue(forKey: taskID)
                    refreshEnvironmentAndModels()
                    appendLog("✅ 备用源模型下载完成：\(destinationFileName)")
                    return
                case .failure(let secondErr):
                    downloadErrors[taskID] = secondErr.localizedDescription
                    appendLog("❌ 下载失败：\(secondErr.localizedDescription)")
                }
            } else {
                downloadErrors[taskID] = primaryErr.localizedDescription
                appendLog("❌ 下载失败：\(primaryErr.localizedDescription)")
            }
            downloadTasks.removeValue(forKey: taskID)
            activeDownloads.removeValue(forKey: taskID)
        }
    }

    private struct DownloadFailure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    nonisolated private static func performResumableDownload(
        taskID: String,
        url: URL,
        partURL: URL,
        destURL: URL,
        onProgress: @Sendable @escaping (ModelDownloadProgress) async -> Void
    ) async -> Result<Void, Error> {
        var existingSize: Int64 = 0
        if let attrs = try? FileManager.default.attributesOfItem(atPath: partURL.path),
           let size = attrs[.size] as? Int64 {
            existingSize = size
        }

        var request = URLRequest(url: url)
        request.setValue("Quad25/1.0 (macOS; Apple Silicon)", forHTTPHeaderField: "User-Agent")
        if existingSize > 0 {
            request.setValue("bytes=\(existingSize)-", forHTTPHeaderField: "Range")
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60 * 60 * 6
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        do {
            let (byteStream, response) = try await session.bytes(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .failure(DownloadFailure(message: "未收到有效的 HTTP 响应"))
            }

            if http.statusCode == 416 && existingSize > 10_000_000 {
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try? FileManager.default.removeItem(at: destURL)
                }
                try FileManager.default.moveItem(at: partURL, to: destURL)
                return .success(())
            }

            guard http.statusCode == 200 || http.statusCode == 206 else {
                return .failure(DownloadFailure(message: "服务器返回状态码 HTTP \(http.statusCode)"))
            }

            let isResumed = (http.statusCode == 206 && existingSize > 0)
            let startOffset: Int64 = isResumed ? existingSize : 0
            let expectedRemaining = response.expectedContentLength > 0 ? response.expectedContentLength : 0
            let totalExpected: Int64 = expectedRemaining > 0 ? (startOffset + expectedRemaining) : 0

            if totalExpected > 0 && totalExpected < 1_000_000 {
                return .failure(DownloadFailure(message: "远端文件体积异常（\(totalExpected) 字节），请切换镜像源重试"))
            }

            if !isResumed || !FileManager.default.fileExists(atPath: partURL.path) {
                FileManager.default.createFile(atPath: partURL.path, contents: nil)
            }

            let handle = try FileHandle(forWritingTo: partURL)
            defer { try? handle.close() }
            if isResumed {
                try handle.seekToEnd()
            } else {
                try handle.truncate(atOffset: 0)
            }

            var writtenBytes: Int64 = startOffset
            var buffer = Data()
            buffer.reserveCapacity(262_144)

            var lastReportTime = CFAbsoluteTimeGetCurrent()
            var bytesSinceLastReport: Int64 = 0
            var smoothedSpeed: Double = 0

            for try await byte in byteStream {
                if Task.isCancelled {
                    try? handle.synchronize()
                    return .failure(CancellationError())
                }
                buffer.append(byte)
                if buffer.count >= 262_144 {
                    try handle.write(contentsOf: buffer)
                    writtenBytes += Int64(buffer.count)
                    bytesSinceLastReport += Int64(buffer.count)
                    buffer.removeAll(keepingCapacity: true)

                    let now = CFAbsoluteTimeGetCurrent()
                    let elapsed = now - lastReportTime
                    if elapsed >= 0.35 {
                        let instantSpeed = Double(bytesSinceLastReport) / elapsed
                        smoothedSpeed = smoothedSpeed == 0 ? instantSpeed : (smoothedSpeed * 0.65 + instantSpeed * 0.35)
                        lastReportTime = now
                        bytesSinceLastReport = 0
                        await onProgress(
                            ModelDownloadProgress(
                                modelID: taskID,
                                downloadedBytes: writtenBytes,
                                totalBytes: totalExpected,
                                speedBytesPerSec: smoothedSpeed
                            )
                        )
                    }
                }
            }

            if !buffer.isEmpty {
                try handle.write(contentsOf: buffer)
                writtenBytes += Int64(buffer.count)
                buffer.removeAll()
            }
            try handle.synchronize()
            try handle.close()

            let checkHandle = try FileHandle(forReadingFrom: partURL)
            let magicData = try checkHandle.read(upToCount: 4) ?? Data()
            try? checkHandle.close()
            if String(data: magicData, encoding: .ascii) != "GGUF" {
                try? FileManager.default.removeItem(at: partURL)
                return .failure(DownloadFailure(message: "下载内容非有效 GGUF 模型格式（已自动清理损坏分片），请切换镜像源重试"))
            }

            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.moveItem(at: partURL, to: destURL)
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    // MARK: - 一键本地部署与进程生命周期管理 (llama-server · Metal + Flash Attention + Jinja)

    public func deployAndStartModel(modelURL: URL, displayName: String, port: Int) async {
        refreshEnvironmentAndModels()

        guard FileManager.default.fileExists(atPath: modelURL.path) else {
            deploymentState = .failed(message: "未找到模型文件：\(modelURL.lastPathComponent)")
            return
        }

        guard let serverBin = detectedServerBinaryPath else {
            deploymentState = .failed(message: "尚未安装本地推理引擎 llama-server，请先点击「一键安装本地引擎」。")
            return
        }

        stopServer()

        deploymentState = .starting(modelName: displayName)
        appendLog("🚀 正在部署模型 \(displayName) (端口 \(port) · Metal GPU 全层加速 · Flash Attention · Jinja)...")

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: serverBin)
        proc.arguments = [
            "-m", modelURL.path,
            "--host", "127.0.0.1",
            "--port", "\(port)",
            "-ngl", "99",
            "-fa", "on",
            "--jinja",
            "-c", "16384"
        ]

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] fileHandle in
            let data = fileHandle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor [weak self] in
                self?.appendRawChunkToLogs(chunk)
            }
        }

        proc.terminationHandler = { [weak self] terminatedProc in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.serverProcess === terminatedProc {
                    self.outputPipe?.fileHandleForReading.readabilityHandler = nil
                    self.serverProcess = nil
                    self.outputPipe = nil
                    if case .running = self.deploymentState {
                        self.deploymentState = .stopped
                        self.appendLog("⏹ 本地模型服务已停止（退出码 \(terminatedProc.terminationStatus)）。")
                    }
                }
            }
        }

        do {
            try proc.run()
            self.serverProcess = proc
            self.outputPipe = pipe
        } catch {
            deploymentState = .failed(message: "启动 llama-server 失败：\(error.localizedDescription)")
            appendLog("❌ 启动失败：\(error.localizedDescription)")
            return
        }

        // 轮询 /health 等待模型加载至 Metal 统一内存（30B/35B 大模型放宽至 90 秒）
        let healthURL = URL(string: "http://127.0.0.1:\(port)/health")!
        let checkSession = URLSession(configuration: .ephemeral)
        defer { checkSession.finishTasksAndInvalidate() }

        for _ in 0..<200 {
            if !proc.isRunning {
                deploymentState = .failed(message: "llama-server 意外退出（退出码 \(proc.terminationStatus)），若加载最新 2026 架构模型失败，可点击「升级引擎」更新 llama.cpp。")
                return
            }
            if let (data, resp) = try? await checkSession.data(from: healthURL),
               let http = resp as? HTTPURLResponse,
               http.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               (json["status"] as? String) == "ok" {
                deploymentState = .running(modelName: displayName, modelPath: modelURL.path, port: port)
                appendLog("✅ 模型 \(displayName) 部署就绪！OpenAI 兼容本地接口：http://127.0.0.1:\(port)/v1")
                return
            }
            try? await Task.sleep(nanoseconds: 450_000_000)
        }

        deploymentState = .failed(message: "等待模型加载超时（90秒），请查看实时日志。")
    }

    public func stopServer() {
        outputPipe?.fileHandleForReading.readabilityHandler = nil
        if let proc = serverProcess, proc.isRunning {
            proc.terminate()
            appendLog("⏹ 正在关闭本地 llama-server 服务...")
        }
        serverProcess = nil
        outputPipe = nil
        deploymentState = .stopped
    }

    // MARK: - 日志辅助

    private func appendLog(_ line: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let stamped = "[\(formatter.string(from: Date()))] \(line)"
        serverLogs.append(stamped)
        if serverLogs.count > 160 {
            serverLogs.removeFirst(serverLogs.count - 160)
        }
    }

    private func appendRawChunkToLogs(_ chunk: String) {
        let lines = chunk
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        for line in lines {
            serverLogs.append(line)
        }
        if serverLogs.count > 160 {
            serverLogs.removeFirst(serverLogs.count - 160)
        }
    }
}
