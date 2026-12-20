import SwiftUI

struct AssistantView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @State private var conversations: [AssistantConversationSummary] = []
    @State private var selected: String?
    @State private var input = ""
    @State private var transcript = ""
    @State private var status = ""
    @State private var busy = false
    @State private var configured = true

    var body: some View {
        VStack(spacing: 0) {
            if !configured {
                RelayEmptyState(title: "Ask Relay indisponible", detail: "L’assistant n’est pas configuré sur ce backend.")
            } else {
                ScrollView {
                    Text(transcript.isEmpty ? "Posez une question sur vos fiches, engagements ou réunions." : transcript)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .textSelection(.enabled)
                }
                if !status.isEmpty { Text(status).font(.caption).foregroundStyle(.secondary) }
                HStack {
                    TextField("Message", text: $input, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                    Button("Envoyer", action: send).disabled(busy || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding()
            }
        }
        .relayScreen()
        .relayNavigationBar("Ask Relay")
        .task { await load() }
        .accessibilityIdentifier("assistant-screen")
    }

    private func load() async {
        if let list = try? await deps.api.assistantConversations(workspace: workspace.id) {
            conversations = list.data ?? []
            configured = list.configured ?? true
            selected = conversations.first?.id
        }
    }

    private func send() {
        let message = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        busy = true
        transcript += "\nVous : \(message)\n"
        input = ""
        status = "Ask Relay rédige…"
        Task {
            defer { busy = false }
            do {
                try await deps.api.ask(workspace: workspace.id, message: message, conversationId: selected) { event in
                    Task { @MainActor in
                        switch event.type {
                        case "text":
                            transcript += event.text ?? ""
                        case "conversation":
                            selected = event.id
                        case "complete":
                            status = ""
                        case "error":
                            status = event.error ?? "Erreur"
                        case "step":
                            status = "Outil en cours"
                        default:
                            break
                        }
                    }
                }
            } catch {
                status = error.localizedDescription
            }
        }
    }
}
