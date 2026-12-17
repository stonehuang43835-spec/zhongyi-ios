//
//  PageRoutes.swift
//  由 contract/pages/generate.py 从 pages.json 生成，请勿手改。
//

import Foundation

enum PageRoutes {
    /// AnomalyAlertActivity → anomalyAlertView
    static let anomaly_alert = "anomalyAlert"
    /// AvatarCropActivity → avatarCropView
    static let avatar_crop = "avatarCrop"
    /// BackgroundSettingsActivity → monitorView
    static let background_settings = "monitor"
    /// BurnoutActivity → caregiverBurnoutView
    static let burnout = "burnout"
    /// CaregiverScriptsActivity → caregiverScriptsView
    static let caregiver_scripts = "caregiverScripts"
    /// CheckInActivity → checkInView
    static let check_in = "checkIn"
    /// ClinicalToolsActivity → clinicalToolsView
    static let clinical_tools = "clinicalTools"
    /// CloudVoiceActivity → voiceFullView
    static let cloud_voice = "voiceFull"
    /// CoachConsultationsActivity → coachConsultationsView
    static let coach_consultations = "coachConsultations"
    /// CoachEscalationsActivity → coachEscalationsView
    static let coach_escalations = "coachEscalations"
    /// CoachListActivity → coachesView
    static let coach_list = "coaches"
    /// CoachMainActivity → coachMainView
    static let coach_main = "coachMain"
    /// CoachProfileActivity → coachDetailView
    static let coach_profile = "coachDetail"
    /// CoachRegistrationActivity → coachRegistrationView
    static let coach_registration = "coachRegistration"
    /// CommunicationRecordsActivity → communicationView
    static let communication_records = "communication"
    /// ConsentPrivacyActivity → consentPrivacyView
    static let consent_privacy = "consentPrivacy"
    /// ConstitutionTestActivity → constitutionTestView
    static let constitution_test = "constitutionTest"
    /// ConsultationChatActivity → consultationDetailView
    static let consultation_chat = "consultationDetail"
    /// DailyGuidanceActivity → guidanceView
    static let daily_guidance = "guidance"
    /// DailyReportActivity → dailyReportView
    static let daily_report = "dailyReport"
    /// DeviceCapabilitiesActivity → deviceCapabilitiesView
    static let device_capabilities = "deviceCaps"
    /// DevicePwdSetupActivity → devicePwdView
    static let device_pwd_setup = "devicePwd"
    /// DevicesActivity → devicesView
    static let devices = "devices"
    /// DialectActivity → dialectView
    static let dialect = "dialect"
    /// DiseaseStrategyActivity → diseaseStrategyView
    static let disease_strategy = "diseaseStrategy"
    /// EcgMeasureActivity → ecgView
    static let ecg_measure = "ecg"
    /// ElderLocationActivity → elderLocationView
    static let elder_location = "elderLocation"
    /// ElderLocationHomeActivity → elderLocationView
    static let elder_location_home = "elderLocation"
    /// ElderLocationRecordsActivity → elderLocationView
    static let elder_location_records = "elderLocation"
    /// ExtraMetricDetailActivity → metricDetailView
    static let extra_metric_detail = "metricDetail"
    /// FamilyCareActivity → familyCareView
    static let family_care = "familyCare"
    /// FamilyJoinRequestsActivity → inviteReviewView
    static let family_join_requests = "inviteReview"
    /// FirstCheckActivity → firstCheckView
    static let first_check = "firstCheck"
    /// FollowUpPlanActivity → followUpPlanView
    static let follow_up_plan = "followUpPlan"
    /// GeofenceActivity → geofenceView
    static let geofence = "geofence"
    /// GoalsTasksActivity → goalsView
    static let goals_tasks = "goals"
    /// HealthAnalysisActivity → healthAnalysisView
    static let health_analysis = "healthAnalysis"
    /// HealthArchiveActivity → archiveView
    static let health_archive = "archive"
    /// HealthStatusActivity → healthStatusView
    static let health_status = "healthStatus"
    /// FocusWeightActivity → focusWeightView
    static let focus_weight = "focusWeight"
    /// HistoryActivity → historyView
    static let history = "history"
    /// InstallPromptActivity → installHelpView
    static let install_prompt = "installHelp"
    /// InviteFamilyActivity → inviteLandingView
    static let invite_family = "inviteLanding"
    /// JoinFamilyActivity → inviteJoinView
    static let join_family = "inviteJoin"
    /// LiveLocationActivity → liveLocationView
    static let live_location = "liveLocation"
    /// LoginActivity → loginView
    static let login = "login"
    /// MainActivity → homeView
    static let main = "home"
    /// MedicationRecordActivity → medicationRecordView
    static let medication_record = "medicationRecord"
    /// ReminderSettingsActivity → ReminderSettingsView（2026-12-15：全程序 14 类提醒设置）
    static let reminder_settings = "reminderSettings"
    /// MedicineConsultActivity → medicineConsultView
    static let medicine_consult = "medicineConsult"
    /// MembershipActivity → membershipView
    static let membership = "membership"
    /// MetricDetailActivity → metricDetailView
    static let metric_detail = "metricDetail"
    /// MyCareActivity → myCareView
    static let my_care = "myCare"
    /// OnboardingActivity → onboardingView
    static let onboarding = "onboarding"
    /// OtherServicesActivity → otherServicesView
    static let other_services = "otherServices"
    /// PendingApprovalActivity → pendingHomeView
    static let pending_approval = "pendingHome"
    /// PermissionSetupActivity → permissionSetupView
    static let permission_setup = "permissionSetup"
    /// PrivacyActivity → consentPrivacyView
    static let privacy = "consentPrivacy"
    /// PrivateKbActivity → privateKbView
    static let private_kb = "privateKb"
    /// RealtimeVoiceActivity → realtimeVoiceView
    static let realtime_voice = "realtimeVoice"
    /// RecordsCenterActivity → familyRecordsView
    static let records_center = "familyRecords"
    /// CareHubActivity 无对应 Android Activity；就医转介单在 Android 是 `ReferralActivity`，
    /// 在 iOS 由 `CareHubView` 承担（见 Features/Care/CareHubView.swift）。
    static let care_hub = "careHub"
    /// 推荐有礼（iOS 独有页面；Android 无对应 Activity，
    /// 其「推荐有礼」菜单实际打开的是就医转介单 ReferralActivity）
    static let referral = "referral"
    /// RegisterActivity → registerView
    static let register = "register"
    /// RobotBindActivity → robotBindView
    static let robot_bind = "robotBind"
    /// ServiceHubActivity → serviceHubView
    static let service_hub = "serviceHub"
    /// SettingsActivity → settingsView
    static let settings = "settings"
    /// ShareCardActivity → shareCardView
    static let share_card = "shareCard"
    /// SosActivity → sosView
    static let sos = "sos"
    /// TokenCenterActivity → tokenCenterView
    static let token_center = "tokenCenter"
    /// TongueActivity → tongueView
    static let tongue = "tongue"
    /// UnifiedCoachActivity → unifiedCoachView
    static let unified_coach = "unifiedCoach"
    /// UnifiedUserActivity → unifiedUserView
    static let unified_user = "unifiedUser"
    /// UserConsultationsActivity → coachConsultationsView
    static let user_consultations = "coachConsultations"
    /// UserEscalationActivity → escalationListView
    static let user_escalation = "escalations"
    /// VoiceActivity → chatView
    static let voice = "chat"
    /// VoiceHistoryActivity → voiceHistoryView
    static let voice_history = "voiceHistory"
    /// VoiceRecordActivity → voiceRecordView
    static let voice_record = "voiceRecord"
    /// VoiceRobotActivity → voiceRobotView
    static let voice_robot = "voiceRobot"
    /// WakePhraseActivity → wakePhraseView
    static let wake_phrase = "wakePhrase"
    /// WeeklyStoryActivity → weeklyStoryView
    static let weekly_story = "weeklyStory"
    /// WomenHealthActivity → womenView
    static let women_health = "women"
    /// XiaozhiBindActivity → xiaozhiBindView
    static let xiaozhi_bind = "xiaozhiBind"
    /// YuchengRingActivity → ringView
    static let yucheng_ring = "ring"

