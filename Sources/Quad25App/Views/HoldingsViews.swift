import SwiftUI
import Quad25Core

// MARK: - 板块 2：4×25% 持仓配置管理视图

struct HoldingsConfigurationView: View {
    let coordinator: AppCoordinator

    @State private var editingItem: HoldingItem?
    @State private var addingForCategory: AssetCategory?
    @State private var showAddSheet: Bool = false
    @State private var showDividendSheet: Bool = false
    @State private var showResetConfirm: Bool = false

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 顶部操作栏
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("4 × 25% 资产配置明细")
                            .font(.title2.weight(.bold))
                        Text("支持 A股/美股/港股 ETF 自动行情联动、实物黄金克/盎司计重以及银行现金/直持国债手动余额混合计价（当前汇率：\(vm.exchangeRates.rateDescription(for: eval.baseCurrency))）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        showDividendSheet = true
                    } label: {
                        Label("归集分红/利息入现金", systemImage: "arrow.down.to.line.compact")
                    }
                    .help("遵循原书第10/11章关闭红利再投资(DRIP)原则，将股息与债券利息直接计入现金储备")

                    Menu {
                        ForEach(QuickPortfolioSeed.allCases) { seed in
                            Button(seed.title) {
                                vm.applyQuickSeed(seed)
                            }
                        }
                        if !vm.holdings.isEmpty {
                            Divider()
                            Button("清空全部持仓与快照...", role: .destructive) {
                                showResetConfirm = true
                            }
                        }
                    } label: {
                        Label("预设模板", systemImage: "wand.and.stars")
                    }

                    Button {
                        addingForCategory = .stocks
                        editingItem = nil
                        showAddSheet = true
                    } label: {
                        Label("新增持仓资产", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }

                // 按四大象限分组展示
                ForEach(AssetCategory.allCases) { category in
                    let alloc = eval.allocations.first(where: { $0.category == category })
                    let catHoldings = vm.holdings.filter { $0.category == category }
                    categorySectionCard(
                        category: category,
                        allocation: alloc,
                        items: catHoldings,
                        baseCurrency: eval.baseCurrency,
                        rates: vm.exchangeRates
                    )
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showAddSheet) {
            HoldingEditorSheet(
                existingItem: editingItem,
                defaultCategory: addingForCategory ?? .stocks,
                defaultCurrency: vm.settings.baseCurrency
            ) { saved in
                if editingItem != nil {
                    vm.updateHolding(saved)
                } else {
                    vm.addHolding(saved)
                }
                if saved.autoRefreshQuote && saved.valuationMode != .manualAmount {
                    Task { await vm.observeNow(isManual: true) }
                }
            }
        }
        .sheet(isPresented: $showDividendSheet) {
            DividendSweepSheet(defaultCurrency: vm.settings.baseCurrency) { amount, currency, note in
                vm.recordDividendSweepToCash(amount: amount, currency: currency, sourceDescription: note)
            }
        }
        .confirmationDialog(
            "确定要清空当前所有持仓与历史观测快照吗？",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button("清空全部数据", role: .destructive) {
                vm.clearAllHoldingsAndSnapshots()
            }
            Button("取消", role: .cancel) {}
        }
    }

