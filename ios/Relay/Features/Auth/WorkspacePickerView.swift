import SwiftUI

struct WorkspacePickerView: View {
    let workspaces: [Workspace]
    let blocked: [Workspace]
    let onSelect: (Workspace) -> Void
    @EnvironmentObject private var auth: AuthService

    var body: some View {
        NavigationStack {
            List {
                if workspaces.isEmpty {
                    RelayEmptyState(title: "Aucun espace", detail: "Aucun espace de travail n’est accessible avec ce compte.")
                }
                ForEach(workspaces) { workspace in
                    Button {
                        onSelect(workspace)
                    } label: {
                        RelayListRow(title: workspace.name, subtitle: workspace.role, trailing: workspace.currency)
                    }
                }
                if !blocked.isEmpty {
                    Section("Double authentification requise") {
                        ForEach(blocked) { workspace in
                            RelayListRow(title: workspace.name, subtitle: "Activez la 2FA pour ouvrir cet espace")
                        }
                    }
                }
            }
            .relayNavigationBar("Espaces")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Déconnexion") { Task { await auth.signOut() } }
                }
            }
        }
        .accessibilityIdentifier("workspace-picker")
    }
}
