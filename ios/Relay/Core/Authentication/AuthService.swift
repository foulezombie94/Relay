import Foundation
import Supabase

@MainActor
final class AuthService: ObservableObject {
    @Published private(set) var session: Session?
    @Published private(set) var mfaRequired = false
    @Published var lastError: String?

    let client: SupabaseClient

    init(client: SupabaseClient = SupabaseClient(
        supabaseURL: RelayConfig.supabaseURL,
        supabaseKey: RelayConfig.supabasePublishableKey
    )) {
        self.client = client
    }

    var accessToken: String? { session?.accessToken }
    var isSignedIn: Bool { session != nil && !mfaRequired }

    func restore() async {
        do {
            session = try await client.auth.session
            try await refreshMFAState()
        } catch {
            session = nil
            mfaRequired = false
        }
    }

    func signIn(email: String, password: String) async throws {
        lastError = nil
        session = try await client.auth.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
        try await refreshMFAState()
    }

    func verifyMFA(code: String) async throws {
        let factors = try await client.auth.mfa.listFactors()
        guard let factor = factors.totp.first else {
            throw RelayAPIError.message("Aucun facteur TOTP n’est configuré.", 400)
        }
        let challenge = try await client.auth.mfa.challenge(params: .init(factorId: factor.id))
        session = try await client.auth.mfa.verify(
            params: .init(factorId: factor.id, challengeId: challenge.id, code: code)
        )
        try await refreshMFAState()
    }

    func mfaFactors() async throws -> [(id: String, verified: Bool)] {
        let factors = try await client.auth.mfa.listFactors()
        return factors.totp.map { ($0.id, $0.status == .verified) }
    }

    func startMFAEnrollment() async throws -> (id: String, secret: String) {
        let response = try await client.auth.mfa.enroll(params: .totp(issuer: "Relay", friendlyName: "Relay iPhone"))
        guard let secret = response.totp?.secret, !secret.isEmpty else {
            throw RelayAPIError.message("Le secret de double authentification est indisponible.", 500)
        }
        return (response.id, secret)
    }

    func confirmMFAEnrollment(factorId: String, code: String) async throws {
        let challenge = try await client.auth.mfa.challenge(params: .init(factorId: factorId))
        session = try await client.auth.mfa.verify(
            params: .init(factorId: factorId, challengeId: challenge.id, code: code.trimmingCharacters(in: .whitespacesAndNewlines))
        )
        try await refreshMFAState()
    }

    func removeMFA(factorId: String) async throws {
        try await client.auth.mfa.unenroll(params: .init(factorId: factorId))
        try await refreshMFAState()
    }

    func resetPassword(email: String) async throws {
        try await client.auth.resetPasswordForEmail(email.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func signOut() async {
        try? await client.auth.signOut()
        session = nil
        mfaRequired = false
    }

    func refreshIfNeeded() async throws -> String {
        let current = try await client.auth.session
        session = current
        return current.accessToken
    }

    private func refreshMFAState() async throws {
        let assurance = try await client.auth.mfa.getAuthenticatorAssuranceLevel()
        mfaRequired = assurance.nextLevel == "aal2" && assurance.currentLevel != "aal2"
    }
}