    private func categorySectionCard(
        category: AssetCategory,
        allocation: CategoryAllocationSummary?,
        items: [HoldingItem],
        baseCurrency: CurrencyCode,
        rates: ExchangeRateTable
    ) -> some View {
        let accent = Quad25Theme.color(for: category)
        let catValue = allocation?.currentValue ?? 0
        let catWeight = (allocation?.currentWeight ?? 0) * 100

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(category.title, systemImage: category.systemIconName)
                    .font(.headline)
                    .foregroundStyle(accent)

                Text(category.economicCycle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("小计：\(baseCurrency.format(catValue))")
                    .font(.callout.monospacedDigit().weight(.semibold))

                Text(String(format: "%.2f%% / 25%%", catWeight))
                    .font(.caption.monospacedDigit().weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(accent.opacity(0.14)))
                    .foregroundStyle(accent)

                Button {
                    addingForCategory = category
                    editingItem = nil
                    showAddSheet = true
                } label: {
                    Label("添加\(category.title)", systemImage: "plus.circle")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Text(category.bookStandardSummary)
                .font(.caption)
                .foregroundStyle(.secondary)

            if items.isEmpty {
                HStack {
                    Text("尚未配置「\(category.title)」标的。")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
                .padding(.vertical, 8)
            } else {
                Divider()
                ForEach(items) { item in
                    holdingRow(item: item, baseCurrency: baseCurrency, rates: rates)
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
    }

    private func holdingRow(item: HoldingItem, baseCurrency: CurrencyCode, rates: ExchangeRateTable) -> some View {
        let baseVal = item.marketValue(in: baseCurrency, rates: rates)

        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(item.name)
                        .font(.body.weight(.medium))
                    if !item.symbol.isEmpty {
                        Text(item.symbol)
                            .font(.caption2.monospaced())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.07)))
                    }
                    if !item.institution.isEmpty {
                        Text(item.institution)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 10) {
                    Text(item.valuationMode.title)
                    switch item.valuationMode {
                    case .marketQuote:
                        Text("份额：\(String(format: "%.2f", item.quantity)) × 最新价 \(item.currency.format(item.latestUnitPrice, maximumFractionDigits: 3))")
                    case .physicalGold:
                        Text("重量：\(String(format: "%.2f", item.quantity)) \(item.goldWeightUnit.shortLabel) × 单价 \(item.currency.format(item.latestUnitPrice))")
                    case .manualAmount:
                        Text("账户余额：\(item.currency.format(item.manualBalance))")
                    }
                    if let chg = item.dailyChangePercent {
                        Text(String(format: "日涨跌 %@%.2f%%", chg >= 0 ? "+" : "", chg))
                            .foregroundStyle(chg >= 0 ? .red : .green)
                    }
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(baseCurrency.format(baseVal))
                    .font(.callout.monospacedDigit().weight(.semibold))
                if item.currency != baseCurrency {
                    Text("原币 \(item.currency.format(item.marketValueInOriginalCurrency))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 6) {
                Button {
                    editingItem = item
                    addingForCategory = item.category
                    showAddSheet = true
                } label: {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(role: .destructive) {
                    coordinator.viewModel.deleteHolding(id: item.id)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }
}

/// 新增 / 编辑持仓弹窗（含原书推荐标的快捷选择器）
struct HoldingEditorSheet: View {
    let existingItem: HoldingItem?
    let defaultCategory: AssetCategory
    let defaultCurrency: CurrencyCode
    let onSave: (HoldingItem) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var category: AssetCategory = .stocks
    @State private var valuationMode: ValuationMode = .marketQuote
    @State private var currency: CurrencyCode = .cny
    @State private var symbol: String = ""
    @State private var quantity: Double = 100
    @State private var goldUnit: GoldWeightUnit = .gram
    @State private var latestUnitPrice: Double = 1.0
    @State private var costBasisText: String = ""
    @State private var manualBalance: Double = 25000
    @State private var institution: String = ""
    @State private var autoRefreshQuote: Bool = true
    @State private var notes: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(existingItem == nil ? "添加永久投资组合资产" : "编辑持仓资产")
                    .font(.title3.weight(.bold))
                Spacer()
                Menu {
                    ForEach(AssetCategory.allCases) { cat in
                        Section(cat.title) {
                            ForEach(PresetAssetTemplate.catalog.filter { $0.category == cat }) { tpl in
                                Button("[\(tpl.marketLabel)] \(tpl.name)") {
                                    applyTemplate(tpl)
                                }
                            }
                        }
                    }
                } label: {
                    Label("从原书合规标的库快速填充", systemImage: "sparkles.rectangle.stack")
                }
            }

            Form {
                Picker("所属四象限", selection: $category) {
                    ForEach(AssetCategory.allCases) { cat in
                        Text("\(cat.title)（25% · \(cat.economicCycle)）").tag(cat)
                    }
                }

                TextField("资产名称（如：沪深300 ETF / VTI / 银行熊猫金币）", text: $name)

                Picker("估值方式", selection: $valuationMode) {
                    ForEach(ValuationMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }

                Picker("计价币种", selection: $currency) {
                    ForEach(CurrencyCode.allCases) { cur in
                        Text(cur.displayName).tag(cur)
                    }
                }

                switch valuationMode {
                case .marketQuote:
                    TextField("证券/ETF 代码（如 510300、518880、VTI、TLT、02800.HK）", text: $symbol)
                    TextField("持有份额 / 股数", value: $quantity, format: .number)
                    TextField("当前单价（保存后若开启自动刷新将实时更新）", value: $latestUnitPrice, format: .number)
                    TextField("成本单价（选填）", text: $costBasisText)
                    Toggle("定时自动拉取最新市场行情", isOn: $autoRefreshQuote)

                case .physicalGold:
                    Picker("重量单位", selection: $goldUnit) {
                        ForEach(GoldWeightUnit.allCases) { u in
                            Text(u.title).tag(u)
                        }
                    }
                    TextField("持有黄金重量（\(goldUnit.shortLabel)）", value: $quantity, format: .number)
                    TextField("每\(goldUnit.shortLabel)金价（开启自动刷新将同步实时现货金价）", value: $latestUnitPrice, format: .number)
                    Toggle("自动同步现货黄金最新价格", isOn: $autoRefreshQuote)

                case .manualAmount:
                    TextField("当前账户市值 / 现金余额 (\(currency.symbol))", value: $manualBalance, format: .number)
                }

                TextField("托管券商 / 银行 / 存放位置（用于第14章机构分散度检查）", text: $institution)
                TextField("备注（选填）", text: $notes)
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("保存持仓") {
                    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    let finalName = trimmedName.isEmpty ? "\(category.title)持仓" : trimmedName
                    let item = HoldingItem(
                        id: existingItem?.id ?? UUID(),
                        name: finalName,
                        category: category,
                        valuationMode: valuationMode,
                        currency: currency,
                        symbol: symbol,
                        quantity: quantity,
                        goldWeightUnit: goldUnit,
                        latestUnitPrice: latestUnitPrice,
                        costBasisPerUnit: Double(costBasisText.trimmingCharacters(in: .whitespaces)),
                        manualBalance: manualBalance,
                        institution: institution,
                        autoRefreshQuote: valuationMode == .manualAmount ? false : autoRefreshQuote,
                        lastQuoteUpdatedAt: existingItem?.lastQuoteUpdatedAt,
                        dailyChangePercent: existingItem?.dailyChangePercent,
                        notes: notes
                    )
                    onSave(item)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 560, height: 540)
        .onAppear {
            if let existing = existingItem {
                name = existing.name
                category = existing.category
                valuationMode = existing.valuationMode
                currency = existing.currency
                symbol = existing.symbol
                quantity = existing.quantity
                goldUnit = existing.goldWeightUnit
                latestUnitPrice = existing.latestUnitPrice
                if let c = existing.costBasisPerUnit {
                    costBasisText = String(c)
                }
                manualBalance = existing.manualBalance
                institution = existing.institution
                autoRefreshQuote = existing.autoRefreshQuote
                notes = existing.notes
            } else {
                category = defaultCategory
                currency = defaultCurrency
                if defaultCategory == .cash {
                    valuationMode = .manualAmount
                }
            }
        }
    }

    private func applyTemplate(_ tpl: PresetAssetTemplate) {
        name = tpl.name
        category = tpl.category
        currency = tpl.currency
        valuationMode = tpl.valuationMode
        symbol = tpl.symbol
        notes = tpl.note
        autoRefreshQuote = tpl.valuationMode != .manualAmount
        if tpl.valuationMode == .physicalGold {
            goldUnit = tpl.currency == .cny ? .gram : .troyOunce
            quantity = tpl.currency == .cny ? 50 : 5
            latestUnitPrice = tpl.currency == .cny ? 620 : 2650
        }
    }
}

/// 分红/利息归集入现金弹窗
struct DividendSweepSheet: View {
    let defaultCurrency: CurrencyCode
    let onConfirm: (Double, CurrencyCode, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var amount: Double = 500
    @State private var currency: CurrencyCode = .cny
    @State private var sourceNote: String = "沪深300 ETF / 国债派息"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("分红与债券利息归集入现金池")
                .font(.title3.weight(.bold))
            Text("《哈利·布朗的永久投资组合》第 10、11 章指出：请关闭基金红利自动再投资（DRIP），将所有股票分红与债券利息统一存入「现金」配置中，既减少碎股记账与虚伪交易税务风险，又能自然积累用于逢低买入滞后资产的干粉。")
                .font(.caption)
                .foregroundStyle(.secondary)

            Form {
                Picker("分红币种", selection: $currency) {
                    ForEach(CurrencyCode.allCases) { c in
                        Text(c.displayName).tag(c)
                    }
                }
                TextField("到账金额", value: $amount, format: .number)
                TextField("来源说明", text: $sourceNote)
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                Button("计入现金象限") {
                    onConfirm(amount, currency, sourceNote)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(amount <= 0)
            }
        }
        .padding(20)
        .frame(width: 480, height: 340)
        .onAppear {
            currency = defaultCurrency
        }
    }
}
