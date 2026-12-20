import SwiftUI

struct SearchView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var query = ""
    @State private var resultText = ""
    @State private var error: String?
    @State private var task: Task<Void, Never>?

    var body: some View {
        VStack {
            RelaySearchField(text: $query)
                .padding()
                .onChange(of: query) { _, value in
                    task?.cancel()
                    task = Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        guard !Task.isCancelled else { return }
                        await search(value)
                    }
                }
            if let error { Text(error).foregroundStyle(RelayTheme.danger).padding() }
            ScrollView {
                Text(resultText.isEmpty ? "Saisissez au moins 2 caractères." : resultText)
                    .font(.footnote)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .textSelection(.enabled)
            }
        }
        .relayScreen()
        .relayNavigationBar("Recherche")
    }

    private func search(_ value: String) async {
        let term = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term.count >= 2 else { resultText = ""; return }
        do {
            let response = try await deps.api.search(workspace: workspace.id, q: term)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            resultText = String(data: try encoder.encode(response), encoding: .utf8) ?? ""
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct NotificationsView: View {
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
                    RelayListRow(title: item.title ?? "Notification", subtitle: item.body, trailing: item.read_at == nil ? "Non lue" : nil)
                }
            }
        }
        .relayNavigationBar("Notifications")
        .task { await load() }
    }

    private func load() async {
        do {
            items = try await deps.api.notifications(workspace: workspace.id).data ?? []
        } catch {
            self.error = error.localizedDescription
        }
    }
}
