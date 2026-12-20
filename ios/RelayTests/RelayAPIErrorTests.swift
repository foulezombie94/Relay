import XCTest
@testable import Relay

final class RelayAPIErrorTests: XCTestCase {
    func testMapsMFAAndUnauthorized() {
        XCTAssertEqual(RelayAPIError.from(status: 401, body: APIErrorBody(error: "x", code: "mfa_required")), .mfaRequired)
        XCTAssertEqual(RelayAPIError.from(status: 401, body: APIErrorBody(error: "Connexion requise.", code: nil)), .unauthorized)
        XCTAssertEqual(RelayAPIError.from(status: 409, body: APIErrorBody(error: "Version", code: nil)), .conflict("Version"))
    }

    func testDecodesWorkspaceList() throws {
        let json = """
        {"data":[{"id":"11111111-1111-1111-1111-111111111111","name":"Atelier","role":"owner"}],"mfa_blocked":[],"user":{"id":"u1","email":"a@b.c"}}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(WorkspaceListResponse.self, from: json)
        XCTAssertEqual(decoded.data.first?.name, "Atelier")
        XCTAssertEqual(decoded.user.email, "a@b.c")
    }

    func testDecodesRecordPage() throws {
        let json = """
        {"data":[{"id":"r1","object_id":"o1","display_name":"Alex Laurent","email":"alex@example.com","version":2}],"count":1,"page":0,"size":50}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(PageResponse<CrmRecord>.self, from: json)
        XCTAssertEqual(decoded.data.first?.display_name, "Alex Laurent")
        XCTAssertEqual(decoded.data.first?.version, 2)
    }

    func testAssistantEventDecoding() throws {
        let json = #"{"type":"text","text":"Bonjour"}"#.data(using: .utf8)!
        let event = try JSONDecoder().decode(AssistantEvent.self, from: json)
        XCTAssertEqual(event.type, "text")
        XCTAssertEqual(event.text, "Bonjour")
    }

    func testAssistantStepEventDecoding() throws {
        let json = #"{"type":"step","step":{"id":"tool-1","label":"Lecture des fiches","status":"running","detail":"Personnes"}}"#.data(using: .utf8)!
        let event = try JSONDecoder().decode(AssistantEvent.self, from: json)
        XCTAssertEqual(event.step?.label, "Lecture des fiches")
        XCTAssertEqual(event.step?.status, "running")
    }

    func testAssistantHistoryUsesConversationsKey() throws {
        let json = #"{"configured":true,"model":"relay","conversations":[{"id":"c1","title":"Pipeline"}]}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AssistantListResponse.self, from: json)
        XCTAssertEqual(decoded.items.first?.title, "Pipeline")
    }
}
