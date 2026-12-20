import SwiftUI

private struct ChatTurn: Identifiable, Equatable {
    var id: String
    var role: String
    var text: String
    var steps: [AssistantStep]
    var sources: [AssistantSource]
    var elapsedMs: Double?
    var failed: Bool
}

private struct AskStarter: Identifiable {
    var id: String { label }
    var label: String
    var icon: String
    var prompt: String
}

struct AssistantView: View {
    let workspace: Workspace
    @EnvironmentObject private var deps: AppDependencies
    @Environment(\.colorScheme) private var scheme
    @State private var conversations: [AssistantConversationSummary] = []
    @State private var conversationId: String?
    @State private var turns: [ChatTurn] = []
    @State private var input = ""
    @State private var busy = false
    @State private var configured = true
    @State private var historyOpen = false
    @State private var expandedSteps: Set<String> = []
    @State private var startedAt: Date?
    @FocusState private var composerFocused: Bool

    private let starters: [AskStarter] = [
        .init(label: "Préparer un rendez-vous", icon: "calendar", prompt: "Prépare mon prochain rendez-vous à partir des notes, réunions et engagements accessibles. Donne le contexte, les questions à poser et les points à vérifier. Cite les sources et reste en lecture seule."),
        .init(label: "Faire le point client", icon: "person.2", prompt: "Aide-moi à faire le point sur un client : informations documentées, échanges récents, engagements et prochaines étapes à envisager. Cite les sources et reste en lecture seule."),
        .init(label: "Analyser mon pipeline", icon: "chart.bar", prompt: "Analyse mon pipeline commercial accessible : opportunités, étapes, échéances et points de vigilance. Cite les sources, sépare les devises, indique les limites des données et reste en lecture seule."),
        .init(label: "Résumer mes échanges", icon: "text.bubble", prompt: "Résume mes échanges récents accessibles, les décisions et les engagements à vérifier. Cite les sources, précise les incertitudes et reste en lecture seule."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            if !configured {
                RelayEmptyState(title: "Ask Relay indisponible", detail: "L’assistant n’est pas configuré sur ce backend.")
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        if turns.isEmpty {
                            welcome
                        } else {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                ForEach(turns) { turn in
                                    turnView(turn)
                                        .id(turn.id)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 18)
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: turns) { _, _ in
                        if let last = turns.last?.id {
                            withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(last, anchor: .bottom) }
                        }
                    }
                }
                composer
            }
        }
        .relayScreen()
        .relayNavigationBar("Ask Relay")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { historyOpen = true } label: { Image(systemName: "clock.arrow.circlepath") }
                    .accessibilityLabel("Historique")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: newChat) { Image(systemName: "square.and.pencil") }
                    .accessibilityLabel("Nouvelle discussion")
                    .disabled(busy)
            }
        }
        .sheet(isPresented: $historyOpen) { historySheet }
        .task { await loadHistory() }
        .accessibilityIdentifier("assistant-screen")
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer(minLength: 36)
            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(RelayTheme.accent)
                .frame(width: 56, height: 56)
                .background(RelayTheme.accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text("Que faisons-nous avancer aujourd’hui ?")
                .font(.title2.weight(.semibold))
            VStack(spacing: 8) {
                ForEach(starters) { starter in
                    Button {
                        input = starter.prompt
                        send()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: starter.icon)
                                .foregroundStyle(RelayTheme.accent)
                                .frame(width: 22)
                            Text(starter.label)
                                .foregroundStyle(RelayTheme.ink(scheme))
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(RelayTheme.muted(scheme))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(RelayTheme.surface(scheme))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(RelayTheme.border(scheme), lineWidth: 1)
                        )
                    }
                    .disabled(busy)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func turnView(_ turn: ChatTurn) -> some View {
        if turn.role == "user" {
            HStack {
                Spacer(minLength: 48)
                Text(turn.text)
                    .font(.body)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RelayTheme.accent.opacity(scheme == .dark ? 0.28 : 0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if !turn.steps.isEmpty || (busy && turn.id == turns.last?.id) {
                    activity(turn)
                }
                if !turn.text.isEmpty {
                    Text(turn.text)
                        .font(.body)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if turn.failed {
                    Text("Cette réponse n’a pas été terminée. Relancez la question.")
                        .font(.subheadline)
                        .foregroundStyle(RelayTheme.muted(scheme))
                }
                if !turn.sources.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(turn.sources) { source in
                                Text(source.label ?? source.type ?? "Source")
                                    .font(.caption)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(RelayTheme.surface(scheme))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(RelayTheme.border(scheme), lineWidth: 1))
                            }
                        }
                    }
                }
            }
        }
    }

    private func activity(_ turn: ChatTurn) -> some View {
        let active = busy && turn.id == turns.last?.id
        let expanded = expandedSteps.contains(turn.id) || active
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                if expandedSteps.contains(turn.id) { expandedSteps.remove(turn.id) }
                else { expandedSteps.insert(turn.id) }
            } label: {
                HStack(spacing: 8) {
                    if active {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: turn.failed ? "exclamationmark.circle" : "checkmark.circle")
                            .foregroundStyle(turn.failed ? RelayTheme.danger : RelayTheme.accent)
                    }
                    Text(activityLabel(turn, active: active))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(RelayTheme.ink(scheme))
                    if let detail = activityDetail(turn, active: active) {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(RelayTheme.muted(scheme))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(RelayTheme.muted(scheme))
                }
            }
            .buttonStyle(.plain)
            if expanded {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(turn.steps) { step in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: step.status == "running" ? "circle.dotted" : step.status == "error" ? "exclamationmark.triangle" : "checkmark")
                                .font(.caption)
                                .foregroundStyle(step.status == "error" ? RelayTheme.danger : RelayTheme.accent)
                                .frame(width: 16)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.label).font(.caption.weight(.semibold))
                                if let detail = step.detail, !detail.isEmpty {
                                    Text(detail).font(.caption2).foregroundStyle(RelayTheme.muted(scheme))
                                }
                            }
                        }
                    }
                }
                .padding(.leading, 4)
            }
        }
        .padding(12)
        .background(RelayTheme.surface(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(RelayTheme.border(scheme), lineWidth: 1)
        )
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Demander à Relay", text: $input, axis: .vertical)
                .lineLimit(1...6)
                .focused($composerFocused)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(canSend ? RelayTheme.accent : RelayTheme.accent.opacity(0.35))
                    .clipShape(Circle())
            }
            .disabled(!canSend)
            .accessibilityLabel("Envoyer")
            .padding(.trailing, 6)
            .padding(.bottom, 6)
        }
        .background(RelayTheme.surface(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(RelayTheme.border(scheme), lineWidth: 1)
        )
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private var historySheet: some View {
        NavigationStack {
            List {
                if conversations.isEmpty {
                    Text("Aucune discussion pour le moment.").foregroundStyle(.secondary)
                }
                ForEach(conversations) { conversation in
                    Button {
                        historyOpen = false
                        Task { await openConversation(conversation.id) }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(conversation.title ?? "Discussion")
                            if let updated = conversation.updated_at {
                                Text(updated).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .relayNavigationBar("Discussions")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { historyOpen = false }
                }
            }
        }
    }

    private var canSend: Bool {
        !busy && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func activityLabel(_ turn: ChatTurn, active: Bool) -> String {
        if !active { return turn.failed ? "Échec" : elapsedLabel(turn.elapsedMs) }
        if !turn.text.isEmpty { return "Rédaction" }
        let running = turn.steps.last(where: { $0.status == "running" })
        if running?.id.hasPrefix("tool-") == true { return "Recherche" }
        if running?.id.hasPrefix("model-") == true { return "Analyse" }
        return "Réflexion"
    }

    private func activityDetail(_ turn: ChatTurn, active: Bool) -> String? {
        if active { return turn.steps.last(where: { $0.status == "running" })?.label }
        guard !turn.steps.isEmpty else { return nil }
        return "\(turn.steps.count) étape\(turn.steps.count > 1 ? "s" : "")"
    }

    private func elapsedLabel(_ ms: Double?) -> String {
        guard let ms, ms > 0 else { return "Terminé" }
        let seconds = Int((ms / 1000).rounded())
        return seconds < 60 ? "Terminé en \(seconds) s" : "Terminé en \(seconds / 60) min"
    }

    private func newChat() {
        conversationId = nil
        turns = []
        input = ""
        expandedSteps = []
    }

    private func loadHistory() async {
        if let list = try? await deps.api.assistantConversations(workspace: workspace.id) {
            conversations = list.items
            configured = list.configured ?? true
        }
    }

    private func openConversation(_ id: String) async {
        do {
            let detail = try await deps.api.assistantConversation(workspace: workspace.id, id: id)
            conversationId = detail.data.id
            turns = (detail.data.messages ?? []).map { message in
                ChatTurn(
                    id: message.id,
                    role: message.role,
                    text: message.role == "user" ? (message.content ?? "") : (message.answer ?? ""),
                    steps: message.steps ?? [],
                    sources: message.sources ?? [],
                    elapsedMs: message.elapsed_ms,
                    failed: message.state == "error" || message.state == "stopped"
                )
            }
        } catch {
            turns = [ChatTurn(id: UUID().uuidString, role: "assistant", text: error.localizedDescription, steps: [], sources: [], elapsedMs: nil, failed: true)]
        }
    }

    private func send() {
        let message = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty, !busy else { return }
        busy = true
        input = ""
        composerFocused = false
        startedAt = Date()
        let userId = UUID().uuidString
        let assistantId = UUID().uuidString
        turns.append(ChatTurn(id: userId, role: "user", text: message, steps: [], sources: [], elapsedMs: nil, failed: false))
        turns.append(ChatTurn(id: assistantId, role: "assistant", text: "", steps: [], sources: [], elapsedMs: nil, failed: false))
        expandedSteps.insert(assistantId)
        Task {
            defer { busy = false }
            do {
                try await deps.api.ask(workspace: workspace.id, message: message, conversationId: conversationId) { event in
                    apply(event, assistantId: assistantId)
                }
            } catch {
                updateAssistant(assistantId) { turn in
                    turn.failed = true
                    if turn.text.isEmpty { turn.text = error.localizedDescription }
                }
            }
            if let startedAt {
                updateAssistant(assistantId) { turn in
                    if turn.elapsedMs == nil { turn.elapsedMs = Date().timeIntervalSince(startedAt) * 1000 }
                }
            }
            await loadHistory()
        }
    }

    private func apply(_ event: AssistantEvent, assistantId: String) {
        switch event.type {
        case "conversation":
            conversationId = event.id
        case "step":
            guard let step = event.step else { return }
            updateAssistant(assistantId) { turn in
                if let index = turn.steps.firstIndex(where: { $0.id == step.id }) {
                    turn.steps[index] = step
                } else {
                    turn.steps.append(step)
                }
            }
        case "text":
            updateAssistant(assistantId) { turn in
                turn.text += event.text ?? ""
            }
        case "complete":
            updateAssistant(assistantId) { turn in
                if let answer = event.message?.answer, !answer.isEmpty { turn.text = answer }
                if let steps = event.message?.steps { turn.steps = steps }
                if let sources = event.message?.sources { turn.sources = sources }
                turn.elapsedMs = event.message?.elapsed_ms ?? turn.elapsedMs
                turn.failed = false
            }
            expandedSteps.remove(assistantId)
        case "error":
            updateAssistant(assistantId) { turn in
                turn.failed = true
                if turn.text.isEmpty { turn.text = event.error ?? "La réponse a été interrompue." }
            }
        default:
            break
        }
    }

    private func updateAssistant(_ id: String, mutate: (inout ChatTurn) -> Void) {
        guard let index = turns.firstIndex(where: { $0.id == id }) else { return }
        mutate(&turns[index])
    }
}
