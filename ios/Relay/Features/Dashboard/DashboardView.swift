import SwiftUI

struct DashboardView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var tasks: [ResourceRow] = []
    @State private var commitments: [ResourceRow] = []
    @State private var stale = false
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        List {
            if stale { RelayBadge(text: "Données hors ligne") }
            if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            Section("À traiter") {
                if tasks.isEmpty && commitments.isEmpty {
                    Text("Aucune tâche ni engagement ouvert.")
                        .foregroundStyle(.secondary)
                }
                ForEach(tasks.prefix(8)) { task in
                    NavigationLink {
                        ResourceDetailView(workspace: workspace, destination: .tasks, row: task)
                    } label: {
                        RelayListRow(title: task.headline, subtitle: "Tâche", trailing: task.status)
                    }
                }
                ForEach(commitments.prefix(8)) { item in
                    NavigationLink {
                        ResourceDetailView(workspace: workspace, destination: .commitments, row: item)
                    } label: {
                        RelayListRow(title: item.headline, subtitle: "Engagement", trailing: item.status)
                    }
                }
            }
            Section {
                NavigationLink("À traiter") { PrioritiesView(workspace: workspace) }
                NavigationLink("Rapports") { ReportsView(workspace: workspace) }
                NavigationLink("Recherche") { SearchView(workspace: workspace) }
                NavigationLink("Notifications") { NotificationsView(workspace: workspace) }
            }
        }
        .relayNavigationBar("Dashboard")
        .overlay { if loading { RelayLoadingState() } }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            async let taskPage: PageResponse<ResourceRow> = deps.api.list(workspace: workspace.id, resource: "tasks")
            async let commitmentPage: PageResponse<ResourceRow> = deps.api.list(workspace: workspace.id, resource: "commitments")
            tasks = try await taskPage.data.filter { $0.status != "done" && $0.status != "cancelled" }
            commitments = try await commitmentPage.data.filter { $0.status != "done" && $0.status != "cancelled" }
            stale = false
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }
}
