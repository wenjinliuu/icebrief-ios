import SwiftData
import XCTest
@testable import IceBrief

private final class AuthStubProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        do {
            let (resp, data) = try handler(request)
            client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}

private final class MemorySecrets: SecretStoring, @unchecked Sendable {
    private var storage: [String: String] = [:]
    func get(_ account: String) -> String? { storage[account] }
    func set(_ value: String, for account: String) -> Bool { storage[account] = value; return true }
    func remove(_ account: String) -> Bool { storage.removeValue(forKey: account); return true }
}

final class PersistenceAndAuthTests: XCTestCase {
    override func tearDown() {
        AuthStubProtocol.handler = nil
        super.tearDown()
    }

    @MainActor
    func testSwiftDataWatchlistAndBookmarksPersistence() {
        let container = IceBriefPersistence.makeContainer(inMemory: true)
        let ctx = container.mainContext

        IceBriefPersistence.saveWatchlist(["nvda", "TSM", "NVDA", "dell"], in: ctx)
        let loadedWatch = IceBriefPersistence.fetchWatchlist(from: ctx)
        XCTAssertEqual(loadedWatch, ["NVDA", "TSM", "DELL"])

        IceBriefPersistence.saveBookmarks(["digest-a", "DIGEST-A", "digest-b"], in: ctx)
        let loadedMarks = IceBriefPersistence.fetchBookmarks(from: ctx)
        XCTAssertEqual(loadedMarks, ["digest-a", "digest-b"])

        IceBriefPersistence.saveFollowedSegments(["GPU/加速器", " 存储 ", "GPU/加速器", "光模块"], in: ctx)
        let loadedSegments = IceBriefPersistence.fetchFollowedSegments(from: ctx)
        XCTAssertEqual(loadedSegments, ["GPU/加速器", "存储", "光模块"])
    }

    @MainActor
    func testAuthSessionExchangeMergeAndDeleteAccount() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [AuthStubProtocol.self]
        let session = URLSession(configuration: config)
        let cacheDir = FileManager.default.temporaryDirectory.appendingPathComponent("AuthTests-\(UUID().uuidString)")
        let api = APIClient(baseURL: URL(string: "https://auth.icebrief.local/app/v1")!, session: session, cacheDirectory: cacheDir)
        let secrets = MemorySecrets()
        let auth = AuthService(api: api, secrets: secrets)
        await api.configureAuth(bearerToken: { auth.currentAccessToken() })

        AuthStubProtocol.handler = { req in
            let path = req.url?.path ?? ""
            if req.httpMethod == "POST", path.hasSuffix("/auth/session") {
                let json = """
                {
                  "ok": true,
                  "access_token": "jwt-access-123",
                  "refresh_token": "ibr_refresh_456",
                  "token_type": "Bearer",
                  "expires_in": 604800,
                  "user": { "user_id": "usr_1", "provider": "apple", "email": "u@example.com", "nickname": "Wen" },
                  "state": {
                    "watchlist": ["NVDA", "TSM", "MU"],
                    "bookmarks": ["pub-digest-1"],
                    "followed_segments": ["GPU/加速器", "光模块"],
                    "push_rules": { "enabled": true, "premarket_digest": true, "option_surge": true, "rating_change": true, "quiet_hours_start": "23:00", "quiet_hours_end": "07:00" },
                    "updated_at": "2026-12-12T13:00:00Z"
                  }
                }
                """.data(using: .utf8)!
                return (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, json)
            }
            if req.httpMethod == "DELETE", path.hasSuffix("/account") {
                XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer jwt-access-123")
                let json = #"{"ok":true,"deleted":true}"#.data(using: .utf8)!
                return (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, json)
            }
            return (HTTPURLResponse(url: req.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!, Data())
        }

        let merged = await auth.exchangeToken(
            provider: "apple",
            idToken: "mock-apple-jwt",
            nickname: "Wen",
            mergeWatchlist: ["NVDA", "TSM"],
            mergeBookmarks: ["pub-digest-1"],
            mergeFollowedSegments: ["GPU/加速器"]
        )
        XCTAssertTrue(auth.isSignedIn)
        XCTAssertEqual(auth.currentUser?.userId, "usr_1")
        XCTAssertEqual(merged?.watchlist, ["NVDA", "TSM", "MU"])
        XCTAssertEqual(merged?.followedSegments, ["GPU/加速器", "光模块"])
        XCTAssertEqual(secrets.get(KeychainKeys.sessionAccessToken), "jwt-access-123")

        // The stub rejects PUT. A failed manual sync must never show a success banner.
        let saved = await auth.pushState(watchlist: ["NVDA"], bookmarks: [], pushRules: PushRulesDTO())
        XCTAssertFalse(saved)

        let deleted = await auth.deleteAccount()
        XCTAssertTrue(deleted)
        XCTAssertFalse(auth.isSignedIn)
        XCTAssertNil(auth.currentUser)
        XCTAssertNil(secrets.get(KeychainKeys.sessionAccessToken))
        try? FileManager.default.removeItem(at: cacheDir)
    }

    func testStoreKitProductIdentifiersMatchDesignSpec() {
        XCTAssertEqual(AppConfig.proMonthlyProductID, "com.wenjinliu.icebrief.pro.monthly")
        XCTAssertEqual(AppConfig.proYearlyProductID, "com.wenjinliu.icebrief.pro.yearly")
        XCTAssertEqual(AppConfig.allSubscriptionProductIDs.count, 2)
    }

    @MainActor
    func testDefaultContainerSafelyDisablesCloudKitInTestsAndSimulator() {
        XCTAssertTrue(IceBriefPersistence.isRunningUnitTests)
        XCTAssertFalse(IceBriefPersistence.canEnableCloudKit)
        let container = IceBriefPersistence.makeContainer(inMemory: false)
        IceBriefPersistence.saveWatchlist(["NVDA"], in: container.mainContext)
        XCTAssertEqual(IceBriefPersistence.fetchWatchlist(from: container.mainContext), ["NVDA"])
    }
}
