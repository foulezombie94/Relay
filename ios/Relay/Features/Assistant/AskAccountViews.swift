import SwiftUI
import Supabase

enum AskAccount {
    static func email(_ session: Session?) -> String {
        session?.user.email ?? ""
    }

    static func displayName(_ session: Session?, fallback: String) -> String {
        let metadata = session?.user.userMetadata ?? [:]
        for key in ["full_name", "name", "display_name"] {
            if let value = metadata[key]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                return value
            }
        }
        let email = email(session)
        if let local = email.split(separator: "@").first, !local.isEmpty {
            return String(local)
        }
        return fallback
    }

    static func initial(_ session: Session?, fallback: String) -> String {
        String(displayName(session, fallback: fallback).prefix(1)).uppercased()
    }
}

struct AskAccountPopup: View {
    let initial: String
    let name: String
    let email: String
    var onSettings: () -> Void
    var onAddAccount: () -> Void
    var onSignOut: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 18)
                Text(initial)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(RelayTheme.accent)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(email)
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.62))
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)

            Divider()
                .overlay(Color.white.opacity(0.12))
                .padding(.horizontal, 18)

            popupRow("Paramètres", icon: "gearshape", action: onSettings)
            popupRow("Ajouter un compte", icon: "person.badge.plus", action: onAddAccount)

            Button(action: onSignOut) {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.body)
                        .frame(width: 22)
                    Text("Se déconnecter")
                        .font(.body)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.red.opacity(0.8))
                }
                .foregroundStyle(Color(red: 1, green: 0.27, blue: 0.23))
                .padding(.horizontal, 18)
                .padding(.vertical, 15)
            }
            .accessibilityLabel("Se déconnecter")
        }
        .buttonStyle(.plain)
        .frame(width: 307)
        .modifier(AskLiquidGlassPopup())
        .accessibilityIdentifier("ask-account-popup")
    }

    private func popupRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.body)
                    .frame(width: 22)
                Text(title)
                    .font(.body)
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct AskProfileAvatarButton: View {
    let initial: String
    var action: () -> Void
    private let blue = Color(red: 35 / 255, green: 85 / 255, blue: 150 / 255)

    var body: some View {
        Button(action: action) {
            Text(initial)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(blue, in: Circle())
                .padding(2.5)
                .modifier(AskLiquidGlassAvatarRim())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Compte")
    }
}

private struct AskLiquidGlassAvatarRim: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(Color.black.opacity(0.35)).interactive(), in: Circle())
        } else {
            content
                .background(Circle().fill(Color.white.opacity(0.14)))
                .overlay {
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.5), Color.white.opacity(0.12)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                }
        }
    }
}

private struct AskLiquidGlassPopup: ViewModifier {
    private let shape = RoundedRectangle(cornerRadius: 40, style: .continuous)

    func body(content: Content) -> some View {
        content
            .background {
                shape
                    .fill(.ultraThickMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay {
                        shape.fill(Color.black.opacity(0.25))
                    }
            }
            .overlay {
                shape.stroke(Color.white.opacity(0.13), lineWidth: 1)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(0.3), radius: 25, y: 10)
    }
}

private enum AskSettingsPage: String, Hashable, Identifiable {
    case profile, appearance, mail, meetings, security, notifications, assistant
    case general, team, data, usage, billing, integrations, developers, activity

