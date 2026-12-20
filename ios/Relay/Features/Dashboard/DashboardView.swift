import SwiftUI

struct DashboardView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var priorities: String = ""
    @State private var dashboard: String = ""
    @State private var stale = false
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: RelayTheme.spacingL) {
                Text(workspace.name).font(.title2.weight(.semibold))
                if stale { RelayBadge(text: "Données hors ligne") }
                RelayCard {
                    VStack(alignment: .leading, spacing: RelayTheme.spacingS) {
                        RelaySectionHeader(title: "À traiter")
                        Text(priorities.isEmpty ? "Aucune priorité chargée." : priorities)
                            .font(.footnote)
                            .textSelection(.enabled)
                    }
                }
                RelayCard {
                    VStack(alignment: .leading, spacing: RelayTheme.spacingS) {
                        RelaySectionHeader(title: "Dashboard")
                        Text(dashboard.isEmpty ? "Aucun indicateur chargé." : dashboard)
                            .font(.footnote)
                            .textSelection(.enabled)
                    }
                }
                NavigationLink("Recherche") { SearchView(workspace: workspace) }
                NavigationLink("Notifications") { NotificationsView(workspace: workspace) }
            }
            .padding()
        }
        .relayScreen()
        .relayNavigationBar("Dashboard")
        .overlay { if loading { RelayLoadingState() } }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            async let p = deps.api.priorities(workspace: workspace.id)
            async let d = deps.api.dashboard(workspace: workspace.id)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let prioritiesValue = try await p
            let dashboardValue = try await d
            priorities = String(data: try encoder.encode(prioritiesValue), encoding: .utf8) ?? ""
            dashboard = String(data: try encoder.encode(dashboardValue), encoding: .utf8) ?? ""
            deps.cache.save(key: "priorities-\(workspace.id)", workspaceId: workspace.id, data: try encoder.encode(prioritiesValue))
            stale = false
        } catch {
            if let cached = deps.cache.load(key: "priorities-\(workspace.id)") {
                priorities = String(data: cached.0, encoding: .utf8) ?? ""
                stale = true
            } else {
                self.error = error.localizedDescription
            }
        }
        loading = false
    }
}
