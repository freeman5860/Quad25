import SwiftUI
import Quad25Core

// MARK: - 获奖级 Liquid Glass & Cinematic Finance 设计系统
// 灵感致敬：Tide Guide (2026 ADA 视觉图像奖)、Things 3 (2026 年度 Mac 应用)、Copilot Money & macOS 26 Liquid Glass

enum Quad25Theme {
    /// 四象限宝石级语义色（兼顾深色黑曜石画布与浅色雪花石画布的高辨识度）
    static func color(for category: AssetCategory, scheme: ColorScheme = .dark) -> Color {
        switch category {
        case .stocks:
            // 繁荣期：电光蓝宝石 Sapphire
            return scheme == .dark
                ? Color(red: 0.35, green: 0.63, blue: 1.00)
                : Color(red: 0.14, green: 0.44, blue: 0.92)
        case .bonds:
            // 通缩期：翡翠绿宝石 Jade Emerald
            return scheme == .dark
                ? Color(red: 0.20, green: 0.84, blue: 0.62)
                : Color(red: 0.06, green: 0.62, blue: 0.45)
        case .cash:
            // 紧缩期：极地冰青蓝 Arctic Cyan
            return scheme == .dark
                ? Color(red: 0.34, green: 0.78, blue: 0.96)
                : Color(red: 0.05, green: 0.54, blue: 0.78)
        case .gold:
            // 通胀期：金库暖琥珀 Bullion Gold
            return scheme == .dark
                ? Color(red: 0.98, green: 0.75, blue: 0.22)
                : Color(red: 0.84, green: 0.55, blue: 0.06)
        }
    }

