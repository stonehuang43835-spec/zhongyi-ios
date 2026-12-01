import SwiftUI

/// 档案页：概览 + 分栏将在后续提交按 docs/android-full-page-inventory.md 逐页补齐。
struct ArchiveTabView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                EmptyState(
                    icon: "doc.text",
                    title: "档案页待接入",
                    message: "档案（概览/分栏/趋势/体检/文档/时间线）按清单逐页实现。"
                )
                .padding(24)
            }
            .navigationTitle("档案")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
