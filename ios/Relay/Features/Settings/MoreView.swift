import SwiftUI

struct MoreView: View {
    let workspace: Workspace
    var onSwitchWorkspace: () -> Void
    @EnvironmentObject private var auth: AuthService

    private let destinations: [RelayDestination] = [
        .priorities, .notes, .commitments, .handovers, .conflicts, .meetings,
        .communications, .sequences, .documents, .quality, .skills, .trash,
        .workflows, .playbooks, .reports, .portals, .integrations, .search, .settings,
    ]

    var body: some View {
        List {
            Section(workspace.name) {
                Text("Rôle : \(workspace.role)")
            }
            Section("Relay") {
                ForEach(destinations) { destination in
                    NavigationLink {
                        destinationView(destination)
                    } label: {
                        Label(destination.title, systemImage: destination.systemImage)
                    }
                }
            }
            Section {
                Button("Changer d’espace", action: onSwitchWorkspace)
                Button("Déconnexion", role: .destructive) {
                    Task { await auth.signOut() }
                }
                .accessibilityIdentifier("logout-button")
            }
        }
        .relayNavigationBar("Plus")
    }

    @ViewBuilder
    private func destinationView(_ destination: RelayDestination) -> some View {
        switch destination {
        case .search:
            SearchView(workspace: workspace)
        case .settings:
            SettingsView(workspace: workspace)
        case .reports:
            DashboardView(workspace: workspace)
        case .documents:
            ResourceListView(workspace: workspace, destination: .documents)
        case .quality, .skills, .trash, .integrations, .portals:
            ResourceFallbackView(workspace: workspace, destination: destination)
        default:
            ResourceListView(workspace: workspace, destination: destination)
        }
    }
}

struct SettingsView: View {
    let workspace: Workspace
    @EnvironmentObject private var auth: AuthService
    var body: some View {
        Form {
            LabeledContent("Espace", value: workspace.name)
            LabeledContent("Rôle", value: workspace.role)
            LabeledContent("Compte", value: auth.session?.user.email ?? "—")
            LabeledContent("Devise", value: workspace.currency ?? "—")
            LabeledContent("Fuseau", value: workspace.timezone ?? "—")
            Text("Les réglages avancés d’équipe, de facturation et d’apparence restent synchronisés avec Relay Web.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .relayNavigationBar("Paramètres")
    }
}

struct ResourceFallbackView: View {
    let workspace: Workspace
    let destination: RelayDestination
    @EnvironmentObject private var deps: AppDependencies
    @State private var rows: [ResourceRow] = []
    @State private var error: String?

    var body: some View {
        Group {
            if let error { RelayErrorState(message: error) { Task { await load() } } }
            else if rows.isEmpty { RelayEmptyState(title: destination.title, detail: "Aucun élément visible pour ce compte.") }
            else {
                List(rows) { row in
                    RelayListRow(title: row.headline, subtitle: row.status, trailing: row.due_date)
                }
            }
        }
        .relayNavigationBar(destination.title)
        .task { await load() }
    }

    private func load() async {
        let resource: String? = {
            switch destination {
            case .integrations: return "integrations"
            case .portals: return "portals"
            case .trash: return "records"
            default: return destination.resource
            }
        }()
        guard let resource else {
            error = "Cette section n’a pas encore de liste mobile."
            return
        }
        do {
            let page: PageResponse<ResourceRow> = try await deps.api.list(
                workspace: workspace.id,
                resource: resource,
                query: destination == .trash ? ["archived": "true"] : [:]
            )
            rows = page.data
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct BackendJSONView: View {
    let workspace: Workspace
    let destination: RelayDestination
    @EnvironmentObject private var deps: AppDependencies
    @State private var text = ""
    @State private var error: String?

    var body: some View {
        ScrollView {
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            Text(text.isEmpty ? "Chargement…" : text)
                .font(.footnote)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .relayNavigationBar(destination.title)
        .task { await load() }
    }

    private func load() async {
        do {
            switch destination {
            case .reports:
                let value = try await deps.api.dashboard(workspace: workspace.id)
                text = pretty(value)
            case .documents:
                let page: PageResponse<ResourceRow> = try await deps.api.list(workspace: workspace.id, resource: "documents")
                text = pretty(page)
            default:
                if let resource = destination.resource {
                    let page: PageResponse<ResourceRow> = try await deps.api.list(workspace: workspace.id, resource: resource)
                    text = pretty(page)
                } else {
                    text = "Cette section s’appuie sur les routes Relay existantes. Les données seront affichées dès que le contrat de liste est disponible pour \(destination.title)."
                }
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func pretty<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? String(data: encoder.encode(value), encoding: .utf8)) ?? ""
    }
}
