import SwiftUI

struct CRMHubView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var objects: [ObjectDefinition] = []

    var body: some View {
        List {
            Section("CRM") {
                NavigationLink { RecordListView(workspace: workspace, slug: "people", title: "Personnes") } label: {
                    Label("Personnes", systemImage: "person.2")
                }
                NavigationLink { RecordListView(workspace: workspace, slug: "companies", title: "Entreprises") } label: {
                    Label("Entreprises", systemImage: "building.2")
                }
                NavigationLink { RecordListView(workspace: workspace, slug: "deals", title: "Opportunités") } label: {
                    Label("Opportunités", systemImage: "square.stack.3d.up")
                }
                NavigationLink { ResourceListView(workspace: workspace, destination: .lists) } label: {
                    Label("Listes", systemImage: "list.bullet")
                }
                NavigationLink { PipelineBoardView(workspace: workspace) } label: {
                    Label("Pipelines", systemImage: "rectangle.split.3x1")
                }
            }
            if !objects.filter({ $0.standard != true }).isEmpty {
                Section("Objets") {
                    ForEach(objects.filter { $0.standard != true }) { object in
                        NavigationLink(object.name) {
                            RecordListView(workspace: workspace, slug: object.slug, title: object.name)
                        }
                    }
                }
            }
        }
        .relayNavigationBar("CRM")
        .task { await loadObjects() }
        .accessibilityIdentifier("crm-hub")
    }

    private func loadObjects() async {
        if let page: PageResponse<ObjectDefinition> = try? await deps.api.list(workspace: workspace.id, resource: "objects") {
            objects = page.data
        }
    }
}

struct RecordListView: View {
    let workspace: Workspace
    let slug: String
    let title: String
    @EnvironmentObject private var deps: AppDependencies
    @State private var records: [CrmRecord] = []
    @State private var objects: [ObjectDefinition] = []
    @State private var query = ""
    @State private var error: String?
    @State private var loading = true
    @State private var stale = false
    @State private var creating = false

    var body: some View {
        VStack {
            RelaySearchField(text: $query, placeholder: "Filtrer \(title.lowercased())")
                .padding(.horizontal)
            if stale { RelayBadge(text: "Cache local") }
            if let error { RelayErrorState(message: error) { Task { await load() } } }
            else if loading { RelayLoadingState() }
            else if filtered.isEmpty { RelayEmptyState(title: "Aucun enregistrement", detail: "Les fiches de cet objet apparaîtront ici.") }
            else {
                List(filtered) { record in
                    NavigationLink {
                        RecordDetailView(workspace: workspace, record: record)
                    } label: {
                        RelayListRow(title: record.display_name, subtitle: record.email ?? record.domain ?? record.stage, trailing: record.stage)
                    }
                }
                .listStyle(.plain)
            }
        }
        .relayScreen()
        .relayNavigationBar(title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Créer") { creating = true }
            }
        }
        .sheet(isPresented: $creating) {
            CreateRecordView(workspace: workspace, slug: slug, objects: objects) {
                creating = false
                Task { await load() }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .accessibilityIdentifier("record-list-\(slug)")
    }

    private var filtered: [CrmRecord] {
        guard !query.isEmpty else { return records }
        return records.filter { $0.display_name.localizedCaseInsensitiveContains(query) || ($0.email ?? "").localizedCaseInsensitiveContains(query) }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            let objectPage: PageResponse<ObjectDefinition> = try await deps.api.list(workspace: workspace.id, resource: "objects", size: 100)
            objects = objectPage.data
            guard let object = objects.first(where: { $0.slug == slug }) else {
                throw RelayAPIError.message("Objet \(slug) introuvable.", 404)
            }
            let page: PageResponse<CrmRecord> = try await deps.api.list(
                workspace: workspace.id,
                resource: "records",
                query: ["object_id": object.id]
            )
            records = page.data
            if let data = try? JSONEncoder().encode(page) {
                deps.cache.save(key: "records-\(workspace.id)-\(slug)", workspaceId: workspace.id, data: data)
            }
            stale = false
        } catch {
            if let cached = deps.cache.load(key: "records-\(workspace.id)-\(slug)"),
               let page = try? JSONDecoder().decode(PageResponse<CrmRecord>.self, from: cached.0) {
                records = page.data
                stale = true
            } else {
                self.error = error.localizedDescription
            }
        }
        loading = false
    }
}

struct CreateRecordView: View {
    let workspace: Workspace
    let slug: String
    let objects: [ObjectDefinition]
    var onDone: () -> Void
    @EnvironmentObject private var deps: AppDependencies
    @State private var name = ""
    @State private var email = ""
    @State private var error = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                RelayTextField(title: "Nom", text: $name)
                if slug == "people" { RelayTextField(title: "Email", text: $email, keyboard: .emailAddress) }
                if !error.isEmpty { Text(error).foregroundStyle(RelayTheme.danger) }
                RelayButton(title: "Enregistrer", busy: busy, action: save)
            }
            .relayNavigationBar("Nouvelle fiche")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler", action: onDone) } }
        }
    }

    private func save() {
        guard let object = objects.first(where: { $0.slug == slug }) else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                var body: [String: JSONValue] = [
                    "object_id": .string(object.id),
                    "display_name": .string(name),
                ]
                if !email.isEmpty { body["email"] = .string(email) }
                _ = try await deps.api.create(workspace: workspace.id, resource: "records", body: body)
                onDone()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
