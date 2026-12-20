import SwiftUI
import WebKit

func relayRoleLabel(_ role: String) -> String {
    switch role {
    case "owner": "Propriétaire"
    case "admin": "Administrateur"
    case "member": "Membre"
    case "viewer": "Lecteur"
    default: role
    }
}

func relayIsAdmin(_ role: String) -> Bool {
    role == "owner" || role == "admin"
}

struct AskProfileSettingsPage: View {
    let workspace: Workspace
    var onSwitchWorkspace: () -> Void
    @EnvironmentObject private var auth: AuthService
    @EnvironmentObject private var deps: AppDependencies
    @State private var workspaces: [Workspace] = []
    @State private var error: String?

    var body: some View {
        List {
            Section("Votre compte") {
                LabeledContent("Nom", value: AskAccount.displayName(auth.session, fallback: workspace.name))
                LabeledContent("Email", value: AskAccount.email(auth.session))
                LabeledContent("Rôle", value: relayRoleLabel(workspace.role))
            }
            Section("Vos espaces") {
                if let error { Text(error).foregroundStyle(RelayTheme.danger) }
                ForEach(workspaces) { item in
                    Button {
                        if item.id != workspace.id { onSwitchWorkspace() }
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.name)
                                Text(relayRoleLabel(item.role)).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if item.id == workspace.id { Image(systemName: "checkmark") }
                        }
                    }
                }
            }
            Section {
                Button("Se déconnecter", role: .destructive) {
                    Task { await auth.signOut() }
                }
            }
        }
        .relayNavigationBar("Profil")
        .task {
            do { workspaces = try await deps.api.workspaces().data }
            catch { self.error = error.localizedDescription }
        }
    }
}

struct AskAppearanceSettingsPage: View {
    @AppStorage("relay.appearance") private var appearance = "system"
    @AppStorage("relay.accent") private var accent = "blue"
    @AppStorage("relay.density") private var density = "comfortable"

    private let accents: [(String, String)] = [
        ("blue", "Bleu"), ("cyan", "Cyan"), ("amber", "Ambre"), ("orange", "Orange"),
        ("pink", "Rose"), ("violet", "Violet"), ("green", "Vert"),
    ]

    var body: some View {
        List {
            Section("Thème") {
                choice("Système", value: "system", current: appearance) { appearance = $0 }
                choice("Clair", value: "light", current: appearance) { appearance = $0 }
                choice("Sombre", value: "dark", current: appearance) { appearance = $0 }
            }
            Section("Accent") {
                ForEach(accents, id: \.0) { item in
                    choice(item.1, value: item.0, current: accent) { accent = $0 }
                }
            }
            Section("Densité") {
                choice("Confortable", value: "comfortable", current: density) { density = $0 }
                choice("Compacte", value: "compact", current: density) { density = $0 }
            }
        }
        .relayNavigationBar("Apparence")
    }

    private func choice(_ title: String, value: String, current: String, set: @escaping (String) -> Void) -> some View {
        Button { set(value) } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if current == value { Image(systemName: "checkmark").foregroundStyle(RelayTheme.accent) }
            }
        }
    }
}

