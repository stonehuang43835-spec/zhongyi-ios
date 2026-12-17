import SwiftUI

/// 演示/截图模式的路由宿主。
///
/// <p>**为什么需要它**（2026-12-14 实测）：<br>
/// `RootView` 在 `session.isCoach == true` 时直接渲染 `CoachWorkbenchView`，
/// **完全绕过 `-demoRoute`** —— 于是 `-demoRoute coachescalations` 截出来的是工作台，
/// 不是工单页；XCUITest 也因此在错误的页面上找元素。</p>
///
/// <p>修法：演示模式下若存在 `-demoRoute`，优先渲染本宿主，
/// 由它按路由分发到目标页。这样无论 role 是 user 还是 coach，
/// 深链都一定生效。</p>
struct DemoRouteHost: View {
    var body: some View {
        if let route = DemoMode.route {
            DemoRouteDestination(route: route)
        } else {
            EmptyState(icon: "questionmark.circle", title: "未知演示页面")
        }
    }
}

/// 路由 → 页面的映射表。
///
/// <p>与 CI workflow 的 `CORE_ROUTES` / `FULL_ROUTES` 一一对应；
/// 新增页面时必须在这里登记，否则该页永远拿不到布局证据。</p>
struct DemoRouteDestination: View {
    let route: String

    var body: some View {
        switch route {
        case "metric": MetricDetailView(metric: .heartRate)
        case "health": HealthStatusLoaderView()
        case "focusweight": FocusWeightView(memberId: DemoMode.memberId)
        case "realtimevoice": VoiceSheet()
        case "unifieduser": ProfileTabView()
        case "voicerobot": VoiceRobotView()
        case "smsauth": SmsAuthView()
        case "permissionsetup": PermissionSetupView()
        case "mycare": MyCareView(tab: .constant(0), onVoice: {})
        case "login": LoginView()
        case "followupplan": FollowUpPlanView()
        case "devicepwdsetup": DevicePwdSetupView(mac: "", deviceId: "demo", deviceName: "演示设备", force: false)
        case "coachregistration": CoachRegistrationView()
        // 2026-12-16（第 193 轮）：策略页原先没有 demo 路由，CI 永远采集不到它。
        case "diseasestrategy": DiseaseStrategyView()
        case "tongue": TongueView()
        case "membership": MembershipView()
        case "tokens": TokenCenterView()
        case "voicehistory": VoiceHistoryView()
        case "privatekb": PrivateKbView()
        case "medicine": MedicineConsultView()
        case "xiaozhibind": XiaozhiBindView()
        case "pending": PendingApprovalView()
        case "capabilities": DeviceCapabilitiesView()
        case "weekly": WeeklyStoryView()
        case "scripts": CaregiverScriptsView()
        case "dialect": DialectView()
        case "sos": SosView()
        case "checkin": CheckInView()
        case "burnout": BurnoutView()
        case "locationrecords": ElderLocationRecordsView()
        case "geofence": GeofenceView()
        case "livelocation": LiveLocationView()
        case "robotbind": RobotBindView()
        case "family": FamilyView()
        case "device": DevicesView()
        case "records": RecordsCenterView()
        case "coach": CoachesView()
        case "guide": DailyGuidanceView()
        case "register": RegisterView()
        case "onboarding": OnboardingView()
        case "report": DailyReportView()
        case "goals": GoalsTasksView()
        case "join": JoinFamilyView()
        // 2026-12-15（第 170 轮）：就医转介单在 iOS 由 CareHubView 承担，
        // Android 的 ReferralActivity 实际是这个页面（不是「推荐有礼」）。
        case "careHub": CareHubView()
        case "referral": ReferralView()
        case "share": ShareCardView()
        case "history": ConversationHistoryView()
        case "clinical": ClinicalToolsView()
        case "constitutiontest": ConstitutionTestView()
        case "ecg": EcgMeasureView()
        case "firstcheck": FirstCheckView()
        case "women": WomenHealthView()
        case "alerts": AlertsView()
        case "privacy": PrivacyView()
        case "privacysettings": PrivacyConsentView()
        case "monitor": MonitorSettingsView()
        case "voicecommand": VoiceCommandView()
        case "escalations": EscalationsView()
        case "about": AboutView()
        case "hub": ServiceHubView()
        case "avatar": AvatarView()
        case "legal": LegalView(document: LegalLibrary.privacy)
        case "install": InstallGuideView()
        case "archive": HealthArchiveView()
        case "voice": VoiceFullView()
        case "consent": ConsentView()

        // 2026-12-13/14 新增 19 页的截图路由
        case "medication": MedicationRecordView()
        case "remindersettings": ReminderSettingsView()
        case "consultationchat":
            ConsultationChatView(mode: "user", consultationId: "demo-c1")
        case "extrametric":
            ExtraMetricDetailView(metricType: "met", metricLabel: "MET", metricUnit: "MET")
        case "wearable": WearableNativeView()
        case "otherservices": OtherServicesView()
        case "familycare": FamilyCareView()
        case "background": BackgroundSettingsView()
        case "userescalation": UserEscalationView()
        case "elderlocationhome": ElderLocationHomeView()
        case "anomaly":
            AnomalyAlertView(metric: "blood_pressure", label: "血压",
                             value: "168/102", message: "静息复测仍偏高，建议尽快就医评估。",
                             level: "2 级（中度）")
        case "wakephrase": WakePhraseView()
        case "capabilityprobe": DeviceCapabilityProbeView()
        case "coachlogin": CoachLoginView()
        case "coachworkbench": CoachWorkbenchView()
        case "coachconsultations": CoachConsultationsWorkbenchView()
        case "coachescalations": CoachEscalationsManageView()
        case "coachprofile": CoachProfileEditView()

        default: EmptyState(icon: "questionmark.circle", title: "未知演示页面")
        }
    }
}
