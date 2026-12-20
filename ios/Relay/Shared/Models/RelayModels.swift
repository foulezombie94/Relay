import Foundation

enum JSONValue: Codable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null; return }
        if let value = try? container.decode(Bool.self) { self = .bool(value); return }
        if let value = try? container.decode(Double.self) { self = .number(value); return }
        if let value = try? container.decode(String.self) { self = .string(value); return }
        if let value = try? container.decode([String: JSONValue].self) { self = .object(value); return }
        if let value = try? container.decode([JSONValue].self) { self = .array(value); return }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "JSON non pris en charge")
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var stringValue: String? {
        switch self {
        case .string(let value): value
        case .number(let value): String(value)
        case .bool(let value): value ? "true" : "false"
        default: nil
        }
    }

    var objectValue: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    var arrayValue: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    subscript(_ key: String) -> JSONValue? { objectValue?[key] }
}

struct RelayUser: Codable, Hashable, Sendable {
    var id: String
    var email: String?
}

struct Workspace: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var name: String
    var timezone: String?
    var currency: String?
    var locale: String?
    var role: String
    var require_mfa: Bool?
    var track_email_opens: Bool?
    var track_email_clicks: Bool?
    var capture_excluded_domains: [String]?
}

struct WorkspaceListResponse: Codable, Sendable {
    var data: [Workspace]
    var mfa_blocked: [Workspace]?
    var user: RelayUser
}

struct ObjectDefinition: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var name: String
    var slug: String
    var icon: String?
    var standard: Bool?
}

struct AttributeDefinition: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var object_id: String
    var key: String
    var name: String
    var type: String
    var required: Bool?
    var options: [String]?
    var archived: Bool?
}

struct CrmRecord: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var workspace_id: String?
    var object_id: String
    var display_name: String
    var email: String?
    var domain: String?
    var stage: String?
    var amount: JSONValue?
    var currency: String?
    var owner_id: String?
    var attributes: [String: JSONValue]?
    var archived: Bool?
    var version: Int?
    var close_date: String?
    var pipeline_id: String?
    var probability: Double?
    var lost_reason: String?
}

struct ResourceRow: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var title: String?
    var name: String?
    var display_name: String?
    var content: String?
    var status: String?
    var due_date: String?
    var record_id: String?
    var version: Int?
    var evidence: String?
    var source_quote: String?
    var owner_id: String?
    var `private`: Bool?
    var description: String?
    var priority: String?
    var stage: String?
    var summary: String?
    var starts_at: String?
    var record: RelatedRecord?

    var headline: String {
        title ?? name ?? display_name ?? content ?? id
    }
}

struct RelatedRecord: Codable, Hashable, Sendable {
    var id: String
    var display_name: String?
    var object_id: String?
    var archived: Bool?
}

struct PageResponse<T: Codable & Sendable>: Codable, Sendable {
    var data: [T]
    var count: Int?
    var page: Int?
    var size: Int?
}

struct APIErrorBody: Codable, Sendable {
    var error: String?
    var code: String?
}

struct SearchHit: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var title: String?
    var display_name: String?
    var content: String?
    var headline: String { title ?? display_name ?? content ?? id }
}

struct SearchGroup: Codable, Sendable {
    var resource: String?
    var data: [SearchHit]?
}

struct SearchResponse: Codable, Sendable {
    var data: [SearchGroup]?
    var results: [SearchGroup]?
}

struct NotificationItem: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var title: String?
    var body: String?
    var read_at: String?
    var entity_type: String?
    var entity_id: String?
}

struct NotificationList: Codable, Sendable {
    var data: [NotificationItem]?
    var unread: Int?
}

struct AssistantConversationSummary: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var title: String?
    var updated_at: String?
}

struct AssistantListResponse: Codable, Sendable {
    var data: [AssistantConversationSummary]?
    var conversations: [AssistantConversationSummary]?
    var configured: Bool?
    var model: String?

    var items: [AssistantConversationSummary] { conversations ?? data ?? [] }
}

struct AssistantStep: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var label: String
    var detail: String?
    var status: String
    var elapsed_ms: Double?
}

struct AssistantSource: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var type: String?
    var label: String?
}

struct AssistantHistoryMessage: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var role: String
    var content: String?
    var answer: String?
    var state: String?
    var steps: [AssistantStep]?
    var sources: [AssistantSource]?
    var elapsed_ms: Double?
}

struct AssistantConversationBody: Codable, Sendable {
    var id: String
    var title: String?
    var messages: [AssistantHistoryMessage]?
}

struct AssistantConversationDetail: Codable, Sendable {
    var data: AssistantConversationBody
}

struct AssistantEvent: Codable, Sendable {
    var type: String
    var text: String?
    var error: String?
    var id: String?
    var title: String?
    var step: AssistantStep?
    var message: AssistantHistoryMessage?
}

struct SkillSummary: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var name: String
    var description: String?
    var status: String?
    var visibility: String?
    var enabled: Bool?
    var category: String?
}

struct SkillListResponse: Codable, Sendable {
    var data: [SkillSummary]?
}

