import SwiftData
import SwiftUI
import UIKit
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

final class IceBriefAppDelegate: NSObject, UIApplicationDelegate {
    var onReceiveDeviceToken: ((Data) -> Void)?

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        onReceiveDeviceToken?(deviceToken)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        // 模拟器或未签发推送描述文件时静默忽略
    }
}

@main
struct IceBriefApp: App {
    @UIApplicationDelegateAdaptor(IceBriefAppDelegate.self) private var appDelegate
    private let modelContainer: ModelContainer

    init() {
        self.modelContainer = IceBriefPersistence.makeContainer(inMemory: false)
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(appDelegate: appDelegate)
                .preferredColorScheme(.light)
                .onOpenURL { url in
                    #if canImport(GoogleSignIn)
                    _ = GIDSignIn.sharedInstance.handle(url)
                    #endif
                }
        }
        .modelContainer(modelContainer)
    }
}
