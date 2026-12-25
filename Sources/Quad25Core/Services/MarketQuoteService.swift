import Foundation

/// 单只标的行情结果
public struct QuoteTick: Equatable, Sendable {
    public let requestedSymbol: String
    public let normalizedSymbol: String
    public let displayName: String?
    public let price: Double
    public let dailyChangePercent: Double?
    public let updatedAt: Date

    public init(
        requestedSymbol: String,
        normalizedSymbol: String,
        displayName: String? = nil,
        price: Double,
        dailyChangePercent: Double? = nil,
        updatedAt: Date = Date()
    ) {
        self.requestedSymbol = requestedSymbol
        self.normalizedSymbol = normalizedSymbol
        self.displayName = displayName
        self.price = price
        self.dailyChangePercent = dailyChangePercent
        self.updatedAt = updatedAt
    }
}

/// 市场行情与汇率自动更新服务（内置腾讯财经 + 东方财富现货金 + Yahoo Finance 多源容灾）
public final class MarketQuoteService: Sendable {
    private let session: URLSession

    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 12
            config.timeoutIntervalForResource = 20
            self.session = URLSession(configuration: config)
        }
    }

    // MARK: - 代码标准化

    /// 将用户输入的各种证券代码标准化为腾讯行情接口代码（如 sh510300 / sz159937 / hk02800 / usVTI）
    public static func normalizeToTencentCode(_ raw: String, hintCurrency: CurrencyCode = .cny) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let lower = trimmed.lowercased()
        let upper = trimmed.uppercased()

        if lower.hasPrefix("sh") || lower.hasPrefix("sz") || lower.hasPrefix("bj") {
            return lower
        }
        if lower.hasPrefix("hk") {
            let digits = String(lower.dropFirst(2)).filter(\.isNumber)
            let padded = String(repeating: "0", count: max(0, 5 - digits.count)) + digits
            return "hk\(padded)"
        }
        if lower.hasPrefix("us") && trimmed.count > 2 {
            let ticker = String(trimmed.dropFirst(2)).uppercased()
            return "us\(ticker)"
        }

        if upper.hasSuffix(".SS") || upper.hasSuffix(".SH") {
            let base = String(upper.dropLast(3))
            return "sh\(base)"
        }
        if upper.hasSuffix(".SZ") {
            let base = String(upper.dropLast(3))
            return "sz\(base)"
        }
        if upper.hasSuffix(".HK") {
            let digits = String(upper.dropLast(3)).filter(\.isNumber)
            let padded = String(repeating: "0", count: max(0, 5 - digits.count)) + digits
            return "hk\(padded)"
        }

        // 纯数字代码自动识别 A 股 / 港股
        if trimmed.allSatisfy(\.isNumber) {
            if hintCurrency == .hkd || trimmed.count <= 5 {
                let padded = String(repeating: "0", count: max(0, 5 - trimmed.count)) + trimmed
                return "hk\(padded)"
            }
            if trimmed.count == 6 {
                if trimmed.hasPrefix("5") || trimmed.hasPrefix("6") || trimmed.hasPrefix("9") || trimmed.hasPrefix("11") {
                    return "sh\(trimmed)"
                } else {
                    return "sz\(trimmed)"
                }
            }
        }

        // 纯字母默认视作美股代码
        if upper.allSatisfy({ $0.isLetter || $0 == "." || $0 == "-" }) {
            return "us\(upper)"
        }

        return trimmed
    }

    /// 转换为 Yahoo Finance 备用接口代码
    public static func normalizeToYahooCode(_ raw: String, hintCurrency: CurrencyCode = .cny) -> String {
        let tencent = normalizeToTencentCode(raw, hintCurrency: hintCurrency)
        if tencent.hasPrefix("sh") {
            return "\(tencent.dropFirst(2)).SS"
        } else if tencent.hasPrefix("sz") {
            return "\(tencent.dropFirst(2)).SZ"
        } else if tencent.hasPrefix("hk") {
            let digits = String(tencent.dropFirst(2))
            let trimmedFour = digits.count == 5 && digits.hasPrefix("0") ? String(digits.dropFirst()) : digits
            return "\(trimmedFour).HK"
        } else if tencent.hasPrefix("us") {
            return String(tencent.dropFirst(2)).uppercased()
        }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    // MARK: - 批量刷新持仓与汇率

    public struct RefreshSummary: Sendable {
        public let updatedHoldings: [HoldingItem]
        public let updatedRates: ExchangeRateTable
        public let updatedCount: Int
        public let failedSymbols: [String]
        public let refreshedAt: Date
    }

    /// 一键刷新组合汇率、证券/ETF行情与实物金价
    public func refreshPortfolio(
        holdings: [HoldingItem],
        currentRates: ExchangeRateTable
    ) async -> RefreshSummary {
        let now = Date()

        // 1. 尝试更新多币种汇率（失败则保留上次缓存汇率）
        let latestRates = await fetchExchangeRates(fallback: currentRates)

        // 2. 收集需要更新行情的证券项
        var updatedList = holdings
        var updatedCount = 0
        var failedSymbols: [String] = []

        let marketIndices = updatedList.indices.filter {
            updatedList[$0].autoRefreshQuote &&
            updatedList[$0].valuationMode == .marketQuote &&
            !updatedList[$0].symbol.isEmpty
        }

        if !marketIndices.isEmpty {
            var codeToIndices: [String: [Int]] = [:]
            for idx in marketIndices {
                let code = Self.normalizeToTencentCode(updatedList[idx].symbol, hintCurrency: updatedList[idx].currency)
                if !code.isEmpty {
                    codeToIndices[code, default: []].append(idx)
                }
            }

            let tencentTicks = await fetchTencentQuotes(codes: Array(codeToIndices.keys))

            for (code, indices) in codeToIndices {
                if let tick = tencentTicks[code], tick.price > 0 {
                    for idx in indices {
                        updatedList[idx].latestUnitPrice = tick.price
                        updatedList[idx].dailyChangePercent = tick.dailyChangePercent
                        updatedList[idx].lastQuoteUpdatedAt = now
                        updatedCount += 1
                    }
                } else {
                    // 单只降级尝试 Yahoo Finance
                    let sample = updatedList[indices[0]]
                    let yahooSymbol = Self.normalizeToYahooCode(sample.symbol, hintCurrency: sample.currency)
                    if let yahooTick = await fetchYahooQuote(symbol: yahooSymbol), yahooTick.price > 0 {
                        for idx in indices {
                            updatedList[idx].latestUnitPrice = yahooTick.price
                            updatedList[idx].dailyChangePercent = yahooTick.dailyChangePercent
                            updatedList[idx].lastQuoteUpdatedAt = now
                            updatedCount += 1
                        }
                    } else {
                        failedSymbols.append(sample.symbol)
                    }
                }
            }
        }

        // 3. 若有自动刷新金价的实物黄金项，拉取现货金价
        let goldIndices = updatedList.indices.filter {
            updatedList[$0].autoRefreshQuote && updatedList[$0].valuationMode == .physicalGold
        }
        if !goldIndices.isEmpty {
            let spotGold = await fetchSpotGoldPrices(rates: latestRates)
            for idx in goldIndices {
                let item = updatedList[idx]
                if let unitPrice = spotGold.price(for: item.goldWeightUnit, currency: item.currency), unitPrice > 0 {
                    updatedList[idx].latestUnitPrice = unitPrice
                    updatedList[idx].dailyChangePercent = spotGold.changePercent
                    updatedList[idx].lastQuoteUpdatedAt = now
                    updatedCount += 1
                } else {
                    failedSymbols.append(item.name)
                }
            }
        }

        return RefreshSummary(
            updatedHoldings: updatedList,
            updatedRates: latestRates,
            updatedCount: updatedCount,
            failedSymbols: failedSymbols,
            refreshedAt: now
        )
    }

    // MARK: - 腾讯行情解析（公开可测）

    public func fetchTencentQuotes(codes: [String]) async -> [String: QuoteTick] {
        guard !codes.isEmpty else { return [:] }
        let joined = codes.joined(separator: ",")
        guard let url = URL(string: "https://qt.gtimg.cn/q=\(joined)") else { return [:] }

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0)", forHTTPHeaderField: "User-Agent")
        request.setValue("https://gu.qq.com/", forHTTPHeaderField: "Referer")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return [:]
            }
            let gbEncoding = String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
                )
            )
            let rawText = String(data: data, encoding: gbEncoding) ?? String(decoding: data, as: UTF8.self)
            return Self.parseTencentResponse(rawText)
        } catch {
            return [:]
        }
    }

    public static func parseTencentResponse(_ responseText: String) -> [String: QuoteTick] {
        var results: [String: QuoteTick] = [:]
        let lines = responseText.components(separatedBy: CharacterSet(charactersIn: ";\n\r"))

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.hasPrefix("v_"),
                  let eqIdx = trimmed.firstIndex(of: "=") else {
                continue
            }
            let keyPart = String(trimmed[trimmed.index(trimmed.startIndex, offsetBy: 2)..<eqIdx])
            var payload = String(trimmed[trimmed.index(after: eqIdx)...])
            if payload.hasPrefix("\"") { payload.removeFirst() }
            if payload.hasSuffix("\"") { payload.removeLast() }

            let fields = payload.components(separatedBy: "~")
            guard fields.count > 4 else { continue }

            let name = fields[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let latestRaw = Double(fields[3]) ?? 0
            let prevClose = Double(fields[4]) ?? 0
            let effectivePrice = latestRaw > 0 ? latestRaw : prevClose
            guard effectivePrice > 0 else { continue }

            let changePct: Double?
            if latestRaw > 0 && prevClose > 0 {
                changePct = ((latestRaw - prevClose) / prevClose) * 100.0
            } else {
                changePct = nil
            }

            results[keyPart] = QuoteTick(
                requestedSymbol: keyPart,
                normalizedSymbol: keyPart,
                displayName: name.isEmpty ? nil : name,
                price: effectivePrice,
                dailyChangePercent: changePct
            )
        }
        return results
    }

    // MARK: - Yahoo Finance 备用单标的行情

    public func fetchYahooQuote(symbol: String) async -> QuoteTick? {
        guard let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://query1.finance.yahoo.com/v8/finance/chart/\(encoded)?interval=1d&range=2d") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            return Self.parseYahooChartJSON(data: data, requestedSymbol: symbol)
        } catch {
            return nil
        }
    }

    public static func parseYahooChartJSON(data: Data, requestedSymbol: String) -> QuoteTick? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let chart = root["chart"] as? [String: Any],
              let resultArr = chart["result"] as? [[String: Any]],
              let first = resultArr.first,
              let meta = first["meta"] as? [String: Any],
              let marketPrice = meta["regularMarketPrice"] as? Double,
              marketPrice > 0 else {
            return nil
        }

        let prevClose = (meta["chartPreviousClose"] as? Double) ?? (meta["previousClose"] as? Double) ?? 0
        let changePct: Double? = prevClose > 0 ? (((marketPrice - prevClose) / prevClose) * 100.0) : nil
        let shortName = meta["shortName"] as? String

        return QuoteTick(
            requestedSymbol: requestedSymbol,
            normalizedSymbol: requestedSymbol,
            displayName: shortName,
            price: marketPrice,
            dailyChangePercent: changePct
        )
    }

    // MARK: - 现货黄金价格（支持人民币/克 与 美元/盎司）

    public struct SpotGoldQuote: Sendable {
        public let cnyPerGram: Double?
        public let usdPerTroyOunce: Double?
        public let changePercent: Double?

        public func price(for unit: GoldWeightUnit, currency: CurrencyCode, rates: ExchangeRateTable? = nil) -> Double? {
            switch (unit, currency) {
            case (.gram, .cny):
                return cnyPerGram
            case (.troyOunce, .usd):
                return usdPerTroyOunce
            default:
                return nil
            }
        }
    }

    private struct ResolvedSpotGold {
        let cnyPerGram: Double?
        let usdPerOunce: Double?
        let changePercent: Double?
        let rates: ExchangeRateTable

        func price(for unit: GoldWeightUnit, currency: CurrencyCode) -> Double? {
            // 优先使用对应市场的原生报价，其次通过汇率与盎司克重精确换算
            if unit == .gram && currency == .cny, let cnyPerGram, cnyPerGram > 0 {
                return cnyPerGram
            }
            if unit == .troyOunce && currency == .usd, let usdPerOunce, usdPerOunce > 0 {
                return usdPerOunce
            }
            if let cnyPerGram, cnyPerGram > 0 {
                let cnyForUnit = (unit == .gram) ? cnyPerGram : (cnyPerGram * GoldWeightUnit.gramsPerTroyOunce)
                return rates.convert(cnyForUnit, from: .cny, to: currency)
            }
            if let usdPerOunce, usdPerOunce > 0 {
                let usdForUnit = (unit == .troyOunce) ? usdPerOunce : (usdPerOunce / GoldWeightUnit.gramsPerTroyOunce)
                return rates.convert(usdForUnit, from: .usd, to: currency)
            }
            return nil
        }
    }

    private func fetchSpotGoldPrices(rates: ExchangeRateTable) async -> ResolvedSpotGold {
        // 1. 优先尝试东方财富上海金 AU9999 (人民币/克) 与 国际现货金 XAU (美元/盎司)
        if let url = URL(string: "https://push2.eastmoney.com/api/qt/ulist.np/get?fltt=2&fields=f2,f3,f12,f14&secids=118.AU9999,122.XAU") {
            var req = URLRequest(url: url)
            req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0)", forHTTPHeaderField: "User-Agent")
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let dataObj = root["data"] as? [String: Any],
               let diffArr = dataObj["diff"] as? [[String: Any]] {
                var cnyGram: Double?
                var usdOz: Double?
                var pct: Double?
                for entry in diffArr {
                    let code = (entry["f12"] as? String)?.uppercased() ?? ""
                    let price = entry["f2"] as? Double
                    let chg = entry["f3"] as? Double
                    if code == "AU9999", let price, price > 0 {
                        cnyGram = price
                        pct = pct ?? chg
                    } else if code == "XAU", let price, price > 0 {
                        usdOz = price
                        pct = pct ?? chg
                    }
                }
                if cnyGram != nil || usdOz != nil {
                    return ResolvedSpotGold(cnyPerGram: cnyGram, usdPerOunce: usdOz, changePercent: pct, rates: rates)
                }
            }
        }

        // 2. 备用：Yahoo Finance COMEX 黄金 (GC=F, USD/oz)
        if let yahooGold = await fetchYahooQuote(symbol: "GC=F"), yahooGold.price > 0 {
            return ResolvedSpotGold(
                cnyPerGram: nil,
                usdPerOunce: yahooGold.price,
                changePercent: yahooGold.dailyChangePercent,
                rates: rates
            )
        }

        // 3. 兜底：通过腾讯行情 sh518880（华安黄金ETF 约 0.01克/份，或 usGLD 约 0.093盎司/股）近似估算
        let fallbackTicks = await fetchTencentQuotes(codes: ["usGLD"])
        if let gld = fallbackTicks["usGLD"], gld.price > 0 {
            // GLD 每份约为 1/10.75 盎司现货金
            return ResolvedSpotGold(
                cnyPerGram: nil,
                usdPerOunce: gld.price * 10.75,
                changePercent: gld.dailyChangePercent,
                rates: rates
            )
        }

        return ResolvedSpotGold(cnyPerGram: nil, usdPerOunce: nil, changePercent: nil, rates: rates)
    }

    // MARK: - 多币种汇率更新

    public func fetchExchangeRates(fallback: ExchangeRateTable) async -> ExchangeRateTable {
        if let url = URL(string: "https://open.er-api.com/v6/latest/CNY") {
            do {
                let (data, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse,
                   (200..<300).contains(http.statusCode),
                   let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let ratesDict = json["rates"] as? [String: Any] {
                    let cnyToUSD = (ratesDict["USD"] as? Double) ?? 0
                    let cnyToHKD = (ratesDict["HKD"] as? Double) ?? 0
                    if cnyToUSD > 0 && cnyToHKD > 0 {
                        return ExchangeRateTable(
                            ratesToCNY: [
                                .cny: 1.0,
                                .usd: 1.0 / cnyToUSD,
                                .hkd: 1.0 / cnyToHKD
                            ],
                            updatedAt: Date(),
                            isLive: true
                        )
                    }
                }
            } catch {
                // 继续尝试备用源
            }
        }

        // 备用：Yahoo Finance USDCNY=X 与 HKDCNY=X
        async let usdTick = fetchYahooQuote(symbol: "USDCNY=X")
        async let hkdTick = fetchYahooQuote(symbol: "HKDCNY=X")
        let (usd, hkd) = await (usdTick, hkdTick)
        if let u = usd?.price, u > 0 {
            let h = (hkd?.price ?? 0) > 0 ? hkd!.price : (u / 7.80)
            return ExchangeRateTable(
                ratesToCNY: [
                    .cny: 1.0,
                    .usd: u,
                    .hkd: h
                ],
                updatedAt: Date(),
                isLive: true
            )
        }

        return fallback
    }
}