struct ConnectionItem: Codable, Hashable, Identifiable, Sendable {
    var provider: String
    var name: String?
    var status: String?
    var email: String?
    var description: String?
    var configured: Bool?
    var id: String { provider }
}

struct ConnectionList: Codable, Sendable {
    var data: [ConnectionItem]?
}

struct DuplicateSide: Codable, Hashable, Sendable {
    var id: String?
    var display_name: String?
}

struct DuplicatePairRow: Codable, Hashable, Identifiable, Sendable {
    var key: String
    var a: DuplicateSide?
    var b: DuplicateSide?
    var strength: String?
    var reasons: [String]?
    var id: String { key }
}

struct DuplicateListResponse: Codable, Sendable {
    var data: [DuplicatePairRow]?
    var total: Int?
}

struct TeamMember: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var display_name: String?
    var role: String?
    var user_id: String?
}

struct TeamListResponse: Codable, Sendable {
    var data: [TeamMember]?
    var count: Int?
}

struct PrioritySignal: Codable, Hashable, Sendable {
    var code: String?
    var label: String?
}

struct PriorityItem: Codable, Hashable, Identifiable, Sendable {
    var record: CrmRecord?
    var score: Double?
    var signals: [PrioritySignal]?
    var id: String { record?.id ?? UUID().uuidString }
}

struct PriorityResponse: Codable, Sendable {
    var data: [PriorityItem]?
    var matching: Int?
    var without_next_action: Int?
}

struct SalesReportWrap: Codable, Sendable {
    var data: JSONValue?
}

struct DashboardTile: Codable, Hashable, Identifiable, Sendable {
    var title: String?
    var name: String?
    var value: JSONValue?
    var total: JSONValue?
    var id: String { title ?? name ?? UUID().uuidString }
}

struct DashboardPayload: Codable, Sendable {
    var name: String?
    var tiles: [DashboardTile]?
}

struct DashboardWrap: Codable, Sendable {
    var data: DashboardPayload?
}

struct TrashResponse: Codable, Sendable {
    var data: [CrmRecord]
    var count: Int?
    var retention_days: Int?
}

enum SyncState: String, Codable, Sendable {
    case synced, pending, syncing, failed, conflict
}

enum RelayDestination: String, CaseIterable, Identifiable, Hashable {
    case dashboard, assistant, priorities
    case companies, people, deals, lists, tasks
    case communications, meetings, notes, sequences
    case quality, skills, trash
    case commitments, handovers, conflicts, portals
    case workflows, playbooks, reports
    case pipelines, search, settings, integrations, documents

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "Dashboard"
        case .assistant: "Ask Relay"
        case .priorities: "À traiter"
        case .companies: "Entreprises"
        case .people: "Personnes"
        case .deals: "Opportunités"
        case .lists: "Listes"
        case .tasks: "Tâches"
        case .communications: "Messages"
        case .meetings: "Réunions"
        case .notes: "Notes"
        case .sequences: "Séquences"
        case .quality: "Qualité des données"
        case .skills: "Skills"
        case .trash: "Corbeille"
        case .commitments: "Engagements"
        case .handovers: "Réalisation"
        case .conflicts: "Contradictions"
        case .portals: "Portails clients"
        case .workflows: "Automatisations"
        case .playbooks: "Modèles de processus"
        case .reports: "Rapports"
        case .pipelines: "Pipelines"
        case .search: "Recherche"
        case .settings: "Paramètres"
        case .integrations: "Intégrations"
        case .documents: "Documents"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: "square.grid.2x2"
        case .assistant: "sparkles"
        case .priorities: "tray"
        case .companies: "building.2"
        case .people: "person.2"
        case .deals: "square.stack.3d.up"
        case .lists: "list.bullet"
        case .tasks: "checkmark.square"
        case .communications: "envelope"
        case .meetings: "video"
        case .notes: "note.text"
        case .sequences: "list.number"
        case .quality: "exclamationmark.triangle"
        case .skills: "wand.and.stars"
        case .trash: "trash"
        case .commitments: "handshake"
        case .handovers: "arrow.triangle.branch"
        case .conflicts: "exclamationmark.bubble"
        case .portals: "globe"
        case .workflows: "flowchart"
        case .playbooks: "book"
        case .reports: "chart.bar"
        case .pipelines: "rectangle.split.3x1"
        case .search: "magnifyingglass"
        case .settings: "gearshape"
        case .integrations: "puzzlepiece"
        case .documents: "doc"
        }
    }

    var resource: String? {
        switch self {
        case .tasks: "tasks"
        case .notes: "notes"
        case .commitments: "commitments"
        case .conflicts: "conflicts"
        case .handovers: "handovers"
        case .lists: "lists"
        case .meetings: "meetings"
        case .communications: "communications"
        case .sequences: "sequences"
        case .workflows, .playbooks: "workflows"
        case .pipelines: "pipelines"
        case .documents: "documents"
        case .portals: "portals"
        default: nil
        }
    }

    var objectSlug: String? {
        switch self {
        case .people: "people"
        case .companies: "companies"
        case .deals: "deals"
        default: nil
        }
    }
}
