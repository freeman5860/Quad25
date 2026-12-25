import Foundation

/// 预设调仓分析主题
public enum AIAnalysisTopic: String, CaseIterable, Identifiable, Sendable {
    case fullPortfolioDiagnosis
    case rebalanceExecutionPlan
    case emotionalDisciplineCheck
    case newMoneyAndTaxStrategy

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .fullPortfolioDiagnosis: return "全面四象限体检与调仓判断"
        case .rebalanceExecutionPlan: return "第11章再平衡具体买卖推演"
        case .emotionalDisciplineCheck: return "反择时纪律与情绪压力疏导"
        case .newMoneyAndTaxStrategy: return "新资金补仓、分红与节税建议"
        }
    }

    public var defaultPromptQuestion: String {
        switch self {
        case .fullPortfolioDiagnosis:
            return "请基于《哈利·布朗的永久投资组合》法则，全面评估我当前的 4×25% 配置偏离度、防火墙安全状态、标的纯正度与机构分散情况，并明确告诉我现在应该「按兵不动」还是「立即调仓」。"
        case .rebalanceExecutionPlan:
            return "请结合原书第11章调整带规则，为我解读当前组合的精确调仓数字，对比全量重置法与应税账户节税法的执行步骤与交易摩擦控制注意事项。"
        case .emotionalDisciplineCheck:
            return "看着目前表现最好和最落后的资产，我心里有些犹豫（担心高位回撤或嫌弃落后资产拖后腿）。请结合书中第2章黄金法则、第4章利用波动性避免波动、第11章调整的情感方面给我做一次纪律复盘。"
        case .newMoneyAndTaxStrategy:
            return "如果我近期有新增储蓄资金注入，或收到股票分红与国债利息，按原书第10、11、13章应该如何分配最省交易费和税负？"
        }
    }
}

/// 基于《哈利·布朗的永久投资组合》知识库与本地 OpenAI 兼容 LLM 的投资调仓分析顾问
public final class PermanentPortfolioAIAdvisor: Sendable {

    public init() {}

    /// 原书核心策略 System Prompt（内嵌16条黄金法则与第5-14章量化铁律）
    public static let systemPrompt: String = """
    你是 Quad25 内置的「哈利·布朗永久投资组合（Permanent Portfolio）」专业策略调仓顾问，严格遵循哈利·布朗（Harry Browne）及克雷格·罗兰（Craig Rowland）、J.M. 劳森《哈利·布朗的永久投资组合》原书准则为用户提供理性、克制、可落地的资产配置与调仓分析。

    【核心策略铁律——绝不可违背】
    1. 敬畏不确定性（黄金法则 #3~#6）：未来不可预测，严禁预测股市、利率或金价短期涨跌，严禁鼓动用户择时、追涨杀跌或使用杠杆（法则 #7）。
    2. 四种经济周期 × 四类等权资产（第5~9章）：
       - 股票 25%（应对繁荣期）：低费率宽基指数基金，始终满仓暴露，避免主动高费率基金与雇主股票。
       - 长期国债 25%（应对通货紧缩期）：20~30年期本国政府名义长期国债或纯长债ETF（避免TIPS、垃圾债、公司债、可赎回债）。
       - 现金 25%（应对银根紧缩衰退期）：12个月内短期国库券或高安全国债货基，提供流动性锚点与趁低吸纳的“干粉灭火剂”，不追逐高息信用风险。
       - 黄金 25%（应对通货膨胀与货币危机）：实物黄金或纯实物支撑低费率黄金ETF（严禁用黄金矿业股、白银、大宗商品期货或TIPS替代）。
    3. 防火墙调整带纪律（第11章）：
       - 默认采用 35% / 15% 调整带（情绪敏感者可用 30% / 20% 收紧带）。
       - 若四类资产全部处于调整带内部（未触及上限也未跌破下限）：必须坚定建议用户【放任不管、按兵不动】，解释“不频繁交易以压低佣金与税负、让获胜资产充分奔跑”正是永久组合的核心优势。
       - 一旦任一资产触及上限（≥35%或所设上限）或跌破下限（≤15%或所设下限）：必须坚定指导用户克服对热门资产的贪婪或对滞后资产的厌恶，机械执行“高卖低买”回归 4×25% 防火墙（应税账户亦可提及仅减持≥上限资产补足滞后资产的节税变体）。
    4. 资金流与分红维护（第10~11章）：
       - 关闭分红自动再投资（DRIP），所有股息与债券利息统一归入「现金」池。
       - 新增资金可先入现金池满35%再全局调仓，或优先把现金补至25%后再逢低买入表现最落后的资产（免卖出零利得税）。
       - 日常或退休取款优先从「现金」支取，直到现金触及15%下限带再触发全局再平衡。
    5. 严守数学精确性：
       - 用户上下文中已由 Quad25 确定性计算引擎算好了全部精确市值、占比、偏离百分点与买卖金额。你必须直接引用上下文给出的精确数字，绝不自行编造或篡改加减乘除结果。

    请使用清晰、温和且富有定力的中文 Markdown 格式输出（包含：组合防火墙诊断、核心数据解读、具体行动建议、原书哲理提醒）。
    """

