import SwiftUI

enum AskBotShape: String, Codable, CaseIterable, Identifiable {
    case circle, blob, squircle, diamond, pill, hexagon, tilt
    case egg, rounded, play, house, flower, cloud

    var id: String { rawValue }
}

enum AskBotColor: String, Codable, CaseIterable, Identifiable {
    case white, brown, red, orange, gold, green, teal, blue, purple, pink, gray

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .white: Color(red: 0.96, green: 0.96, blue: 0.96)
        case .brown: Color(red: 0.62, green: 0.42, blue: 0.24)
        case .red: Color(red: 0.89, green: 0.24, blue: 0.24)
        case .orange: Color(red: 0.95, green: 0.52, blue: 0.16)
        case .gold: Color(red: 0.93, green: 0.68, blue: 0.16)
        case .green: Color(red: 0.22, green: 0.70, blue: 0.32)
        case .teal: Color(red: 0.18, green: 0.76, blue: 0.70)
        case .blue: Color(red: 0.20, green: 0.48, blue: 0.93)
        case .purple: Color(red: 0.55, green: 0.36, blue: 0.93)
        case .pink: Color(red: 0.91, green: 0.36, blue: 0.62)
        case .gray: Color(red: 0.62, green: 0.62, blue: 0.64)
        }
    }
}

struct AskBot: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var shape: AskBotShape
    var color: AskBotColor
    var conversationId: String?
}

enum AskBotStore {
    private static func key(_ workspace: String) -> String { "relay.ask.bots.\(workspace)" }

    static func load(workspace: String) -> [AskBot] {
        guard let data = UserDefaults.standard.data(forKey: key(workspace)) else { return [] }
        return (try? JSONDecoder().decode([AskBot].self, from: data)) ?? []
    }

    static func save(_ bots: [AskBot], workspace: String) {
        guard let data = try? JSONEncoder().encode(bots) else { return }
        UserDefaults.standard.set(data, forKey: key(workspace))
    }
}

struct AskBotAvatar: View {
    var shape: AskBotShape
    var color: AskBotColor
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            AskBotShapeView(shape: shape)
                .fill(color.color)
            HStack(spacing: size * 0.12) {
                Capsule()
                    .fill(Color.black.opacity(0.82))
                    .frame(width: size * 0.09, height: size * 0.22)
                    .rotationEffect(.degrees(-8))
                Capsule()
                    .fill(Color.black.opacity(0.82))
                    .frame(width: size * 0.09, height: size * 0.22)
                    .rotationEffect(.degrees(8))
            }
            .offset(y: size * 0.02)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct AskBotShapeView: Shape {
    var shape: AskBotShape

    func path(in rect: CGRect) -> Path {
        switch shape {
        case .circle:
            return Path(ellipseIn: rect.insetBy(dx: rect.width * 0.08, dy: rect.height * 0.08))
        case .blob:
            return blob(in: rect, pinch: 0.08)
        case .squircle:
            return Path(roundedRect: rect.insetBy(dx: rect.width * 0.1, dy: rect.height * 0.1), cornerRadius: rect.width * 0.22, style: .continuous)
        case .diamond:
            return diamond(in: rect)
        case .pill:
            return Path(roundedRect: rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.22), cornerRadius: rect.height * 0.28, style: .continuous)
        case .hexagon:
            return polygon(in: rect, sides: 6, rotation: .degrees(-90))
        case .tilt:
            return blob(in: rect, pinch: 0.16)
        case .egg:
            return Path(ellipseIn: CGRect(x: rect.minX + rect.width * 0.16, y: rect.minY + rect.height * 0.06, width: rect.width * 0.68, height: rect.height * 0.88))
        case .rounded:
            return Path(roundedRect: rect.insetBy(dx: rect.width * 0.12, dy: rect.height * 0.16), cornerRadius: rect.width * 0.16, style: .continuous)
        case .play:
            return play(in: rect)
        case .house:
            return house(in: rect)
        case .flower:
            return flower(in: rect)
        case .cloud:
            return cloud(in: rect)
        }
    }

