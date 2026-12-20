import SwiftUI

struct ResourceListView: View {
    let workspace: Workspace
    let destination: RelayDestination
    @EnvironmentObject private var deps: AppDependencies
    @State private var rows: [ResourceRow] = []
    @State private var error: String?
    @State private var loading = true
    @State private var creating = false
    @State private var draft = ""

    var body: some View {
        Group {
            if loading { RelayLoadingState() }
            else if let error { RelayErrorState(message: error) { Task { await load() } } }
            else if rows.isEmpty { RelayEmptyState(title: destination.title, detail: "Aucun élément pour le moment.") }
            else {
                List(rows) { row in
                    NavigationLink {
                        ResourceDetailView(workspace: workspace, destination: destination, row: row)
                    } label: {
                        RelayListRow(title: row.headline, subtitle: row.status ?? row.record?.display_name, trailing: row.due_date)
                    }
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .relayNavigationBar(destination.title)
        .toolbar {
            if destination.resource != nil && destination != .documents && destination != .portals {
                ToolbarItem(placement: .topBarTrailing) { Button("Créer") { creating = true } }
            }
        }
        .sheet(isPresented: $creating) {
            NavigationStack {
                Form {
                    RelayTextField(title: destination == .notes ? "Contenu" : "Titre", text: $draft)
                    RelayButton(title: "Enregistrer", action: create)
                }
                .relayNavigationBar("Nouveau")
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        guard let resource = destination.resource else {
            loading = false
            return
        }
        do {
            let page: PageResponse<ResourceRow> = try await deps.api.list(workspace: workspace.id, resource: resource)
            rows = page.data
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private func create() {
        guard let resource = destination.resource else { return }
        Task {
            do {
                var body: [String: JSONValue] = [:]
                switch destination {
                case .notes:
                    body["content"] = .string(draft)
                case .tasks, .commitments, .conflicts, .lists, .meetings:
                    body["title"] = .string(draft)
                    if destination == .conflicts { body["field"] = .string("display_name") }
                default:
                    body["title"] = .string(draft)
                }
                _ = try await deps.api.create(workspace: workspace.id, resource: resource, body: body)
                creating = false
                draft = ""
                await load()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct ResourceDetailView: View {
    let workspace: Workspace
    let destination: RelayDestination
    let row: ResourceRow
    @EnvironmentObject private var deps: AppDependencies
    @State private var evidence = ""
    @State private var message = ""

    var body: some View {
        Form {
            Text(row.headline).font(.headline)
            if let status = row.status { RelayBadge(text: status) }
            if let quote = row.source_quote { Text(quote) }
            if let content = row.content { Text(content) }
            if destination == .commitments {
                RelayTextField(title: "Preuve", text: $evidence)
                RelayButton(title: "Marquer terminé") {
                    Task { await completeCommitment() }
                }
            }
            if destination == .tasks, row.status != "done" {
                RelayButton(title: "Marquer terminée") {
                    Task { await completeTask() }
                }
            }
            if !message.isEmpty { Text(message).font(.footnote) }
        }
        .relayNavigationBar(destination.title)
        .onAppear { evidence = row.evidence ?? "" }
    }

    private func completeTask() async {
        do {
            _ = try await deps.api.patch(
                workspace: workspace.id,
                resource: "tasks",
                id: row.id,
                version: row.version,
                values: ["status": .string("done")]
            )
            message = "Tâche mise à jour."
        } catch {
            message = error.localizedDescription
        }
    }

    private func completeCommitment() async {
        do {
            _ = try await deps.api.patch(
                workspace: workspace.id,
                resource: "commitments",
                id: row.id,
                version: row.version,
                values: ["status": .string("done"), "evidence": .string(evidence)]
            )
            message = "Engagement mis à jour."
        } catch {
            message = error.localizedDescription
        }
    }
}
