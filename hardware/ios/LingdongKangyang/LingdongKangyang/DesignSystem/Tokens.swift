import SwiftUI

/// 设计 tokens 与 Android `care_*` 一一对应，见 docs/cross-platform-ui-parity.md。
enum Tokens {
    static let background = Color(hex: 0xF6F5FD)
    static let card = Color.white
    static let ink = Color(hex: 0x20212F)
    static let sub = Color(hex: 0x6B6C7E)
    static let purple = Color(hex: 0x6C5CE7)
    static let purpleSoft = Color(hex: 0xDCD5FF)
    static let hermes = Color(hex: 0xF37021)
    static let border = Color(hex: 0xE9E7F5)
    static let green = Color(hex: 0x2E9E6B)

    static let radius: CGFloat = 18
    static let padding: CGFloat = 16
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

struct HeroCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(Tokens.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tokens.card)
            .clipShape(RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous)
                    .stroke(Tokens.border, lineWidth: 1)
            )
    }
}

struct PrimaryButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(enabled ? Tokens.purple : Tokens.purple.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .disabled(!enabled)
    }
}
