import SwiftUI

/// 「更多指标」目录——逐字对齐 Android `HomeFragment.renderExtraMetrics()`。
///
/// Android 在首页指标卡下方按后端返回的类型渲染额外指标卡，点击进入
/// `ExtraMetricDetailActivity`。iOS 此前只展示 `MetricKey` 的 10 种固定指标，
/// 额外指标（MET/血糖/EDA/体脂/体水分/肌肉量/骨量/蛋白质/呼吸率/睡眠呼吸暂停/心电）
/// **完全没有入口**。本文件补齐目录与入口。
///
/// 类型 / 中文名 / 单位 三者的对应关系完全照抄 Android：
/// `met→梅脱 MET→MET`、`glucose→血糖→mmol/L`、`eda→皮电 EDA→µS`、
/// `body_fat→体脂率→%`、`body_water→体水分→%`、
/// `muscle_mass/bone_mass/protein→kg`、`respiratory_rate→次/分`、`sleep_apnea→次`、
/// `ecg→心电记录→（无单位）`。
struct ExtraMetricCatalog {
    /// 对齐 Android `extraLabel()` 的顺序与取值。
    static let types: [String] = [
        "met", "glucose", "eda", "body_fat", "body_water",
        "muscle_mass", "bone_mass", "protein",
        "respiratory_rate", "sleep_apnea", "ecg",
    ]

    /// 首页动态指标额外支持的类型（后端能力位/已上报数据可返回，不在「更多指标」原目录）。
    static let supplementalTypes: [String] = ["weight", "bmr", "visceral_fat", "pai"]

    /// `MetricKey` 之外、本目录可识别并渲染的全部类型。
    static let allTypes: [String] = types + supplementalTypes

    /// 对齐 Android `extraLabel()`；走 L10n，未翻译语言回退 zh-CN。
    static func label(_ type: String, _ language: String) -> String {
        let key = "extraMetric.label." + type
        let text = L10n.t(key, language)
        // L10n 未命中时返回 key 本身，这里退化到类型名，避免把 key 露给用户。
        return text == key ? type : text
    }

    /// 对齐 Android `extraUnit()`。
    static func unit(_ type: String, _ language: String) -> String {
        let key = "extraMetric.unit." + type
        let text = L10n.t(key, language)
        return text == key ? "" : text
    }

    /// 该类型在 SF Symbols 里的近似图标（Android 用自绘 drawable，iOS 用系统图标）。
    static func icon(_ type: String) -> String {
        switch type {
        case "met": return "figure.run"
        case "glucose": return "drop.triangle.fill"
        case "eda": return "bolt.heart.fill"
        case "body_fat": return "figure.stand"
        case "body_water": return "drop.fill"
        case "muscle_mass": return "figure.strengthtraining.traditional"
        case "bone_mass": return "figure.walk"
        case "protein": return "leaf.fill"
        case "respiratory_rate": return "wind"
        case "sleep_apnea": return "moon.zzz.fill"
        case "ecg": return "waveform.path.ecg"
        case "weight": return "scalemass.fill"
        case "bmr": return "flame.fill"
        case "visceral_fat": return "figure.stand"
        case "pai": return "figure.run"
        default: return "chart.bar.fill"
        }
    }
}

/// 首页「更多指标」网格——对齐 Android `renderExtraMetrics()` 的渲染位。
///
/// 只渲染**后端确实返回了数据**的类型（与 Android 一致：`types[type]` 存在才出卡）。
struct ExtraMetricGrid: View {
    @EnvironmentObject private var session: SessionStore

    /// 首页已拿到的 `types` 字典（key = metric_type）。
    let types: [String: Any]

    private let columns = [GridItem(.flexible(), spacing: 10),
                           GridItem(.flexible(), spacing: 10)]

    /// 后端有数据的额外指标（保持 catalog 顺序，与 Android 一致）。
    private var available: [String] {
        ExtraMetricCatalog.types.filter { types[$0] != nil }
    }

    var body: some View {
        if !available.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L10n.t("extraMetric.moreTitle", session.language))
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(available, id: \.self) { type in
                        NavigationLink {
                            ExtraMetricDetailView(
                                metricType: type,
                                metricLabel: ExtraMetricCatalog.label(type, session.language),
                                metricUnit: ExtraMetricCatalog.unit(type, session.language))
                        } label: {
                            tile(type)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func tile(_ type: String) -> some View {
        let node = APIClient.dict(types[type])
        let value = node.num("latest")
        let text = node.str("latest_text") ?? ""
        let shown: String = {
            if let value, value != 0 {
                // 对齐 Android formatExtraValue：整数值不带小数，其余一位。
                return value == value.rounded()
                    ? String(Int(value))
                    : String(format: "%.1f", value)
            }
            return text.isEmpty ? "--" : text
        }()

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: ExtraMetricCatalog.icon(type))
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.purple)
                    .frame(width: 26, height: 26)
                    .background(Tokens.purple.opacity(0.12))
                    .clipShape(Circle())
                Text(ExtraMetricCatalog.label(type, session.language))
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(shown)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                let unit = ExtraMetricCatalog.unit(type, session.language)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.muted)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Tokens.tileFill)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(Tokens.tileBorder, lineWidth: 1))
    }
}
