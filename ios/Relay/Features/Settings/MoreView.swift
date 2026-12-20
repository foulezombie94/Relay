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
                NavigationLink {
                    NotificationsView(workspace: workspace)
                } label: {
                    Label("Notifications", systemImage: "bell")
                }
                NavigationLink {
                    PipelineBoardView(workspace: workspace)
                } label: {
                    Label("Pipelines", systemImage: "rectangle.split.3x1")
                }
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
            AskSettingsFromMore(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace)
        case .priorities:
            PrioritiesView(workspace: workspace)
        case .reports:
            ReportsView(workspace: workspace)
        case .skills:
            SkillsView(workspace: workspace)
        case .trash:
            TrashView(workspace: workspace)
        case .quality:
            QualityView(workspace: workspace)
        case .integrations:
            IntegrationsView(workspace: workspace)
        case .portals:
            PortalsView(workspace: workspace)
        case .workflows:
            WorkflowsView(workspace: workspace)
        case .documents:
            ResourceListView(workspace: workspace, destination: .documents)
        default:
            ResourceListView(workspace: workspace, destination: destination)
        }
    }
}

private struct AskSettingsFromMore: View {
    let workspace: Workspace
    var onSwitchWorkspace: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AskSettingsSheet(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace) {
            dismiss()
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
            NavigationLink("Équipe") { TeamView(workspace: workspace) }
            Text("L’équipe s’affiche pour les administrateurs. Les autres réglages restent synchronisés avec Relay Web.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .relayNavigationBar("Paramètres")
    }
}
