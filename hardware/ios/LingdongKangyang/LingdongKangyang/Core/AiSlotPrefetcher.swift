import Foundation

/// iOS AI 时段预取（2026-12-20）。
///
/// 规则：AI 栏目按 2 小时时段、边界前约 1 分钟预取，边界到点从缓存切换。
/// 覆盖：dailyGuidance（康养准则/行动/方案）、healthOverview + healthOverviewAi（健康概览/AI）、
/// morning（首页问候）。iOS 没有 Android 式常驻后台服务，本实现只在 App 活跃期间运行；
/// 后台执行限制见 docs/wearable-rules-master-2026-12-20.md。
@MainActor
final class AiSlotPrefetcher {
    static let shared = AiSlotPrefetcher()

    private let session = SessionStore.shared
    private var task: Task<Void, Never>?
    private var lastBoundary: Date?
    private var lastMemberId: String?
    private var lastLanguage: String?

    private init() {}

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(nanoseconds: 30_000_000_000)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func tick() async {
        guard let token = session.token, !token.isEmpty,
              let memberId = session.memberId, !memberId.isEmpty else { return }
        let language = session.language
        if lastMemberId != memberId || lastLanguage != language {
            lastBoundary = nil
            lastMemberId = memberId
            lastLanguage = language
        }
        let now = Date()
        let boundary = AiSlot.nextBoundary(after: now)
        guard boundary.timeIntervalSince(now) <= 60, boundary != lastBoundary else { return }
        // 同一 boundary 只触发一次；失败不在 30 秒轮询里重复烧 AI。
        lastBoundary = boundary
        await prefetchNext(slot: AiSlot.next(after: now), boundary: boundary,
                           memberId: memberId, token: token, language: language)
    }

    private func prefetchNext(slot: Int, boundary: Date,
                              memberId: String, token: String, language: String) async {
        let api = HealthAPI(token: token, language: language)
        async let guidanceTask = try? await api.dailyGuidance(memberId: memberId, refresh: true, slot: slot)
        async let overviewTask = try? await api.healthOverview(memberId: memberId, refresh: true)
        async let aiTask = try? await api.healthOverviewAi(memberId: memberId, refresh: true)
        async let morningTask = try? await api.morning()

        let guidance = await guidanceTask
        let overview = await overviewTask
        let ai = await aiTask
        let morning = await morningTask

        if let guidance {
            AiSlotCache.shared.save(guidance, kind: .guidance, memberId: memberId,
                                    language: language, slot: slot)
        }
        if let overview {
            AiSlotCache.shared.save(overview, kind: .healthOverview, memberId: memberId,
                                    language: language, slot: slot)
        }
        if let ai {
            AiSlotCache.shared.save(ai, kind: .healthOverviewAi, memberId: memberId,
                                    language: language, slot: slot)
        }
        if let morning {
            AiSlotCache.shared.save(morning, kind: .morning, memberId: memberId,
                                    language: language, slot: slot)
        }

        let delay = max(0, boundary.timeIntervalSinceNow)
        Task { @MainActor in
            if delay > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            NotificationCenter.default.post(name: .aiSlotChanged, object: nil)
        }
    }
}
