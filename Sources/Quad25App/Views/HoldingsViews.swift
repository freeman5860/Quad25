import SwiftUI
import Quad25Core

// MARK: - 板块 2：Copilot Money 风格 4×25% 多币种资产配置明细

struct HoldingsConfigurationView: View {
    let coordinator: AppCoordinator
    @Environment(\.colorScheme) private var scheme

    @State private var editingItem: HoldingItem?
    @State private var addingForCategory: AssetCategory?
    @State private var showAddSheet: Bool = false
    @State private var showDividendSheet: Bool = false
    @State private var showResetConfirm: Bool = false
    @AppStorage("quad25.appearanceMode") private var appearanceRaw: String = Quad25AppearanceMode.obsidianDark.rawValue

    private var appearanceMode: Quad25AppearanceMode {
        Quad25AppearanceMode(rawValue: appearanceRaw) ?? .obsidianDark
    }

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation
        let institutions = Set(vm.holdings.map(\.institution).filter { !$0.isEmpty })

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 顶部概览与快捷工具舱
                GlassCard(cornerRadius: 22, padding: 22) {
                    HStack(alignment: .center, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 10) {
                                Text("4 × 25% 多币种持仓账本")
                                    .font(.system(size: 20, weight: .bold, design: .rounded))

                                Text("共 \(vm.holdings.count) 项标的 · \(max(1, institutions.count)) 家托管机构")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Quad25Theme.brandAccent.opacity(0.14)))
                                    .foregroundStyle(Quad25Theme.brandAccent)
                            }

                            Text("原生支持 A股/美股/港股 ETF 实时行情、实物黄金克/盎司计重与银行现金余额混合折算（主币种：\(eval.baseCurrency.displayName)）")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        HStack(spacing: 10) {
                            Button {
                                showDividendSheet = true
                            } label: {
                                Label("归集分红入现金", systemImage: "arrow.down.to.line.compact")
                            }
                            .buttonStyle(GlassCapsuleButtonStyle())
                            .help("原书第10/11章：关闭红利再投资(DRIP)，将股息与债券利息统一汇入现金池积攒调仓干粉")

                            Menu {
                                Section("一键载入标准预设组合") {
                                    ForEach(QuickPortfolioSeed.allCases) { seed in
                                        Button(seed.title) {
                                            vm.applyQuickSeed(seed)
                                        }
                                    }
                                }
                                if !vm.holdings.isEmpty {
                                    Divider()
                                    Button("清空全部持仓与历史快照...", role: .destructive) {
                                        showResetConfirm = true
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "wand.and.stars")
                                    Text("预设模板")
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(scheme == .dark ? Color.white.opacity(0.07) : Color.white.opacity(0.9))
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.09), lineWidth: 0.9)
                                        )
                                )
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()

                            Button {
                                addingForCategory = .stocks
                                editingItem = nil
                                showAddSheet = true
                            } label: {
                                Label("新增资产", systemImage: "plus")
                            }
                            .buttonStyle(GlassCapsuleButtonStyle(isProminent: true))
                        }
                    }
                }

                // 四大资产象限独立玻璃舱
                ForEach(AssetCategory.allCases) { category in
                    let alloc = eval.allocations.first(where: { $0.category == category })
                    let catHoldings = vm.holdings.filter { $0.category == category }
                    categoryVaultCard(
                        category: category,
                        allocation: alloc,
                        items: catHoldings,
                        totalPortfolioValue: eval.totalValue,
                        baseCurrency: eval.baseCurrency,
                        rates: vm.exchangeRates
                    )
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)
            .padding(.bottom, 30)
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
            .preferredColorScheme(appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $showDividendSheet) {
            DividendSweepSheet(defaultCurrency: vm.settings.baseCurrency) { amount, currency, note in
                vm.recordDividendSweepToCash(amount: amount, currency: currency, sourceDescription: note)
            }
            .preferredColorScheme(appearanceMode.preferredColorScheme)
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

    private func categoryVaultCard(
        category: AssetCategory,
        allocation: CategoryAllocationSummary?,
        items: [HoldingItem],
        totalPortfolioValue: Double,
        baseCurrency: CurrencyCode,
        rates: ExchangeRateTable
    ) -> some View {
        let accent = Quad25Theme.color(for: category, scheme: scheme)
        let catValue = allocation?.currentValue ?? 0
        let catWeight = (allocation?.currentWeight ?? 0) * 100

        return GlassCard(cornerRadius: 20, padding: 20, accentTint: accent) {
            VStack(alignment: .leading, spacing: 14) {
                // 象限头部栏
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(Quad25Theme.gradient(for: category, scheme: scheme))
                            .frame(width: 36, height: 36)
                        Image(systemName: category.systemIconName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(category.title)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Text(category.economicCycle)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        Text(category.bookStandardSummary)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(baseCurrency.format(catValue))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .monospacedDigit()

                        Text(String(format: "当前 %.2f%% / 目标 25%%", catWeight))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                    }

                    Button {
                        addingForCategory = category
                        editingItem = nil
                        showAddSheet = true
                    } label: {
                        Label("添加\(category.title)", systemImage: "plus")
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(tint: accent, isCompact: true))
                }

                // 标的卡片列表
                if items.isEmpty {
                    HStack {
                        Image(systemName: "tray")
                            .foregroundStyle(.secondary)
                        Text("尚未配置「\(category.title)」标的，点击右上角即可从原书合规标的库一键选用。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(scheme == .dark ? Color.white.opacity(0.03) : Color.black.opacity(0.025))
                    )
                } else {
                    VStack(spacing: 8) {
                        ForEach(items) { item in
                            holdingRowCard(
                                item: item,
                                accent: accent,
                                totalPortfolioValue: totalPortfolioValue,
                                baseCurrency: baseCurrency,
                                rates: rates
                            )
                        }
                    }
                }
            }
        }
    }

    private func holdingRowCard(
        item: HoldingItem,
        accent: Color,
        totalPortfolioValue: Double,
        baseCurrency: CurrencyCode,
        rates: ExchangeRateTable
    ) -> some View {
        let baseVal = item.marketValue(in: baseCurrency, rates: rates)
        let sharePct = totalPortfolioValue > 0 ? (baseVal / totalPortfolioValue) * 100 : 0

        return HStack(spacing: 14) {
            // 左侧色条锚点
            RoundedRectangle(cornerRadius: 2.5)
                .fill(accent)
                .frame(width: 4, height: 38)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(item.name)
                        .font(.system(size: 13.5, weight: .semibold))

                    if !item.symbol.isEmpty {
                        Text(item.symbol.uppercased())
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(accent.opacity(0.14))
                            )
                            .foregroundStyle(accent)
                    }

                    if !item.institution.isEmpty {
                        HStack(spacing: 3) {
                            Image(systemName: "building.2")
                                .font(.system(size: 9.5))
                            Text(item.institution)
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                        .foregroundStyle(.secondary)
                    }

                    if let chg = item.dailyChangePercent {
                        Text(String(format: "%@%.2f%%", chg >= 0 ? "+" : "", chg))
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule().fill((chg >= 0 ? Color.red : Color.green).opacity(0.14))
                            )
                            .foregroundStyle(chg >= 0 ? Color.red : Color.green)
                    }
                }

                HStack(spacing: 12) {
                    Text(item.valuationMode.title)
                        .foregroundStyle(.secondary)

                    switch item.valuationMode {
                    case .marketQuote:
                        Text("份额 \(String(format: "%.2f", item.quantity)) × 现价 \(item.currency.format(item.latestUnitPrice, maximumFractionDigits: 3))")
                    case .physicalGold:
                        Text("净重 \(String(format: "%.2f", item.quantity)) \(item.goldWeightUnit.shortLabel) × 金价 \(item.currency.format(item.latestUnitPrice))")
                    case .manualAmount:
                        Text("余额 \(item.currency.format(item.manualBalance))")
                    }

                    if let pnl = item.unrealizedPnLInOriginalCurrency {
                        Text("浮盈 \(pnl >= 0 ? "+" : "")\(item.currency.format(pnl, maximumFractionDigits: 0))")
                            .foregroundStyle(pnl >= 0 ? Color.red.opacity(0.85) : Color.green.opacity(0.85))
                    }
                }
                .font(.system(size: 11.5, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                HStack(spacing: 8) {
                    Text(String(format: "%.1f%%", sharePct))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    Text(baseCurrency.format(baseVal))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }

                if item.currency != baseCurrency {
                    Text("原币 \(item.currency.format(item.marketValueInOriginalCurrency))")
                        .font(.system(size: 10.5, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 6) {
                Button {
                    editingItem = item
                    addingForCategory = item.category
                    showAddSheet = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                .help("编辑此持仓")

                Button(role: .destructive) {
                    coordinator.viewModel.deleteHolding(id: item.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(GlassCapsuleButtonStyle(tint: .red, isCompact: true))
                .help("删除此持仓")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.038) : Color.black.opacity(0.025))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(scheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045), lineWidth: 0.8)
                )
        )
    }
}

// MARK: - 现代化玻璃质感新增/编辑持仓弹窗

struct HoldingEditorSheet: View {
    let existingItem: HoldingItem?
    let defaultCategory: AssetCategory
    let defaultCurrency: CurrencyCode
    let onSave: (HoldingItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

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
        ZStack {
            AmbientCanvasBackground()

            VStack(alignment: .leading, spacing: 18) {
                // 弹窗头部
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(existingItem == nil ? "添加永久投资组合标的" : "编辑持仓标的")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                        Text("可手动录入，或从右侧《哈利·布朗的永久投资组合》合规标的库一键填充")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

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
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                            Text("合规标的库快速填充")
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Quad25Theme.brandAccent)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(Quad25Theme.brandAccent.opacity(0.14))
                                .overlay(Capsule().strokeBorder(Quad25Theme.brandAccent.opacity(0.35), lineWidth: 0.9))
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                // 1. 四象限可视化选择卡片矩阵
                HStack(spacing: 10) {
                    ForEach(AssetCategory.allCases) { cat in
                        let selected = (category == cat)
                        let accent = Quad25Theme.color(for: cat, scheme: scheme)
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                category = cat
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: cat.systemIconName)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(selected ? .white : accent)
                                    .frame(width: 26, height: 26)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(selected ? accent : accent.opacity(0.14))
                                    )
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(cat.title)
                                        .font(.system(size: 12.5, weight: .bold))
                                    Text("25% 靶心")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selected ? accent.opacity(0.15) : (scheme == .dark ? Color.white.opacity(0.04) : Color.white.opacity(0.8)))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(selected ? accent.opacity(0.7) : Color.primary.opacity(0.08), lineWidth: selected ? 1.4 : 0.8)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // 2. 核心表单玻璃卡
                ScrollView {
                    GlassCard(cornerRadius: 18, padding: 18) {
                        VStack(alignment: .leading, spacing: 14) {
                            labeledInput("资产名称") {
                                TextField("如：沪深300 ETF / VTI / 银行积存金", text: $name)
                                    .textFieldStyle(.roundedBorder)
                            }

                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("估值方式")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    GlassPillPicker(
                                        options: ValuationMode.allCases,
                                        selection: $valuationMode,
                                        titleForOption: { mode in
                                            switch mode {
                                            case .marketQuote: return "证券行情"
                                            case .physicalGold: return "实物黄金"
                                            case .manualAmount: return "手动余额"
                                            }
                                        }
                                    )
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    Text("计价币种")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    GlassPillPicker(
                                        options: CurrencyCode.allCases,
                                        selection: $currency,
                                        titleForOption: { $0.rawValue }
                                    )
                                }
                            }

                            switch valuationMode {
                            case .marketQuote:
                                HStack(spacing: 14) {
                                    labeledInput("证券 / ETF 代码") {
                                        TextField("如 sh510300、usVTI、hk02800", text: $symbol)
                                            .textFieldStyle(.roundedBorder)
                                    }
                                    labeledInput("持有份额 / 股数") {
                                        TextField("份额", value: $quantity, format: .number)
                                            .textFieldStyle(.roundedBorder)
                                    }
                                }

                                HStack(spacing: 14) {
                                    labeledInput("最新单价 (\(currency.symbol))") {
                                        TextField("单价", value: $latestUnitPrice, format: .number)
                                            .textFieldStyle(.roundedBorder)
                                    }
                                    labeledInput("成本单价（选填）") {
                                        TextField("用于计算浮动盈亏", text: $costBasisText)
                                            .textFieldStyle(.roundedBorder)
                                    }
                                }

                                Toggle("定时自动同步市场实时行情", isOn: $autoRefreshQuote)
                                    .font(.system(size: 12.5, weight: .medium))

                            case .physicalGold:
                                HStack(spacing: 14) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("计重单位")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(.secondary)
                                        GlassPillPicker(
                                            options: GoldWeightUnit.allCases,
                                            selection: $goldUnit,
                                            titleForOption: { $0.title }
                                        )
                                    }
                                    labeledInput("持有净重 (\(goldUnit.shortLabel))") {
                                        TextField("重量", value: $quantity, format: .number)
                                            .textFieldStyle(.roundedBorder)
                                    }
                                    labeledInput("每\(goldUnit.shortLabel)金价 (\(currency.symbol))") {
                                        TextField("金价", value: $latestUnitPrice, format: .number)
                                            .textFieldStyle(.roundedBorder)
                                    }
                                }

                                Toggle("自动同步国内外现货黄金实时报价", isOn: $autoRefreshQuote)
                                    .font(.system(size: 12.5, weight: .medium))

                            case .manualAmount:
                                labeledInput("当前账户市值 / 现金余额 (\(currency.symbol))") {
                                    TextField("金额", value: $manualBalance, format: .number)
                                        .textFieldStyle(.roundedBorder)
                                }
                            }

                            HStack(spacing: 14) {
                                labeledInput("托管机构 / 存放账户（第 14 章分散度体检）") {
                                    TextField("如：招商证券 / Interactive Brokers / 银行金库", text: $institution)
                                        .textFieldStyle(.roundedBorder)
                                }
                                labeledInput("备注（选填）") {
                                    TextField("补充说明", text: $notes)
                                        .textFieldStyle(.roundedBorder)
                                }
                            }
                        }
                    }
                }

                // 底部确认栏
                HStack {
                    Spacer()
                    Button("取消") { dismiss() }
                        .buttonStyle(GlassCapsuleButtonStyle())
                        .keyboardShortcut(.cancelAction)

                    Button("保存持仓") {
                        saveAndDismiss()
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isProminent: true))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
        }
        .frame(width: 640, height: 590)
        .onAppear(perform: populateInitialValues)
    }

    private func labeledInput<Field: View>(_ label: String, @ViewBuilder field: () -> Field) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
            field()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func populateInitialValues() {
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

    private func saveAndDismiss() {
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

// MARK: - 分红与利息归集入现金弹窗 (反 DRIP 纪律)

struct DividendSweepSheet: View {
    let defaultCurrency: CurrencyCode
    let onConfirm: (Double, CurrencyCode, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var amount: Double = 1000
    @State private var currency: CurrencyCode = .cny
    @State private var sourceNote: String = "宽基股票分红 / 长期国债派息"

    var body: some View {
        ZStack {
            AmbientCanvasBackground()

            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    StatusPulseBadge(text: "原书第 10 · 11 章实操铁律", color: Quad25Theme.brandAccent, compact: true)
                    Text("将股息与债券利息归集入「现金」象限")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                    Text("请关闭基金红利自动再投资（DRIP）：所有现金分红与国债票息统一汇入 25% 现金池，既避免高点追高与碎股税务成本，又能自然积累逢低补仓滞后资产的“干粉”。")
                        .font(.system(size: 12))
                        .lineSpacing(3)
                        .foregroundStyle(.secondary)
                }

                GlassCard(cornerRadius: 18, padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("到账币种")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            GlassPillPicker(
                                options: CurrencyCode.allCases,
                                selection: $currency,
                                titleForOption: { $0.displayName }
                            )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("分红 / 票息到账金额 (\(currency.symbol))")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                TextField("金额", value: $amount, format: .number)
                                    .textFieldStyle(.roundedBorder)
                                ForEach([500.0, 2000.0, 5000.0], id: \.self) { quick in
                                    Button("+\(Int(quick))") {
                                        amount = quick
                                    }
                                    .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("派息来源备注")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            TextField("来源说明", text: $sourceNote)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }

                HStack {
                    Spacer()
                    Button("取消") { dismiss() }
                        .buttonStyle(GlassCapsuleButtonStyle())
                    Button("汇入现金象限") {
                        onConfirm(amount, currency, sourceNote)
                        dismiss()
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isProminent: true))
                    .disabled(amount <= 0)
                }
            }
            .padding(24)
        }
        .frame(width: 520, height: 390)
        .onAppear {
            currency = defaultCurrency
        }
    }
}