    /// Android 页面名 → 鸿蒙路由
    static let androidToRoute: [String: String] = [
        "AnomalyAlertActivity": "anomalyAlert",
        "AvatarCropActivity": "avatarCrop",
        "BackgroundSettingsActivity": "monitor",
        "BurnoutActivity": "burnout",
        "CaregiverScriptsActivity": "caregiverScripts",
        "CheckInActivity": "checkIn",
        "ClinicalToolsActivity": "clinicalTools",
        "CloudVoiceActivity": "voiceFull",
        "CoachConsultationsActivity": "coachConsultations",
        "CoachEscalationsActivity": "coachEscalations",
        "CoachListActivity": "coaches",
        "CoachMainActivity": "coachMain",
        "CoachProfileActivity": "coachDetail",
        "CoachRegistrationActivity": "coachRegistration",
        "CommunicationRecordsActivity": "communication",
        "ConsentPrivacyActivity": "consentPrivacy",
        "ConstitutionTestActivity": "constitutionTest",
        "ConsultationChatActivity": "consultationDetail",
        "DailyGuidanceActivity": "guidance",
        "DailyReportActivity": "dailyReport",
        "DeviceCapabilitiesActivity": "deviceCaps",
        "DevicePwdSetupActivity": "devicePwd",
        "DevicesActivity": "devices",
        "DialectActivity": "dialect",
        "DiseaseStrategyActivity": "diseaseStrategy",
        "EcgMeasureActivity": "ecg",
        "ElderLocationActivity": "elderLocation",
        "ElderLocationHomeActivity": "elderLocation",
        "ElderLocationRecordsActivity": "elderLocation",
        "ExtraMetricDetailActivity": "metricDetail",
        "FamilyCareActivity": "familyCare",
        "FamilyJoinRequestsActivity": "inviteReview",
        "FirstCheckActivity": "firstCheck",
        "FollowUpPlanActivity": "followUpPlan",
        "GeofenceActivity": "geofence",
        "GoalsTasksActivity": "goals",
        "HealthAnalysisActivity": "healthAnalysis",
        "HealthArchiveActivity": "archive",
        "HealthStatusActivity": "healthStatus",
        "FocusWeightActivity": "focusWeight",
        "HistoryActivity": "history",
        "InstallPromptActivity": "installHelp",
        "InviteFamilyActivity": "inviteLanding",
        "JoinFamilyActivity": "inviteJoin",
        "LiveLocationActivity": "liveLocation",
        "LoginActivity": "login",
        "MainActivity": "home",
        "MedicationRecordActivity": "medicationRecord",
        "ReminderSettingsActivity": "reminderSettings",
        "MedicineConsultActivity": "medicineConsult",
        "MembershipActivity": "membership",
        "MetricDetailActivity": "metricDetail",
        "MyCareActivity": "myCare",
        "OnboardingActivity": "onboarding",
        "OtherServicesActivity": "otherServices",
        "PendingApprovalActivity": "pendingHome",
        "PermissionSetupActivity": "permissionSetup",
        "PrivacyActivity": "consentPrivacy",
        "PrivateKbActivity": "privateKb",
        "RealtimeVoiceActivity": "realtimeVoice",
        "RecordsCenterActivity": "familyRecords",
        // ReferralActivity 是「就医转介单」（/care/referral），不是「推荐有礼」
    "ReferralActivity": "careHub",
        "RegisterActivity": "register",
        "RobotBindActivity": "robotBind",
        "ServiceHubActivity": "serviceHub",
        "SettingsActivity": "settings",
        "ShareCardActivity": "shareCard",
        "SosActivity": "sos",
        "TokenCenterActivity": "tokenCenter",
        "TongueActivity": "tongue",
        "UnifiedCoachActivity": "unifiedCoach",
        "UnifiedUserActivity": "unifiedUser",
        "UserConsultationsActivity": "coachConsultations",
        "UserEscalationActivity": "escalations",
        "VoiceActivity": "chat",
        "VoiceHistoryActivity": "voiceHistory",
        "VoiceRecordActivity": "voiceRecord",
        "VoiceRobotActivity": "voiceRobot",
        "WakePhraseActivity": "wakePhrase",
        "WeeklyStoryActivity": "weeklyStory",
        "WomenHealthActivity": "women",
        "XiaozhiBindActivity": "xiaozhiBind",
        "YuchengRingActivity": "ring",
    ]
}