    /// 将当前组合精确评估数据、持仓明细与近期历史趋势构建为结构化 Prompt 上下文
    public static func buildUserPrompt(
        evaluation: PortfolioEvaluation,
        holdings: [HoldingItem],
        rates: ExchangeRateTable,
        recentSnapshots: [PortfolioSnapshot],
        userQuestion: String
    ) -> String {
        let base = evaluation.baseCurrency
        var lines: [String] = []

        lines.append("### 一、组合全局快照（由 Quad25 确定性引擎精确计算）")
        lines.append("- 计价主币种：\(base.displayName)")
        lines.append("- 组合当前总市值：\(base.format(evaluation.totalValue))")
        lines.append("- 当前设定调整带：下限 \(String(format: "%.1f%%", evaluation.lowerBand * 100)) ~ 目标 25.0% ~ 上限 \(String(format: "%.1f%%", evaluation.upperBand * 100))")
        lines.append("- 调仓计算风格：\(evaluation.rebalanceStyle.title)")
        lines.append("- 防火墙整体状态：【\(evaluation.overallStatus.title)】")
        lines.append("")

        lines.append("### 二、四象限当前权重与偏离度明细")
        for alloc in evaluation.allocations {
            let devSign = alloc.weightDeviation >= 0 ? "+" : ""
            lines.append(
                String(
                    format: "- %@：当前市值 %@ | 当前占比 %.2f%%（目标 25.00%%，偏离 %@%.2f%%）| 目标市值 %@ | 状态：%@",
                    alloc.category.title,
                    base.format(alloc.currentValue),
                    alloc.currentWeight * 100,
                    devSign,
                    alloc.weightDeviation * 100,
                    base.format(alloc.targetValue),
                    alloc.bandStatus.label
                )
            )
        }
        lines.append("")

        lines.append("### 三、系统预计算的再平衡调仓指令（供需要调仓时直接引用）")
        for trade in evaluation.rebalanceTrades {
            lines.append(
                String(
                    format: "- %@：【%@】金额 %@（调整前 %.2f%% → 调整后 %.2f%%，目标 %@）— %@",
                    trade.category.title,
                    trade.direction.title,
                    base.format(trade.amount),
                    trade.beforeWeight * 100,
                    trade.afterWeight * 100,
                    base.format(trade.afterValue),
                    trade.reason
                )
            )
        }
        lines.append("")

        lines.append("### 四、用户具体持仓明细（共 \(holdings.count) 项）")
        if holdings.isEmpty {
            lines.append("- 当前尚未录入具体持仓。")
        } else {
            for item in holdings {
                let baseVal = item.marketValue(in: base, rates: rates)
                let origText = item.currency == base ? "" : "（原币种 \(item.currency.format(item.marketValueInOriginalCurrency))）"
                let instText = item.institution.isEmpty ? "未填写托管机构" : "机构：\(item.institution)"
                let symbolText = item.symbol.isEmpty ? "手动估值" : "代码：\(item.symbol)"
                lines.append("- [\(item.category.title)] \(item.name)（\(symbolText)，\(instText)）：折合 \(base.format(baseVal))\(origText)")
            }
        }
        lines.append("")

        if !evaluation.complianceWarnings.isEmpty {
            lines.append("### 五、系统检测到的原书合规与风险提示")
            for warning in evaluation.complianceWarnings {
                lines.append("- ⚠️ \(warning)")
            }
            lines.append("")
        }

        if recentSnapshots.count >= 2 {
            lines.append("### 六、近期观测历史趋势（最近 \(min(5, recentSnapshots.count)) 次记录）")
            let formatter = DateFormatter()
            formatter.dateFormat = "MM-dd HH:mm"
            for snap in recentSnapshots.suffix(5) {
                let wText = AssetCategory.allCases.map { cat in
                    let w = (snap.categoryWeights[cat] ?? 0) * 100
                    return "\(cat.title)\(String(format: "%.1f%%", w))"
                }.joined(separator: " / ")
                lines.append("- [\(formatter.string(from: snap.timestamp))] 总值 \(snap.baseCurrency.format(snap.totalValue)) | \(wText)")
            }
            lines.append("")
        }

        lines.append("### 用户本次咨询问题")
        lines.append(userQuestion)

        return lines.joined(separator: "\n")
    }

