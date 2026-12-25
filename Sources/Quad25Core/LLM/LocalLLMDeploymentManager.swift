import Foundation
import Observation

/// 开源大模型下载（支持断点续传与镜像切换）与本地 llama.cpp Metal 一键部署管理器
@MainActor
@Observable
public final class LocalLLMDeploymentManager {
    public let modelsDirectoryURL: URL
    public let runtimeDirectoryURL: URL

    public private(set) var detectedServerBinaryPath: String?
    public private(set) var detectedBrewPath: String?
    public private(set) var downloadedFileNames: Set<String> = []
    public private(set) var activeDownloads: [String: ModelDownloadProgress] = [:]
    public private(set) var downloadErrors: [String: String] = [:]
    public private(set) var deploymentState: LocalServerDeploymentState = .stopped
    public private(set) var serverLogs: [String] = []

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
        refreshEnvironmentAndModels()
    }

    // MARK: - 环境与模型扫描

    public func refreshEnvironmentAndModels() {
        detectedServerBinaryPath = Self.locateLlamaServerBinary(runtimeDirectoryURL: runtimeDirectoryURL)
        detectedBrewPath = Self.locateHomebrewBinary()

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

    public func localModelURL(for spec: ManagedLLMModelSpec) -> URL {
        modelsDirectoryURL.appendingPathComponent(spec.fileName)
    }

    public func isModelDownloaded(_ spec: ManagedLLMModelSpec) -> Bool {
        downloadedFileNames.contains(spec.fileName) &&
        FileManager.default.fileExists(atPath: localModelURL(for: spec).path)
    }

    /// 获取目录下全部可用 .gguf 文件列表（含用户自定义下载或导入的模型）
    public func allLocalGGUFFiles() -> [URL] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: modelsDirectoryURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return urls
            .filter { $0.pathExtension.lowercased() == "gguf" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public func partialBytesOnDisk(for spec: ManagedLLMModelSpec) -> Int64 {
        let partURL = modelsDirectoryURL.appendingPathComponent("\(spec.fileName).part")
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: partURL.path),
              let size = attrs[.size] as? Int64 else {
            return 0
        }
        return size
    }

    // MARK: - 一键安装本地推理引擎 (llama.cpp)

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

        deploymentState = .installingRuntime(status: "正在通过 Homebrew 安装 llama.cpp 引擎...")
        appendLog("▶ 开始执行：\(brewPath) install llama.cpp")

        let exitCode = await Task.detached { () -> Int32 in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: brewPath)
            proc.arguments = ["install", "llama.cpp"]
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
                    self.appendLog("❌ 启动安装进程失败：\(error.localizedDescription)")
                }
                return -1
            }
        }.value

        refreshEnvironmentAndModels()
        if exitCode == 0, let bin = detectedServerBinaryPath {
            deploymentState = .stopped
            appendLog("✅ llama.cpp Metal 推理引擎安装成功：\(bin)")
        } else {
            deploymentState = .failed(message: "llama.cpp 自动安装未完成（退出码 \(exitCode)），请查看日志面板。")
        }
    }

    // MARK: - 开源 GGUF 模型断点续传下载器

    public func startDownload(spec: ManagedLLMModelSpec, mirror: ModelDownloadMirror) {
        guard downloadTasks[spec.id] == nil else { return }
        guard let remoteURL = spec.downloadURL(using: mirror) else {
            downloadErrors[spec.id] = "无效的模型下载链接"
            return
        }
        startFileDownload(
            taskID: spec.id,
            remoteURL: remoteURL,
            destinationFileName: spec.fileName,
            fallbackURL: mirror == .hfMirror ? spec.downloadURL(using: .huggingFaceOfficial) : spec.downloadURL(using: .hfMirror)
        )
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

    /// 导入本地已有 .gguf 模型（创建软链接或复制到模型库，避免双倍占用磁盘则优先符号链接）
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
        let destURL = modelsDirectoryURL.appendingPathComponent(destinationFileName)
        let partURL = modelsDirectoryURL.appendingPathComponent("\(destinationFileName).part")

        try? FileManager.default.createDirectory(at: modelsDirectoryURL, withIntermediateDirectories: true)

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
        appendLog("⬇️ 开始下载模型 \(destinationFileName)（源：\(remoteURL.host ?? "")）")

        let task = Task { [weak self] in
            guard let self else { return }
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
                self.downloadTasks.removeValue(forKey: taskID)
                self.activeDownloads.removeValue(forKey: taskID)
                self.refreshEnvironmentAndModels()
                self.appendLog("✅ 模型下载完成：\(destinationFileName)")

            case .failure(let primaryErr):
                if let fallbackURL, !Task.isCancelled {
                    self.appendLog("⚠️ 主镜像源下载受阻（\(primaryErr.localizedDescription)），自动切换备用源重试...")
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
                        self.downloadTasks.removeValue(forKey: taskID)
                        self.activeDownloads.removeValue(forKey: taskID)
                        self.refreshEnvironmentAndModels()
                        self.appendLog("✅ 备用源模型下载完成：\(destinationFileName)")
                        return
                    case .failure(let secondErr):
                        self.downloadErrors[taskID] = secondErr.localizedDescription
                        self.appendLog("❌ 下载失败：\(secondErr.localizedDescription)")
                    }
                } else {
                    self.downloadErrors[taskID] = primaryErr.localizedDescription
                    self.appendLog("❌ 下载失败：\(primaryErr.localizedDescription)")
                }
                self.downloadTasks.removeValue(forKey: taskID)
                self.activeDownloads.removeValue(forKey: taskID)
            }
        }

        downloadTasks[taskID] = task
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

            // 416 表示本地 .part 可能已满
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

            // 防止把小于 1MB 的错误网关 HTML 页面误存为 GGUF 模型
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

            // 校验 GGUF 魔数 ("GGUF" 前4字节)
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

    // MARK: - 一键本地部署与进程生命周期管理 (llama-server)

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

        // 若已有正在运行的托管进程，先平滑停止
        stopServer()

        deploymentState = .starting(modelName: displayName)
        appendLog("🚀 正在部署模型 \(displayName) (端口 \(port) · Metal GPU 全层加速)...")

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: serverBin)
        proc.arguments = [
            "-m", modelURL.path,
            "--host", "127.0.0.1",
            "--port", "\(port)",
            "-ngl", "99",
            "-c", "4096"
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

        // 轮询 /health 等待模型加载至 Metal 显存完成
        let healthURL = URL(string: "http://127.0.0.1:\(port)/health")!
        let checkSession = URLSession(configuration: .ephemeral)
        defer { checkSession.finishTasksAndInvalidate() }

        for _ in 0..<100 {
            if !proc.isRunning {
                deploymentState = .failed(message: "llama-server 意外退出（退出码 \(proc.terminationStatus)），请检查端口占用或模型完整性。")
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

        deploymentState = .failed(message: "等待模型加载超时（45秒），请查看实时日志。")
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
