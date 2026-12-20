import Foundation

enum RelayConfig {
    static let apiBaseURL = URL(string: "https://relay-eight-topaz.vercel.app")!
    static let supabaseURL = URL(string: "https://duhnmyxpxizxbxlhbtzs.supabase.co")!
    /// Publishable browser key already served by the production web client. Never a service role key.
    static let supabasePublishableKey = "sb_publishable_0ZHThV1CG3Hu8XVKTPdhIw_VrheUYCM"
    static let urlScheme = "relay"
}
