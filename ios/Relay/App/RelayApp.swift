import SwiftUI
import SwiftData

@main
struct RelayApp: App {
    @StateObject private var dependencies = AppDependencies()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(dependencies)
                .environmentObject(dependencies.auth)
                .modelContainer(dependencies.cache.container)
                .onOpenURL { url in
                    NotificationCenter.default.post(name: .relayDeepLink, object: url)
                }
        }
    }
}

extension Notification.Name {
    static let relayDeepLink = Notification.Name("relayDeepLink")
    static let relaySelectTab = Notification.Name("relaySelectTab")
    static let relayTabBarHidden = Notification.Name("relayTabBarHidden")
    static let relayWorkspaceUpdated = Notification.Name("relayWorkspaceUpdated")
}
