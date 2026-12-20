import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var auth: AuthService
    @State private var email = ""
    @State private var password = ""
    @State private var resetMode = false
    @State private var busy = false
    @State private var message = ""
    @State private var error = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: RelayTheme.spacingL) {
                Text("Relay").font(.largeTitle.weight(.semibold))
                Text("Votre contexte, vos prochaines actions")
                    .foregroundStyle(.secondary)
                RelayCard {
                    VStack(alignment: .leading, spacing: RelayTheme.spacingM) {
                        RelayTextField(title: "Email", text: $email, keyboard: .emailAddress)
                        if !resetMode {
                            RelayTextField(title: "Mot de passe", text: $password, isSecure: true)
                        }
                        if !error.isEmpty { Text(error).foregroundStyle(RelayTheme.danger).font(.footnote) }
                        if !message.isEmpty { Text(message).font(.footnote) }
                        RelayButton(title: resetMode ? "Envoyer le lien" : "Se connecter", busy: busy, action: submit)
                            .accessibilityIdentifier("login-submit")
                        Button(resetMode ? "Retour à la connexion" : "Mot de passe oublié") {
                            resetMode.toggle()
                            error = ""
                            message = ""
                        }
                        .font(.footnote)
                    }
                }
            }
            .padding(RelayTheme.spacingXL)
        }
        .relayScreen()
        .accessibilityIdentifier("login-screen")
    }

    private func submit() {
        busy = true
        error = ""
        message = ""
        Task {
            defer { busy = false }
            do {
                if resetMode {
                    try await auth.resetPassword(email: email)
                    message = "Si ce compte existe, un lien de récupération a été envoyé."
                } else {
                    try await auth.signIn(email: email, password: password)
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct MFAView: View {
    @EnvironmentObject private var auth: AuthService
    @State private var code = ""
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: RelayTheme.spacingL) {
            Text("Double authentification").font(.title2.weight(.semibold))
            Text("Saisissez le code de votre application d’authentification.")
                .foregroundStyle(.secondary)
            RelayTextField(title: "Code", text: $code, keyboard: .numberPad)
            if !error.isEmpty { Text(error).foregroundStyle(RelayTheme.danger) }
            RelayButton(title: "Confirmer", busy: busy) {
                busy = true
                Task {
                    defer { busy = false }
                    do { try await auth.verifyMFA(code: code) }
                    catch { self.error = error.localizedDescription }
                }
            }
            RelayButton(title: "Se déconnecter", kind: .ghost) {
                Task { await auth.signOut() }
            }
        }
        .padding(RelayTheme.spacingXL)
        .relayScreen()
    }
}