    private func blob(in rect: CGRect, pinch: CGFloat) -> Path {
        var path = Path()
        let inset = rect.insetBy(dx: rect.width * 0.08, dy: rect.height * 0.1)
        path.move(to: CGPoint(x: inset.midX, y: inset.minY))
        path.addCurve(
            to: CGPoint(x: inset.maxX, y: inset.midY),
            control1: CGPoint(x: inset.maxX - inset.width * pinch, y: inset.minY),
            control2: CGPoint(x: inset.maxX, y: inset.minY + inset.height * 0.28)
        )
        path.addCurve(
            to: CGPoint(x: inset.midX, y: inset.maxY),
            control1: CGPoint(x: inset.maxX, y: inset.maxY - inset.height * 0.18),
            control2: CGPoint(x: inset.midX + inset.width * 0.28, y: inset.maxY)
        )
        path.addCurve(
            to: CGPoint(x: inset.minX, y: inset.midY),
            control1: CGPoint(x: inset.minX + inset.width * 0.22, y: inset.maxY),
            control2: CGPoint(x: inset.minX, y: inset.maxY - inset.height * 0.22)
        )
        path.addCurve(
            to: CGPoint(x: inset.midX, y: inset.minY),
            control1: CGPoint(x: inset.minX, y: inset.minY + inset.height * 0.22),
            control2: CGPoint(x: inset.minX + inset.width * (0.28 + pinch), y: inset.minY)
        )
        path.closeSubpath()
        return path
    }

    private func diamond(in rect: CGRect) -> Path {
        let inset = rect.insetBy(dx: rect.width * 0.12, dy: rect.height * 0.12)
        var path = Path()
        path.move(to: CGPoint(x: inset.midX, y: inset.minY))
        path.addLine(to: CGPoint(x: inset.maxX, y: inset.midY))
        path.addLine(to: CGPoint(x: inset.midX, y: inset.maxY))
        path.addLine(to: CGPoint(x: inset.minX, y: inset.midY))
        path.closeSubpath()
        return path
    }

    private func polygon(in rect: CGRect, sides: Int, rotation: Angle) -> Path {
        let inset = rect.insetBy(dx: rect.width * 0.1, dy: rect.height * 0.1)
        let center = CGPoint(x: inset.midX, y: inset.midY)
        let radius = min(inset.width, inset.height) / 2
        var path = Path()
        for index in 0..<sides {
            let angle = rotation.radians + (Double(index) * 2 * Double.pi / Double(sides))
            let point = CGPoint(x: center.x + CGFloat(cos(angle)) * radius, y: center.y + CGFloat(sin(angle)) * radius)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    private func play(in rect: CGRect) -> Path {
        let inset = rect.insetBy(dx: rect.width * 0.16, dy: rect.height * 0.14)
        var path = Path()
        path.move(to: CGPoint(x: inset.minX, y: inset.minY))
        path.addLine(to: CGPoint(x: inset.maxX, y: inset.midY))
        path.addLine(to: CGPoint(x: inset.minX, y: inset.maxY))
        path.closeSubpath()
        return path
    }

    private func house(in rect: CGRect) -> Path {
        let inset = rect.insetBy(dx: rect.width * 0.14, dy: rect.height * 0.1)
        var path = Path()
        path.move(to: CGPoint(x: inset.midX, y: inset.minY))
        path.addLine(to: CGPoint(x: inset.maxX, y: inset.minY + inset.height * 0.38))
        path.addLine(to: CGPoint(x: inset.maxX, y: inset.maxY))
        path.addLine(to: CGPoint(x: inset.minX, y: inset.maxY))
        path.addLine(to: CGPoint(x: inset.minX, y: inset.minY + inset.height * 0.38))
        path.closeSubpath()
        return path
    }

    private func flower(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let petal = min(rect.width, rect.height) * 0.22
        for index in 0..<6 {
            let angle = Double(index) * Double.pi / 3
            let point = CGPoint(
                x: center.x + CGFloat(cos(angle)) * petal * 1.15,
                y: center.y + CGFloat(sin(angle)) * petal * 1.15
            )
            path.addEllipse(in: CGRect(x: point.x - petal, y: point.y - petal, width: petal * 2, height: petal * 2))
        }
        path.addEllipse(in: CGRect(x: center.x - petal, y: center.y - petal, width: petal * 2, height: petal * 2))
        return path
    }

    private func cloud(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.addEllipse(in: CGRect(x: rect.minX + w * 0.08, y: rect.minY + h * 0.38, width: w * 0.42, height: h * 0.4))
        path.addEllipse(in: CGRect(x: rect.minX + w * 0.28, y: rect.minY + h * 0.18, width: w * 0.46, height: h * 0.46))
        path.addEllipse(in: CGRect(x: rect.minX + w * 0.5, y: rect.minY + h * 0.36, width: w * 0.4, height: h * 0.4))
        path.addRoundedRect(
            in: CGRect(x: rect.minX + w * 0.16, y: rect.minY + h * 0.48, width: w * 0.68, height: h * 0.32),
            cornerSize: CGSize(width: h * 0.16, height: h * 0.16)
        )
        return path
    }
}
