import SwiftUI

struct MainTabView: View {
    let workspace: Workspace
    var onSwitchWorkspace: () -> Void
    @State private var tab: Tab = .home
    @State private var assistantHidesBar = false
    @Environment(\.colorScheme) private var scheme

    enum Tab: Hashable, CaseIterable {
        case home, crm, tasks, assistant, more

        var title: String {
            switch self {
            case .home: "Accueil"
            case .crm: "CRM"
            case .tasks: "Tâches"
            case .assistant: "Ask Relay"
            case .more: "Plus"
            }
        }

        var icon: String {
            switch self {
            case .home: "square.grid.2x2"
            case .crm: "person.2"
            case .tasks: "checkmark.square"
            case .assistant: "bubble.left.and.bubble.right"
            case .more: "ellipsis"
            }
        }

        var selectedIcon: String {
            switch self {
            case .home: "square.grid.2x2.fill"
            case .crm: "person.2.fill"
            case .tasks: "checkmark.square.fill"
            case .assistant: "bubble.left.and.bubble.right.fill"
            case .more: "ellipsis"
            }
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            tabRoot(Tab.home) { DashboardView(workspace: workspace) }
            tabRoot(Tab.crm) { CRMHubView(workspace: workspace) }
            tabRoot(Tab.tasks) { ResourceListView(workspace: workspace, destination: .tasks) }
            tabRoot(Tab.assistant) { AssistantView(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace) }
            tabRoot(Tab.more) { MoreView(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace) }
        }
        .toolbar(.hidden, for: .tabBar)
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
        .onReceive(NotificationCenter.default.publisher(for: .relayTabBarHidden)) { note in
            assistantHidesBar = (note.object as? Bool) ?? false
        }
    }

    private func tabRoot<Content: View>(_ item: Tab, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .safeAreaPadding(.bottom, item == .assistant && assistantHidesBar ? 0 : 36)
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !(item == .assistant && assistantHidesBar) {
                claudeTabBar(for: item)
            }
        }
        .tag(item)
    }

    private func claudeTabBar(for host: Tab) -> some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { item in
                Button {
                    tab = item
                } label: {
                    Image(systemName: tab == item ? item.selectedIcon : item.icon)
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(RelayTheme.ink(scheme))
                        .frame(width: 58, height: 36)
                        .background {
                            if tab == item {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(RelayTheme.ink(scheme).opacity(scheme == .dark ? 0.16 : 0.08))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(barBackground(for: host).ignoresSafeArea(edges: .bottom))
    }

    private func barBackground(for item: Tab) -> Color {
        switch item {
        case .assistant: RelayTheme.surface(scheme)
        case .crm: RelayTheme.surfaceSoft(scheme)
        case .home, .tasks, .more: Color(.systemGroupedBackground)
        }
    }
}
