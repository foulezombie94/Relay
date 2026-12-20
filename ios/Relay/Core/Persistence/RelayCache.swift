import Foundation
import SwiftData

@Model
final class CachedPayload {
    @Attribute(.unique) var key: String
    var workspaceId: String
    var json: Data
    var updatedAt: Date
    var syncState: String

    init(key: String, workspaceId: String, json: Data, updatedAt: Date = .now, syncState: SyncState = .synced) {
        self.key = key
        self.workspaceId = workspaceId
        self.json = json
        self.updatedAt = updatedAt
        self.syncState = syncState.rawValue
    }
}

@Model
final class PendingMutation {
    @Attribute(.unique) var id: String
    var workspaceId: String
    var resource: String
    var method: String
    var body: Data
    var createdAt: Date
    var syncState: String

    init(id: String = UUID().uuidString, workspaceId: String, resource: String, method: String, body: Data) {
        self.id = id
        self.workspaceId = workspaceId
        self.resource = resource
        self.method = method
        self.body = body
        self.createdAt = .now
        self.syncState = SyncState.pending.rawValue
    }
}

@MainActor
final class RelayCache {
    let container: ModelContainer

    init() {
        let schema = Schema([CachedPayload.self, PendingMutation.self])
        container = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: false))
    }

    func save(key: String, workspaceId: String, data: Data) {
        let context = container.mainContext
        let descriptor = FetchDescriptor<CachedPayload>(predicate: #Predicate { $0.key == key })
        if let existing = try? context.fetch(descriptor).first {
            existing.json = data
            existing.updatedAt = .now
            existing.syncState = SyncState.synced.rawValue
        } else {
            context.insert(CachedPayload(key: key, workspaceId: workspaceId, json: data))
        }
        try? context.save()
    }

    func load(key: String) -> (Data, Date)? {
        let descriptor = FetchDescriptor<CachedPayload>(predicate: #Predicate { $0.key == key })
        guard let row = try? container.mainContext.fetch(descriptor).first else { return nil }
        return (row.json, row.updatedAt)
    }

    func enqueue(_ mutation: PendingMutation) {
        container.mainContext.insert(mutation)
        try? container.mainContext.save()
    }

    func pending() -> [PendingMutation] {
        (try? container.mainContext.fetch(FetchDescriptor<PendingMutation>())) ?? []
    }
}