    static func gradient(for category: AssetCategory, scheme: ColorScheme = .dark) -> LinearGradient {
        let base = color(for: category, scheme: scheme)
        let secondary: Color = {
            switch category {
            case .stocks: return Color(red: 0.48, green: 0.42, blue: 0.98)
            case .bonds:  return Color(red: 0.08, green: 0.68, blue: 0.58)
            case .cash:   return Color(red: 0.45, green: 0.58, blue: 0.88)
            case .gold:   return Color(red: 0.95, green: 0.55, blue: 0.15)
            }
        }()
        return LinearGradient(colors: [base, secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func firewallColor(for status: PortfolioFirewallStatus, scheme: ColorScheme = .dark) -> Color {
        switch status {
        case .empty:
            return Color.secondary
        case .healthy:
            return scheme == .dark
                ? Color(red: 0.20, green: 0.84, blue: 0.60)
                : Color(red: 0.07, green: 0.62, blue: 0.42)
        case .approachingBand:
            return scheme == .dark
                ? Color(red: 0.98, green: 0.70, blue: 0.22)
                : Color(red: 0.86, green: 0.52, blue: 0.06)
        case .rebalanceRequired:
            return scheme == .dark
                ? Color(red: 0.98, green: 0.36, blue: 0.40)
                : Color(red: 0.86, green: 0.20, blue: 0.25)
        }
    }

    static func bandStatusColor(for status: BandHealthStatus, scheme: ColorScheme = .dark) -> Color {
        switch status {
        case .normal:
            return scheme == .dark
                ? Color(red: 0.20, green: 0.84, blue: 0.60)
                : Color(red: 0.07, green: 0.62, blue: 0.42)
        case .approachingLower, .approachingUpper:
            return scheme == .dark
                ? Color(red: 0.98, green: 0.70, blue: 0.22)
                : Color(red: 0.86, green: 0.52, blue: 0.06)
        case .breachedLower, .breachedUpper:
            return scheme == .dark
                ? Color(red: 0.98, green: 0.36, blue: 0.40)
                : Color(red: 0.86, green: 0.20, blue: 0.25)
        }
    }

    /// 品牌主光晕色
    static let brandAccent = Color(red: 0.30, green: 0.58, blue: 0.98)
}

// MARK: - 沉浸式环境极光底板 (Tide Guide 氛围感画布)

struct AmbientCanvasBackground: View {
    var status: PortfolioFirewallStatus = .healthy
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            if scheme == .dark {
                // 深邃黑曜石午夜底色 (#0A0E17 -> #0F1624)
                LinearGradient(
                    colors: [
                        Color(red: 0.039, green: 0.055, blue: 0.090),
                        Color(red: 0.055, green: 0.078, blue: 0.129),
                        Color(red: 0.043, green: 0.059, blue: 0.098)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // 左上蓝宝石极光微晕
                RadialGradient(
                    colors: [
                        Color(red: 0.22, green: 0.48, blue: 0.96).opacity(0.11),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 560
                )

                // 右上暖金/状态微晕
                RadialGradient(
                    colors: [
                        (status == .rebalanceRequired
                            ? Color(red: 0.96, green: 0.32, blue: 0.36).opacity(0.12)
                            : Color(red: 0.95, green: 0.72, blue: 0.22).opacity(0.08)),
                        Color.clear
                    ],
                    center: .topTrailing,
                    startRadius: 20,
                    endRadius: 520
                )

                // 右下翡翠微晕
                RadialGradient(
                    colors: [
                        Color(red: 0.12, green: 0.76, blue: 0.56).opacity(0.07),
                        Color.clear
                    ],
                    center: .bottomTrailing,
                    startRadius: 40,
                    endRadius: 540
                )
            } else {
                // 纯净雪花石与冷珍珠渐变底色 (#F4F6FA -> #EEF2F8)
                LinearGradient(
                    colors: [
                        Color(red: 0.965, green: 0.973, blue: 0.988),
                        Color(red: 0.941, green: 0.955, blue: 0.980),
                        Color(red: 0.955, green: 0.966, blue: 0.984)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [
                        Color(red: 0.20, green: 0.52, blue: 0.95).opacity(0.07),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 520
                )

                RadialGradient(
                    colors: [
                        Color(red: 0.92, green: 0.65, blue: 0.16).opacity(0.06),
                        Color.clear
                    ],
                    center: .topTrailing,
                    startRadius: 20,
                    endRadius: 460
                )
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Liquid Glass 容器卡片 (macOS 26 顶光高光细线 + 连续曲率圆角)

struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 20
    var padding: CGFloat = 20
    var accentTint: Color? = nil
    var isHighlighted: Bool = false
    @ViewBuilder let content: () -> Content

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content()
            .padding(padding)
            .background {
                ZStack {
                    if scheme == .dark {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isHighlighted ? 0.085 : 0.058),
                                    Color.white.opacity(isHighlighted ? 0.048 : 0.028)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        if let tint = accentTint {
                            shape.fill(
                                LinearGradient(
                                    colors: [tint.opacity(isHighlighted ? 0.14 : 0.075), Color.clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        }
                    } else {
                        shape.fill(Color.white.opacity(isHighlighted ? 0.94 : 0.84))
                        if let tint = accentTint {
                            shape.fill(
                                LinearGradient(
                                    colors: [tint.opacity(isHighlighted ? 0.10 : 0.045), Color.clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        }
                    }
                }
            }
            .overlay {
                // 顶部高光镜面细线边框 (Specular Rim)
                shape.strokeBorder(
                    LinearGradient(
                        colors: borderColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: isHighlighted ? 1.4 : 1.0
                )
            }
            .shadow(
                color: scheme == .dark
                    ? Color.black.opacity(0.28)
                    : Color(red: 0.12, green: 0.18, blue: 0.30).opacity(0.06),
                radius: isHighlighted ? 18 : 12,
                x: 0,
                y: isHighlighted ? 8 : 5
            )
    }

    private var borderColors: [Color] {
        if let tint = accentTint, isHighlighted {
            return [tint.opacity(0.75), tint.opacity(0.22)]
        }
        if scheme == .dark {
            return [Color.white.opacity(0.18), Color.white.opacity(0.04)]
        } else {
            return [Color.black.opacity(0.08), Color.black.opacity(0.04)]
        }
    }
}

// MARK: - 丝滑滑动胶囊分段选择器 (替代生硬的系统 Segmented Picker)

struct GlassPillPicker<Option: Hashable & Identifiable>: View {
    let options: [Option]
    @Binding var selection: Option
    let titleForOption: (Option) -> String
    var iconForOption: ((Option) -> String?)? = nil

    @Namespace private var pillNamespace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { option in
                let isSelected = (selection == option)
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 6) {
                        if let icon = iconForOption?(option) {
                            Image(systemName: icon)
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(titleForOption(option))
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    scheme == .dark
                                        ? Color.white.opacity(0.14)
                                        : Color.white
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            scheme == .dark ? Color.white.opacity(0.20) : Color.black.opacity(0.08),
                                            lineWidth: 0.8
                                        )
                                )
                                .shadow(color: Color.black.opacity(scheme == .dark ? 0.25 : 0.06), radius: 4, y: 2)
                                .matchedGeometryEffect(id: "activePill", in: pillNamespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(scheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.045))
                .overlay(
                    Capsule()
                        .strokeBorder(scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05), lineWidth: 0.8)
                )
        )
    }
}

// MARK: - 触感胶囊按钮样式 (Things 3 / Linear 细腻微交互)

struct GlassCapsuleButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var isProminent: Bool = false
    var isCompact: Bool = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let accent = tint ?? Quad25Theme.brandAccent
        let padH: CGFloat = isCompact ? 11 : 15
        let padV: CGFloat = isCompact ? 5.5 : 8

        configuration.label
            .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
            .foregroundStyle(foregroundColor(accent: accent))
            .padding(.horizontal, padH)
            .padding(.vertical, padV)
            .background {
                if isProminent {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accent, accent.opacity(0.82)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.9)
                        )
                        .shadow(color: accent.opacity(scheme == .dark ? 0.35 : 0.24), radius: 8, y: 3)
                } else {
                    Capsule()
                        .fill(
                            scheme == .dark
                                ? (tint != nil ? accent.opacity(0.14) : Color.white.opacity(0.07))
                                : (tint != nil ? accent.opacity(0.10) : Color.white.opacity(0.9))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    tint != nil
                                        ? accent.opacity(0.35)
                                        : (scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.09)),
                                    lineWidth: 0.9
                                )
                        )
                }
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1.0) : 0.45)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }

    private func foregroundColor(accent: Color) -> Color {
        if isProminent {
            return .white
        }
        if tint != nil {
            return accent
        }
        return .primary
    }
}

// MARK: - 呼吸发光状态徽标

struct StatusPulseBadge: View {
    let text: String
    let color: Color
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: compact ? 6 : 7, height: compact ? 6 : 7)
                .shadow(color: color.opacity(0.75), radius: 4)

            Text(text)
                .font(.system(size: compact ? 11 : 12, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
        }
        .padding(.horizontal, compact ? 9 : 11)
        .padding(.vertical, compact ? 3.5 : 5)
        .background(
            Capsule()
                .fill(color.opacity(0.14))
                .overlay(
                    Capsule()
                        .strokeBorder(color.opacity(0.32), lineWidth: 0.8)
                )
        )
    }
}

// MARK: - 4 × 25% 交互式四象限星环图 (Copilot Money 风格环形可视化)

struct QuadrantDonutChart: View {
    let evaluation: PortfolioEvaluation
    var highlightedCategory: AssetCategory? = nil
    var onHoverCategory: ((AssetCategory?) -> Void)? = nil
    var size: CGFloat = 196
    var lineWidth: CGFloat = 22
    var showCenterText: Bool = true

    @Environment(\.colorScheme) private var scheme

    private struct ArcSegment: Identifiable {
        let category: AssetCategory
        let startFraction: Double
        let endFraction: Double
        let weight: Double
        let value: Double
        var id: String { category.rawValue }
    }

    private var segments: [ArcSegment] {
        guard evaluation.totalValue > 0 else {
            // 空态展示标准 4×25% 示意环
            return AssetCategory.allCases.enumerated().map { idx, cat in
                ArcSegment(
                    category: cat,
                    startFraction: Double(idx) * 0.25,
                    endFraction: Double(idx + 1) * 0.25,
                    weight: 0.25,
                    value: 0
                )
            }
        }
        var cursor = 0.0
        var result: [ArcSegment] = []
        for alloc in evaluation.allocations {
            let w = max(0.005, alloc.currentWeight)
            result.append(
                ArcSegment(
                    category: alloc.category,
                    startFraction: cursor,
                    endFraction: min(1.0, cursor + w),
                    weight: alloc.currentWeight,
                    value: alloc.currentValue
                )
            )
            cursor += w
        }
        return result
    }

    var body: some View {
        let gap: Double = 0.014

        ZStack {
            // 外圈 4×25% 标准锚点刻度环
            Circle()
                .stroke(
                    scheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04),
                    lineWidth: lineWidth
                )

            ForEach(0..<4, id: \.self) { tick in
                Rectangle()
                    .fill(scheme == .dark ? Color.white.opacity(0.22) : Color.black.opacity(0.18))
                    .frame(width: 1.5, height: 6)
                    .offset(y: -(size / 2 + lineWidth * 0.36))
                    .rotationEffect(.degrees(Double(tick) * 90))
            }

            // 四象限圆弧段
            ForEach(segments) { seg in
                let isSelected = (highlightedCategory == seg.category)
                let isDimmed = (highlightedCategory != nil && highlightedCategory != seg.category)
                let trimStart = min(1, max(0, seg.startFraction + gap / 2))
                let trimEnd = max(trimStart + 0.004, min(1, seg.endFraction - gap / 2))
                let color = Quad25Theme.color(for: seg.category, scheme: scheme)

                Circle()
                    .trim(from: trimStart, to: trimEnd)
                    .stroke(
                        Quad25Theme.gradient(for: seg.category, scheme: scheme),
                        style: StrokeStyle(
                            lineWidth: isSelected ? lineWidth + 4 : lineWidth,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-90))
                    .opacity(evaluation.totalValue <= 0 ? 0.35 : (isDimmed ? 0.38 : 1.0))
                    .shadow(
                        color: color.opacity(isSelected ? 0.55 : 0.20),
                        radius: isSelected ? 10 : 4
                    )
                    .animation(.spring(response: 0.32, dampingFraction: 0.8), value: isSelected)
                    .animation(.spring(response: 0.45, dampingFraction: 0.85), value: seg.weight)
            }

            // 环心数据展示
            if showCenterText {
                if let activeCat = highlightedCategory,
                   let alloc = evaluation.allocations.first(where: { $0.category == activeCat }) {
                    VStack(spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: activeCat.systemIconName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(activeCat.title)
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(Quad25Theme.color(for: activeCat, scheme: scheme))

                        Text(String(format: "%.1f%%", alloc.currentWeight * 100))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        Text(evaluation.baseCurrency.format(alloc.currentValue, maximumFractionDigits: 0))
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                } else {
                    VStack(spacing: 3) {
                        Text("4 × 25%")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.0)
                            .foregroundStyle(.secondary)

                        Text(evaluation.totalValue > 0
                             ? String(format: "±%.1f%%", evaluation.maxAbsoluteDeviation * 100)
                             : "待建仓")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                evaluation.overallStatus == .rebalanceRequired
                                    ? Quad25Theme.firewallColor(for: .rebalanceRequired, scheme: scheme)
                                    : Color.primary
                            )

                        Text(evaluation.totalValue > 0 ? "最大偏离度" : "目标均分")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 升级版防火墙调整带标尺微件（带发光指示器与安全走廊渐变）

struct FirewallBandGauge: View {
    let weight: Double
    let lowerBand: Double
    let upperBand: Double
    let accentColor: Color
    var compact: Bool = false

    @Environment(\.colorScheme) private var scheme
    private let maxScale: Double = 0.50

    var body: some View {
        let trackH: CGFloat = compact ? 6 : 8
        let dotSize: CGFloat = compact ? 11 : 14

        GeometryReader { geo in
            let width = geo.size.width
            let lowerX = width * min(1, max(0, lowerBand / maxScale))
            let targetX = width * (0.25 / maxScale)
            let upperX = width * min(1, max(0, upperBand / maxScale))
            let clampedWeight = min(maxScale, max(0, weight))
            let dotX = width * (clampedWeight / maxScale)

            ZStack(alignment: .leading) {
                // 底层轨道
                Capsule()
                    .fill(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.06))
                    .frame(height: trackH)

                // 安全防火墙走廊高亮带 (15% ~ 35%)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                accentColor.opacity(0.14),
                                accentColor.opacity(0.32),
                                accentColor.opacity(0.14)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(6, upperX - lowerX), height: trackH)
                    .offset(x: lowerX)

                // 下限警戒刻度
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color.red.opacity(0.55))
                    .frame(width: 1.5, height: trackH + 6)
                    .offset(x: lowerX)

                // 25% 靶心刻度
                RoundedRectangle(cornerRadius: 1)
                    .fill(scheme == .dark ? Color.white.opacity(0.45) : Color.black.opacity(0.35))
                    .frame(width: 1.5, height: trackH + 6)
                    .offset(x: targetX)

                // 上限警戒刻度
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color.red.opacity(0.55))
                    .frame(width: 1.5, height: trackH + 6)
                    .offset(x: upperX)

                // 当前权重发光指针
                Circle()
                    .fill(accentColor)
                    .overlay(
                        Circle()
                            .stroke(scheme == .dark ? Color(red: 0.06, green: 0.08, blue: 0.13) : Color.white, lineWidth: 2.2)
                    )
                    .frame(width: dotSize, height: dotSize)
                    .shadow(color: accentColor.opacity(0.65), radius: 5, y: 1)
                    .offset(x: max(0, min(width - dotSize, dotX - dotSize / 2)))
                    .animation(.spring(response: 0.4, dampingFraction: 0.82), value: weight)
            }
        }
        .frame(height: dotSize + 4)
    }
}

// MARK: - 顶部菜单栏（通知栏）常驻微件面板 (Alcove / Copilot Widget 风格)

struct MenuBarResidentView: View {
    let coordinator: AppCoordinator
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let vm = coordinator.viewModel
        let eval = vm.evaluation
        let statusColor = Quad25Theme.firewallColor(for: eval.overallStatus, scheme: scheme)

        ZStack {
            AmbientCanvasBackground(status: eval.overallStatus)

            VStack(alignment: .leading, spacing: 14) {
                // 顶部品牌与刷新栏
                HStack(alignment: .center, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.24, green: 0.54, blue: 0.98),
                                        Color(red: 0.14, green: 0.72, blue: 0.58)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 30, height: 30)
                        Image(systemName: "shield.checkered")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quad25 永久组合")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        Text(eval.overallStatus.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(statusColor)
                    }

                    Spacer()

                    Button {
                        Task { await vm.observeNow(isManual: true) }
                    } label: {
                        if vm.isRefreshingQuotes {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12, weight: .semibold))
                        }
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isCompact: true))
                    .help("立即刷新行情与配置比例")
                }

                // 迷你英雄净值 + 四象限微缩星环
                GlassCard(cornerRadius: 16, padding: 14, accentTint: statusColor) {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("总资产 (\(eval.baseCurrency.rawValue))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)

                            Text(eval.baseCurrency.format(eval.totalValue))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())

                            Text("防火墙带 \(Int(round(eval.lowerBand * 100)))% · 25% · \(Int(round(eval.upperBand * 100)))%")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        QuadrantDonutChart(
                            evaluation: eval,
                            size: 62,
                            lineWidth: 8,
                            showCenterText: false
                        )
                    }
                }

                // 四象限实时权重标尺
                if eval.totalValue > 0 {
                    GlassCard(cornerRadius: 16, padding: 13) {
                        VStack(spacing: 10) {
                            ForEach(eval.allocations) { item in
                                let accent = Quad25Theme.color(for: item.category, scheme: scheme)
                                let breached = item.bandStatus.isBreached
                                VStack(spacing: 4) {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(accent)
                                            .frame(width: 7, height: 7)
                                        Text(item.category.title)
                                            .font(.system(size: 12, weight: .semibold))
                                        Spacer()
                                        Text(eval.baseCurrency.format(item.currentValue, maximumFractionDigits: 0))
                                            .font(.system(size: 11, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                        Text(String(format: "%.1f%%", item.currentWeight * 100))
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(breached ? Quad25Theme.bandStatusColor(for: item.bandStatus, scheme: scheme) : Color.primary)
                                            .frame(width: 48, alignment: .trailing)
                                    }

                                    FirewallBandGauge(
                                        weight: item.currentWeight,
                                        lowerBand: eval.lowerBand,
                                        upperBand: eval.upperBand,
                                        accentColor: breached ? .red : accent,
                                        compact: true
                                    )
                                }
                            }
                        }
                    }
                } else {
                    GlassCard(cornerRadius: 14, padding: 14) {
                        HStack(spacing: 10) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(Quad25Theme.brandAccent)
                            Text("打开主面板即可一键载入 4×25% 模板或录入真实持仓。")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // 本地引擎与观测时间胶囊
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.llmManager.deploymentState.isRunning ? Color.green : Color.secondary.opacity(0.5))
                        .frame(width: 6, height: 6)
                    Text("本地 AI：\(vm.llmManager.deploymentState.badgeText)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    if let lastObs = vm.lastObservedAt {
                        Text(lastObs, style: .time)
                            .font(.system(size: 11, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 2)

                // 快捷双按钮
                HStack(spacing: 10) {
                    Button {
                        coordinator.activateMainWindow(openWindow: openWindow, targetTab: .dashboard)
                    } label: {
                        Label("打开主工作台", systemImage: "macwindow")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GlassCapsuleButtonStyle(isProminent: true))

                    Button {
                        coordinator.activateMainWindow(openWindow: openWindow, targetTab: .aiAdvisor)
                        if eval.totalValue > 0 && !vm.isAnalyzingWithLLM {
                            vm.startAIAnalysis(question: AIAnalysisTopic.fullPortfolioDiagnosis.defaultPromptQuestion)
                        }
                    } label: {
                        Label("AI 诊断", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GlassCapsuleButtonStyle())
                }

                // 底部常驻信息与显式退出
                HStack {
                    Text("巡检：\(vm.settings.observationInterval.title)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(role: .destructive) {
                        coordinator.performExplicitQuit()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "power")
                            Text("彻底退出 Quad25")
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.red.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 2)
            }
            .padding(16)
        }
        .frame(width: 360)
    }
}
