import Foundation

actor RelayAPIClient {
    private let baseURL: URL
    private let session: URLSession
    private let tokenProvider: @Sendable () async throws -> String

    init(
        baseURL: URL = RelayConfig.apiBaseURL,
        session: URLSession = .shared,
        tokenProvider: @escaping @Sendable () async throws -> String
    ) {
        self.baseURL = baseURL
        self.session = session
        self.tokenProvider = tokenProvider
    }

    func workspaces() async throws -> WorkspaceListResponse {
        try await get("/api/workspaces")
    }

    func list<T: Decodable>(workspace: String, resource: String, page: Int = 0, size: Int = 50, query: [String: String] = [:]) async throws -> PageResponse<T> {
        var items = [URLQueryItem(name: "page", value: String(page)), URLQueryItem(name: "size", value: String(size))]
        items.append(contentsOf: query.map { URLQueryItem(name: $0.key, value: $0.value) })
        return try await get("/api/\(workspace)/\(resource)", query: items)
    }

    func create(workspace: String, resource: String, body: [String: JSONValue], idempotencyKey: String = UUID().uuidString) async throws -> ResourceRow {
        struct Wrap: Decodable { var data: ResourceRow }
        let wrap: Wrap = try await send(path: "/api/\(workspace)/\(resource)", method: "POST", body: body, idempotencyKey: idempotencyKey)
        return wrap.data
    }

    func patch(workspace: String, resource: String, id: String, version: Int?, values: [String: JSONValue]) async throws -> ResourceRow {
        struct Body: Encodable {
            var id: String
            var version: Int?
            var values: [String: JSONValue]
        }
        struct Wrap: Decodable { var data: ResourceRow }
        let wrap: Wrap = try await sendEncodable(path: "/api/\(workspace)/\(resource)", method: "PATCH", body: Body(id: id, version: version, values: values))
        return wrap.data
    }

    func archiveRecord(workspace: String, id: String) async throws {
        struct Ok: Decodable { var ok: Bool? }
        let _: Ok = try await send(path: "/api/\(workspace)/records", method: "DELETE", query: [URLQueryItem(name: "id", value: id)])
    }

    func search(workspace: String, q: String) async throws -> SearchResponse {
        try await get("/api/\(workspace)/search", query: [URLQueryItem(name: "q", value: q), URLQueryItem(name: "scope", value: "all")])
    }

    func context(workspace: String, recordId: String) async throws -> JSONValue {
        try await get("/api/\(workspace)/context", query: [
            URLQueryItem(name: "record_id", value: recordId),
            URLQueryItem(name: "view", value: "all"),
        ])
    }

    func priorities(workspace: String) async throws -> JSONValue {
        try await get("/api/\(workspace)/priorities")
    }

    func dashboard(workspace: String) async throws -> JSONValue {
        try await get("/api/\(workspace)/reports/dashboard")
    }

    func notifications(workspace: String) async throws -> NotificationList {
        try await get("/api/\(workspace)/notifications")
    }

    func prioritiesBoard(workspace: String) async throws -> PriorityResponse {
        try await get("/api/\(workspace)/priorities")
    }

    func salesReport(workspace: String) async throws -> SalesReportWrap {
        try await get("/api/\(workspace)/reports")
    }

    func dashboardBoard(workspace: String) async throws -> JSONValue {
        try await get("/api/\(workspace)/reports/dashboard")
    }

    func skills(workspace: String) async throws -> SkillListResponse {
        try await get("/api/\(workspace)/skills")
    }

    func trash(workspace: String) async throws -> TrashResponse {
        try await get("/api/\(workspace)/trash")
    }

    func connections(workspace: String) async throws -> ConnectionList {
        try await get("/api/\(workspace)/connections")
    }

    func duplicates(workspace: String) async throws -> DuplicateListResponse {
        try await get("/api/\(workspace)/duplicates")
    }

    func team(workspace: String) async throws -> TeamListResponse {
        try await get("/api/\(workspace)/team")
    }

    func automation(workspace: String) async throws -> PageResponse<ResourceRow> {
        try await get("/api/\(workspace)/automation")
    }

    func assistantConversations(workspace: String) async throws -> AssistantListResponse {
        try await get("/api/\(workspace)/assistant")
    }

    func assistantConversation(workspace: String, id: String) async throws -> AssistantConversationDetail {
        try await get("/api/\(workspace)/assistant", query: [URLQueryItem(name: "id", value: id)])
    }

    func ask(workspace: String, message: String, conversationId: String?, onEvent: @escaping @MainActor (AssistantEvent) -> Void) async throws {
        var request = try await authorizedRequest(path: "/api/\(workspace)/assistant", method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var payload: [String: JSONValue] = [
            "action": .string("ask"),
            "message": .string(message),
            "approval_mode": .string("review"),
        ]
        if let conversationId { payload["conversation_id"] = .string(conversationId) }
        request.httpBody = try JSONEncoder().encode(payload)
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw RelayAPIError.network }
        if http.statusCode >= 400 {
            throw RelayAPIError.from(status: http.statusCode, body: nil)
        }
        for try await line in bytes.lines {
            guard let data = line.data(using: .utf8), !line.isEmpty else { continue }
            if let event = try? JSONDecoder().decode(AssistantEvent.self, from: data) {
                await onEvent(event)
            }
        }
    }

    func json(
        _ path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        body: [String: JSONValue]? = nil,
        origin: Bool = false
    ) async throws -> JSONValue {
        var request = try await authorizedRequest(path: path, method: method, query: query)
        if origin {
            request.setValue(baseURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")), forHTTPHeaderField: "Origin")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        return try await perform(request)
    }

    func oauthStart(workspace: String, provider: String) async throws -> (url: URL, cookies: [HTTPCookie]) {
        var request = try await authorizedRequest(path: "/api/\(workspace)/oauth/\(provider)", method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(baseURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")), forHTTPHeaderField: "Origin")
        request.httpBody = Data("{}".utf8)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw RelayAPIError.network }
        if http.statusCode >= 400 {
            let body = try? JSONDecoder().decode(APIErrorBody.self, from: data)
            throw RelayAPIError.from(status: http.statusCode, body: body)
        }
        let payload = try JSONDecoder().decode(JSONValue.self, from: data)
        guard let raw = payload["url"]?.stringValue, let url = URL(string: raw) else { throw RelayAPIError.decoding }
        let cookies = HTTPCookie.cookies(withResponseHeaderFields: http.allHeaderFields as? [String: String] ?? [:], for: http.url ?? baseURL)
        return (url, cookies)
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        try await send(path: path, method: "GET", query: query)
    }

    private func send<T: Decodable>(
        path: String,
        method: String,
        query: [URLQueryItem] = [],
        body: [String: JSONValue]? = nil,
        idempotencyKey: String? = nil
    ) async throws -> T {
        var request = try await authorizedRequest(path: path, method: method, query: query)
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        if let idempotencyKey {
            request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        }
        return try await perform(request)
    }

    private func sendEncodable<T: Decodable, B: Encodable>(path: String, method: String, body: B) async throws -> T {
        var request = try await authorizedRequest(path: path, method: method)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try await perform(request)
    }

    private func authorizedRequest(path: String, method: String, query: [URLQueryItem] = []) async throws -> URLRequest {
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let token = try await tokenProvider()
        guard !token.isEmpty else { throw RelayAPIError.unauthorized }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw RelayAPIError.network
        }
        guard let http = response as? HTTPURLResponse else { throw RelayAPIError.network }
        if http.statusCode >= 400 {
            let body = try? JSONDecoder().decode(APIErrorBody.self, from: data)
            throw RelayAPIError.from(status: http.statusCode, body: body)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw RelayAPIError.decoding
        }
    }
}
