import SwiftUI

struct RecordDetailView: View {
    let workspace: Workspace
    let record: CrmRecord
    @EnvironmentObject private var deps: AppDependencies
    @State private var contextSections: [(String, [String])] = []
    @State private var attributes: [AttributeDefinition] = []
    @State private var error: String?
    @State private var editing = false
    @State private var name: String

    init(workspace: Workspace, record: CrmRecord) {
        self.workspace = workspace
        self.record = record
        _name = State(initialValue: record.display_name)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: RelayTheme.spacingL) {
                RelayCard {
                    VStack(alignment: .leading, spacing: RelayTheme.spacingS) {
                        Text(record.display_name).font(.title3.weight(.semibold))
                        if let email = record.email { Text(email) }
                        if let stage = record.stage { RelayBadge(text: stage) }
                        if let amount = record.amount?.stringValue {
                            Text("\(amount) \(record.currency ?? "")")
                        }
                    }
                }
                if !attributes.isEmpty {
                    RelayCard {
                        VStack(alignment: .leading, spacing: RelayTheme.spacingS) {
                            RelaySectionHeader(title: "Attributs")
                            ForEach(attributes.filter { $0.archived != true }) { attribute in
                                HStack {
                                    Text(attribute.name)
                                    Spacer()
                                    Text(record.attributes?[attribute.key]?.stringValue ?? "—")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                RelayCard {
                    VStack(alignment: .leading, spacing: RelayTheme.spacingS) {
                        RelaySectionHeader(title: "Contexte client")
                        if contextSections.isEmpty {
                            Text("Chargement du contexte…").foregroundStyle(.secondary)
                        } else {
                            ForEach(contextSections, id: \.0) { section in
                                Text(section.0).font(.subheadline.weight(.semibold))
                                ForEach(section.1, id: \.self) { line in
                                    Text(line).font(.footnote)
                                }
                            }
                        }
                    }
                }
                if let error { Text(error).foregroundStyle(RelayTheme.danger) }
            }
            .padding()
        }
        .relayScreen()
        .relayNavigationBar(record.display_name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button("Modifier") { editing = true } }
        }
        .sheet(isPresented: $editing) {
            NavigationStack {
                Form {
                    RelayTextField(title: "Nom", text: $name)
                    RelayButton(title: "Enregistrer") {
                        Task { await save() }
                    }
                }
                .relayNavigationBar("Modifier")
            }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            let page: PageResponse<AttributeDefinition> = try await deps.api.list(
                workspace: workspace.id,
                resource: "attributes",
                size: 100,
                query: ["object_id": record.object_id]
            )
            attributes = page.data
            let context = try await deps.api.context(workspace: workspace.id, recordId: record.id)
            contextSections = Self.sections(from: context)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private static func sections(from value: JSONValue) -> [(String, [String])] {
        guard let object = value.objectValue else { return [("Contexte", [value.stringValue ?? "Aucun détail"])] }
        return object.keys.sorted().compactMap { key in
            let lines = lines(from: object[key])
            return lines.isEmpty ? nil : (key.replacingOccurrences(of: "_", with: " ").capitalized, lines)
        }
    }

    private static func lines(from value: JSONValue?) -> [String] {
        guard let value else { return [] }
        if let text = value.stringValue, !text.isEmpty { return [text] }
        if let array = value.arrayValue {
            return array.prefix(8).compactMap { item in
                item["title"]?.stringValue ?? item["display_name"]?.stringValue ?? item["content"]?.stringValue ?? item.stringValue
            }
        }
        if let object = value.objectValue {
            return object.keys.sorted().prefix(8).compactMap { key in
                guard let text = object[key]?.stringValue, !text.isEmpty else { return nil }
                return "\(key) : \(text)"
            }
        }
        return []
    }

    private func save() async {
        do {
            _ = try await deps.api.patch(
                workspace: workspace.id,
                resource: "records",
                id: record.id,
                version: record.version,
                values: ["display_name": .string(name)]
            )
            editing = false
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct PipelineBoardView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var deals: [CrmRecord] = []
    @State private var error: String?

    var body: some View {
        Group {
            if let error { RelayErrorState(message: error) { Task { await load() } } }
            else {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: RelayTheme.spacingM) {
                        ForEach(stages, id: \.self) { stage in
                            VStack(alignment: .leading) {
                                RelaySectionHeader(title: stage)
                                ForEach(deals.filter { ($0.stage ?? "Sans étape") == stage }) { deal in
                                    NavigationLink {
                                        RecordDetailView(workspace: workspace, record: deal)
                                    } label: {
                                        RelayCard { Text(deal.display_name) }
                                    }
                                }
                            }
                            .frame(width: 220)
                        }
                    }
                    .padding()
                }
            }
        }
        .relayScreen()
        .relayNavigationBar("Pipelines")
        .task { await load() }
    }

    private var stages: [String] {
        let values = Array(Set(deals.map { $0.stage ?? "Sans étape" }))
        return values.sorted()
    }

    private func load() async {
        do {
            let objects: PageResponse<ObjectDefinition> = try await deps.api.list(workspace: workspace.id, resource: "objects")
            guard let dealsObject = objects.data.first(where: { $0.slug == "deals" }) else { return }
            let page: PageResponse<CrmRecord> = try await deps.api.list(
                workspace: workspace.id,
                resource: "records",
                size: 100,
                query: ["object_id": dealsObject.id]
            )
            deals = page.data
        } catch {
            self.error = error.localizedDescription
        }
    }
}
