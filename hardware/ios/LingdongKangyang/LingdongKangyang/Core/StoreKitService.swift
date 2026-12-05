import Foundation
import StoreKit

/// App Store 订阅（产品 ID 来自交付文档：`lingdong_kangyang`）。
/// 只以 StoreKit 2 的验证结果作为已购依据；未验证的交易一律不发权益，也不伪造成功。
@MainActor
final class StoreKitService: ObservableObject {
    static let shared = StoreKitService()
    static let productID = "lingdong_kangyang"

    @Published private(set) var product: Product?
    @Published private(set) var purchased = false
    @Published private(set) var loading = false
    @Published private(set) var statusText = ""
    @Published private(set) var errorText: String?

    private var updatesTask: Task<Void, Never>?

    var priceText: String {
        product?.displayPrice ?? "价格以 App Store 为准"
    }

    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                await self?.handle(update)
            }
        }
        Task { await load() }
    }

    func load() async {
        loading = true
        defer { loading = false }
        do {
            let products = try await Product.products(for: [Self.productID])
            product = products.first
            if products.isEmpty {
                statusText = "App Store 尚未返回商品，请确认内购商品已创建并处于可售状态"
            }
            await refreshEntitlement()
        } catch {
            errorText = error.localizedDescription
        }
    }

    func purchase() async {
        guard let product else {
            errorText = "商品未加载，无法发起购买"
            return
        }
        loading = true
        defer { loading = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    purchased = true
                    statusText = "订阅成功"
                    errorText = nil
                } else {
                    errorText = "交易未通过 App Store 验证，未发放权益"
                }
            case .userCancelled:
                statusText = "已取消购买"
            case .pending:
                statusText = "等待家长或银行确认"
            @unknown default:
                statusText = "购买状态未知，请稍后在「恢复购买」里重试"
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    func restore() async {
        loading = true
        defer { loading = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            statusText = purchased ? "已恢复订阅" : "没有可恢复的订阅"
        } catch {
            errorText = error.localizedDescription
        }
    }

    func refreshEntitlement() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                active = true
            }
        }
        purchased = active
        if active { statusText = "订阅有效" }
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        switch result {
        case .verified(let transaction):
            await transaction.finish()
            await refreshEntitlement()
        case .unverified:
            errorText = "收到未验证的交易，未发放权益"
        }
    }
}
