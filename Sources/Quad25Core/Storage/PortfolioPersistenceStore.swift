import Foundation

/// 持久化状态容器
public struct PersistedPortfolioState: Codable, Equatable, Sendable {
    public var holdings: [HoldingItem]
    public var settings: AppSettings
    public var exchangeRates: ExchangeRateTable
    public var snapshots: [PortfolioSnapshot]
    public var analysisHistory: [AIAnalysisRecord]

    public init(
        holdings: [HoldingItem] = [],
        settings: AppSettings = AppSettings(),
        exchangeRates: ExchangeRateTable = ExchangeRateTable(),
        snapshots: [PortfolioSnapshot] = [],
        analysisHistory: [AIAnalysisRecord] = []
    ) {
        self.holdings = holdings
        self.settings = settings
        self.exchangeRates = exchangeRates
        self.snapshots = snapshots
        self.analysisHistory = analysisHistory
    }
}

/// 本地 JSON 持久化仓库（默认存储于 ~/Library/Application Support/Quad25/）
public final class PortfolioPersistenceStore: Sendable {
    public let baseDirectoryURL: URL
    public let stateFileURL: URL

    public init(customDirectoryURL: URL? = nil) {
        if let customDirectoryURL {
            self.baseDirectoryURL = customDirectoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            self.baseDirectoryURL = appSupport.appendingPathComponent("Quad25", isDirectory: true)
        }
        self.stateFileURL = self.baseDirectoryURL.appendingPathComponent("portfolio_state.json")
    }

    public func load() -> PersistedPortfolioState {
        guard FileManager.default.fileExists(atPath: stateFileURL.path) else {
            return PersistedPortfolioState()
        }
        do {
            let data = try Data(contentsOf: stateFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(PersistedPortfolioState.self, from: data)
        } catch {
            return PersistedPortfolioState()
        }
    }

    public func save(_ state: PersistedPortfolioState) throws {
        try FileManager.default.createDirectory(at: baseDirectoryURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(state)
        try data.write(to: stateFileURL, options: .atomic)
    }

    /// 导出备份 JSON
    public func exportData(_ state: PersistedPortfolioState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(state)
    }

    /// 导入备份 JSON
    public func decodeImportedData(_ data: Data) throws -> PersistedPortfolioState {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PersistedPortfolioState.self, from: data)
    }
}
