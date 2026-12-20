import AuthenticationServices
import Foundation
import Observation
import UIKit
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

@MainActor
@Observable
public final class AuthService {
    public private(set) var currentUser: AuthUserDTO?
    public private(set) var isBusy = false
    public var errorMessage: String?

    private let api: APIClient
    private let secrets: SecretStoring

    public init(api: APIClient = .shared, secrets: SecretStoring = KeychainStore.shared) {
        self.api = api
        self.secrets = secrets
        if let raw = secrets.get(KeychainKeys.sessionUserJSON),
           let data = raw.data(using: .utf8),
           let user = try? JSONDecoder().decode(AuthUserDTO.self, from: data) {
            self.currentUser = user
        }
    }

    public var isSignedIn: Bool {
        currentUser != nil && currentAccessToken() != nil
    }

    public nonisolated func currentAccessToken() -> String? {
        secrets.get(KeychainKeys.sessionAccessToken)
    }

    public func configureGoogleSDK() {
        #if canImport(GoogleSignIn)
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: AppConfig.googleIOSClientID)
        #endif
    }

    public func handleOpenURL(_ url: URL) -> Bool {
        #if canImport(GoogleSignIn)
        return GIDSignIn.sharedInstance.handle(url)
        #else
        return false
        #endif
    }

    // MARK: - Sign in with Apple

    public func handleAppleAuthorization(
        _ result: Result<ASAuthorization, Error>,
        mergeWatchlist: [String],
        mergeBookmarks: [String],
        mergeFollowedSegments: [String] = []
    ) async -> UserStateDTO? {
        errorMessage = nil
        switch result {
        case .failure(let err):
            if (err as? ASAuthorizationError)?.code != .canceled {
                errorMessage = "Apple 登录未完成：\(err.localizedDescription)"
            }
            return nil
        case .success(let auth):
            guard let cred = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = cred.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                errorMessage = "未能从 Apple 获取有效的身份令牌"
                return nil
            }
            let fullName = [cred.fullName?.givenName, cred.fullName?.familyName]
                .compactMap { $0 }
                .joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return await exchangeToken(
                provider: "apple",
                idToken: idToken,
                nickname: fullName.isEmpty ? nil : fullName,
                mergeWatchlist: mergeWatchlist,
                mergeBookmarks: mergeBookmarks,
                mergeFollowedSegments: mergeFollowedSegments
            )
        }
    }

    // MARK: - Google Sign-In

    public func signInWithGoogle(
        mergeWatchlist: [String],
        mergeBookmarks: [String],
        mergeFollowedSegments: [String] = []
    ) async -> UserStateDTO? {
        errorMessage = nil
        #if canImport(GoogleSignIn)
        guard let presenter = Self.topViewController() else {
            errorMessage = "无法找到当前窗口，请稍后重试"
            return nil
        }
        configureGoogleSDK()
        isBusy = true
        defer { isBusy = false }
        do {
            let result: GIDSignInResult = try await withCheckedThrowingContinuation { continuation in
                GIDSignIn.sharedInstance.signIn(withPresenting: presenter) { signInResult, signInError in
                    if let signInError {
                        continuation.resume(throwing: signInError)
                    } else if let signInResult {
                        continuation.resume(returning: signInResult)
                    } else {
                        continuation.resume(throwing: NSError(
                            domain: "com.wenjinliu.icebrief.auth",
                            code: -1,
                            userInfo: [NSLocalizedDescriptionKey: "未能获取 Google 登录结果"]
                        ))
                    }
                }
            }
            guard let idToken = result.user.idToken?.tokenString else {
                errorMessage = "未能从 Google 获取身份令牌"
                return nil
            }
            return await exchangeToken(
                provider: "google",
                idToken: idToken,
                nickname: result.user.profile?.name,
                mergeWatchlist: mergeWatchlist,
                mergeBookmarks: mergeBookmarks,
                mergeFollowedSegments: mergeFollowedSegments
            )
        } catch {
            if (error as? GIDSignInError)?.code != .canceled {
                errorMessage = "Google 登录未完成：\(error.localizedDescription)"
            }
            return nil
        }
        #else
        errorMessage = "Google 登录模块未链接"
        return nil
        #endif
    }

    // MARK: - Exchange & Persistence

    public func exchangeToken(
        provider: String,
        idToken: String,
        nickname: String?,
        mergeWatchlist: [String],
        mergeBookmarks: [String],
        mergeFollowedSegments: [String] = []
    ) async -> UserStateDTO? {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let resp = try await api.authenticate(
                provider: provider,
                idToken: idToken,
                nickname: nickname,
                mergeWatchlist: mergeWatchlist,
                mergeBookmarks: mergeBookmarks,
                mergeFollowedSegments: mergeFollowedSegments
            )
            persistSession(resp)
            return resp.state
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    public func pushState(
        watchlist: [String],
        bookmarks: [String],
        followedSegments: [String] = [],
        pushRules: PushRulesDTO
    ) async -> Bool {
        guard isSignedIn else { return false }
        let result = try? await api.saveUserState(
            watchlist: watchlist,
            bookmarks: bookmarks,
            followedSegments: followedSegments,
            pushRules: pushRules,
            merge: false
        )
        return result?.ok == true
    }

    public func signOut() {
        clearLocalSession()
        #if canImport(GoogleSignIn)
        GIDSignIn.sharedInstance.signOut()
        #endif
    }

    /// App Store Guideline 5.1.1(v)：一键彻底删除云端账号与用户状态
    public func deleteAccount() async -> Bool {
        guard isSignedIn else { return false }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let resp = try await api.deleteAccount()
            if resp.deleted {
                signOut()
                return true
            }
            errorMessage = "云端账号删除未确认"
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func persistSession(_ resp: AuthSessionResponseDTO) {
        secrets.set(resp.accessToken, for: KeychainKeys.sessionAccessToken)
        secrets.set(resp.refreshToken, for: KeychainKeys.sessionRefreshToken)
        if let data = try? JSONEncoder().encode(resp.user),
           let str = String(data: data, encoding: .utf8) {
            secrets.set(str, for: KeychainKeys.sessionUserJSON)
        }
        currentUser = resp.user
    }

    private func clearLocalSession() {
        secrets.remove(KeychainKeys.sessionAccessToken)
        secrets.remove(KeychainKeys.sessionRefreshToken)
        secrets.remove(KeychainKeys.sessionUserJSON)
        currentUser = nil
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var top = keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