    var id: String { rawValue }
}

private struct AskSettingsItem: Identifiable {
    var id: String { title }
    var title: String
    var icon: String
    var value: String?
    var page: AskSettingsPage
}

struct AskSettingsSheet: View {
    let workspace: Workspace
    var onSwitchWorkspace: () -> Void
    var onClose: () -> Void
    @EnvironmentObject private var auth: AuthService
    @AppStorage("relay.appearance") private var appearance = "system"
    @State private var query = ""
    @State private var path: [AskSettingsPage] = []

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                        .background(Color.black)
                    ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            profileCard
                        }
                        ForEach(visibleSections, id: \.title) { section in
                            settingsSection(section.title, items: section.items)
                        }
                        if matches("Changer d’espace") {
                            actionCard("Changer d’espace", icon: "rectangle.2.swap", destructive: false) {
                                onClose()
                                onSwitchWorkspace()
                            }
                        }
                        if matches("Se déconnecter") {
                            actionCard("Se déconnecter", icon: "rectangle.portrait.and.arrow.right", destructive: true) {
                                Task { await auth.signOut() }
                            }
                        }
                        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(versionLabel)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.35))
                                .frame(maxWidth: .infinity)
                                .padding(.top, 8)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    searchBar
                        .background(
                            LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                                .padding(.top, -18)
                                .ignoresSafeArea()
                        )
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AskSettingsPage.self) { page in
                destination(page)
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("ask-settings")
    }

    private var header: some View {
        ZStack {
            Text("Paramètres")
                .font(.headline)
                .foregroundStyle(.white)
            HStack {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.1))
                        .clipShape(Circle())
                }
                .accessibilityLabel("Fermer")
                Spacer()
            }
        }
        .padding(.top, 8)
    }

    private var profileCard: some View {
        Button { path.append(.profile) } label: {
            HStack(spacing: 14) {
                Text(AskAccount.initial(auth.session, fallback: workspace.name))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(RelayTheme.accent)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(AskAccount.displayName(auth.session, fallback: workspace.name))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                    Text(AskAccount.email(auth.session))
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.55))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.35))
            }
            .padding(16)
            .background(Color(white: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .accessibilityLabel("Compte")
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.white.opacity(0.45))
            TextField("Paramètres de recherche", text: $query)
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(Color(white: 0.16))
        .clipShape(Capsule())
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private var visibleSections: [(title: String, items: [AskSettingsItem])] {
        sections.compactMap { section in
            let items = section.items.filter { matches($0.title) }
            return items.isEmpty ? nil : (section.title, items)
        }
    }

    private var sections: [(title: String, items: [AskSettingsItem])] {
        [
            ("Personnel", [
                .init(title: "Profil", icon: "person", value: nil, page: .profile),
                .init(title: "Apparence", icon: "circle.lefthalf.filled", value: appearanceLabel, page: .appearance),
                .init(title: "Emails et calendriers", icon: "envelope", value: nil, page: .mail),
                .init(title: "Intelligence des réunions", icon: "video", value: nil, page: .meetings),
                .init(title: "Sécurité", icon: "lock.shield", value: nil, page: .security),
                .init(title: "Notifications", icon: "bell", value: nil, page: .notifications),
                .init(title: "Ask Relay", icon: "sparkles", value: nil, page: .assistant),
            ]),
            ("Espace de travail", [
                .init(title: "Général", icon: "building.2", value: workspace.name, page: .general),
                .init(title: "Membres et accès", icon: "person.2", value: nil, page: .team),
                .init(title: "Objets et champs", icon: "cylinder", value: nil, page: .data),
                .init(title: "Utilisation Ask Relay", icon: "gauge", value: nil, page: .usage),
                .init(title: "Facturation", icon: "creditcard", value: nil, page: .billing),
                .init(title: "Intégrations", icon: "link", value: nil, page: .integrations),
                .init(title: "Développeurs", icon: "chevron.left.forwardslash.chevron.right", value: nil, page: .developers),
                .init(title: "Historique d’activité", icon: "clock", value: nil, page: .activity),
            ]),
        ]
    }

    private func settingsSection(_ title: String, items: [AskSettingsItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !title.isEmpty {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.45))
                    .padding(.horizontal, 4)
            }
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Button { path.append(item.page) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.icon)
                                .font(.body)
                                .frame(width: 22)
                            Text(item.title)
                                .font(.body)
                            Spacer()
                            if let value = item.value {
                                Text(value)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.white.opacity(0.45))
                                    .lineLimit(1)
                            }
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.28))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }
                    if index < items.count - 1 {
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 1)
                            .padding(.leading, 50)
                    }
                }
            }
            .background(Color(white: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func actionCard(_ title: String, icon: String, destructive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .frame(width: 22)
                Text(title)
                Spacer()
            }
            .font(.body)
            .foregroundStyle(destructive ? Color(red: 1, green: 0.27, blue: 0.23) : .white)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color(white: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private func destination(_ page: AskSettingsPage) -> some View {
        switch page {
        case .profile:
            AskProfileSettingsPage(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace)
        case .appearance:
            AskAppearanceSettingsPage()
        case .mail:
            AskMailSettingsPage(workspace: workspace)
        case .meetings:
            AskMeetingSettingsPage(workspace: workspace)
        case .security:
            AskSecuritySettingsPage(workspace: workspace)
        case .notifications:
            AskNotificationsSettingsPage(workspace: workspace)
        case .assistant:
            AskAssistantSettingsPage(workspace: workspace)
        case .general:
            AskGeneralSettingsPage(workspace: workspace)
        case .team:
            AskTeamSettingsPage(workspace: workspace)
        case .data:
            AskDataSettingsPage(workspace: workspace)
        case .usage:
            AskUsageSettingsPage(workspace: workspace)
        case .billing:
            AskBillingSettingsPage(workspace: workspace)
        case .integrations:
            AskIntegrationsSettingsPage(workspace: workspace)
        case .developers:
            AskDeveloperSettingsPage(workspace: workspace)
        case .activity:
            AskActivitySettingsPage(workspace: workspace)
        }
    }

    private var accountPage: some View {
        List {
            LabeledContent("Nom", value: AskAccount.displayName(auth.session, fallback: workspace.name))
            LabeledContent("Email", value: AskAccount.email(auth.session))
            LabeledContent("Espace", value: workspace.name)
            LabeledContent("Rôle", value: workspace.role)
        }
        .relayNavigationBar("Compte")
    }

    private var appearancePage: some View {
        List {
            appearanceRow("Système", value: "system")
            appearanceRow("Clair", value: "light")
            appearanceRow("Sombre", value: "dark")
        }
        .relayNavigationBar("Apparence")
    }

    private func appearanceRow(_ title: String, value: String) -> some View {
        Button {
            appearance = value
        } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if appearance == value {
                    Image(systemName: "checkmark").foregroundStyle(RelayTheme.accent)
                }
            }
        }
    }

    private var appearanceLabel: String {
        switch appearance {
        case "light": "Clair"
        case "dark": "Sombre"
        default: "Système"
        }
    }

    private var versionLabel: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "VERSION \(version) (\(build))"
    }

    private func matches(_ title: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        return title.localizedCaseInsensitiveContains(needle)
    }
}
