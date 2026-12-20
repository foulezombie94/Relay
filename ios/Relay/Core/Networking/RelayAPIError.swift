import Foundation

enum RelayAPIError: Error, LocalizedError, Equatable {
    case unauthorized
    case mfaRequired
    case forbidden(String)
    case conflict(String)
    case validation(String)
    case unavailable
    case decoding
    case network
    case message(String, Int)

    var errorDescription: String? {
        switch self {
        case .unauthorized: "Connectez-vous pour continuer."
        case .mfaRequired: "Confirmez votre code de double authentification."
        case .forbidden(let message), .conflict(let message), .validation(let message), .message(let message, _):
            message
        case .unavailable: "Service temporairement indisponible. Réessayez."
        case .decoding: "Réponse Relay illisible."
        case .network: "Réseau indisponible."
        }
    }

    static func from(status: Int, body: APIErrorBody?) -> RelayAPIError {
        let message = body?.error ?? "Impossible de terminer cette action."
        if status == 401 && body?.code == "mfa_required" { return .mfaRequired }
        if status == 401 { return .unauthorized }
        if status == 403 { return .forbidden(message) }
        if status == 409 { return .conflict(message) }
        if status == 400 { return .validation(message) }
        if status == 503 { return .unavailable }
        return .message(message, status)
    }
}
