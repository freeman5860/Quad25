import SwiftUI
import AppKit
import UniformTypeIdentifiers
import Quad25Core

// MARK: - 板块 4：Essayist / Linear 风格本地 AI 投研室 + Metal 大模型一键部署舱

struct AIAdvisorWorkspaceView: View {
    let coordinator: AppCoordinator
    @Environment(\.colorScheme) private var scheme

    @State private var customQuestion: String = ""
    @State private var selectedHistoryRecord: AIAnalysisRecord?
    @State private var copiedFeedback: Bool = false

    var body: some View {
        let vm = coordinator.viewModel
        let llm = vm.llmManager

        HStack(alignment: .top, spacing: 18) {
            // 左侧：主投研工作台（模型状态舱 + 场景卡片 + 结构化研报画布 + 悬浮提问栏）
            VStack(alignment: .leading, spacing: 16) {
                // 1. 本地推理引擎状态舱
                GlassCard(cornerRadius: 18, padding: 16) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(engineIndicatorColor(vm: vm).opacity(0.16))
                                .frame(width: 36, height: 36)
                            Image(systemName: "cpu.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(engineIndicatorColor(vm: vm))
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(
                                    vm.settings.llmBackendMode == .managedLocalModel
                                        ? "Apple Silicon 本地引擎 · \(llm.deploymentState.badgeText)"
                                        : "外部本地服务 · \(vm.settings.externalLLMModelName)"
                                )
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))

                                Text("100% 离线隐私保护")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.green.opacity(0.15)))
                                    .foregroundStyle(Color.green)
                            }
                            Text("您的资产净值、券商分布与调仓指令全程仅在本机内存与本地开源大模型间闭环推演，绝不上传任何云端服务器。")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button {
                            coordinator.showModelDeploymentSheet = true
                        } label: {
                            Label("模型下载与部署中心", systemImage: "server.rack")
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(isProminent: !llm.deploymentState.isRunning, isCompact: true))
                    }
                }

                // 2. 四大原书经典诊断场景 Bento 胶囊卡
                HStack(spacing: 10) {
                    ForEach(AIAnalysisTopic.allCases) { topic in
                        Button {
                            selectedHistoryRecord = nil
                            vm.startAIAnalysis(question: topic.defaultPromptQuestion)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: icon(for: topic))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(Quad25Theme.brandAccent)
                                Text(topic.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(scheme == .dark ? Color.white.opacity(0.055) : Color.white.opacity(0.86))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .strokeBorder(scheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.07), lineWidth: 0.9)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(vm.isAnalyzingWithLLM)
                    }
                }

                // 错误引导横幅
                if let err = vm.aiErrorMessage {
                    GlassCard(cornerRadius: 14, padding: 13, accentTint: .orange) {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Color.orange)
                            Text(err)
                                .font(.system(size: 12.5))
                            Spacer()
                            Button("打开模型部署中心") {
                                coordinator.showModelDeploymentSheet = true
                            }
                            .buttonStyle(GlassCapsuleButtonStyle(tint: .orange, isProminent: true, isCompact: true))
                        }
                    }
                }

                // 3. 杂志级结构化投研备忘录画布
                GlassCard(cornerRadius: 20, padding: 22) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            if vm.isAnalyzingWithLLM || !vm.streamingAIResponse.isEmpty {
                                HStack {
                                    StatusPulseBadge(
                                        text: "本地大模型推演中 · \(vm.activeAIModelLabel.isEmpty ? "正在唤醒 Metal 引擎" : vm.activeAIModelLabel)",
                                        color: Quad25Theme.brandAccent,
                                        compact: true
                                    )
                                    Spacer()
                                    if vm.isAnalyzingWithLLM {
                                        ProgressView()
                                            .controlSize(.small)
                                        Button("停止") {
                                            vm.cancelAIAnalysis()
                                        }
                                        .buttonStyle(GlassCapsuleButtonStyle(tint: .red, isCompact: true))
                                    } else {
                                        copyMarkdownButton(text: vm.streamingAIResponse)
                                    }
                                }

                                Divider().opacity(0.35)

                                if vm.streamingAIResponse.isEmpty {
                                    HStack(spacing: 10) {
                                        ProgressView()
                                            .controlSize(.small)
                                        Text("正在读取您的 4×25% 持仓权重、第 11 章防火墙偏离度与历史快照，请稍候...")
                                            .font(.system(size: 13))
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 24)
                                } else {
                                    StructuredMarkdownMemoView(markdown: vm.streamingAIResponse)
                                }
                            } else if let record = selectedHistoryRecord ?? vm.analysisHistory.first {
                                HStack(alignment: .center) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 8) {
                                            Text("投研归档 · \(record.modelName)")
                                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                                .foregroundStyle(Quad25Theme.brandAccent)
                                            Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                                                .font(.system(size: 11, design: .rounded))
                                                .foregroundStyle(.secondary)
                                        }
                                        Text("议题：\(record.promptFocus)")
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Text("快照净值 \(record.baseCurrency.format(record.snapshotTotalValue, maximumFractionDigits: 0))")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)

                                    copyMarkdownButton(text: record.responseMarkdown)
                                }

                                Divider().opacity(0.35)

                                StructuredMarkdownMemoView(markdown: record.responseMarkdown)
                            } else {
                                VStack(spacing: 14) {
                                    ZStack {
                                        Circle()
                                            .fill(Quad25Theme.brandAccent.opacity(0.12))
                                            .frame(width: 64, height: 64)
                                        Image(systemName: "sparkles.rectangle.stack.fill")
                                            .font(.system(size: 26, weight: .semibold))
                                            .foregroundStyle(Quad25Theme.brandAccent)
                                    }

                                    Text("哈利·布朗永久组合 · 本地 AI 投研室")
                                        .font(.system(size: 17, weight: .bold, design: .rounded))

                                    Text("内嵌《哈利·布朗的永久投资组合》16 条黄金法则与第 11 章防火墙纪律。\n点击右上角「模型下载与部署中心」一键部署 Qwen4、Muse Glimmer 1.5、Qwen3.5 或 Gemma 4 等 2026 最新开源模型，也可直接在线检索 Hugging Face 最新 GGUF 模型。")
                                        .font(.system(size: 13))
                                        .lineSpacing(4)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: 520)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 64)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // 4. 底部悬浮玻璃提问舱
                HStack(spacing: 12) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Quad25Theme.brandAccent)
                        .padding(.leading, 6)

                    TextField("向本地 AI 顾问提问（如：黄金涨到 33% 要提前卖吗？刚发 5 万年终奖怎么按滞后原则补仓？）", text: $customQuestion)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .onSubmit {
                            submitCustomQuestion()
                        }

                    Button {
                        submitCustomQuestion()
                    } label: {
                        Label("推演分析", systemImage: "arrow.up.circle.fill")
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))
                    .disabled(vm.isAnalyzingWithLLM || customQuestion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(scheme == .dark ? Color.white.opacity(0.07) : Color.white.opacity(0.92))
                        .overlay(
                            Capsule()
                                .strokeBorder(scheme == .dark ? Color.white.opacity(0.15) : Color.black.opacity(0.09), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.24 : 0.05), radius: 10, y: 4)
                )
            }

            // 右侧：历史投研归档时间轴
            GlassCard(cornerRadius: 20, padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("历史投研备忘录", systemImage: "clock.arrow.circlepath")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        Spacer()
                        Text("\(vm.analysisHistory.count)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.primary.opacity(0.08)))
                            .foregroundStyle(.secondary)
                    }

                    if vm.analysisHistory.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("暂无历史归档")
                                .font(.system(size: 12.5, weight: .semibold))
                            Text("每次生成的调仓分析报告会自动保存在本机，方便跨季度复盘防火墙决策。")
                                .font(.system(size: 11.5))
                                .lineSpacing(3)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 12)
                        Spacer()
                    } else {
                        ScrollView {
                            VStack(spacing: 8) {
                                ForEach(vm.analysisHistory) { item in
                                    let activeRecordID = selectedHistoryRecord?.id ?? vm.analysisHistory.first?.id
                                    let isSelected = (!vm.isAnalyzingWithLLM && vm.streamingAIResponse.isEmpty && activeRecordID == item.id)

                                    Button {
                                        vm.streamingAIResponse = ""
                                        selectedHistoryRecord = item
                                    } label: {
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text(item.promptFocus)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)

                                            HStack {
                                                Text(item.modelName)
                                                    .lineLimit(1)
                                                Spacer()
                                                Text(item.createdAt, style: .date)
                                            }
                                            .font(.system(size: 10.5, design: .rounded))
                                            .foregroundStyle(.secondary)
                                        }
                                        .padding(11)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(
                                                    isSelected
                                                        ? Quad25Theme.brandAccent.opacity(scheme == .dark ? 0.20 : 0.12)
                                                        : (scheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.025))
                                                )
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                        .strokeBorder(
                                                            isSelected ? Quad25Theme.brandAccent.opacity(0.55) : Color.clear,
                                                            lineWidth: 1
                                                        )
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(width: 264)
        }
        .padding(.horizontal, 28)
        .padding(.top, 6)
        .padding(.bottom, 24)
    }

    private func copyMarkdownButton(text: String) -> some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copiedFeedback = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                copiedFeedback = false
            }
        } label: {
            Label(copiedFeedback ? "已复制" : "复制报告", systemImage: copiedFeedback ? "checkmark" : "doc.on.doc")
        }
        .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
    }

    private func icon(for topic: AIAnalysisTopic) -> String {
        switch topic {
        case .fullPortfolioDiagnosis: return "shield.checkered"
        case .rebalanceExecutionPlan: return "arrow.triangle.2.circlepath"
        case .emotionalDisciplineCheck: return "heart.text.square.fill"
        case .newMoneyAndTaxStrategy: return "plus.circle.fill"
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
            return Quad25Theme.brandAccent
        }
        return vm.llmManager.deploymentState.isRunning ? Color.green : Color.orange
    }
}

