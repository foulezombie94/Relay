import SwiftUI
import UIKit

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
    var prompt: String
}

struct AssistantView: View {
    let workspace: Workspace
    var onSwitchWorkspace: () -> Void = {}
    @EnvironmentObject private var deps: AppDependencies
    @EnvironmentObject private var auth: AuthService
    @Environment(\.colorScheme) private var scheme
    @AppStorage("relay.appearance") private var appearance = "system"
    @State private var conversations: [AssistantConversationSummary] = []
    @State private var conversationId: String?
    @State private var turns: [ChatTurn] = []
    @State private var input = ""
    @State private var busy = false
    @State private var configured = true
    @State private var historyOpen = false
    @State private var sidebarSearch = ""
    @State private var sidebarSearching = false
    @State private var accountMenuOpen = false
    @State private var settingsOpen = false
    @State private var bots: [AskBot] = []
    @State private var activeBotId: String?
    @State private var createBotOpen = false
    @State private var editingBot = false
    @State private var expandedSteps: Set<String> = []
    @State private var startedAt: Date?
    @State private var sendTask: Task<Void, Never>?
    @State private var copied = false
    @State private var dictation = AskDictation()
    @State private var dictating = false
    @State private var dictationBase = ""
    @State private var dictationError: String?
    @FocusState private var composerFocused: Bool

    private let starters: [AskStarter] = [
        .init(label: "Préparer un rendez-vous", prompt: "Prépare mon prochain rendez-vous à partir des notes, réunions et engagements accessibles. Donne le contexte, les questions à poser et les points à vérifier. Cite les sources et reste en lecture seule."),
        .init(label: "Faire le point client", prompt: "Aide-moi à faire le point sur un client : informations documentées, échanges récents, engagements et prochaines étapes à envisager. Cite les sources et reste en lecture seule."),
        .init(label: "Analyser mon pipeline", prompt: "Analyse mon pipeline commercial accessible : opportunités, étapes, échéances et points de vigilance. Cite les sources, sépare les devises, indique les limites des données et reste en lecture seule."),
        .init(label: "Résumer mes échanges", prompt: "Résume mes échanges récents accessibles, les décisions et les engagements à vérifier. Cite les sources, précise les incertitudes et reste en lecture seule."),
    ]

