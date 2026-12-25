import SwiftUI
import AppKit
import UniformTypeIdentifiers
import Quad25Core

// MARK: - 板块 4：本地 LLM 投资调仓分析工作台 + 开源模型下载与一键部署中心

struct AIAdvisorWorkspaceView: View {
    let coordinator: AppCoordinator
    @State private var customQuestion: String = ""
    @State private var selectedHistoryRecord: AIAnalysisRecord?

    var body: some View {
        let vm = coordinator.viewModel
        let llm = vm.llmManager

        HSplitView {
            // 左侧：主分析流式输出与提问区
            VStack(alignment: .leading, spacing: 16) {
                // 顶部模型引擎状态横幅
                HStack(spacing: 12) {
                    Circle()
                        .fill(engineIndicatorColor(vm: vm))
                        .frame(width: 10, height: 10)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.settings.llmBackendMode == .managedLocalModel
                             ? "内置本地引擎：\(llm.deploymentState.badgeText)"
                             : "外部本地接口：\(vm.settings.externalLLMModelName) (\(vm.settings.externalLLMEndpoint))")
                            .font(.subheadline.weight(.semibold))
                        Text("所有持仓市值数据仅在您的 Mac 本地内存与本地大模型间交互，100% 离线隐私安全。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        coordinator.showModelDeploymentSheet = true
                    } label: {
                        Label("下载 / 部署开源大模型", systemImage: "server.rack")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))

                // 4个原书高频场景快捷按钮
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(AIAnalysisTopic.allCases) { topic in
                            Button {
                                selectedHistoryRecord = nil
                                vm.startAIAnalysis(question: topic.defaultPromptQuestion)
                            } label: {
                                Label(topic.title, systemImage: "sparkles")
                            }
                            .buttonStyle(.bordered)
                            .disabled(vm.isAnalyzingWithLLM)
                        }
                    }
                }

                // 错误提示（如尚未下载模型时一键引导打开部署中心）
                if let err = vm.aiErrorMessage {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(err)
                            .font(.callout)
                        Spacer()
                        Button("打开模型下载与部署中心") {
                            coordinator.showModelDeploymentSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.12)))
                }

                // 报告正文区域
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if vm.isAnalyzingWithLLM || !vm.streamingAIResponse.isEmpty {
                            HStack {
                                Label("本地大模型实时调仓分析（\(vm.activeAIModelLabel.isEmpty ? "加载中..." : vm.activeAIModelLabel)）", systemImage: "brain.head.profile")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.blue)
                                Spacer()
                                if vm.isAnalyzingWithLLM {
                                    ProgressView()
                                        .controlSize(.small)
                                    Button("停止生成") {
                                        vm.cancelAIAnalysis()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                            Divider()
                            Text(vm.streamingAIResponse.isEmpty ? "正在唤醒本地模型并推演您的 4×25% 持仓数据，请稍候..." : vm.streamingAIResponse)
                                .font(.body)
                                .lineSpacing(5)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else if let record = selectedHistoryRecord ?? vm.analysisHistory.first {
                            HStack {
                                Text("分析归档 · \(record.modelName) · \(record.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("当时总值：\(record.baseCurrency.format(record.snapshotTotalValue))")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                            }
                            Text("提问：\(record.promptFocus)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Divider()
                            Text(record.responseMarkdown)
                                .font(.body)
                                .lineSpacing(5)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            VStack(spacing: 12) {
                                Image(systemName: "cpu")
                                    .font(.system(size: 40))
                                    .foregroundStyle(.secondary)
                                Text("本地 LLM 永久组合调仓顾问已准备就绪")
                                    .font(.headline)
                                Text("第一步：点击右上角「下载 / 部署开源大模型」一键下载 Qwen 2.5 或 DeepSeek-R1 开源模型并在本机启动；\n第二步：点击上方任一快捷诊断主题或在下方输入您的调仓疑问。")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                        }
                    }
                    .padding(18)
                }
                .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))

                // 底部自由提问框
                HStack(spacing: 10) {
                    TextField("向本地 AI 提问（例如：黄金涨到33%了我要提前卖吗？刚发了5万奖金怎么补仓？）", text: $customQuestion)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            submitCustomQuestion()
                        }

                    Button {
                        submitCustomQuestion()
                    } label: {
                        Label("发送分析", systemImage: "paperplane.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.isAnalyzingWithLLM || customQuestion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(20)
            .frame(minWidth: 560)

            // 右侧：历史分析归档记录
            VStack(alignment: .leading, spacing: 10) {
                Text("历史调仓分析记录")
                    .font(.headline)
                    .padding(.horizontal, 14)
                    .padding(.top, 16)

                if vm.analysisHistory.isEmpty {
                    Text("每次生成的调仓报告将自动保存在本地，方便跨季度对比复盘。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(14)
                    Spacer()
                } else {
                    List(vm.analysisHistory, selection: Binding(
                        get: { selectedHistoryRecord?.id },
                        set: { id in selectedHistoryRecord = vm.analysisHistory.first(where: { $0.id == id }) }
                    )) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.promptFocus)
                                .font(.caption.weight(.medium))
                                .lineLimit(2)
                            HStack {
                                Text(item.modelName)
                                Spacer()
                                Text(item.createdAt, style: .date)
                            }
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 3)
                        .tag(item.id)
                    }
                }
            }
            .frame(minWidth: 220, idealWidth: 250, maxWidth: 300)
        }
    }

    private func submitCustomQuestion() {
        let q = customQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        selectedHistoryRecord = nil
        coordinator.viewModel.startAIAnalysis(question: q)
        customQuestion = ""
    }

    private func engineIndicatorColor(vm: PortfolioViewModel) -> Color {
        if vm.settings.llmBackendMode == .externalOpenAICompatible {
            return .blue
        }
        return vm.llmManager.deploymentState.isRunning ? .green : .orange
    }
}

