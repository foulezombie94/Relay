import SwiftUI

struct AskCreateBotSheet: View {
    var existing: AskBot?
    var onCancel: () -> Void
    var onSave: (String, AskBotShape, AskBotColor) -> Void

    @State private var name: String
    @State private var shape: AskBotShape
    @State private var color: AskBotColor
    @FocusState private var nameFocused: Bool

    init(
        existing: AskBot?,
        onCancel: @escaping () -> Void,
        onSave: @escaping (String, AskBotShape, AskBotColor) -> Void
    ) {
        self.existing = existing
        self.onCancel = onCancel
        self.onSave = onSave
        _name = State(initialValue: existing?.name ?? "")
        _shape = State(initialValue: existing?.shape ?? .pill)
        _color = State(initialValue: existing?.color ?? .teal)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Text(existing == nil ? "Créer un nouveau Bot" : "Modifier le Bot")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                }
                .overlay(alignment: .trailing) {
                    Button(action: onCancel) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.7))
                            .frame(width: 28, height: 28)
                    }
                    .accessibilityLabel("Fermer")
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)

                AskBotAvatar(shape: shape, color: color, size: 84)
                    .padding(.top, 18)
                    .padding(.bottom, 18)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Nom")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.55))
                    TextField("", text: $name, prompt: Text("Nommez votre Bot").foregroundStyle(Color.white.opacity(0.38)))
                        .focused($nameFocused)
                        .textInputAutocapitalization(.words)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityLabel("Nommez votre Bot")
                }
                .padding(.horizontal, 16)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Avatar")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.55))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 12) {
                        ForEach(AskBotShape.allCases) { item in
                            Button {
                                shape = item
                            } label: {
                                AskBotAvatar(shape: item, color: color, size: 36)
                                    .padding(4)
                                    .background(shape == item ? Color.white.opacity(0.12) : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Forme \(item.rawValue)")
                            .accessibilityAddTraits(shape == item ? .isSelected : [])
                        }
                    }
                    HStack(spacing: 8) {
                        ForEach(AskBotColor.allCases) { item in
                            Button {
                                color = item
                            } label: {
                                Circle()
                                    .fill(item.color)
                                    .frame(width: 22, height: 22)
                                    .overlay {
                                        Circle()
                                            .stroke(Color.white, lineWidth: color == item ? 2 : 0)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Couleur \(item.rawValue)")
                            .accessibilityAddTraits(color == item ? .isSelected : [])
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(14)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.top, 16)

                HStack(spacing: 10) {
                    Button("Annuler", action: onCancel)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Color.white.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Button(existing == nil ? "Créer" : "Enregistrer") {
                        onSave(trimmedName, shape, color)
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(trimmedName.isEmpty ? Color.white.opacity(0.35) : .black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(trimmedName.isEmpty ? Color.white.opacity(0.12) : Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .disabled(trimmedName.isEmpty)
                    .accessibilityLabel(existing == nil ? "Créer" : "Enregistrer")
                }
                .padding(16)
            }
            .background(Color(red: 0.11, green: 0.11, blue: 0.12))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(.horizontal, 18)
        }
        .onAppear {
            if let existing {
                name = existing.name
                shape = existing.shape
                color = existing.color
            }
            nameFocused = true
        }
    }
}