    var body: some View {
        GeometryReader { geo in
            let drawer = min(geo.size.width * 0.88, 360)
            ZStack(alignment: .leading) {
                chat
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipShape(RoundedRectangle(cornerRadius: historyOpen ? 28 : 0, style: .continuous))
                    .offset(x: historyOpen ? drawer : 0)
                    .disabled(historyOpen)
                    .overlay {
                        if historyOpen {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { closeSidebar() }
                        }
                    }
                    .shadow(color: .black.opacity(historyOpen ? 0.35 : 0), radius: 18, x: -4)
                if historyOpen {
                    sidebar
                        .frame(width: drawer, height: geo.size.height)
                        .transition(.move(edge: .leading))
                }
                if accountMenuOpen {
                    Color.clear
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { accountMenuOpen = false }
                    VStack {
                        Spacer()
                        AskAccountPopup(
                            initial: accountInitial,
                            name: accountName,
                            email: accountEmail,
                            onSettings: {
                                accountMenuOpen = false
                                settingsOpen = true
                            },
                            onAddAccount: {
                                accountMenuOpen = false
                                Task { await auth.signOut() }
                            },
                            onSignOut: {
                                accountMenuOpen = false
                                Task { await auth.signOut() }
                            }
                        )
                        .padding(.leading, 12)
                        .padding(.bottom, 70)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottomLeading)))
                }
            }
        }
        .background((historyOpen || settingsOpen ? Color.black : RelayTheme.surface(scheme)).ignoresSafeArea())
        .animation(.easeOut(duration: 0.22), value: historyOpen)
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: accountMenuOpen)
        .toolbar(.hidden, for: .tabBar)
        .toolbar(historyOpen || settingsOpen ? .hidden : .automatic, for: .navigationBar)
        .onAppear { publishTabBarHidden() }
        .onChange(of: historyOpen) { _, _ in publishTabBarHidden() }
        .onChange(of: settingsOpen) { _, _ in publishTabBarHidden() }
        .onChange(of: composerFocused) { _, _ in publishTabBarHidden() }
        .onDisappear {
            NotificationCenter.default.post(name: .relayTabBarHidden, object: false)
        }
        .preferredColorScheme(historyOpen || settingsOpen ? .dark : preferredAppearance)
        .fullScreenCover(isPresented: $settingsOpen) {
            AskSettingsSheet(workspace: workspace, onSwitchWorkspace: onSwitchWorkspace) {
                settingsOpen = false
            }
        }
        .fullScreenCover(isPresented: $createBotOpen) {
            AskCreateBotSheet(
                existing: editingBot ? activeBot : nil,
                onCancel: {
                    createBotOpen = false
                    editingBot = false
                },
                onSave: { name, shape, color in
                    saveBot(name: name, shape: shape, color: color)
                }
            )
        }
        .task {
            bots = AskBotStore.load(workspace: workspace.id)
            await loadHistory()
        }
        .accessibilityIdentifier("assistant-screen")
    }

    private var chat: some View {
        VStack(spacing: 0) {
            if !configured {
                RelayEmptyState(title: "Ask Relay indisponible", detail: "L’assistant n’est pas configuré sur ce backend.")
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        if turns.isEmpty {
                            welcome
                        } else {
                            LazyVStack(alignment: .leading, spacing: 22) {
                                ForEach(turns) { turn in
                                    turnView(turn).id(turn.id)
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.top, 12)
                            .padding(.bottom, 18)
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
                if turns.isEmpty && input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    starterRow
                }
            }
        }
        .padding(.bottom, historyOpen || settingsOpen || composerFocused ? 0 : 54)
        .background(RelayTheme.surface(scheme).ignoresSafeArea())
        .relayNavigationBar(activeBot == nil ? "Ask Relay" : "")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    composerFocused = false
                    historyOpen = true
                } label: { Image(systemName: "line.3.horizontal") }
                    .accessibilityLabel("Sidebar")
            }
            if let activeBot {
                if #available(iOS 26.0, *) {
                    ToolbarItem(placement: .principal) {
                        botHeader(activeBot)
                    }
                    .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .principal) {
                        botHeader(activeBot)
                    }
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(action: startAskRelayChat) {
                    Image(systemName: "square.and.pencil")
                }
                .accessibilityLabel("Nouvelle discussion")
                .disabled(busy)
                Menu {
                    Button("Nouvelle discussion", action: startAskRelayChat)
                        .disabled(busy)
                    if activeBot != nil {
                        Button("Modifier le Bot") {
                            composerFocused = false
                            editingBot = true
                            createBotOpen = true
                        }
                    }
                    Button("Discussions") {
                        composerFocused = false
                        historyOpen = true
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel("Plus")
            }
        }
    }

    private var welcome: some View {
        VStack(spacing: 10) {
            Spacer(minLength: 120)
            if let activeBot {
                AskBotAvatar(shape: activeBot.shape, color: activeBot.color, size: 56)
            }
            Text(activeBot == nil ? "Que faisons-nous avancer aujourd’hui ?" : activeBot?.name ?? "")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Posez une question sur vos fiches, engagements ou réunions.")
                .font(.subheadline)
                .foregroundStyle(RelayTheme.muted(scheme))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
    }

    private var starterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(starters) { starter in
                    Button {
                        input = starter.prompt
                        send()
                    } label: {
                        Text(starter.label)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(RelayTheme.ink(scheme))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RelayTheme.surfaceSoft(scheme))
                            .clipShape(Capsule())
                    }
                    .disabled(busy)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private func turnView(_ turn: ChatTurn) -> some View {
        if turn.role == "user" {
            HStack {
                Spacer(minLength: 56)
                Text(turn.text)
                    .font(.body)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(scheme == .dark ? Color.white.opacity(0.12) : Color(red: 0.93, green: 0.93, blue: 0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if !turn.steps.isEmpty || (busy && turn.id == turns.last?.id) {
                    thinking(turn)
                }
                if !turn.text.isEmpty {
                    Text(turn.text)
                        .font(.body)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !turn.text.isEmpty && !(busy && turn.id == turns.last?.id) {
                    HStack(spacing: 16) {
                        Button {
                            UIPasteboard.general.string = turn.text
                            copied = true
                        } label: {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        }
                        .accessibilityLabel("Copier")
                    }
                    .font(.body)
                    .foregroundStyle(RelayTheme.muted(scheme))
                }
            }
        }
    }

    private func thinking(_ turn: ChatTurn) -> some View {
        let active = busy && turn.id == turns.last?.id
        let expanded = expandedSteps.contains(turn.id)
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                if expanded { expandedSteps.remove(turn.id) } else { expandedSteps.insert(turn.id) }
            } label: {
                HStack(spacing: 6) {
                    if active {
                        ShimmerLabel(text: activityLabel(turn, active: true))
                    } else {
                        Text(activityLabel(turn, active: false))
                            .font(.subheadline)
                            .foregroundStyle(RelayTheme.muted(scheme))
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(RelayTheme.muted(scheme))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }
            }
            .buttonStyle(.plain)
            if active, let detail = turn.steps.last(where: { $0.status == "running" })?.label {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(RelayTheme.muted(scheme))
            }
            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(turn.steps) { step in
                        Text(step.detail?.isEmpty == false ? "\(step.label) · \(step.detail ?? "")" : step.label)
                            .font(.footnote)
                            .foregroundStyle(RelayTheme.muted(scheme))
                    }
                }
                .padding(.leading, 2)
            }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                composerPlus
                composerField
                if showsSend {
                    composerSend
                } else {
                    composerMic
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            if let dictationError {
                Text(dictationError)
                    .font(.footnote)
                    .foregroundStyle(RelayTheme.danger)
                    .padding(.horizontal, 16)
            }
        }
        .background(scheme == .dark ? Color.white.opacity(0.08) : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(RelayTheme.ink(scheme).opacity(0.08), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.04), radius: 10, y: 2)
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .animation(.easeOut(duration: 0.16), value: showsSend)
        .onChange(of: input) { _, value in
            if dictating && value != dictationBase && !value.hasPrefix(dictationBase) {
                stopDictation()
            }
        }
    }

    private var showsSend: Bool {
        busy || !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var composerField: some View {
        TextField("Demander à…", text: $input, axis: .vertical)
            .lineLimit(1...6)
            .focused($composerFocused)
            .textInputAutocapitalization(.sentences)
            .autocorrectionDisabled()
            .font(.system(size: 17))
    }

    private var composerPlus: some View {
        Button {
            composerFocused = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(RelayTheme.ink(scheme))
                .frame(width: 32, height: 32)
        }
        .accessibilityLabel("Écrire")
    }

    private var composerMic: some View {
        Button {
            Task { await toggleDictation() }
        } label: {
            Image(systemName: dictating ? "mic.fill" : "mic")
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(dictating ? RelayTheme.accent : RelayTheme.ink(scheme))
                .frame(width: 36, height: 36)
        }
        .accessibilityLabel(dictating ? "Arrêter la dictée" : "Dictée")
    }

    private var composerSend: some View {
        Button(action: composerAction) {
            Image(systemName: busy ? "stop.fill" : "arrow.up")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: 36, height: 36)
                .background(RelayTheme.ink(scheme))
                .clipShape(Circle())
        }
        .disabled(!busy && !canSend)
        .accessibilityLabel(busy ? "Arrêter" : "Envoyer")
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                sidebarIconButton("magnifyingglass", label: "Rechercher") {
                    sidebarSearching.toggle()
                    if !sidebarSearching { sidebarSearch = "" }
                }
                Spacer()
                sidebarIconButton("plus", label: "Nouveau Bot") {
                    editingBot = false
                    createBotOpen = true
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            if sidebarSearching {
                TextField("Rechercher", text: $sidebarSearch)
                    .font(.system(size: 20))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
            }
            ScrollView(showsIndicators: true) {
                VStack(alignment: .leading, spacing: 0) {
                    sidebarTab("Accueil", icon: "square.grid.2x2", tab: "home")
                    sidebarTab("CRM", icon: "person.2", tab: "crm")
                    sidebarTab("Tâches", icon: "checkmark.square", tab: "tasks")
                    sidebarTab("Ask Relay", icon: "sparkles", tab: "assistant")
                    sidebarTab("Plus", icon: "ellipsis", tab: "more")
                    if !bots.isEmpty {
                        Text("Bots")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.45))
                            .padding(.horizontal, 22)
                            .padding(.top, 22)
                        ForEach(bots) { bot in
                            Button {
                                closeSidebar()
                                Task { await openBot(bot) }
                            } label: {
                                HStack(spacing: 12) {
                                    AskBotAvatar(shape: bot.shape, color: bot.color, size: 28)
                                    Text(bot.name)
                                        .font(.system(size: 20))
                                        .lineLimit(1)
                                        .foregroundStyle(.white)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                            }
                            .accessibilityLabel(bot.name)
                        }
                    }
                    if filteredConversations.isEmpty {
                        Text("Aucune discussion")
                            .font(.system(size: 20))
                            .foregroundStyle(Color.white.opacity(0.45))
                            .padding(.horizontal, 22)
                            .padding(.top, 26)
                    }
                    ForEach(filteredConversations) { conversation in
                        Button {
                            closeSidebar()
                            activeBotId = bots.first(where: { $0.conversationId == conversation.id })?.id
                            Task { await openConversation(conversation.id) }
                        } label: {
                            Text(conversation.title ?? "Discussion")
                                .font(.system(size: 20))
                                .lineLimit(1)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 16)
                        }
                    }
                }
                .padding(.top, 22)
                .padding(.bottom, 16)
            }
            HStack(alignment: .center, spacing: 12) {
                AskProfileAvatarButton(initial: accountInitial) {
                    accountMenuOpen.toggle()
                }
                Spacer(minLength: 12)
                Button {
                    closeSidebar()
                    startAskRelayChat()
                } label: {
                    Label("Chat", systemImage: "square.and.pencil")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .accessibilityLabel("Chat")
            }
            .frame(height: 49)
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .background(Color.black.ignoresSafeArea())
        .accessibilityIdentifier("ask-sidebar")
    }

    private func sidebarIconButton(_ systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(Color.white.opacity(0.08))
                .clipShape(Circle())
        }
        .accessibilityLabel(label)
    }

    private func sidebarTab(_ title: String, icon: String, tab: String) -> some View {
        Button {
            closeSidebar(focusComposer: false)
            NotificationCenter.default.post(name: .relaySelectTab, object: tab)
        } label: {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 22))
                    .frame(width: 28)
                Text(title)
                    .font(.system(size: 22))
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 15)
        }
    }

    private var filteredConversations: [AssistantConversationSummary] {
        let query = sidebarSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return conversations }
        return conversations.filter { ($0.title ?? "").localizedCaseInsensitiveContains(query) }
    }

    private var accountEmail: String {
        AskAccount.email(auth.session)
    }

    private var accountName: String {
        AskAccount.displayName(auth.session, fallback: workspace.name)
    }

    private var accountInitial: String {
        AskAccount.initial(auth.session, fallback: workspace.name)
    }

    private var preferredAppearance: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private func publishTabBarHidden() {
        NotificationCenter.default.post(name: .relayTabBarHidden, object: historyOpen || settingsOpen || composerFocused)
    }

    private func closeSidebar(focusComposer: Bool = true) {
        historyOpen = false
        sidebarSearching = false
        sidebarSearch = ""
        accountMenuOpen = false
        guard focusComposer else {
            composerFocused = false
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            guard !historyOpen else { return }
            composerFocused = true
        }
    }

    private var canSend: Bool {
        !busy && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func composerAction() {
        stopDictation()
        if busy { stop() } else { send() }
    }

    private func toggleDictation() async {
        dictationError = nil
        if dictating {
            await finishDictation()
            return
        }
        dictationBase = input
        do {
            try await dictation.start()
            dictating = true
        } catch {
            dictating = false
            dictation.cancel()
            dictationError = error.localizedDescription
        }
    }

    private func finishDictation() async {
        dictating = false
        do {
            let text = try await dictation.finish()
            let prefix = dictationBase.trimmingCharacters(in: .whitespacesAndNewlines)
            input = prefix.isEmpty ? text : prefix + " " + text
        } catch {
            dictation.cancel()
            dictationError = "La dictée n’est pas disponible."
        }
    }

    private func stopDictation() {
        dictation.cancel()
        dictating = false
    }

    private func activityLabel(_ turn: ChatTurn, active: Bool) -> String {
        if !active {
            if turn.failed { return "Réflexion interrompue" }
            guard let ms = turn.elapsedMs, ms > 0 else { return "Réfléchi" }
            let seconds = max(1, Int((ms / 1000).rounded()))
            return "Réfléchi pendant \(seconds) s"
        }
        if !turn.text.isEmpty { return "Rédaction" }
        let running = turn.steps.last(where: { $0.status == "running" })
        if running?.id.hasPrefix("tool-") == true { return "Recherche" }
        if running?.id.hasPrefix("model-") == true { return "Analyse" }
        return "Réflexion"
    }

    private var activeBot: AskBot? {
        bots.first(where: { $0.id == activeBotId })
    }

    private func botHeader(_ bot: AskBot) -> some View {
        HStack(spacing: 8) {
            AskBotAvatar(shape: bot.shape, color: bot.color, size: 28)
            Text(bot.name)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(RelayTheme.ink(scheme))
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(bot.name)
    }

    private func newChat() {
        stopDictation()
        stop()
        conversationId = nil
        turns = []
        input = ""
        expandedSteps = []
    }

    private func startAskRelayChat() {
        activeBotId = nil
        newChat()
    }

    private func saveBot(name: String, shape: AskBotShape, color: AskBotColor) {
        if editingBot, let activeBotId, let index = bots.firstIndex(where: { $0.id == activeBotId }) {
            bots[index].name = name
            bots[index].shape = shape
            bots[index].color = color
        } else {
            let bot = AskBot(id: UUID().uuidString, name: name, shape: shape, color: color, conversationId: nil)
            bots.insert(bot, at: 0)
            activeBotId = bot.id
            newChat()
            closeSidebar()
        }
        AskBotStore.save(bots, workspace: workspace.id)
        createBotOpen = false
        editingBot = false
    }

    private func openBot(_ bot: AskBot) async {
        activeBotId = bot.id
        if let conversationId = bot.conversationId {
            await openConversation(conversationId)
        } else {
            newChat()
        }
    }

    private func stop() {
        sendTask?.cancel()
        sendTask = nil
        busy = false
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
        copied = false
        input = ""
        composerFocused = false
        startedAt = Date()
        let assistantId = UUID().uuidString
        turns.append(ChatTurn(id: UUID().uuidString, role: "user", text: message, steps: [], sources: [], elapsedMs: nil, failed: false))
        turns.append(ChatTurn(id: assistantId, role: "assistant", text: "", steps: [], sources: [], elapsedMs: nil, failed: false))
        sendTask = Task {
            defer {
                busy = false
                sendTask = nil
            }
            do {
                try await deps.api.ask(workspace: workspace.id, message: message, conversationId: conversationId) { event in
                    apply(event, assistantId: assistantId)
                }
            } catch is CancellationError {
                updateAssistant(assistantId) { turn in
                    turn.failed = true
                    if turn.text.isEmpty { turn.text = "Réponse arrêtée." }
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
            if let activeBotId, let index = bots.firstIndex(where: { $0.id == activeBotId }), let id = event.id {
                bots[index].conversationId = id
                AskBotStore.save(bots, workspace: workspace.id)
            }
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

private struct ShimmerLabel: View {
    let text: String
    @State private var phase: CGFloat = -0.6

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .overlay {
                LinearGradient(
                    colors: [.clear, Color.primary.opacity(0.85), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .offset(x: phase * 90)
                .mask(Text(text).font(.subheadline))
            }
            .onAppear {
                withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                    phase = 1.2
                }
            }
    }
}
