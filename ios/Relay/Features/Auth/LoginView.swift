import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.colorScheme) private var scheme
    @State private var email = ""
    @State private var password = ""
    @State private var resetMode = false
    @State private var revealPassword = false
    @State private var busy = false
    @State private var message = ""
    @State private var error = ""
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header
                form
                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 32)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollBounceBehavior(.basedOnSize)
        .relayScreen()
        .accessibilityIdentifier("login-screen")
        .onAppear { focus = .email }
    }

    private var header: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(RelayTheme.accent)
                    .frame(width: 72, height: 72)
                Text("R")
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(red: 0xF3 / 255, green: 0xF9 / 255, blue: 0xFD / 255))
            }
            .accessibilityHidden(true)
            Text("Relay")
                .font(.largeTitle.weight(.semibold))
            Text(resetMode ? "Retrouver votre accès" : "Heureux de vous retrouver")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text(resetMode
                 ? "Recevez un lien pour choisir un nouveau mot de passe."
                 : "Connectez-vous à votre espace de travail.")
                .font(.subheadline)
                .foregroundStyle(RelayTheme.muted(scheme))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 0) {
                emailRow
                if !resetMode {
                    Divider().padding(.leading, 16)
                    passwordRow
                }
            }
            .background(RelayTheme.surface(scheme))
            .clipShape(RoundedRectangle(cornerRadius: RelayTheme.radiusCard, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: RelayTheme.radiusCard, style: .continuous)
                    .stroke(RelayTheme.border(scheme), lineWidth: 1)
            )

            if !error.isEmpty {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(RelayTheme.danger)
                    .accessibilityIdentifier("login-error")
            }
            if !message.isEmpty {
                Label(message, systemImage: "checkmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(RelayTheme.accent)
            }

            Button(action: submit) {
                HStack(spacing: 8) {
                    if busy { ProgressView().tint(.white) }
                    Text(busy ? "Un instant…" : (resetMode ? "Envoyer le lien" : "Se connecter"))
                        .font(.body.weight(.semibold))
                }
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(Color(red: 0xF3 / 255, green: 0xF9 / 255, blue: 0xFD / 255))
                .background(canSubmit ? RelayTheme.accent : RelayTheme.accent.opacity(0.38))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .disabled(!canSubmit || busy)
            .accessibilityIdentifier("login-submit")
        }
    }

    private var emailRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "envelope")
                .foregroundStyle(RelayTheme.muted(scheme))
                .frame(width: 22)
            TextField("Email professionnel", text: $email)
                .keyboardType(.emailAddress)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(resetMode ? .send : .next)
                .focused($focus, equals: .email)
                .onSubmit {
                    if resetMode { submit() } else { focus = .password }
                }
                .accessibilityLabel("Email")
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
    }

    private var passwordRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock")
                .foregroundStyle(RelayTheme.muted(scheme))
                .frame(width: 22)
            Group {
                if revealPassword {
                    TextField("Mot de passe", text: $password)
                } else {
                    SecureField("Mot de passe", text: $password)
                }
            }
            .textContentType(.password)
            .submitLabel(.go)
            .focused($focus, equals: .password)
            .onSubmit(submit)
            .accessibilityLabel("Mot de passe")
            Button {
                revealPassword.toggle()
            } label: {
                Image(systemName: revealPassword ? "eye.slash" : "eye")
                    .foregroundStyle(RelayTheme.muted(scheme))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(revealPassword ? "Masquer le mot de passe" : "Afficher le mot de passe")
        }
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .frame(minHeight: 52)
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Button(resetMode ? "Retour à la connexion" : "Mot de passe oublié") {
                resetMode.toggle()
                error = ""
                message = ""
                focus = .email
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(RelayTheme.accent)
            .disabled(busy)
        }
        .frame(maxWidth: .infinity)
    }

    private var canSubmit: Bool {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if resetMode { return address.contains("@") }
        return address.contains("@") && !password.isEmpty
    }

    private static func authMessage(_ error: Error) -> String {
        let text = error.localizedDescription.lowercased()
        if text.contains("invalid login") || text.contains("invalid credentials") {
            return "Email ou mot de passe incorrect."
        }
        if text.contains("email not confirmed") {
            return "Confirmez votre adresse email avant de vous connecter."
        }
        if text.contains("rate limit") || text.contains("too many") {
            return "Trop de tentatives. Patientez puis réessayez."
        }
        if text.contains("network") || text.contains("offline") || text.contains("timed out") {
            return "Connexion interrompue. Vérifiez votre connexion puis réessayez."
        }
        return "Impossible de terminer cette action. Vérifiez les informations puis réessayez."
    }

    private func submit() {
        guard canSubmit, !busy else { return }
        busy = true
        error = ""
        message = ""
        focus = nil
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
                self.error = Self.authMessage(error)
            }
        }
    }
}

struct MFAView: View {
    @EnvironmentObject private var auth: AuthService
    @Environment(\.colorScheme) private var scheme
    @State private var code = ""
    @State private var busy = false
    @State private var error = ""
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(RelayTheme.accent)
                        .frame(width: 72, height: 72)
                        .background(RelayTheme.accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    Text("Double authentification")
                        .font(.title2.weight(.semibold))
                    Text("Saisissez le code à 6 chiffres de votre application d’authentification.")
                        .font(.subheadline)
                        .foregroundStyle(RelayTheme.muted(scheme))
                        .multilineTextAlignment(.center)
                }
                TextField("000000", text: $code)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .tracking(8)
                    .focused($focused)
                    .padding(.vertical, 16)
                    .background(RelayTheme.surface(scheme))
                    .clipShape(RoundedRectangle(cornerRadius: RelayTheme.radiusCard, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: RelayTheme.radiusCard, style: .continuous)
                            .stroke(RelayTheme.border(scheme), lineWidth: 1)
                    )
                    .onChange(of: code) { _, value in
                        code = String(value.filter(\.isNumber).prefix(6))
                    }
                    .accessibilityLabel("Code")
                if !error.isEmpty {
                    Text(error).font(.footnote).foregroundStyle(RelayTheme.danger)
                }
                Button(action: confirm) {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(.white) }
                        Text(busy ? "Un instant…" : "Confirmer")
                            .font(.body.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(Color(red: 0xF3 / 255, green: 0xF9 / 255, blue: 0xFD / 255))
                    .background(code.count == 6 ? RelayTheme.accent : RelayTheme.accent.opacity(0.38))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(code.count != 6 || busy)
                Button("Se déconnecter") {
                    Task { await auth.signOut() }
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(RelayTheme.accent)
            }
            .padding(.horizontal, 24)
            .padding(.top, 48)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .relayScreen()
        .onAppear { focused = true }
    }

    private func confirm() {
        guard code.count == 6, !busy else { return }
        busy = true
        error = ""
        Task {
            defer { busy = false }
            do { try await auth.verifyMFA(code: code) }
            catch { self.error = "Code incorrect. Réessayez." }
        }
    }
}
