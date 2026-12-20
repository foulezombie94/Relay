import Foundation

@MainActor
final class AppDependencies: ObservableObject {
    let auth: AuthService
    let cache: RelayCache
    let api: RelayAPIClient

    init() {
        let auth = AuthService()
        self.auth = auth
        self.cache = RelayCache()
        self.api = RelayAPIClient(tokenProvider: {
            try await auth.refreshIfNeeded()
        })
    }
}
