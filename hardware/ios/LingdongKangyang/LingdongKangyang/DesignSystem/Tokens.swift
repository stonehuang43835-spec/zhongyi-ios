import SwiftUI

/// 设计 tokens 与 Android `care_*` 一一对应，见 docs/cross-platform-ui-parity.md。
enum Tokens {
    static let background = Color(hex: 0xF6F5FD)
    static let card = Color.white
    static let ink = Color(hex: 0x20212F)
    static let sub = Color(hex: 0x73758A)
    static let muted = Color(hex: 0xA6A8BA)
    static let purple = Color(hex: 0x6C5CE7)
    static let purpleDeep = Color(hex: 0x5140C8)
    static let purpleSoft = Color(hex: 0xDCD5FF)
    static let lavender = Color(hex: 0xEEECFF)
    static let hermes = Color(hex: 0xF37021)
    static let border = Color(hex: 0xE9E7F5)
    static let chipBorder = Color(hex: 0xE6E3F4)
    static let tileFill = Color(hex: 0xFBFAFF)
    static let tileBorder = Color(hex: 0xEDEAF8)
    static let soft = Color(hex: 0xF9F8FF)
    static let green = Color(hex: 0x2E6B57)

    static let radius: CGFloat = 22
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
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 46)
                .background(enabled ? Tokens.purple : Tokens.purple.opacity(0.4))
                .clipShape(Capsule())
        }
        .disabled(!enabled)
    }
}
