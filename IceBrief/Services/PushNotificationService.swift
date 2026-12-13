import Foundation
import Observation
import UIKit
import UserNotifications

@MainActor
@Observable
public final class PushNotificationService {
    public static let shared = PushNotificationService()

    public private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    public private(set) var deviceTokenHex: String?
    public var lastSyncError: String?

    private init() {}

    public func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    public func requestAuthorizationAndRegister() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            await refreshAuthorizationStatus()
            if granted {
                UIApplication.shared.registerForRemoteNotifications()
            }
            return granted
        } catch {
            lastSyncError = error.localizedDescription
            return false
        }
    }

    public func didRegisterForRemoteNotifications(
        deviceToken: Data,
        api: APIClient,
        watchlist: [String],
        followedSegments: [String] = [],
        rules: PushRulesDTO
    ) {
        let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
        deviceTokenHex = hex
        Task {
            await syncDevice(api: api, watchlist: watchlist, followedSegments: followedSegments, rules: rules)
        }
    }

    public func syncDevice(
        api: APIClient,
        watchlist: [String],
        followedSegments: [String] = [],
        rules: PushRulesDTO
    ) async {
        guard let token = deviceTokenHex, !token.isEmpty else { return }
        #if DEBUG
        let env = "sandbox"
        #else
        let env = "production"
        #endif
        do {
            try await api.registerPushDevice(
                deviceToken: token,
                watchlist: watchlist,
                followedSegments: followedSegments,
                rules: rules,
                environment: env
            )
            lastSyncError = nil
        } catch {
            lastSyncError = error.localizedDescription
        }
    }
}