// MARK: - 杂志级结构化 Markdown 投研备忘录渲染器

struct StructuredMarkdownMemoView: View {
    let markdown: String

    private enum Block: Identifiable {
        case heading(level: Int, text: String, id: Int)
        case bullet(marker: String, text: String, id: Int)
        case quote(text: String, id: Int)
        case divider(id: Int)
        case paragraph(text: String, id: Int)

        var id: Int {
            switch self {
            case .heading(_, _, let id),
                 .bullet(_, _, let id),
                 .quote(_, let id),
                 .divider(let id),
                 .paragraph(_, let id):
                return id
            }
        }
    }

    private var blocks: [Block] {
        let lines = markdown.components(separatedBy: .newlines)
        var parsed: [Block] = []
        var idx = 0
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            defer { idx += 1 }
            if line.isEmpty { continue }
            if line == "---" || line == "***" {
                parsed.append(.divider(id: idx))
            } else if line.hasPrefix("### ") {
                parsed.append(.heading(level: 3, text: String(line.dropFirst(4)), id: idx))
            } else if line.hasPrefix("## ") {
                parsed.append(.heading(level: 2, text: String(line.dropFirst(3)), id: idx))
            } else if line.hasPrefix("# ") {
                parsed.append(.heading(level: 1, text: String(line.dropFirst(2)), id: idx))
            } else if line.hasPrefix("> ") {
                parsed.append(.quote(text: String(line.dropFirst(2)), id: idx))
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("• ") {
                parsed.append(.bullet(marker: "•", text: String(line.dropFirst(2)), id: idx))
            } else if let dotRange = line.range(of: #"^\d+\.\s+"#, options: .regularExpression) {
                let marker = String(line[dotRange]).trimmingCharacters(in: .whitespaces)
                let rest = String(line[dotRange.upperBound...])
                parsed.append(.bullet(marker: marker, text: rest, id: idx))
            } else {
                parsed.append(.paragraph(text: line, id: idx))
            }
        }
        return parsed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            ForEach(blocks) { block in
                switch block {
                case .heading(let level, let text, _):
                    inlineMarkdownText(text)
                        .font(.system(
                            size: level == 1 ? 18 : (level == 2 ? 15.5 : 14),
                            weight: .bold,
                            design: .rounded
                        ))
                        .foregroundStyle(level <= 2 ? Color.primary : Quad25Theme.brandAccent)
                        .padding(.top, level <= 2 ? 6 : 3)

                case .bullet(let marker, let text, _):
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Text(marker)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(Quad25Theme.brandAccent)
                            .frame(minWidth: 16, alignment: .leading)
                        inlineMarkdownText(text)
                            .font(.system(size: 13.5))
                            .lineSpacing(4.5)
                            .foregroundStyle(.primary.opacity(0.92))
                    }

                case .quote(let text, _):
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Quad25Theme.brandAccent)
                            .frame(width: 3)
                        inlineMarkdownText(text)
                            .font(.system(size: 13))
                            .italic()
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)

