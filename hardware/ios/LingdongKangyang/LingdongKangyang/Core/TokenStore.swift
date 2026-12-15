import Foundation

// MARK: - TOKEN 额度与加油包（对齐 Android `TokenPacks` + `TokenCenterActivity`）
//
// 2026-12-15（第 80 轮）：iOS 此前**完全没有**这 4 个接口：
//   /api/v1/membership/token-status   余额 / 今日已用 / 累计
//   /api/v1/membership/token-products 加油包档位
//   /api/v1/membership/token-orders   订单（列表 + 下单）
//   /api/v1/membership/usage          消耗流水
//
// 业务模型：AI 调用按「点数」计量；报告解析 / 健康分析消耗不同点数。
// Android 用 `TokenPacks.COST_REPORT` / `COST_ANALYSIS` 做等价换算。

/// 一个加油包档位（对齐 Android `TokenPacks.Pack`）。
struct TokenPack: Identifiable, Equatable {
    let id: String
    /// 价格（元）
    let priceYuan: Double
    /// 点数
    let tokens: Int
    /// 有效期（天）
    let validDays: Int

    /// 每点单价（用于「单点约 ¥x」）。
    var perPoint: Double {
        tokens > 0 ? priceYuan / Double(tokens) : 0
    }

    /// 价格显示（去掉无意义的小数，对齐 Android `formatYuan`）。
    var yuanText: String {
        priceYuan == priceYuan.rounded()
            ? String(format: "%.0f", priceYuan)
            : String(format: "%.2f", priceYuan)
    }
}

/// 额度状态（对齐 Android `TokenPacks.fetchStatus`）。
struct TokenStatus: Equatable {
    var balance: Int = 0
    var dailyUsed: Int = 0
    var dailyLimit: Int = 0
    var monthUsed: Int = 0
    var monthPurchased: Int = 0
    /// 本年度套餐额度：已用 / 剩余
    var planUsed: Int = 0
    var planRemaining: Int = 0
}

/// 消耗流水的一条记录。
struct TokenUsageRecord: Identifiable, Equatable {
    let id: String
    /// 类别 key（ai_chat / ai_report / ai_analysis / …）
    let kind: String
    let tokens: Int
    /// 本地化时间文本（后端已给或前端格式化）
    let atText: String

    var kindLabel: String {
        switch kind {
        case "ai_chat": return "AI 健康对话"
        case "ai_report": return "AI 报告/档案解析"
        case "ai_analysis": return "AI 健康分析解读"
        default: return kind
        }
    }
}

/// 订单。
struct TokenOrder: Identifiable, Equatable {
    let id: String
    /// 订单号
    let orderNo: String
    let tokens: Int
    let amountYuan: Double
    /// unpaid / paid / cancelled / refunded
    let status: String
    let createdAtText: String

    var statusLabel: String {
        switch status {
        case "unpaid": return "未支付"
        case "paid": return "已支付"
        case "cancelled": return "已取消"
        case "refunded": return "已退款"
        default: return status
        }
    }
}

/// TOKEN 相关接口封装。
@MainActor
final class TokenStore: ObservableObject {
    @Published var status: TokenStatus?
    @Published var packs: [TokenPack] = []
    @Published var usage: [TokenUsageRecord] = []
    @Published var orders: [TokenOrder] = []
    @Published var loading = false
    @Published var errorText: String?

    private let session: SessionStore

    init(session: SessionStore) {
        self.session = session
    }

    private var token: String { session.token ?? "" }
    private var language: String { session.language }

    /// 拉取全部数据（余额 + 档位 + 流水 + 订单）。
    func loadAll() async {
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            async let s = fetchStatus()
            async let p = fetchPacks()
            async let u = fetchUsage()
            async let o = fetchOrders()
            status = try await s
            packs = try await p
            usage = try await u
            orders = try await o
        } catch {
            errorText = "额度信息加载失败，请稍后重试"
        }
    }

    func fetchStatus() async throws -> TokenStatus {
        let raw = try await APIClient.payload(
            "/api/v1/membership/token-status", token: token, language: language)
        let data = APIClient.dict(raw)
        var v = TokenStatus()
        v.balance = data.integer("balance") ?? 0
        v.dailyUsed = data.integer("daily_used") ?? 0
        v.dailyLimit = data.integer("daily_limit") ?? 0
        v.monthUsed = data.integer("month_used") ?? 0
        v.monthPurchased = data.integer("month_purchased") ?? 0
        v.planUsed = data.integer("plan_used") ?? 0
        v.planRemaining = data.integer("plan_remaining") ?? 0
        return v
    }

    func fetchPacks() async throws -> [TokenPack] {
        let data = try await APIClient.payload(
            "/api/v1/membership/token-products", token: token, language: language)
        let items = APIClient.array(data)
        return items.compactMap { raw in
            let d = raw as? [String: Any] ?? [:]
            let id = d.str("id") ?? d.str("sku") ?? ""
            guard !id.isEmpty else { return nil }
            return TokenPack(
                id: id,
                priceYuan: d.num("price") ?? d.num("amount") ?? 0,
                tokens: d.integer("tokens") ?? d.integer("token_count") ?? 0,
                validDays: d.integer("valid_days") ?? 0)
        }
    }

    func fetchUsage() async throws -> [TokenUsageRecord] {
        let data = try await APIClient.payload(
            "/api/v1/membership/usage", token: token, language: language)
        let items = APIClient.array(data)
        return items.compactMap { raw in
            let d = raw as? [String: Any] ?? [:]
            let id = d.str("id") ?? ""
            guard !id.isEmpty else { return nil }
            return TokenUsageRecord(
                id: id,
                kind: d.str("kind") ?? d.str("type") ?? "",
                tokens: d.integer("tokens") ?? d.integer("amount") ?? 0,
                atText: d.str("at") ?? d.str("created_at") ?? "")
        }
    }

    func fetchOrders() async throws -> [TokenOrder] {
        let data = try await APIClient.payload(
            "/api/v1/membership/token-orders", token: token, language: language)
        let items = APIClient.array(data)
        return items.compactMap { raw in
            let d = raw as? [String: Any] ?? [:]
            let id = d.str("id") ?? ""
            guard !id.isEmpty else { return nil }
            return TokenOrder(
                id: id,
                orderNo: d.str("order_no") ?? d.str("no") ?? "",
                tokens: d.integer("tokens") ?? 0,
                amountYuan: d.num("amount") ?? 0,
                status: d.str("status") ?? "",
                createdAtText: d.str("created_at") ?? "")
        }
    }

    /// 下单（对齐 Android `TokenPacks.purchase`）。
    func purchase(_ pack: TokenPack) async throws -> (balance: Int, orderNo: String) {
        let raw = try await APIClient.payload(
            "/api/v1/membership/token-orders",
            method: "POST",
            body: ["product_id": pack.id, "tokens": pack.tokens],
            token: token,
            language: language)
        let data = APIClient.dict(raw)
        return (data.integer("balance") ?? 0, data.str("order_no") ?? "")
    }
}