struct AskMailSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var connections: [JSONValue] = []
    @State private var domains = ""
    @State private var trackOpens = false
    @State private var trackClicks = false
    @State private var error: String?
    @State private var busy = false
    @State private var trackingReady = false
    @State private var oauth: OAuthLaunch?

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            Section("Création automatique des contacts") {
                ForEach(Array(connections.enumerated()), id: \.offset) { _, row in
                    if row["status"]?.stringValue == "connected" {
                        Toggle(connectionTitle(row), isOn: captureBinding(row))
                            .disabled(busy || workspace.role == "viewer")
                    }
                }
                if connections.allSatisfy({ $0["status"]?.stringValue != "connected" }) {
                    Text("Connectez une boîte mail ou un agenda pour activer la capture.")
                        .foregroundStyle(.secondary)
                }
            }
            if relayIsAdmin(workspace.role) {
                Section("Domaines jamais capturés") {
                    TextField("partenaire.fr, cabinet.fr", text: $domains)
                    Button("Enregistrer les exclusions") { Task { await saveDomains() } }
                        .disabled(busy)
                }
                Section("Suivi des emails de séquences") {
                    Toggle("Ouvertures", isOn: $trackOpens)
                        .onChange(of: trackOpens) { _, value in
                            guard trackingReady else { return }
                            Task { await saveTracking(opens: value, clicks: trackClicks) }
                        }
                    Toggle("Clics", isOn: $trackClicks)
                        .onChange(of: trackClicks) { _, value in
                            guard trackingReady else { return }
                            Task { await saveTracking(opens: trackOpens, clicks: value) }
                        }
                    Text("Le pixel d’ouverture est une estimation. Les robots de sécurité sont ignorés.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Connexions") {
                ForEach(["gmail", "outlook", "google-calendar", "outlook-calendar"], id: \.self) { provider in
                    connectionRow(provider)
                }
            }
        }
        .relayNavigationBar("Emails et calendriers")
        .task { await load() }
        .sheet(item: $oauth) { launch in
            RelayOAuthBrowser(url: launch.url, cookies: launch.cookies) {
                oauth = nil
                Task { await load() }
            }
        }
    }

    private func connectionTitle(_ row: JSONValue) -> String {
        let provider = row["provider"]?.stringValue ?? ""
        let email = row["email"]?.stringValue
        return email.map { "\(provider) · \($0)" } ?? provider
    }

    private func captureBinding(_ row: JSONValue) -> Binding<Bool> {
        Binding(
            get: {
                if case .bool(let value) = row["capture_contacts"] { return value }
                return false
            },
            set: { enabled in
                guard let provider = row["provider"]?.stringValue else { return }
                Task { await setCapture(provider: provider, enabled: enabled) }
            }
        )
    }

    private func connectionRow(_ provider: String) -> some View {
        let row = connections.first { $0["provider"]?.stringValue == provider }
        return HStack {
            VStack(alignment: .leading) {
                Text(provider)
                Text(row?["email"]?.stringValue ?? row?["status"]?.stringValue ?? "Non connecté")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(row?["status"]?.stringValue == "connected" ? "Reconnecter" : "Connecter") {
                Task { await connect(provider) }
            }
        }
    }

    private func load() async {
        error = nil
        do {
            let capture = try await deps.api.json("/api/\(workspace.id)/contact-capture")
            connections = capture["data"]?.arrayValue ?? []
            let list = try await deps.api.workspaces().data
            if let current = list.first(where: { $0.id == workspace.id }) {
                domains = (current.capture_excluded_domains ?? []).joined(separator: ", ")
                trackOpens = current.track_email_opens ?? false
                trackClicks = current.track_email_clicks ?? false
            }
            trackingReady = true
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func setCapture(provider: String, enabled: Bool) async {
        busy = true
        defer { busy = false }
        do {
            _ = try await deps.api.json(
                "/api/\(workspace.id)/contact-capture",
                method: "POST",
                body: ["provider": .string(provider), "enabled": .bool(enabled)]
            )
            await load()
        } catch { self.error = error.localizedDescription }
    }

    private func saveDomains() async {
        busy = true
        defer { busy = false }
        let list = domains.split { ",; ".contains($0) }.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty }
        do {
            _ = try await deps.api.json("/api/workspaces", method: "PATCH", body: [
                "id": .string(workspace.id),
                "values": .object(["capture_excluded_domains": .array(list.map { .string($0) })]),
            ])
            NotificationCenter.default.post(name: .relayWorkspaceUpdated, object: nil)
        } catch { self.error = error.localizedDescription }
    }

    private func saveTracking(opens: Bool, clicks: Bool) async {
        guard relayIsAdmin(workspace.role) else { return }
        do {
            _ = try await deps.api.json("/api/workspaces", method: "PATCH", body: [
                "id": .string(workspace.id),
                "values": .object(["track_email_opens": .bool(opens), "track_email_clicks": .bool(clicks)]),
            ])
        } catch { self.error = error.localizedDescription }
    }

    private func connect(_ provider: String) async {
        do {
            let start = try await deps.api.oauthStart(workspace: workspace.id, provider: provider)
            oauth = OAuthLaunch(url: start.url, cookies: start.cookies)
        } catch { self.error = error.localizedDescription }
    }
}

struct AskMeetingSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var items: [ConnectionItem] = []
    @State private var error: String?
    @State private var oauth: OAuthLaunch?

    private let providers = ["google-meet", "microsoft-teams", "zoom"]

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            ForEach(providers, id: \.self) { provider in
                let item = items.first { $0.provider == provider }
                HStack {
                    VStack(alignment: .leading) {
                        Text(item?.name ?? provider)
                        Text(item?.email ?? item?.status ?? "Non connecté")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(item?.status == "connected" ? "Reconnecter" : "Connecter") {
                        Task { await connect(provider) }
                    }
                }
            }
        }
        .relayNavigationBar("Réunions")
        .task { await load() }
        .sheet(item: $oauth) { launch in
            RelayOAuthBrowser(url: launch.url, cookies: launch.cookies) {
                oauth = nil
                Task { await load() }
            }
        }
    }

    private func load() async {
        do { items = try await deps.api.connections(workspace: workspace.id).data ?? [] }
        catch { self.error = error.localizedDescription }
    }

    private func connect(_ provider: String) async {
        do {
            let start = try await deps.api.oauthStart(workspace: workspace.id, provider: provider)
            oauth = OAuthLaunch(url: start.url, cookies: start.cookies)
        } catch { self.error = error.localizedDescription }
    }
}

