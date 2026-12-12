import Foundation
import Observation
import StoreKit

@MainActor
@Observable
public final class StoreKitManager {
    public private(set) var products: [Product] = []
    public private(set) var isProActive: Bool = false
    public private(set) var activeProductID: String?
    public private(set) var activeExpirationDate: Date?
    public private(set) var activeTransactionJWS: String?
    public private(set) var isLoading = false
    public var statusMessage: String?

    private let api: APIClient
    private var updatesTask: Task<Void, Never>?

    public init(api: APIClient = .shared) {
        self.api = api
    }

    public func startObserving() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { break }
                await self.handle(verificationResult: result, finishTransaction: true)
            }
        }
        Task {
            await refreshProducts()
            await refreshEntitlements()
        }
    }

    public func refreshProducts() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await Product.products(for: AppConfig.allSubscriptionProductIDs)
            products = loaded.sorted { $0.price < $1.price }
        } catch {
            statusMessage = "暂未能读取 App Store 商品信息：\(error.localizedDescription)"
        }
    }

    public func refreshEntitlements() async {
        var foundActive = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result,
               AppConfig.allSubscriptionProductIDs.contains(tx.productID),
               tx.revocationDate == nil,
               (tx.expirationDate == nil || (tx.expirationDate ?? .distantFuture) > Date()) {
                foundActive = true
                activeProductID = tx.productID
                activeExpirationDate = tx.expirationDate
                activeTransactionJWS = result.jwsRepresentation
                isProActive = true
                await syncJWSWithBackend(result.jwsRepresentation)
                break
            }
        }
        if !foundActive {
            isProActive = false
            activeProductID = nil
            activeExpirationDate = nil
            activeTransactionJWS = nil
        }
    }

    public func purchase(_ product: Product) async {
        isLoading = true
        statusMessage = nil
        defer { isLoading = false }
        do {
            let purchaseResult = try await product.purchase()
            switch purchaseResult {
            case .success(let verification):
                await handle(verificationResult: verification, finishTransaction: true)
            case .pending:
                statusMessage = "购买正在等待系统批准"
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            statusMessage = "购买未完成：\(error.localizedDescription)"
        }
    }

    public func restorePurchases() async {
        isLoading = true
        statusMessage = nil
        defer { isLoading = false }
        do {
            try await StoreKit.AppStore.sync()
            await refreshEntitlements()
            statusMessage = isProActive ? "已恢复 IceBrief Pro 订阅权益" : "当前 Apple 账号暂无有效订阅记录"
        } catch {
            statusMessage = "恢复购买失败：\(error.localizedDescription)"
        }
    }

    public func trialDescription(for product: Product) -> String? {
        guard let intro = product.subscription?.introductoryOffer,
              intro.paymentMode == .freeTrial else {
            return nil
        }
        let value = intro.period.value
        switch intro.period.unit {
        case .day: return "含 \(value) 天免费试用"
        case .week: return "含 \(value) 周免费试用"
        case .month: return "含 \(value) 个月免费试用"
        case .year: return "含 \(value) 年免费试用"
        @unknown default: return "含免费试用"
        }
    }

    private func handle(verificationResult: VerificationResult<Transaction>, finishTransaction: Bool) async {
        switch verificationResult {
        case .unverified(_, let error):
            statusMessage = "交易签名校验失败：\(error.localizedDescription)"
        case .verified(let transaction):
            if AppConfig.allSubscriptionProductIDs.contains(transaction.productID) {
                let isValid = transaction.revocationDate == nil
                    && (transaction.expirationDate == nil || (transaction.expirationDate ?? .distantFuture) > Date())
                isProActive = isValid
                activeProductID = isValid ? transaction.productID : nil
                activeExpirationDate = isValid ? transaction.expirationDate : nil
                activeTransactionJWS = isValid ? verificationResult.jwsRepresentation : nil
                await syncJWSWithBackend(verificationResult.jwsRepresentation)
                if isValid {
                    statusMessage = "IceBrief Pro 订阅已激活"
                }
            }
            if finishTransaction {
                await transaction.finish()
            }
        }
    }

    private func syncJWSWithBackend(_ jws: String) async {
        _ = try? await api.verifySubscription(jws: jws)
    }
}
