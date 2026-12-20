import SwiftUI

struct PrioritiesView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var items: [PriorityItem] = []
    @State private var summary = ""
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        Group {
            if loading { RelayLoadingState() }
            else if let error { RelayErrorState(message: error) { Task { await load() } } }
            else if items.isEmpty { RelayEmptyState(title: "À traiter", detail: "Aucune fiche prioritaire pour le moment.") }
            else {
                List {
                    if !summary.isEmpty { Text(summary).font(.footnote).foregroundStyle(.secondary) }
                    ForEach(items) { item in
                        if let record = item.record {
                            NavigationLink {
                                RecordDetailView(workspace: workspace, record: record)
                            } label: {
                                RelayListRow(
                                    title: record.display_name,
                                    subtitle: item.signals?.compactMap(\.label).joined(separator: " · "),
                                    trailing: item.score.map { String(Int($0)) }
                                )
                            }
                        }
                    }
                }
            }
        }
        .relayNavigationBar("À traiter")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            let response = try await deps.api.prioritiesBoard(workspace: workspace.id)
            items = response.data ?? []
            summary = "\(response.matching ?? items.count) fiche(s) à suivre · \(response.without_next_action ?? 0) sans prochaine action"
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }
}

struct ReportsView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var tiles: [(String, String)] = []
    @State private var reportLines: [String] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        Group {
            if loading { RelayLoadingState() }
            else if let error { RelayErrorState(message: error) { Task { await load() } } }
            else {
                List {
                    Section("Tableau de bord") {
                        if tiles.isEmpty { Text("Aucun indicateur.").foregroundStyle(.secondary) }
                        ForEach(Array(tiles.enumerated()), id: \.offset) { _, tile in
                            RelayListRow(title: tile.0, trailing: tile.1)
                        }
                    }
                    Section("Rapport commercial") {
                        if reportLines.isEmpty { Text("Aucun total.").foregroundStyle(.secondary) }
                        ForEach(reportLines, id: \.self) { line in
                            Text(line)
                        }
                    }
                }
            }
        }
        .relayNavigationBar("Rapports")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            async let dashboard = deps.api.dashboardBoard(workspace: workspace.id)
            async let sales = deps.api.salesReport(workspace: workspace.id)
            tiles = Self.tiles(from: try await dashboard)
            reportLines = summarize(try await sales.data)
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private static func tiles(from value: JSONValue) -> [(String, String)] {
        let rows = value["data"]?["tiles"]?.arrayValue ?? []
        return rows.enumerated().map { index, row in
            let title = row["tile"]?["title"]?.stringValue ?? row["tile"]?["name"]?.stringValue ?? "Indicateur \(index + 1)"
            let total = row["current"]?["total"]?.stringValue ?? row["error"]?.stringValue ?? "—"
            return (title, total)
        }
    }

    private func summarize(_ value: JSONValue?) -> [String] {
        guard let object = value?.objectValue else { return [] }
        var lines: [String] = []
        if let total = object["total"]?.stringValue { lines.append("Opportunités : \(total)") }
        if let tasks = object["tasks"]?.stringValue { lines.append("Tâches ouvertes : \(tasks)") }
        if let counts = object["counts"]?.objectValue {
            for (stage, count) in counts.sorted(by: { $0.key < $1.key }) {
                lines.append("\(stage) : \(count.stringValue ?? "0")")
            }
        }
        return lines
    }
}

struct SkillsView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var skills: [SkillSummary] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        listBody(loading: loading, error: error, empty: skills.isEmpty, title: "Skills", retry: load) {
            List(skills) { skill in
                RelayListRow(title: skill.name, subtitle: skill.description, trailing: skill.status)
            }
        }
        .relayNavigationBar("Skills")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do { skills = try await deps.api.skills(workspace: workspace.id).data ?? [] }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}

struct TrashView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var records: [CrmRecord] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        listBody(loading: loading, error: error, empty: records.isEmpty, title: "Corbeille", retry: load) {
            List(records) { record in
                RelayListRow(title: record.display_name, subtitle: record.email ?? record.stage, trailing: "Archivée")
            }
        }
        .relayNavigationBar("Corbeille")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do { records = try await deps.api.trash(workspace: workspace.id).data }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}

struct QualityView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var pairs: [DuplicatePairRow] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        listBody(loading: loading, error: error, empty: pairs.isEmpty, title: "Qualité des données", retry: load) {
            List(pairs) { pair in
                RelayListRow(
                    title: "\(pair.a?.display_name ?? "Fiche") · \(pair.b?.display_name ?? "Fiche")",
                    subtitle: pair.reasons?.joined(separator: " · "),
                    trailing: pair.strength
                )
            }
        }
        .relayNavigationBar("Qualité des données")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do { pairs = try await deps.api.duplicates(workspace: workspace.id).data ?? [] }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}

struct IntegrationsView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var items: [ConnectionItem] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        listBody(loading: loading, error: error, empty: items.isEmpty, title: "Intégrations", retry: load) {
            List(items) { item in
                RelayListRow(title: item.name ?? item.provider, subtitle: item.email ?? item.description, trailing: item.status)
            }
        }
        .relayNavigationBar("Intégrations")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do { items = try await deps.api.connections(workspace: workspace.id).data ?? [] }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}

struct PortalsView: View {
    let workspace: Workspace
    var body: some View {
        ResourceListView(workspace: workspace, destination: .portals)
    }
}

struct WorkflowsView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var workflows: [ResourceRow] = []
    @State private var runs: [ResourceRow] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        Group {
            if loading { RelayLoadingState() }
            else if let error { RelayErrorState(message: error) { Task { await load() } } }
            else {
                List {
                    Section("Automatisations") {
                        if workflows.isEmpty { Text("Aucune automatisation.").foregroundStyle(.secondary) }
                        ForEach(workflows) { row in
                            RelayListRow(title: row.headline, subtitle: row.status)
                        }
                    }
                    Section("Exécutions") {
                        if runs.isEmpty { Text("Aucune exécution récente.").foregroundStyle(.secondary) }
                        ForEach(runs) { row in
                            RelayListRow(title: row.headline, subtitle: row.status, trailing: row.record?.display_name)
                        }
                    }
                }
            }
        }
        .relayNavigationBar("Automatisations")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            async let workflowPage: PageResponse<ResourceRow> = deps.api.list(workspace: workspace.id, resource: "workflows")
            async let runPage: PageResponse<ResourceRow> = deps.api.automation(workspace: workspace.id)
            workflows = try await workflowPage.data
            runs = try await runPage.data
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }
}

struct TeamView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var members: [TeamMember] = []
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        listBody(loading: loading, error: error, empty: members.isEmpty, title: "Équipe", retry: load) {
            List(members) { member in
                RelayListRow(title: member.display_name ?? "Membre", trailing: member.role)
            }
        }
        .relayNavigationBar("Équipe")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true
        error = nil
        do { members = try await deps.api.team(workspace: workspace.id).data ?? [] }
        catch { self.error = error.localizedDescription }
        loading = false
    }
}

@MainActor
@ViewBuilder
private func listBody<Content: View>(
    loading: Bool,
    error: String?,
    empty: Bool,
    title: String,
    retry: @escaping @MainActor () async -> Void,
    @ViewBuilder content: () -> Content
) -> some View {
    if loading { RelayLoadingState() }
    else if let error { RelayErrorState(message: error) { Task { await retry() } } }
    else if empty { RelayEmptyState(title: title, detail: "Aucun élément visible pour ce compte.") }
    else { content() }
}
