import SwiftUI

struct MainTabView: View {
    let workspace: Workspace
    var onSwitchWorkspace: () -> Void
    @State private var tab: Tab = .home

    enum Tab: Hashable { case home, crm, tasks, assistant, more }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { DashboardView(workspace: workspace) }
                .tabItem { Label("Accueil", systemImage: "square.grid.2x2") }
                .tag(Tab.home)
            NavigationStack { CRMHubView(workspace: workspace) }
                .tabItem { Label("CRM", systemImage: "person.2") }
                .tag(Tab.crm)
            NavigationStack { ResourceListView(workspace: workspace, destination: .tasks) }
                .tabItem { Label("Tâches", systemImage: "checkmark.square") }
                .tag(Tab.tasks)
            NavigationStack { AssistantView(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace) }
                .tabItem { Label("Ask Relay", systemImage: "sparkles") }
                .tag(Tab.assistant)
            NavigationStack { MoreView(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace) }
                .tabItem { Label("Plus", systemImage: "ellipsis") }
                .tag(Tab.more)
        }
        .tint(RelayTheme.accent)
        .accessibilityIdentifier("main-tabs")
        .onReceive(NotificationCenter.default.publisher(for: .relaySelectTab)) { note in
            switch note.object as? String {
            case "home": tab = .home
            case "crm": tab = .crm
            case "tasks": tab = .tasks
            case "assistant": tab = .assistant
            case "more": tab = .more
            default: break
            }
        }
    }
}