struct AskSecuritySettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var auth: AuthService
    @EnvironmentObject private var deps: AppDependencies
    @State private var factors: [(id: String, verified: Bool)] = []
    @State private var enrollment: (id: String, secret: String)?
    @State private var code = ""
    @State private var requireMFA = false
    @State private var error: String?
    @State private var confirmEnable = false
    @State private var busy = false

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            Section("Double authentification") {
                if factors.contains(where: \.verified) {
                    Text("Un facteur TOTP est actif sur ce compte.")
                    Button("Retirer le facteur", role: .destructive) { Task { await removeFactor() } }
                        .disabled(busy)
                } else if let enrollment {
                    Text("Ajoutez ce secret dans votre application d’authentification, puis saisissez le code.")
                        .font(.footnote)
                    Text(enrollment.secret)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                    TextField("Code à 6 chiffres", text: $code)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                    Button("Confirmer") { Task { await confirmEnrollment() } }
                        .disabled(busy || code.trimmingCharacters(in: .whitespaces).count < 6)
                } else {
                    Button("Activer la double authentification") { Task { await startEnrollment() } }
                        .disabled(busy)
                }
            }
            Section("Espace") {
                Toggle("Exiger pour tous les membres", isOn: $requireMFA)
                    .disabled(!relayIsAdmin(workspace.role) || busy)
                    .onChange(of: requireMFA) { old, value in
                        guard old != value else { return }
                        if value { confirmEnable = true }
                        else { Task { await saveRequirement(false) } }
                    }
                if !relayIsAdmin(workspace.role) {
                    Text("Seuls les administrateurs modifient ce réglage.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .relayNavigationBar("Sécurité")
        .task {
            requireMFA = workspace.require_mfa ?? false
            await loadFactors()
        }
        .confirmationDialog(
            "Exiger la double authentification ? Les membres sans second facteur perdront l’accès à l’espace jusqu’à son activation.",
            isPresented: $confirmEnable,
            titleVisibility: .visible
        ) {
            Button("Exiger", role: .destructive) { Task { await saveRequirement(true) } }
            Button("Annuler", role: .cancel) { requireMFA = false }
        }
    }

    private func loadFactors() async {
        do { factors = try await auth.mfaFactors() }
        catch { self.error = error.localizedDescription }
    }

    private func startEnrollment() async {
        busy = true
        defer { busy = false }
        do { enrollment = try await auth.startMFAEnrollment() }
        catch { self.error = error.localizedDescription }
    }

    private func confirmEnrollment() async {
        guard let enrollment else { return }
        busy = true
        defer { busy = false }
        do {
            try await auth.confirmMFAEnrollment(factorId: enrollment.id, code: code)
            self.enrollment = nil
            code = ""
            await loadFactors()
        } catch { self.error = error.localizedDescription }
    }

    private func removeFactor() async {
        guard let factor = factors.first(where: \.verified) else { return }
        busy = true
        defer { busy = false }
        do {
            try await auth.removeMFA(factorId: factor.id)
            await loadFactors()
        } catch { self.error = error.localizedDescription }
    }

    private func saveRequirement(_ value: Bool) async {
        busy = true
        defer { busy = false }
        do {
            _ = try await deps.api.json("/api/workspaces", method: "PATCH", body: [
                "id": .string(workspace.id),
                "values": .object(["require_mfa": .bool(value)]),
            ])
            requireMFA = value
            NotificationCenter.default.post(name: .relayWorkspaceUpdated, object: nil)
        } catch {
            requireMFA = workspace.require_mfa ?? false
            self.error = error.localizedDescription
        }
    }
}

struct AskNotificationsSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var items: [NotificationItem] = []
    @State private var error: String?

    var body: some View {
        Group {
            if let error { RelayErrorState(message: error) { Task { await load() } } }
            else if items.isEmpty { RelayEmptyState(title: "Notifications", detail: "Aucune notification.") }
            else {
                List(items) { item in
                    Button {
                        Task { await markRead(item) }
                    } label: {
                        RelayListRow(
                            title: item.title ?? "Notification",
                            subtitle: item.body,
                            trailing: item.read_at == nil ? "Non lue" : nil
                        )
                    }
                }
            }
        }
        .relayNavigationBar("Notifications")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Tout lire") { Task { await markAll() } }
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do { items = try await deps.api.notifications(workspace: workspace.id).data ?? [] }
        catch { self.error = error.localizedDescription }
    }

    private func markRead(_ item: NotificationItem) async {
        guard item.read_at == nil else { return }
        do {
            _ = try await deps.api.json("/api/\(workspace.id)/notifications", method: "PATCH", body: ["id": .string(item.id)])
            await load()
        } catch { self.error = error.localizedDescription }
    }

    private func markAll() async {
        do {
            _ = try await deps.api.json("/api/\(workspace.id)/notifications", method: "PATCH", body: ["all": .bool(true)])
            await load()
        } catch { self.error = error.localizedDescription }
    }
}