                case .divider:
                    Divider().opacity(0.35)

                case .paragraph(let text, _):
                    inlineMarkdownText(text)
                        .font(.system(size: 13.5))
                        .lineSpacing(5)
                        .foregroundStyle(.primary.opacity(0.92))
                }
            }
        }
        .textSelection(.enabled)
    }

    private func inlineMarkdownText(_ raw: String) -> Text {
        if let attr = try? AttributedString(markdown: raw) {
            return Text(attr)
        }
        return Text(raw)
    }
}

// MARK: - App Store 级开源大模型下载与本地 Metal 一键部署中心

struct ModelDeploymentCenterSheet: View {
    let coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    enum HubTab: String, CaseIterable, Identifiable {
        case curated2026 = "2026 前沿精选库"
        case liveHubSearch = "全网在线搜索 GGUF"
        case externalAPI = "外部 Ollama / LM Studio"
        var id: String { rawValue }
    }

    @State private var activeHubTab: HubTab = .curated2026
    @State private var hubQueryInput: String = "Qwen4"
    @State private var expandedRepoIDs: Set<String> = []
    @State private var customURLInput: String = ""
    @State private var showServerLogs: Bool = false
    @State private var onlyShowCompatibleModels: Bool = false

    private let hotSearchTags = ["Qwen4", "Muse-Glimmer", "Qwen3.5", "Gemma-4", "DeepSeek"]

