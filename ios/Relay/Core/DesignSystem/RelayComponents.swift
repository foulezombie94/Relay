import SwiftUI

struct RelayButton: View {
    enum Kind { case primary, secondary, danger, ghost }
    let title: String
    var kind: Kind = .primary
    var busy = false
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: RelayTheme.spacingS) {
                if busy { ProgressView().tint(kind == .primary ? .white : RelayTheme.accent) }
                Text(title).font(.body.weight(kind == .primary ? .medium : .regular))
            }
            .frame(maxWidth: .infinity, minHeight: RelayTheme.controlHeight)
            .padding(.horizontal, RelayTheme.spacingM)
            .background(background)
            .foregroundStyle(foreground)
            .overlay(
                RoundedRectangle(cornerRadius: RelayTheme.radiusControl)
                    .stroke(kind == .secondary ? RelayTheme.border(scheme) : .clear, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: RelayTheme.radiusControl))
        }
        .disabled(busy)
        .accessibilityAddTraits(.isButton)
    }

    private var background: Color {
        switch kind {
        case .primary: RelayTheme.accent
        case .secondary, .ghost: RelayTheme.surface(scheme)
        case .danger: RelayTheme.danger.opacity(0.12)
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary: Color(red: 0xF3 / 255, green: 0xF9 / 255, blue: 0xFD / 255)
        case .secondary, .ghost: RelayTheme.ink(scheme)
        case .danger: RelayTheme.danger
        }
    }
}

struct RelayIconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }
}

struct RelayTextField: View {
    let title: String
    @Binding var text: String
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: RelayTheme.spacingXS) {
            Text(title).font(.caption).foregroundStyle(RelayTheme.muted(scheme))
            Group {
                if isSecure {
                    SecureField(title, text: $text)
                } else {
                    TextField(title, text: $text)
                        .keyboardType(keyboard)
                        .textInputAutocapitalization(keyboard == .emailAddress ? .never : .sentences)
                        .autocorrectionDisabled(keyboard == .emailAddress)
                }
            }
            .padding(.horizontal, RelayTheme.spacingM)
            .frame(minHeight: RelayTheme.controlHeight)
            .background(RelayTheme.surface(scheme))
            .overlay(
                RoundedRectangle(cornerRadius: RelayTheme.radiusControl)
                    .stroke(RelayTheme.border(scheme), lineWidth: 1)
            )
        }
    }
}

struct RelaySearchField: View {
    @Binding var text: String
    var placeholder = "Rechercher"
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(RelayTheme.muted(scheme))
            TextField(placeholder, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, RelayTheme.spacingM)
        .frame(minHeight: 40)
        .background(RelayTheme.surface(scheme))
        .overlay(
            RoundedRectangle(cornerRadius: RelayTheme.radiusControl)
                .stroke(RelayTheme.border(scheme), lineWidth: 1)
        )
        .accessibilityLabel(placeholder)
    }
}

struct RelayCard<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        content
            .padding(RelayTheme.spacingL)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RelayTheme.surface(scheme))
            .overlay(
                RoundedRectangle(cornerRadius: RelayTheme.radiusCard)
                    .stroke(RelayTheme.border(scheme), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: RelayTheme.radiusCard))
    }
}

struct RelayBadge: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(RelayTheme.accent.opacity(0.12))
            .foregroundStyle(RelayTheme.accent)
            .clipShape(Capsule())
    }
}

struct RelayAvatar: View {
    let name: String
    var body: some View {
        Text(initials)
            .font(.caption.weight(.semibold))
            .frame(width: 32, height: 32)
            .background(RelayTheme.accent.opacity(0.15))
            .foregroundStyle(RelayTheme.accent)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
    private var initials: String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return letters.isEmpty ? "R" : String(letters).uppercased()
    }
}

struct RelayListRow: View {
    let title: String
    var subtitle: String?
    var trailing: String?
    var body: some View {
        HStack(spacing: RelayTheme.spacingM) {
            RelayAvatar(name: title)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let trailing { Text(trailing).font(.caption).foregroundStyle(.secondary) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct RelaySectionHeader: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct RelayEmptyState: View {
    let title: String
    var detail: String
    var body: some View {
        VStack(spacing: RelayTheme.spacingS) {
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(RelayTheme.spacingXL)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct RelayLoadingState: View {
    var label = "Chargement"
    var body: some View {
        ProgressView(label).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct RelayErrorState: View {
    let message: String
    var retry: (() -> Void)?
    var body: some View {
        VStack(spacing: RelayTheme.spacingM) {
            Text(message).multilineTextAlignment(.center)
            if let retry { RelayButton(title: "Réessayer", kind: .secondary, action: retry) }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct RelayToast: View {
    let message: String
    var body: some View {
        Text(message)
            .font(.subheadline)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
    }
}

struct RelayNavigationBar: ViewModifier {
    let title: String
    func body(content: Content) -> some View {
        content.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

extension View {
    func relayNavigationBar(_ title: String) -> some View {
        modifier(RelayNavigationBar(title: title))
    }
}