struct AskAssistantSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var usage: JSONValue?
    @State private var error: String?

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            Section("Ask Relay") {
                LabeledContent("État", value: configuredLabel)
                LabeledContent("Modèle", value: usage?["model"]?.stringValue ?? "—")
                Text("Ask Relay recherche uniquement les sources auxquelles votre compte a accès. Une réponse ne modifie rien sans confirmation.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .relayNavigationBar("Ask Relay")
        .task { await load() }
    }

    private var configuredLabel: String {
        if case .bool(let value) = usage?["configured"] { return value ? "Disponible" : "Configuration requise" }
        return "—"
    }

    private func load() async {
        do { usage = try await deps.api.json("/api/\(workspace.id)/assistant/usage") }
        catch { self.error = error.localizedDescription }
    }
}

struct AskGeneralSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var name = ""
    @State private var timezone = ""
    @State private var currency = ""
    @State private var locale = "fr"
    @State private var error: String?
    @State private var saved = false
    @State private var busy = false

    var body: some View {
        Form {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            if saved { Text("Informations enregistrées.").foregroundStyle(.secondary) }
            TextField("Nom de l’espace", text: $name)
            TextField("Fuseau horaire", text: $timezone)
            TextField("Devise", text: $currency)
                .textInputAutocapitalization(.characters)
            Picker("Langue", selection: $locale) {
                Text("Français").tag("fr")
                Text("English").tag("en")
            }
            if relayIsAdmin(workspace.role) {
                Button("Enregistrer") { Task { await save() } }
                    .disabled(busy)
            } else {
                Text("Un administrateur peut modifier les informations de cet espace.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .disabled(!relayIsAdmin(workspace.role))
        .relayNavigationBar("Général")
        .onAppear {
            name = workspace.name
            timezone = workspace.timezone ?? ""
            currency = workspace.currency ?? ""
            locale = workspace.locale ?? "fr"
        }
    }

    private func save() async {
        busy = true
        defer { busy = false }
        saved = false
        error = nil
        do {
            _ = try await deps.api.json("/api/workspaces", method: "PATCH", body: [
                "id": .string(workspace.id),
                "values": .object([
                    "name": .string(name.trimmingCharacters(in: .whitespacesAndNewlines)),
                    "timezone": .string(timezone.trimmingCharacters(in: .whitespacesAndNewlines)),
                    "currency": .string(currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()),
                    "locale": .string(locale),
                ]),
            ])
            saved = true
            NotificationCenter.default.post(name: .relayWorkspaceUpdated, object: nil)
        } catch { self.error = error.localizedDescription }
    }
}

struct AskTeamSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var members: [JSONValue] = []
    @State private var invitations: [JSONValue] = []
    @State private var email = ""
    @State private var role = "member"
    @State private var inviteURL: String?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            if !relayIsAdmin(workspace.role) {
                Text("La liste des membres est réservée aux administrateurs.")
                    .foregroundStyle(.secondary)
            }
            Section("Membres") {
                ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                    VStack(alignment: .leading) {
                        Text(member["display_name"]?.stringValue ?? "Membre")
                        Text(relayRoleLabel(member["role"]?.stringValue ?? ""))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if relayIsAdmin(workspace.role) {
                Section("Invitations") {
                    ForEach(Array(invitations.enumerated()), id: \.offset) { _, invite in
                        Text(invite["email"]?.stringValue ?? "Invitation")
                    }
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    Picker("Rôle", selection: $role) {
                        Text("Administrateur").tag("admin")
                        Text("Membre").tag("member")
                        Text("Lecteur").tag("viewer")
                    }
                    Button("Inviter") { Task { await invite() } }
                        .disabled(busy || email.trimmingCharacters(in: .whitespaces).isEmpty)
                    if let inviteURL {
                        Text(inviteURL).font(.footnote.monospaced()).textSelection(.enabled)
                        Text("Ce lien n’est affiché qu’ici. Partagez-le uniquement avec la personne invitée.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .relayNavigationBar("Membres et accès")
        .task { await load() }
    }

    private func load() async {
        guard relayIsAdmin(workspace.role) else { return }
        do {
            members = try await deps.api.json("/api/\(workspace.id)/team", query: [URLQueryItem(name: "kind", value: "members")])["data"]?.arrayValue ?? []
            invitations = try await deps.api.json("/api/\(workspace.id)/team", query: [URLQueryItem(name: "kind", value: "invitations")])["data"]?.arrayValue ?? []
        } catch { self.error = error.localizedDescription }
    }

    private func invite() async {
        busy = true
        defer { busy = false }
        inviteURL = nil
        do {
            let response = try await deps.api.json("/api/\(workspace.id)/team", method: "POST", body: [
                "email": .string(email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()),
                "role": .string(role),
            ])
            inviteURL = response["invitation_url"]?.stringValue
            email = ""
            await load()
        } catch { self.error = error.localizedDescription }
    }
}

struct AskDataSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var objects: [ObjectDefinition] = []
    @State private var attributes: [AttributeDefinition] = []
    @State private var error: String?
    @State private var objectName = ""
    @State private var objectSlug = ""
    @State private var fieldName = ""
    @State private var fieldKey = ""
    @State private var fieldObject = ""
    @State private var busy = false

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            ForEach(objects) { object in
                Section(object.name) {
                    Text(object.slug).font(.footnote).foregroundStyle(.secondary)
                    ForEach(attributes.filter { $0.object_id == object.id }) { attribute in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(attribute.name)
                                Text(attribute.type + (attribute.archived == true ? " · archivé" : ""))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if relayIsAdmin(workspace.role) {
                                Button(attribute.archived == true ? "Réactiver" : "Archiver") {
                                    Task { await archive(attribute) }
                                }
                                .disabled(busy)
                            }
                        }
                    }
                }
            }
            if relayIsAdmin(workspace.role) {
                Section("Nouvel objet") {
                    TextField("Nom", text: $objectName)
                    TextField("Identifiant", text: $objectSlug)
                        .textInputAutocapitalization(.never)
                    Button("Créer l’objet") { Task { await createObject() } }
                        .disabled(busy)
                }
                Section("Nouveau champ") {
                    Picker("Objet", selection: $fieldObject) {
                        ForEach(objects) { object in Text(object.name).tag(object.id) }
                    }
                    TextField("Nom affiché", text: $fieldName)
                    TextField("Identifiant", text: $fieldKey)
                        .textInputAutocapitalization(.never)
                    Button("Ajouter le champ") { Task { await createField() } }
                        .disabled(busy || fieldObject.isEmpty)
                }
            }
        }
        .relayNavigationBar("Objets et champs")
        .task { await load() }
    }

    private func load() async {
        do {
            objects = try await deps.api.list(workspace: workspace.id, resource: "objects", size: 100).data
            attributes = try await deps.api.list(workspace: workspace.id, resource: "attributes", size: 100).data
            if fieldObject.isEmpty { fieldObject = objects.first?.id ?? "" }
        } catch { self.error = error.localizedDescription }
    }

    private func archive(_ attribute: AttributeDefinition) async {
        busy = true
        defer { busy = false }
        do {
            _ = try await deps.api.patch(
                workspace: workspace.id,
                resource: "attributes",
                id: attribute.id,
                version: nil,
                values: ["archived": .bool(!(attribute.archived ?? false))]
            )
            await load()
        } catch { self.error = error.localizedDescription }
    }

    private func createObject() async {
        busy = true
        defer { busy = false }
        do {
            _ = try await deps.api.create(workspace: workspace.id, resource: "objects", body: [
                "name": .string(objectName.trimmingCharacters(in: .whitespacesAndNewlines)),
                "slug": .string(objectSlug.trimmingCharacters(in: .whitespacesAndNewlines)),
            ])
            objectName = ""
            objectSlug = ""
            await load()
        } catch { self.error = error.localizedDescription }
    }

    private func createField() async {
        busy = true
        defer { busy = false }
        do {
            _ = try await deps.api.create(workspace: workspace.id, resource: "attributes", body: [
                "object_id": .string(fieldObject),
                "name": .string(fieldName.trimmingCharacters(in: .whitespacesAndNewlines)),
                "key": .string(fieldKey.trimmingCharacters(in: .whitespacesAndNewlines)),
                "type": .string("text"),
            ])
            fieldName = ""
            fieldKey = ""
            await load()
        } catch { self.error = error.localizedDescription }
    }
}

struct AskUsageSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var payload: JSONValue?
    @State private var error: String?

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            Section("Budget") {
                LabeledContent("Tokens utilisés", value: number(payload?["data"]?["month"]?["tokens_actual"]))
                LabeledContent("Tokens réservés", value: number(payload?["data"]?["month"]?["tokens_reserved"]))
                LabeledContent("Limite mensuelle", value: number(payload?["data"]?["settings"]?["monthly_token_limit"]))
                LabeledContent("Analyses par jour", value: number(payload?["data"]?["settings"]?["daily_runs"]))
                Text("Les réservations restent distinctes des tokens comptabilisés. Cet historique personnel n’est pas le total de l’espace.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Vos dernières analyses") {
                let runs = payload?["data"]?["runs"]?.arrayValue ?? []
                if runs.isEmpty { Text("Vos analyses apparaîtront ici.").foregroundStyle(.secondary) }
                ForEach(Array(runs.enumerated()), id: \.offset) { _, run in
                    VStack(alignment: .leading) {
                        Text(run["status"]?.stringValue ?? "Analyse")
                        Text(run["started_at"]?.stringValue ?? "")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .relayNavigationBar("Utilisation")
        .task { await load() }
        .refreshable { await load() }
    }

    private func number(_ value: JSONValue?) -> String {
        if case .number(let amount) = value {
            return amount.rounded() == amount ? String(Int(amount)) : String(amount)
        }
        return value?.stringValue ?? "—"
    }

    private func load() async {
        do { payload = try await deps.api.json("/api/\(workspace.id)/assistant/usage") }
        catch {
            payload = nil
            self.error = error.localizedDescription
        }
    }
}

struct AskBillingSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var payload: JSONValue?
    @State private var error: String?
    @State private var checkoutURL: URL?

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            if !relayIsAdmin(workspace.role) {
                Text("La facturation est visible par un administrateur.")
                    .foregroundStyle(.secondary)
            } else if let payload {
                Section(workspace.name) {
                    LabeledContent("Offre", value: payload["subscription"]?["plan"]?.stringValue ?? "Aucune")
                    LabeledContent("Statut", value: payload["subscription"]?["status"]?.stringValue ?? "—")
                    LabeledContent("Places facturables", value: payload["billable_seats"]?.stringValue ?? "—")
                    if case .bool(false) = payload["configured"] {
                        Text("La facturation n’est pas configurée sur ce serveur.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Offres") {
                    ForEach(Array((payload["plans"]?.arrayValue ?? []).enumerated()), id: \.offset) { _, plan in
                        Button(plan["id"]?.stringValue ?? "Offre") {
                            Task { await checkout(plan["id"]?.stringValue) }
                        }
                        .disabled(!isAvailable(plan))
                    }
                }
                if payload["subscription"]?["has_customer"]?.stringValue == "true" || bool(payload["subscription"]?["has_customer"]) {
                    Button("Ouvrir le portail de facturation") { Task { await portal() } }
                }
            }
        }
        .relayNavigationBar("Facturation")
        .task { await load() }
        .sheet(item: Binding(
            get: { checkoutURL.map { IdentifiedURL(url: $0) } },
            set: { checkoutURL = $0?.url }
        )) { item in
            SafariLink(url: item.url)
        }
    }

    private func bool(_ value: JSONValue?) -> Bool {
        if case .bool(let flag) = value { return flag }
        return false
    }

    private func isAvailable(_ plan: JSONValue) -> Bool {
        if case .bool(let flag) = plan["available"] { return flag }
        return false
    }

    private func load() async {
        guard relayIsAdmin(workspace.role) else { return }
        do { payload = try await deps.api.json("/api/\(workspace.id)/billing") }
        catch { self.error = error.localizedDescription }
    }

    private func checkout(_ plan: String?) async {
        guard let plan else { return }
        do {
            let response = try await deps.api.json("/api/\(workspace.id)/billing", method: "POST", body: [
                "action": .string("checkout"),
                "plan": .string(plan),
            ])
            checkoutURL = response["url"]?.stringValue.flatMap(URL.init(string:))
        } catch { self.error = error.localizedDescription }
    }

    private func portal() async {
        do {
            let response = try await deps.api.json("/api/\(workspace.id)/billing", method: "POST", body: ["action": .string("portal")])
            checkoutURL = response["url"]?.stringValue.flatMap(URL.init(string:))
        } catch { self.error = error.localizedDescription }
    }
}

struct AskIntegrationsSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var items: [ConnectionItem] = []
    @State private var error: String?
    @State private var oauth: OAuthLaunch?

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            ForEach(items) { item in
                HStack {
                    VStack(alignment: .leading) {
                        Text(item.name ?? item.provider)
                        Text(item.email ?? item.status ?? "Non connecté")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(item.status == "connected" ? "Reconnecter" : "Connecter") {
                        Task { await connect(item.provider) }
                    }
                }
            }
        }
        .relayNavigationBar("Intégrations")
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $oauth) { launch in
            RelayOAuthBrowser(url: launch.url, cookies: launch.cookies) {
                oauth = nil
                Task { await load() }
            }
        }
    }

    private func load() async {
        do { items = try await deps.api.connections(workspace: workspace.id).data ?? [] }
        catch { self.error = error.localizedDescription }
    }

    private func connect(_ provider: String) async {
        do {
            let start = try await deps.api.oauthStart(workspace: workspace.id, provider: provider)
            oauth = OAuthLaunch(url: start.url, cookies: start.cookies)
        } catch { self.error = error.localizedDescription }
    }
}