    var body: some View {
        let vm = coordinator.viewModel
        let llm = vm.llmManager

        ZStack {
            AmbientCanvasBackground()

            VStack(alignment: .leading, spacing: 16) {
                // 顶部标题栏
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("2026 开源大模型下载与本地一键部署中心")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                            StatusPulseBadge(
                                text: "\(llm.hardwareProfile.chipName) · \(llm.hardwareProfile.totalRAMRoundedGB) GB",
                                color: Color.green,
                                compact: true
                            )
                        }
                        Text("原生支持 Qwen4、Muse Glimmer 1.5、Qwen3.5、Gemma 4 等 2026 最新开源架构，并内置 Hugging Face / hf-mirror 实时检索与断点续传")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("完成") {
                        dismiss()
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))
                    .keyboardShortcut(.cancelAction)
                }

                // 三合一模式胶囊切换条
                HStack {
                    GlassPillPicker(
                        options: HubTab.allCases,
                        selection: $activeHubTab,
                        titleForOption: { $0.rawValue },
                        iconForOption: { tab in
                            switch tab {
                            case .curated2026: return "sparkles"
                            case .liveHubSearch: return "magnifyingglass"
                            case .externalAPI: return "network"
                            }
                        }
                    )
                    .onChange(of: activeHubTab) { _, newTab in
                        if newTab == .externalAPI {
                            vm.updateSettings { $0.llmBackendMode = .externalOpenAICompatible }
                        } else {
                            vm.updateSettings { $0.llmBackendMode = .managedLocalModel }
                        }
                    }

                    Spacer()

                    if activeHubTab != .externalAPI {
                        GlassPillPicker(
                            options: ModelDownloadMirror.allCases,
                            selection: Binding(
                                get: { vm.settings.preferredMirrorForModels },
                                set: { m in vm.updateSettings { $0.preferredMirrorForModels = m } }
                            ),
                            titleForOption: { mirror in
                                mirror == .hfMirror ? "hf-mirror 镜像" : "HuggingFace 官方"
                            }
                        )
                    }
                }

                if activeHubTab != .externalAPI {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 15) {
                            // 1. 本机硬件实时画像与 Metal 显存池雷达卡
                            hardwareTelemetryCard(profile: llm.hardwareProfile)

                            // 2. 本地 Metal 推理引擎状态舱 + 升级引擎入口
                            runtimeStatusCard(llm: llm)

                            if activeHubTab == .curated2026 {
                                // 3. 硬件适配筛选与本地目录快捷栏
                                HStack(spacing: 10) {
                                    Toggle("仅显示本机流畅可跑的模型", isOn: $onlyShowCompatibleModels)
                                        .toggleStyle(.switch)
                                        .controlSize(.small)
                                        .font(.system(size: 12, weight: .semibold))

                                    Spacer()

                                    Button {
                                        importLocalGGUFWithPanel(vm: vm, llm: llm)
                                    } label: {
                                        Label("导入本地 .gguf", systemImage: "folder.badge.plus")
                                    }
                                    .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))

                                    Button {
                                        NSWorkspace.shared.open(llm.modelsDirectoryURL)
                                    } label: {
                                        Label("模型目录", systemImage: "folder")
                                    }
                                    .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                                }

                                // 4. 2026 前沿精选开源模型卡片库（按适配度过滤）
                                let filteredSpecs = ManagedLLMModelSpec.curatedCatalog.filter { spec in
                                    !onlyShowCompatibleModels || llm.assessCompatibility(for: spec).tier.isSmoothlyRunnable
                                }
                                ForEach(filteredSpecs) { spec in
                                    curatedModelCard(spec: spec, vm: vm, llm: llm)
                                }

