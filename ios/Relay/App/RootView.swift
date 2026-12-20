import SwiftUI

struct RootView: View {
    @EnvironmentObject private var deps: AppDependencies
    @EnvironmentObject private var auth: AuthService
    @State private var workspaces: [Workspace] = []
    @State private var blocked: [Workspace] = []
    @State private var selected: Workspace?
    @State private var loading = true
    @State private var error: String?
    @AppStorage("relay.appearance") private var appearance = "system"

    var body: some View {
        Group {
            if loading {
                RelayLoadingState(label: "Ouverture de Relay")
            } else if auth.session == nil {
                LoginView()
            } else if auth.mfaRequired {
                MFAView()
            } else if let selected {
                MainTabView(workspace: selected) {
                    self.selected = nil
                }
            } else if let error {
                RelayErrorState(message: error) { Task { await bootstrap() } }
            } else {
                WorkspacePickerView(workspaces: workspaces, blocked: blocked) { selected = $0 }
            }
        }
        .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
        .task { await bootstrap() }
        .onChange(of: auth.session?.accessToken) { _, _ in
            Task { await bootstrap() }
        }
        .onChange(of: auth.mfaRequired) { _, _ in
            Task { await bootstrap() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .relayWorkspaceUpdated)) { _ in
            Task { await refreshSelectedWorkspace() }
        }
    }

    private func bootstrap() async {
        loading = true
        error = nil
        await auth.restore()
        guard auth.isSignedIn else {
            loading = false
            return
        }
        do {
            let list = try await deps.api.workspaces()
            workspaces = list.data
            blocked = list.mfa_blocked ?? []
            if selected == nil, workspaces.count == 1 { selected = workspaces.first }
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private func refreshSelectedWorkspace() async {
        guard auth.isSignedIn, let current = selected else { return }
        guard let list = try? await deps.api.workspaces() else { return }
        workspaces = list.data
        blocked = list.mfa_blocked ?? []
        if let updated = list.data.first(where: { $0.id == current.id }) {
            selected = updated
        }
    }
}