struct AskDeveloperSettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var keys: [JSONValue] = []
    @State private var zapier: [JSONValue] = []
    @State private var mcp: JSONValue?
    @State private var name = ""
    @State private var secret: String?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            if !relayIsAdmin(workspace.role) {
                Text("Les clés développeur sont réservées aux administrateurs.")
                    .foregroundStyle(.secondary)
            }
            Section("Clés API") {
                ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(key["name"]?.stringValue ?? "Clé")
                            Text(key["prefix"]?.stringValue ?? "")
                                .font(.footnote.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if key["revoked_at"]?.stringValue == nil {
                            Button("Révoquer", role: .destructive) { Task { await revoke(key["id"]?.stringValue) } }
                        }
                    }
                }
                TextField("Nom de la clé", text: $name)
                Button("Créer une clé de lecture") { Task { await createKey() } }
                    .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty)
                if let secret {
                    Text(secret).font(.footnote.monospaced()).textSelection(.enabled)
                    Text("Copiez cette clé maintenant. Elle ne sera plus affichée.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Zapier") {
                ForEach(Array(zapier.enumerated()), id: \.offset) { _, key in
                    Text((key["name"]?.stringValue ?? "Zapier") + " · " + (key["suffix"]?.stringValue ?? ""))
                }
            }
            Section("MCP") {
                let connections = mcp?["data"]?["connections"]?.arrayValue ?? []
                if connections.isEmpty { Text("Aucune connexion MCP.").foregroundStyle(.secondary) }
                ForEach(Array(connections.enumerated()), id: \.offset) { _, connection in
                    Text(connection["name"]?.stringValue ?? "Connexion")
                }
                let commands = mcp?["data"]?["commands"]?.arrayValue ?? []
                ForEach(Array(commands.enumerated()), id: \.offset) { _, command in
                    if command["status"]?.stringValue == "pending" {
                        HStack {
                            Text(command["action"]?.stringValue ?? "Action")
                            Spacer()
                            Button("Approuver") { Task { await mcpAction("approve", id: command["id"]?.stringValue) } }
                            Button("Refuser", role: .destructive) { Task { await mcpAction("reject", id: command["id"]?.stringValue) } }
                        }
                    }
                }
            }
        }
        .relayNavigationBar("Développeurs")
        .task { await load() }
    }

    private func load() async {
        do {
            mcp = try await deps.api.json("/api/\(workspace.id)/mcp")
            guard relayIsAdmin(workspace.role) else { return }
            keys = try await deps.api.json("/api/\(workspace.id)/api-keys")["data"]?.arrayValue ?? []
            zapier = try await deps.api.json("/api/\(workspace.id)/zapier")["data"]?.arrayValue ?? []
        } catch { self.error = error.localizedDescription }
    }

    private func createKey() async {
        busy = true
        defer { busy = false }
        secret = nil
        do {
            let response = try await deps.api.json("/api/\(workspace.id)/api-keys", method: "POST", body: [
                "name": .string(name.trimmingCharacters(in: .whitespacesAndNewlines)),
                "scopes": .array([.string("records:read"), .string("tasks:read"), .string("notes:read")]),
                "expires_in_days": .number(90),
            ])
            secret = response["secret"]?.stringValue
            name = ""
            await load()
        } catch { self.error = error.localizedDescription }
    }

    private func revoke(_ id: String?) async {
        guard let id else { return }
        do {
            _ = try await deps.api.json("/api/\(workspace.id)/api-keys", method: "DELETE", query: [URLQueryItem(name: "id", value: id)])
            await load()
        } catch { self.error = error.localizedDescription }
    }

    private func mcpAction(_ operation: String, id: String?) async {
        guard let id else { return }
        do {
            _ = try await deps.api.json(
                "/api/\(workspace.id)/mcp",
                method: "POST",
                body: ["operation": .string(operation), "id": .string(id)],
                origin: true
            )
            await load()
        } catch { self.error = error.localizedDescription }
    }
}