                                // 5. 自定义 GGUF 直链下载与已下载/导入的其它本地模型
                                customDownloadAndExtraFilesCard(vm: vm, llm: llm)
                            } else {
                                // 全网在线实时搜索最新 GGUF 仓库与量化文件
                                liveHubSearchSection(vm: vm, llm: llm)
                            }

                            // 5. 深色终端风实时运行日志抽屉
                            GlassCard(cornerRadius: 16, padding: 14) {
                                DisclosureGroup(
                                    "llama-server 本地引擎实时日志 (\(llm.serverLogs.count) 行)",
                                    isExpanded: $showServerLogs
                                ) {
                                    ScrollView {
                                        VStack(alignment: .leading, spacing: 3) {
                                            ForEach(Array(llm.serverLogs.enumerated()), id: \.offset) { _, line in
                                                Text(line)
                                                    .font(.system(size: 11, design: .monospaced))
                                                    .foregroundStyle(Color(red: 0.45, green: 0.92, blue: 0.68))
                                                    .frame(maxWidth: .infinity, alignment: .leading)
                                            }
                                        }
                                        .padding(10)
                                    }
                                    .frame(height: 140)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(Color(red: 0.03, green: 0.04, blue: 0.07))
                                    )
                                    .padding(.top, 8)
                                }
                                .font(.system(size: 12, weight: .semibold))
                            }
                        }
                        .padding(.trailing, 4)
                    }
                } else {
                    GlassCard(cornerRadius: 20, padding: 22) {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("外部本地 OpenAI 兼容推理服务配置")
                                .font(.system(size: 15, weight: .bold, design: .rounded))

                            VStack(alignment: .leading, spacing: 6) {
                                Text("本地接口 Base URL")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                TextField("如 http://127.0.0.1:11434/v1", text: Binding(
                                    get: { vm.settings.externalLLMEndpoint },
                                    set: { ep in vm.updateSettings { $0.externalLLMEndpoint = ep } }
                                ))
                                .textFieldStyle(.roundedBorder)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("模型标识名称")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                TextField("如 qwen4 / muse-glimmer / qwen3.5:9b / gemma4", text: Binding(
                                    get: { vm.settings.externalLLMModelName },
                                    set: { m in vm.updateSettings { $0.externalLLMModelName = m } }
                                ))
                                .textFieldStyle(.roundedBorder)
                            }

                            HStack(spacing: 8) {
                                Button("填入 Ollama 默认地址") {
                                    vm.updateSettings { $0.externalLLMEndpoint = "http://127.0.0.1:11434/v1" }
                                }
                                .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))

                                Button("填入 LM Studio 默认地址") {
                                    vm.updateSettings { $0.externalLLMEndpoint = "http://127.0.0.1:1234/v1" }
                                }
                                .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                            }
                        }
                    }
                    Spacer()
                }
            }
            .padding(24)
        }
        .frame(width: 900, height: 720)
        .onAppear {
            llm.refreshEnvironmentAndModels()
            if vm.settings.llmBackendMode == .externalOpenAICompatible {
                activeHubTab = .externalAPI
            }
        }
    }

    private func hardwareTelemetryCard(profile: DeviceHardwareProfile) -> some View {
        GlassCard(cornerRadius: 18, padding: 15, accentTint: Quad25Theme.brandAccent) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Quad25Theme.brandAccent.opacity(0.16))
                            .frame(width: 34, height: 34)
                        Image(systemName: "desktopcomputer")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Quad25Theme.brandAccent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("本机硬件画像 · 自动评估每个模型的显存与速度适配度")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        Text(profile.hardwareTierSummary)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }

                HStack(spacing: 10) {
                    hardwareStatPill(icon: "cpu", label: "处理器 / GPU", value: "\(profile.chipName) (\(profile.performanceCPUCores)P/\(profile.totalCPUCores)C)")
                    hardwareStatPill(icon: "memorychip", label: "统一内存", value: "\(profile.totalRAMRoundedGB) GB")
                    hardwareStatPill(icon: "gpu", label: "Metal 可分配显存池", value: String(format: "%.0f GB", profile.metalMaxWorkingSetGB))
                    hardwareStatPill(icon: "internaldrive", label: "磁盘剩余空间", value: String(format: "%.0f GB", profile.availableDiskGB))
                }
            }
        }
    }

    private func hardwareStatPill(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Quad25Theme.brandAccent)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.045) : Color.black.opacity(0.035))
        )
    }

    private func compatibilityColor(for tier: ModelCompatibilityTier) -> Color {
        switch tier {
        case .optimal: return Color.green
        case .recommended: return Quad25Theme.brandAccent
        case .tight: return Color.orange
        case .incompatible: return Color.red
        }
    }

    private func liveHubSearchSection(vm: PortfolioViewModel, llm: LocalLLMDeploymentManager) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            GlassCard(cornerRadius: 18, padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("实时搜索 Hugging Face / hf-mirror 最新开源 GGUF 模型")
                        .font(.system(size: 14, weight: .bold, design: .rounded))

                    HStack(spacing: 10) {
                        TextField("输入任意最新模型名（如 Qwen4、Muse-Glimmer、Gemma-4、Qwen3.5...）", text: $hubQueryInput)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit {
                                Task {
                                    await llm.searchHubModels(query: hubQueryInput, mirror: vm.settings.preferredMirrorForModels)
                                }
                            }

                        Button {
                            Task {
                                await llm.searchHubModels(query: hubQueryInput, mirror: vm.settings.preferredMirrorForModels)
                            }
                        } label: {
                            if llm.isSearchingHub {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("在线检索", systemImage: "magnifyingglass")
                            }
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))
                        .disabled(llm.isSearchingHub)
                    }

                    // 热门 2026 最新模型快捷检索胶囊
                    HStack(spacing: 8) {
                        Text("热门直达：")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        ForEach(hotSearchTags, id: \.self) { tag in
                            Button(tag) {
                                hubQueryInput = tag
                                Task {
                                    await llm.searchHubModels(query: tag, mirror: vm.settings.preferredMirrorForModels)
                                }
                            }
                            .buttonStyle(GlassCapsuleButtonStyle(
                                tint: hubQueryInput == tag ? Quad25Theme.brandAccent : nil,
                                isCompact: true
                            ))
                        }
                    }

                    if let err = llm.hubSearchError {
                        Text(err)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.orange)
                    }
                }
            }

            if llm.hubSearchResults.isEmpty && !llm.isSearchingHub {
                GlassCard(cornerRadius: 16, padding: 24) {
                    HStack(spacing: 12) {
                        Image(systemName: "globe.asia.australia.fill")
                            .font(.title2)
                            .foregroundStyle(Quad25Theme.brandAccent)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("点击上方热门标签或输入关键词，实时拉取全网最新发布的 GGUF 量化模型")
                                .font(.system(size: 13, weight: .semibold))
                            Text("检索出仓库后，展开即可查看该仓库下所有单文件 .gguf 量化版本（含精确 GB 体积）并一键断点下载与 Metal 本地部署。")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
            } else {
                ForEach(llm.hubSearchResults) { repo in
                    hubRepoResultCard(repo: repo, vm: vm, llm: llm)
                }
            }
        }
    }

    private func hubRepoResultCard(
        repo: HubModelSearchResult,
        vm: PortfolioViewModel,
        llm: LocalLLMDeploymentManager
    ) -> some View {
        let isExpanded = expandedRepoIDs.contains(repo.id)
        let files = llm.hubRepoFiles[repo.id] ?? []
        let isLoadingFiles = llm.loadingFilesForRepoIDs.contains(repo.id)

        return GlassCard(cornerRadius: 16, padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(repo.shortName)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                            if !repo.authorName.isEmpty {
                                Text(repo.authorName)
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        HStack(spacing: 12) {
                            Label("\(repo.downloads.formatted()) 下载", systemImage: "arrow.down.circle")
                            Label("\(repo.likes) 赞", systemImage: "heart")
                        }
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        if isExpanded {
                            expandedRepoIDs.remove(repo.id)
                        } else {
                            expandedRepoIDs.insert(repo.id)
                            if files.isEmpty {
                                Task {
                                    await llm.loadHubGGUFFiles(for: repo.id, mirror: vm.settings.preferredMirrorForModels)
                                }
                            }
                        }
                    } label: {
                        Label(
                            isExpanded ? "收起文件" : "查看 GGUF 量化文件",
                            systemImage: isExpanded ? "chevron.up" : "chevron.down"
                        )
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(tint: Quad25Theme.brandAccent, isCompact: true))
                }

                if isExpanded {
                    Divider().opacity(0.35)
                    if isLoadingFiles {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("正在读取仓库中的 .gguf 量化文件列表...")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    } else if files.isEmpty {
                        Text("该仓库暂未检测到单文件 .gguf 权重（可能为分片格式或纯 SafeTensors 仓库），可尝试同系列其它 GGUF 仓库。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 4)
                    } else {
                        VStack(spacing: 7) {
                            ForEach(files.prefix(8)) { file in
                                let taskID = "hub:\(file.fileName)"
                                let progress = llm.activeDownloads[taskID]
                                let downloaded = llm.isFileDownloaded(fileName: file.fileName)
                                let assess = llm.assessCompatibility(for: file)
                                let tierColor = compatibilityColor(for: assess.tier)

                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 8) {
                                        Text(file.fileName)
                                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                                            .lineLimit(1)

                                        Text(file.formattedSize)
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(Quad25Theme.brandAccent.opacity(0.14)))
                                            .foregroundStyle(Quad25Theme.brandAccent)

                                        Text(assess.tier.badgeTitle)
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(tierColor.opacity(0.15)))
                                            .foregroundStyle(tierColor)

                                        Text(String(format: "需显存 ~%.1fG", assess.estimatedRuntimeVRAMGB))
                                            .font(.system(size: 10, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)

                                        Spacer()

                                        if progress != nil {
                                            Button("暂停") {
                                                llm.cancelDownload(modelID: taskID)
                                            }
                                            .buttonStyle(GlassCapsuleButtonStyle(tint: .orange, isCompact: true))
                                        } else if downloaded {
                                            Button {
                                                let localURL = llm.modelsDirectoryURL.appendingPathComponent(file.fileName)
                                                vm.updateSettings { $0.customGGUFPath = localURL.path }
                                                Task {
                                                    await llm.deployAndStartModel(
                                                        modelURL: localURL,
                                                        displayName: localURL.deletingPathExtension().lastPathComponent,
                                                        port: vm.settings.localServerPort
                                                    )
                                                }
                                            } label: {
                                                Label("一键部署", systemImage: "play.fill")
                                            }
                                            .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))
                                        } else {
                                            Button {
                                                llm.startHubFileDownload(file: file, mirror: vm.settings.preferredMirrorForModels)
                                            } label: {
                                                Label(assess.tier == .incompatible ? "仍要下载" : "下载", systemImage: "arrow.down.circle.fill")
                                            }
                                            .buttonStyle(GlassCapsuleButtonStyle(
                                                tint: assess.tier == .incompatible ? .orange : Quad25Theme.brandAccent,
                                                isCompact: true
                                            ))
                                        }
                                    }

                                    Text(assess.reasonSummary)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(assess.tier == .incompatible ? Color.red.opacity(0.85) : Color.secondary)

                                    if let prog = progress {
                                        ProgressView(value: prog.fractionCompleted)
                                            .tint(Quad25Theme.brandAccent)
                                        Text(prog.formattedProgressText)
                                            .font(.system(size: 10.5, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(Quad25Theme.brandAccent)
                                    }

                                    if let err = llm.downloadErrors[taskID] {
                                        Text(err)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(Color.red)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(scheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.025))
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    private func runtimeStatusCard(llm: LocalLLMDeploymentManager) -> some View {
        let hasBinary = (llm.detectedServerBinaryPath != nil)
        let tint: Color = hasBinary ? .green : .orange

        return GlassCard(cornerRadius: 18, padding: 15, accentTint: tint) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(0.16))
                        .frame(width: 38, height: 38)
                    Image(systemName: hasBinary ? "checkmark.seal.fill" : "wrench.and.screwdriver.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 3) {
                    if let binPath = llm.detectedServerBinaryPath {
                        Text("本地 Metal 推理运行时已就绪（\(binPath)）")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        Text("服务状态：\(llm.deploymentState.badgeText) · 已启用 Flash Attention + Jinja 模板")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(llm.deploymentState.isRunning ? Color.green : Color.secondary)
                    } else {
                        Text("尚未检测到本地 llama-server 推理引擎")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("点击右侧按钮可通过 Homebrew 一键自动安装最新版 Apple Silicon Metal 加速 llama.cpp。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if !hasBinary {
                    Button {
                        showServerLogs = true
                        Task { await llm.installLlamaCppRuntimeViaHomebrew() }
                    } label: {
                        Label("一键安装推理引擎", systemImage: "arrow.down.app.fill")
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(tint: .orange, isProminent: true, isCompact: true))
                } else {
                    if llm.detectedBrewPath != nil {
                        Button {
                            showServerLogs = true
                            Task { await llm.upgradeLlamaCppRuntimeViaHomebrew() }
                        } label: {
                            Label("升级引擎", systemImage: "arrow.triangle.2.circlepath")
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                        .help("更新 Homebrew 中的 llama.cpp 以支持最新发布的开源模型架构")
                    }

                    if llm.deploymentState.isRunning {
                        Button(role: .destructive) {
                            llm.stopServer()
                        } label: {
                            Label("停止服务", systemImage: "stop.fill")
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(tint: .red, isCompact: true))
                    }
                }
            }
        }
    }

    private func curatedModelCard(
        spec: ManagedLLMModelSpec,
        vm: PortfolioViewModel,
        llm: LocalLLMDeploymentManager
    ) -> some View {
        let isDownloaded = llm.isModelDownloaded(spec)
        let activeProgress = llm.activeDownloads[spec.id]
        let partialBytes = llm.partialBytesOnDisk(for: spec)
        let assessment = llm.assessCompatibility(for: spec)
        let compatColor = compatibilityColor(for: assessment.tier)
        let localURL = llm.localModelURL(for: spec)
        let isCurrentlyRunning: Bool = {
            if case .running(_, let path, _) = llm.deploymentState {
                return URL(fileURLWithPath: path).lastPathComponent == localURL.lastPathComponent
            }
            return false
        }()

        return GlassCard(
            cornerRadius: 16,
            padding: 15,
            accentTint: isCurrentlyRunning ? .green : (assessment.tier == .incompatible ? .red : (spec.isRecommendedDefault ? Quad25Theme.brandAccent : nil)),
            isHighlighted: isCurrentlyRunning
        ) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            Text(spec.displayName)
                                .font(.system(size: 14.5, weight: .bold, design: .rounded))

                            Text(spec.architectureTag)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Quad25Theme.brandAccent.opacity(0.16)))
                                .foregroundStyle(Quad25Theme.brandAccent)

                            Text("\(assessment.tier.badgeTitle) · \(assessment.estimatedSpeedLabel)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(compatColor.opacity(0.15)))
                                .foregroundStyle(compatColor)

                            Text("\(spec.parameterScale) · 约 \(String(format: "%.1f", spec.estimatedSizeGB)) GB")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }

                        Text(spec.summary)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 6) {
                            Image(systemName: assessment.tier.isSmoothlyRunnable ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .font(.system(size: 10.5))
                                .foregroundStyle(compatColor)
                            Text(assessment.reasonSummary)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(assessment.tier == .incompatible ? Color.red.opacity(0.9) : Color.secondary)
                        }
                    }

                    Spacer()

                    if activeProgress != nil {
                        Button("暂停续传") {
                            llm.cancelDownload(modelID: spec.id)
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(tint: .orange, isCompact: true))
                    } else if isDownloaded {
                        if isCurrentlyRunning {
                            StatusPulseBadge(text: "正在运行", color: .green, compact: true)
                        } else {
                            Button {
                                vm.updateSettings {
                                    $0.selectedManagedModelID = spec.id
                                    $0.customGGUFPath = ""
                                }
                                Task {
                                    await llm.deployAndStartModel(
                                        modelURL: localURL,
                                        displayName: spec.displayName,
                                        port: vm.settings.localServerPort
                                    )
                                }
                            } label: {
                                Label("一键部署启动", systemImage: "play.fill")
                            }
                            .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))
                        }

                        Button(role: .destructive) {
                            try? llm.deleteDownloadedModel(fileName: localURL.lastPathComponent)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(tint: .red, isCompact: true))
                        .help("删除本地 GGUF 文件释放空间")
                    } else {
                        Button {
                            llm.startDownload(spec: spec, mirror: vm.settings.preferredMirrorForModels)
                        } label: {
                            Label(partialBytes > 0 ? "继续断点下载" : "下载模型", systemImage: "arrow.down.circle.fill")
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(tint: Quad25Theme.brandAccent, isCompact: true))
                    }
                }

                if let prog = activeProgress {
                    VStack(alignment: .leading, spacing: 5) {
                        ProgressView(value: prog.fractionCompleted)
                            .tint(Quad25Theme.brandAccent)
                        Text(prog.formattedProgressText)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Quad25Theme.brandAccent)
                    }
                } else if !isDownloaded && partialBytes > 0 {
                    Text(String(format: "已缓存分片 %.0f MB，点击「继续断点下载」可无缝续传。", Double(partialBytes) / (1024 * 1024)))
                        .font(.system(size: 11))
                        .foregroundStyle(Color.orange)
                }

                if let err = llm.downloadErrors[spec.id] {
                    Text("下载提示：\(err)")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.red)
                }
            }
        }
    }

    private func customDownloadAndExtraFilesCard(vm: PortfolioViewModel, llm: LocalLLMDeploymentManager) -> some View {
        let curatedPaths = Set(ManagedLLMModelSpec.curatedCatalog.compactMap { llm.resolvedLocalModelURL(for: $0)?.lastPathComponent })
        let extraLocalFiles = llm.allLocalGGUFFiles().filter { !curatedPaths.contains($0.lastPathComponent) }

        return GlassCard(cornerRadius: 16, padding: 15) {
            VStack(alignment: .leading, spacing: 12) {
                Text("自定义开源 GGUF 直链下载 / 其它已下载与导入模型")
                    .font(.system(size: 13, weight: .bold, design: .rounded))

                HStack(spacing: 10) {
                    TextField("粘贴任意 HuggingFace / hf-mirror / ModelScope 的 .gguf 下载直链...", text: $customURLInput)
                        .textFieldStyle(.roundedBorder)

                    Button("开始下载") {
                        llm.startCustomURLDownload(urlString: customURLInput)
                        customURLInput = ""
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))
                    .disabled(customURLInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                ForEach(extraLocalFiles, id: \.path) { fileURL in
                    HStack(spacing: 10) {
                        Image(systemName: "cube.box.fill")
                            .foregroundStyle(Quad25Theme.brandAccent)
                        Text(fileURL.lastPathComponent)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        Spacer()
                        Button("一键部署启动") {
                            vm.updateSettings { $0.customGGUFPath = fileURL.path }
                            Task {
                                await llm.deployAndStartModel(
                                    modelURL: fileURL,
                                    displayName: fileURL.deletingPathExtension().lastPathComponent,
                                    port: vm.settings.localServerPort
                                )
                            }
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(isProminent: true, isCompact: true))

                        Button(role: .destructive) {
                            try? llm.deleteDownloadedModel(fileName: fileURL.lastPathComponent)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(GlassCapsuleButtonStyle(tint: .red, isCompact: true))
                    }
                    .padding(.vertical, 4)
                }
            }
        }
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
