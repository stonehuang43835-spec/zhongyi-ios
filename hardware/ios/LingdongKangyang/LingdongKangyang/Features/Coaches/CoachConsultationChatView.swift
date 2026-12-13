import SwiftUI

/// 康养师 · 会话页（iOS）——工作台内进入的**专业端**会话。
///
/// 复用已实现的 `ConsultationChatView`（它已支持 `mode: "coach"` →
/// `/api/v1/professional/consultations/{id}[/messages]`），
/// 这里只做一层语义化包装，避免在多个入口重复拼参数。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct CoachConsultationChatView: View {
    let consultationId: String
    var initialTitle: String = ""

    var body: some View {
        ConsultationChatView(mode: "coach",
                             consultationId: consultationId,
                             initialTitle: initialTitle)
    }
}
