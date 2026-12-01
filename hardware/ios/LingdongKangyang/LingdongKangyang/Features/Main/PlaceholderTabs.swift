import SwiftUI

/// 占位页：接口层已就绪，页面将在后续提交按 docs/android-full-page-inventory.md 逐页补齐。
struct ChatTabView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                EmptyState(
                    icon: "bubble.left.and.bubble.right",
                    title: "问询页待接入",
                    message: "本期先打通接口层与设计系统；问询页（默认问题、气泡、附件、SSE 流式、402 引导）随后补齐。"
                )
                .padding(24)
            }
            .navigationTitle("问询")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ArchiveTabView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                EmptyState(
                    icon: "doc.text",
                    title: "档案页待接入",
                    message: "档案（概览/13 个分栏/趋势/体检/文档/时间线）按清单逐页实现。"
                )
                .padding(24)
            }
            .navigationTitle("档案")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ProfileTabView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                VStack(spacing: 16) {
                    EmptyState(
                        icon: "person.crop.circle",
                        title: session.memberId ?? "未登录",
                        message: "我的页（会员/服务菜单/智能穿戴/语言/长辈模式/退出登录）随后补齐。"
                    )
                    Button("退出登录") { session.logout() }
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.hermes)
                    Spacer()
                }
                .padding(24)
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