struct AskActivitySettingsPage: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var rows: [JSONValue] = []
    @State private var error: String?

    var body: some View {
        List {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            if rows.isEmpty && error == nil {
                Text("Les opérations enregistrées dans cet espace apparaîtront ici.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(alignment: .leading) {
                    Text(row["entity"]?.stringValue ?? "Activité")
                    Text(row["action"]?.stringValue ?? "")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(row["created_at"]?.stringValue ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .relayNavigationBar("Historique")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            rows = try await deps.api.json(
                "/api/\(workspace.id)/audit_events",
                query: [URLQueryItem(name: "page", value: "0"), URLQueryItem(name: "size", value: "50")]
            )["data"]?.arrayValue ?? []
        } catch { self.error = error.localizedDescription }
    }
}

private struct OAuthLaunch: Identifiable {
    var id: String { url.absoluteString }
    var url: URL
    var cookies: [HTTPCookie]
}

private struct IdentifiedURL: Identifiable {
    var url: URL
    var id: String { url.absoluteString }
}

private struct SafariLink: View {
    let url: URL
    var body: some View {
        RelayOAuthBrowser(url: url, cookies: []) {}
    }
}

private struct RelayOAuthBrowser: View {
    let url: URL
    let cookies: [HTTPCookie]
    var onClose: () -> Void

    var body: some View {
        NavigationStack {
            RelayWebView(url: url, cookies: cookies)
                .ignoresSafeArea(edges: .bottom)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fermer", action: onClose)
                    }
                }
        }
    }
}

private struct RelayWebView: UIViewRepresentable {
    let url: URL
    let cookies: [HTTPCookie]

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        let store = view.configuration.websiteDataStore.httpCookieStore
        for cookie in cookies {
            store.setCookie(cookie)
        }
        view.load(URLRequest(url: url))
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
