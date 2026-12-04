import SwiftUI

/// 组件规格严格对照 Android `NativeUi`：
/// sectionTitle 15 bold、chip 10、ghostButton 12 / 42 / 22、input 13 / 16 / soft、iconCircle 40 / 19、
/// eyebrow 9 bold / 字距 0.16em、title 24 bold、body 12 sub。
struct SectionTitle: View {
    let title: String
    var action: String?
    var onAction: (() -> Void)?

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Spacer()
            if let action {
                Button(action) { onAction?() }
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.purple)
            }
        }
    }
}

struct Chip: View {
    let text: String
    var tint: Color = Tokens.purple

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(tint == Tokens.purple ? Tokens.purpleDeep : tint)
            .padding(.horizontal, 10)
            .frame(minHeight: 26)
            .background(Tokens.card)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Tokens.chipBorder, lineWidth: 1))
    }
}

struct MetricTile: View {
    let label: String
    let value: String
    var unit: String = ""
    var tone: Color = Tokens.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(Tokens.sub)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(tone)
                if !unit.isEmpty {
                    Text(unit).font(.system(size: 9)).foregroundStyle(Tokens.muted)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GhostButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 14)) }
                Text(title).font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(Tokens.purpleDeep)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 42)
            .background(Tokens.lavender)
            .clipShape(Capsule())
        }
    }
}

struct InputField: View {
    let placeholder: String
    @Binding var text: String
    var secure: Bool = false

    var body: some View {
        Group {
            if secure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Tokens.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Tokens.soft)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct LoadingBar: View {
    var body: some View {
        ProgressView()
            .tint(Tokens.purple)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    var message: String = ""

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 28))
                .foregroundStyle(Tokens.purple.opacity(0.6))
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Tokens.ink)
            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.sub)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
    }
}

struct Banner: View {
    let text: String
    var tone: Color = Tokens.hermes

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(tone)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(tone.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct IconCircle: View {
    let systemName: String
    var tint: Color = Tokens.purple
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.475, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.12))
            .clipShape(Circle())
    }
}

/// 统一页面头：eyebrow 9 bold / 字距 0.16em、标题 24 bold、副标题 body 12 sub（对应 NativeUi.eyebrow/title/body）。
struct PageHeader: View {
    let eyebrow: String
    let title: String
    var subtitle: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(eyebrow)
                .font(.system(size: 9, weight: .bold))
                .tracking(1.44)
                .foregroundStyle(Tokens.purple)
            Text(title)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Tokens.ink)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 统一的分段胶囊（档案/会员/体检周期等页面的横向切换）。
struct SegmentPills<Item: Hashable>: View {
    let items: [(Item, String)]
    @Binding var selection: Item
    var tint: Color = Tokens.purple

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    Button {
                        selection = item.0
                    } label: {
                        Text(item.1)
                            .font(.system(size: 13, weight: selection == item.0 ? .semibold : .regular))
                            .foregroundStyle(selection == item.0 ? .white : Tokens.ink)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(selection == item.0 ? tint : Tokens.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(selection == item.0 ? Color.clear : Tokens.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