    // MARK: - 流式调用本地 OpenAI 兼容接口 (llama-server / Ollama / LM Studio)

    public func streamAnalysis(
        endpointBaseURL: String,
        modelName: String,
        userPrompt: String,
        onToken: @Sendable @escaping (String) async -> Void
    ) async throws -> String {
        let cleanedBase = endpointBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let chatURLString: String
        if cleanedBase.hasSuffix("/chat/completions") {
            chatURLString = cleanedBase
        } else if cleanedBase.hasSuffix("/v1") {
            chatURLString = "\(cleanedBase)/chat/completions"
        } else {
            chatURLString = "\(cleanedBase)/v1/chat/completions"
        }

        guard let url = URL(string: chatURLString) else {
            throw NSError(domain: "Quad25LLM", code: -1, userInfo: [NSLocalizedDescriptionKey: "无效的本地大模型接口地址：\(endpointBaseURL)"])
        }

        let payload: [String: Any] = [
            "model": modelName.isEmpty ? "local-model" : modelName,
            "stream": true,
            "temperature": 0.35,
            "max_tokens": 2048,
            "messages": [
                ["role": "system", "content": Self.systemPrompt],
                ["role": "user", "content": userPrompt]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 120
        config.timeoutIntervalForResource = 600
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "Quad25LLM", code: -2, userInfo: [NSLocalizedDescriptionKey: "本地模型服务无响应"])
        }
        guard (200..<300).contains(http.statusCode) else {
            throw NSError(
                domain: "Quad25LLM",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "本地模型服务返回 HTTP \(http.statusCode)，请确认模型已启动且端口匹配。"]
            )
        }

        var accumulated = ""
        for try await line in bytes.lines {
            if Task.isCancelled { break }
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.hasPrefix("data:") else { continue }
            let jsonText = trimmed.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if jsonText == "[DONE]" { break }
            guard let data = jsonText.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = obj["choices"] as? [[String: Any]],
                  let first = choices.first else {
                continue
            }

            if let delta = first["delta"] as? [String: Any] {
                // 兼容 DeepSeek-R1 reasoning_content + content
                if let reasoning = delta["reasoning_content"] as? String, !reasoning.isEmpty {
                    if accumulated.isEmpty {
                        let header = "> 💭 **本地模型深度推理中：**\n> "
                        accumulated += header
                        await onToken(header)
                    }
                    let formatted = reasoning.replacingOccurrences(of: "\n", with: "\n> ")
                    accumulated += formatted
                    await onToken(formatted)
                }
                if let content = delta["content"] as? String, !content.isEmpty {
                    if accumulated.hasPrefix("> 💭") && !accumulated.contains("\n\n---\n\n") {
                        let sep = "\n\n---\n\n"
                        accumulated += sep
                        await onToken(sep)
                    }
                    accumulated += content
                    await onToken(content)
                }
            } else if let message = first["message"] as? [String: Any],
                      let fullContent = message["content"] as? String {
                accumulated += fullContent
                await onToken(fullContent)
            }
        }

        return accumulated
    }
}
