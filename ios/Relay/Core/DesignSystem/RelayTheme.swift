import SwiftUI

enum RelayTheme {
    static let accent = Color(red: 0x27 / 255, green: 0x83 / 255, blue: 0xDE / 255)
    static let danger = Color(red: 0xC4 / 255, green: 0x55 / 255, blue: 0x4D / 255)
    static let delivery = Color(red: 0x20 / 255, green: 0x2D / 255, blue: 0x48 / 255)

    static let radiusControl: CGFloat = 6
    static let radiusCard: CGFloat = 14
    static let controlHeight: CGFloat = 44
    static let spacingXS: CGFloat = 4
    static let spacingS: CGFloat = 8
    static let spacingM: CGFloat = 12
    static let spacingL: CGFloat = 16
    static let spacingXL: CGFloat = 24

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0x19 / 255, green: 0x19 / 255, blue: 0x19 / 255) : .white
    }

    static func surfaceSoft(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0x20 / 255, green: 0x20 / 255, blue: 0x20 / 255)
            : Color(red: 0xF9 / 255, green: 0xF8 / 255, blue: 0xF7 / 255)
    }

    static func ink(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0xE6 / 255, green: 0xE6 / 255, blue: 0xE4 / 255)
            : Color(red: 0x2C / 255, green: 0x2C / 255, blue: 0x2B / 255)
    }

    static func muted(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0xA6 / 255, green: 0xA3 / 255, blue: 0x9E / 255)
            : Color(red: 0x7D / 255, green: 0x7A / 255, blue: 0x75 / 255)
    }

    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0x33 / 255, green: 0x33 / 255, blue: 0x31 / 255)
            : Color(red: 0xE6 / 255, green: 0xE5 / 255, blue: 0xE3 / 255)
    }
}

struct RelayBackground: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content
            .background(RelayTheme.surfaceSoft(scheme).ignoresSafeArea())
            .foregroundStyle(RelayTheme.ink(scheme))
    }
}

extension View {
    func relayScreen() -> some View { modifier(RelayBackground()) }
}
