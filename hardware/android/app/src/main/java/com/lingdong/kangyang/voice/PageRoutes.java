package com.lingdong.kangyang.voice;

/**
 * 页面路由常量（由 contract/pages/generate.py 从 pages.json 生成，请勿手改）。
 *
 * 与鸿蒙 PageRoutes.ets 同一事实来源；Android 侧仅作对照与埋点用。
 */
public final class PageRoutes {
    private PageRoutes() {}

    /** AnomalyAlertActivity → anomalyAlertView */
    public static final String ANOMALY_ALERT = "anomalyAlert";
    /** AvatarCropActivity → avatarCropView */
    public static final String AVATAR_CROP = "avatarCrop";
    /** BackgroundSettingsActivity → monitorView */
    public static final String BACKGROUND_SETTINGS = "monitor";
    /** BurnoutActivity → caregiverBurnoutView */
    public static final String BURNOUT = "burnout";
    /** CaregiverScriptsActivity → caregiverScriptsView */
    public static final String CAREGIVER_SCRIPTS = "caregiverScripts";
    /** CheckInActivity → checkInView */
    public static final String CHECK_IN = "checkIn";
    /** ClinicalToolsActivity → clinicalToolsView */
    public static final String CLINICAL_TOOLS = "clinicalTools";
    /** CloudVoiceActivity → voiceFullView */
    public static final String CLOUD_VOICE = "voiceFull";
    /** CoachConsultationsActivity → coachConsultationsView */
    public static final String COACH_CONSULTATIONS = "coachConsultations";
    /** CoachEscalationsActivity → coachEscalationsView */
    public static final String COACH_ESCALATIONS = "coachEscalations";
    /** CoachListActivity → coachesView */
    public static final String COACH_LIST = "coaches";
    /** CoachMainActivity → coachMainView */
    public static final String COACH_MAIN = "coachMain";
    /** CoachProfileActivity → coachDetailView */
    public static final String COACH_PROFILE = "coachDetail";
    /** CoachRegistrationActivity → coachRegistrationView */
    public static final String COACH_REGISTRATION = "coachRegistration";
    /** CommunicationRecordsActivity → communicationView */
    public static final String COMMUNICATION_RECORDS = "communication";
    /** ConsentPrivacyActivity → consentPrivacyView */
    public static final String CONSENT_PRIVACY = "consentPrivacy";
    /** ConstitutionTestActivity → constitutionTestView */
    public static final String CONSTITUTION_TEST = "constitutionTest";
    /** ConsultationChatActivity → consultationDetailView */
    public static final String CONSULTATION_CHAT = "consultationDetail";
    /** DailyGuidanceActivity → guidanceView */
    public static final String DAILY_GUIDANCE = "guidance";
    /** DailyReportActivity → dailyReportView */
    public static final String DAILY_REPORT = "dailyReport";
    /** DeviceCapabilitiesActivity → deviceCapabilitiesView */
    public static final String DEVICE_CAPABILITIES = "deviceCaps";
    /** DevicePwdSetupActivity → devicePwdView */
    public static final String DEVICE_PWD_SETUP = "devicePwd";
    /** DevicesActivity → devicesView */
    public static final String DEVICES = "devices";
    /** DialectActivity → dialectView */
    public static final String DIALECT = "dialect";
    /** DiseaseStrategyActivity → diseaseStrategyView */
    public static final String DISEASE_STRATEGY = "diseaseStrategy";
    /** EcgMeasureActivity → ecgView */
    public static final String ECG_MEASURE = "ecg";
    /** ElderLocationActivity → elderLocationView */
    public static final String ELDER_LOCATION = "elderLocation";
    /** ElderLocationHomeActivity → elderLocationView */
    public static final String ELDER_LOCATION_HOME = "elderLocation";
    /** ElderLocationRecordsActivity → elderLocationView */
    public static final String ELDER_LOCATION_RECORDS = "elderLocation";
    /** ExtraMetricDetailActivity → metricDetailView */
    public static final String EXTRA_METRIC_DETAIL = "metricDetail";
    /** FamilyCareActivity → familyCareView */
    public static final String FAMILY_CARE = "familyCare";
    /** FamilyJoinRequestsActivity → inviteReviewView */
    public static final String FAMILY_JOIN_REQUESTS = "inviteReview";
    /** FirstCheckActivity → firstCheckView */
    public static final String FIRST_CHECK = "firstCheck";
    /** FollowUpPlanActivity → followUpPlanView */
    public static final String FOLLOW_UP_PLAN = "followUpPlan";
    /** GeofenceActivity → geofenceView */
    public static final String GEOFENCE = "geofence";
    /** GoalsTasksActivity → goalsView */
    public static final String GOALS_TASKS = "goals";
    /** HealthAnalysisActivity → healthAnalysisView */
    public static final String HEALTH_ANALYSIS = "healthAnalysis";
    /** HealthArchiveActivity → archiveView */
    public static final String HEALTH_ARCHIVE = "archive";
    /** HealthStatusActivity → healthStatusView */
    public static final String HEALTH_STATUS = "healthStatus";
    /** HistoryActivity → historyView */
    public static final String HISTORY = "history";
    /** InstallPromptActivity → installHelpView */
    public static final String INSTALL_PROMPT = "installHelp";
    /** InviteFamilyActivity → inviteLandingView */
    public static final String INVITE_FAMILY = "inviteLanding";
    /** JoinFamilyActivity → inviteJoinView */
    public static final String JOIN_FAMILY = "inviteJoin";
    /** LiveLocationActivity → liveLocationView */
    public static final String LIVE_LOCATION = "liveLocation";
    /** LoginActivity → loginView */
    public static final String LOGIN = "login";
    /** MainActivity → homeView */
    public static final String MAIN = "home";
    /** MedicationRecordActivity → medicationRecordView */
    public static final String MEDICATION_RECORD = "medicationRecord";
    /** MedicineConsultActivity → medicineConsultView */
    public static final String MEDICINE_CONSULT = "medicineConsult";
    /** MembershipActivity → membershipView */
    public static final String MEMBERSHIP = "membership";
    /** MetricDetailActivity → metricDetailView */
    public static final String METRIC_DETAIL = "metricDetail";
    /** MyCareActivity → myCareView */
    public static final String MY_CARE = "myCare";
    /** OnboardingActivity → onboardingView */
    public static final String ONBOARDING = "onboarding";
    /** OtherServicesActivity → otherServicesView */
    public static final String OTHER_SERVICES = "otherServices";
    /** PendingApprovalActivity → pendingHomeView */
    public static final String PENDING_APPROVAL = "pendingHome";
    /** PermissionSetupActivity → permissionSetupView */
    public static final String PERMISSION_SETUP = "permissionSetup";
    /** PrivacyActivity → consentPrivacyView */
    public static final String PRIVACY = "consentPrivacy";
    /** PrivateKbActivity → privateKbView */
    public static final String PRIVATE_KB = "privateKb";
    /** RealtimeVoiceActivity → realtimeVoiceView */
    public static final String REALTIME_VOICE = "realtimeVoice";
    /** RecordsCenterActivity → familyRecordsView */
    public static final String RECORDS_CENTER = "familyRecords";
    /** ReferralActivity → referralView */
    public static final String REFERRAL = "referral";
    /** RegisterActivity → registerView */
    public static final String REGISTER = "register";
    /** RobotBindActivity → robotBindView */
    public static final String ROBOT_BIND = "robotBind";
    /** ServiceHubActivity → serviceHubView */
    public static final String SERVICE_HUB = "serviceHub";
    /** SettingsActivity → settingsView */
    public static final String SETTINGS = "settings";
    /** ShareCardActivity → shareCardView */
    public static final String SHARE_CARD = "shareCard";
    /** SosActivity → sosView */
    public static final String SOS = "sos";
    /** TokenCenterActivity → tokenCenterView */
    public static final String TOKEN_CENTER = "tokenCenter";
    /** TongueActivity → tongueView */
    public static final String TONGUE = "tongue";
    /** UnifiedCoachActivity → unifiedCoachView */
    public static final String UNIFIED_COACH = "unifiedCoach";
    /** UnifiedUserActivity → unifiedUserView */
    public static final String UNIFIED_USER = "unifiedUser";
    /** UserConsultationsActivity → coachConsultationsView */
    public static final String USER_CONSULTATIONS = "coachConsultations";
    /** UserEscalationActivity → escalationListView */
    public static final String USER_ESCALATION = "escalations";
    /** VoiceActivity → chatView */
    public static final String VOICE = "chat";
    /** VoiceHistoryActivity → voiceHistoryView */
    public static final String VOICE_HISTORY = "voiceHistory";
    /** VoiceRobotActivity → voiceRobotView */
    public static final String VOICE_ROBOT = "voiceRobot";
    /** WakePhraseActivity → wakePhraseView */
    public static final String WAKE_PHRASE = "wakePhrase";
    /** WeeklyStoryActivity → weeklyStoryView */
    public static final String WEEKLY_STORY = "weeklyStory";
    /** WomenHealthActivity → womenView */
    public static final String WOMEN_HEALTH = "women";
    /** XiaozhiBindActivity → xiaozhiBindView */
    public static final String XIAOZHI_BIND = "xiaozhiBind";
    /** YuchengRingActivity → ringView */
    public static final String YUCHENG_RING = "ring";
}