// MARK: - 开源大模型下载与一键本地部署中心 Sheet

struct ModelDeploymentCenterSheet: View {
    let coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var customURLInput: String = ""
    @State private var showServerLogs: Bool = false

    var body: some View {
        let vm = coordinator.viewModel
        let llm = vm.llmManager

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("开源大模型下载与本地一键部署中心")
                        .font(.title2.weight(.bold))
                    Text("内置断点续传下载器与 llama.cpp Apple Silicon Metal GPU 加速部署，零配置在本地运行开源金融推理模型。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("完成") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            // 模式切换：App 内置托管下载部署 vs 外部 Ollama / LM Studio
            Picker("运行模式", selection: Binding(
                get: { vm.settings.llmBackendMode },
                set: { mode in vm.updateSettings { $0.llmBackendMode = mode } }
            )) {
                ForEach(LLMBackendMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if vm.settings.llmBackendMode == .managedLocalModel {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        // 1. 本地推理引擎状态条
                        runtimeStatusCard(vm: vm, llm: llm)

                        // 2. 下载源镜像切换与目录操作
                        HStack {
                            Picker("模型下载源", selection: Binding(
                                get: { vm.settings.preferredMirrorForModels },
                                set: { m in vm.updateSettings { $0.preferredMirrorForModels = m } }
                            )) {
                                ForEach(ModelDownloadMirror.allCases) { mirror in
                                    Text(mirror.title).tag(mirror)
                                }
                            }
                            .frame(width: 360)

                            Spacer()

                            Button {
                                importLocalGGUFWithPanel(vm: vm, llm: llm)
                            } label: {
                                Label("导入本地 .gguf 文件", systemImage: "folder.badge.plus")
                            }

                            Button {
                                NSWorkspace.shared.open(llm.modelsDirectoryURL)
                            } label: {
                                Label("打开模型文件夹", systemImage: "folder")
                            }
                        }

                        // 3. 精选开源大模型列表
                        VStack(alignment: .leading, spacing: 10) {
                            Text("精选开源模型库（点击下载后即可一键部署启动）")
                                .font(.subheadline.weight(.semibold))

                            ForEach(ManagedLLMModelSpec.curatedCatalog) { spec in
                                curatedModelCard(spec: spec, vm: vm, llm: llm)
                            }
                        }

                        // 4. 自定义 GGUF 链接下载与本地额外模型列表
                        customDownloadAndExtraFilesCard(vm: vm, llm: llm)

                        // 5. 可展开的实时部署日志控制台
                        DisclosureGroup("本地 llama-server 实时运行日志 (\(llm.serverLogs.count) 行)", isExpanded: $showServerLogs) {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 3) {
                                    ForEach(Array(llm.serverLogs.enumerated()), id: \.offset) { _, line in
                                        Text(line)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                                .padding(8)
                            }
                            .frame(height: 140)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.06)))
                        }
                        .font(.caption.weight(.medium))
                    }
                    .padding(.trailing, 4)
                }
            } else {
                // 外部 Ollama / LM Studio 配置面板
                Form {
                    TextField("OpenAI 兼容接口地址", text: Binding(
                        get: { vm.settings.externalLLMEndpoint },
                        set: { ep in vm.updateSettings { $0.externalLLMEndpoint = ep } }
                    ))
                    TextField("模型名称（如 qwen2.5:7b / deepseek-r1:7b）", text: Binding(
                        get: { vm.settings.externalLLMModelName },
                        set: { m in vm.updateSettings { $0.externalLLMModelName = m } }
                    ))
                    Text("提示：Ollama 默认地址为 http://127.0.0.1:11434/v1，LM Studio 默认地址为 http://127.0.0.1:1234/v1。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .formStyle(.grouped)
                Spacer()
            }
        }
        .padding(22)
        .frame(width: 820, height: 660)
        .onAppear {
            llm.refreshEnvironmentAndModels()
        }
    }

    private func runtimeStatusCard(vm: PortfolioViewModel, llm: LocalLLMDeploymentManager) -> some View {
        HStack(spacing: 14) {
            Image(systemName: llm.detectedServerBinaryPath != nil ? "checkmark.seal.fill" : "wrench.and.screwdriver.fill")
                .font(.title2)
                .foregroundStyle(llm.detectedServerBinaryPath != nil ? .green : .orange)

            VStack(alignment: .leading, spacing: 3) {
                if let binPath = llm.detectedServerBinaryPath {
                    Text("本地 Metal 推理引擎就绪：\(binPath)")
                        .font(.callout.weight(.semibold))
                    Text("当前服务状态：\(llm.deploymentState.badgeText)")
                        .font(.caption)
                        .foregroundStyle(llm.deploymentState.isRunning ? Color.green : Color.secondary)
                } else {
                    Text("尚未检测到本地 llama-server 推理引擎")
                        .font(.callout.weight(.semibold))
                    Text("点击右侧按钮可通过 Homebrew 一键自动安装 Apple Silicon Metal 加速版 llama.cpp。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if llm.detectedServerBinaryPath == nil {
                Button {
                    showServerLogs = true
                    Task { await llm.installLlamaCppRuntimeViaHomebrew() }
                } label: {
                    Label("一键安装本地推理引擎", systemImage: "arrow.down.app")
                }
                .buttonStyle(.borderedProminent)
            } else if llm.deploymentState.isRunning {
                Button(role: .destructive) {
                    llm.stopServer()
                } label: {
                    Label("停止当前模型服务", systemImage: "stop.circle")
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
    }

    private func curatedModelCard(
        spec: ManagedLLMModelSpec,
        vm: PortfolioViewModel,
        llm: LocalLLMDeploymentManager
    ) -> some View {
        let isDownloaded = llm.isModelDownloaded(spec)
        let activeProgress = llm.activeDownloads[spec.id]
        let partialBytes = llm.partialBytesOnDisk(for: spec)
        let isCurrentlyRunning: Bool = {
            if case .running(_, let path, _) = llm.deploymentState {
                return URL(fileURLWithPath: path).lastPathComponent == spec.fileName
            }
            return false
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(spec.displayName)
                            .font(.headline)
                        if spec.isRecommendedDefault {
                            Text("推荐首选")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.blue.opacity(0.16)))
                                .foregroundStyle(.blue)
                        }
                        Text("\(spec.quantization) · 约 \(String(format: "%.2f", spec.estimatedSizeGB)) GB · \(spec.recommendedRAM)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text(spec.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if activeProgress != nil {
                    Button("暂停") {
                        llm.cancelDownload(modelID: spec.id)
                    }
                    .buttonStyle(.bordered)
                } else if isDownloaded {
                    if isCurrentlyRunning {
                        Text("🟢 已部署运行中")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            vm.updateSettings {
                                $0.selectedManagedModelID = spec.id
                                $0.customGGUFPath = ""
                            }
                            Task {
                                await llm.deployAndStartModel(
                                    modelURL: llm.localModelURL(for: spec),
                                    displayName: spec.displayName,
                                    port: vm.settings.localServerPort
                                )
                            }
                        } label: {
                            Label("一键部署启动", systemImage: "play.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    Button(role: .destructive) {
                        try? llm.deleteDownloadedModel(fileName: spec.fileName)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("删除本地模型文件释放磁盘空间")
                } else {
                    Button {
                        llm.startDownload(spec: spec, mirror: vm.settings.preferredMirrorForModels)
                    } label: {
                        Label(partialBytes > 0 ? "继续断点下载" : "一键下载模型", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(.bordered)
                }
            }

            if let prog = activeProgress {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: prog.fractionCompleted)
                    Text(prog.formattedProgressText)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.blue)
                }
            } else if !isDownloaded && partialBytes > 0 {
                Text(String(format: "检测到未完成分片 %.0f MB，点击「继续断点下载」可接着上次进度续传。", Double(partialBytes) / (1024 * 1024)))
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            if let err = llm.downloadErrors[spec.id] {
                Text("下载提示：\(err)")
                    .font(.caption2)
                    .foregroundStyle(.red)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isCurrentlyRunning ? Color.green.opacity(0.6) : Color.primary.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private func customDownloadAndExtraFilesCard(vm: PortfolioViewModel, llm: LocalLLMDeploymentManager) -> some View {
        let catalogNames = Set(ManagedLLMModelSpec.curatedCatalog.map(\.fileName))
        let extraLocalFiles = llm.allLocalGGUFFiles().filter { !catalogNames.contains($0.lastPathComponent) }

        return VStack(alignment: .leading, spacing: 10) {
            Text("自定义开源 GGUF 模型链接下载 / 已导入模型")
                .font(.subheadline.weight(.semibold))

            HStack {
                TextField("粘贴 HuggingFace / hf-mirror / ModelScope 的 .gguf 直链地址...", text: $customURLInput)
                    .textFieldStyle(.roundedBorder)
                Button("下载直链") {
                    llm.startCustomURLDownload(urlString: customURLInput)
                    customURLInput = ""
                }
                .disabled(customURLInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            ForEach(extraLocalFiles, id: \.path) { fileURL in
                HStack {
                    Image(systemName: "doc.zipper")
                        .foregroundStyle(.blue)
                    Text(fileURL.lastPathComponent)
                        .font(.callout.monospaced())
                    Spacer()
                    Button("部署启动此模型") {
                        vm.updateSettings { $0.customGGUFPath = fileURL.path }
                        Task {
                            await llm.deployAndStartModel(
                                modelURL: fileURL,
                                displayName: fileURL.deletingPathExtension().lastPathComponent,
                                port: vm.settings.localServerPort
                            )
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button(role: .destructive) {
                        try? llm.deleteDownloadedModel(fileName: fileURL.lastPathComponent)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(.vertical, 4)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func importLocalGGUFWithPanel(vm: PortfolioViewModel, llm: LocalLLMDeploymentManager) {
        let panel = NSOpenPanel()
        panel.title = "选择本地已有的开源 GGUF 大模型文件"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if let ggufType = UTType(filenameExtension: "gguf") {
            panel.allowedContentTypes = [ggufType]
        }
        if panel.runModal() == .OK, let url = panel.url {
            if let imported = try? llm.importExistingGGUF(from: url) {
                vm.updateSettings { $0.customGGUFPath = imported.path }
            }
        }
    }
}
