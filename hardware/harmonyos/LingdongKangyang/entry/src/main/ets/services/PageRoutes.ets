/**
 * 页面路由常量（由 contract/pages/generate.py 从 pages.json 生成，请勿手改）。
 *
 * 用法：this.page = PageRoutes.MEDICATION_RECORD;
 */
export class PageRoutes {
  /** AnomalyAlertActivity → anomalyAlertView */
  static readonly ANOMALY_ALERT: string = 'anomalyAlert';
  /** AvatarCropActivity → avatarCropView */
  static readonly AVATAR_CROP: string = 'avatarCrop';
  /** BackgroundSettingsActivity → monitorView */
  static readonly BACKGROUND_SETTINGS: string = 'monitor';
  /** BurnoutActivity → caregiverBurnoutView */
  static readonly BURNOUT: string = 'burnout';
  /** CaregiverScriptsActivity → caregiverScriptsView */
  static readonly CAREGIVER_SCRIPTS: string = 'caregiverScripts';
  /** CheckInActivity → checkInView */
  static readonly CHECK_IN: string = 'checkIn';
  /** ClinicalToolsActivity → clinicalToolsView */
  static readonly CLINICAL_TOOLS: string = 'clinicalTools';
  /** CloudVoiceActivity → voiceFullView */
  static readonly CLOUD_VOICE: string = 'voiceFull';
  /** CoachConsultationsActivity → coachConsultationsView */
  static readonly COACH_CONSULTATIONS: string = 'coachConsultations';
  /** CoachEscalationsActivity → coachEscalationsView */
  static readonly COACH_ESCALATIONS: string = 'coachEscalations';
  /** CoachListActivity → coachesView */
  static readonly COACH_LIST: string = 'coaches';
  /** CoachMainActivity → coachMainView */
  static readonly COACH_MAIN: string = 'coachMain';
  /** CoachProfileActivity → coachDetailView */
  static readonly COACH_PROFILE: string = 'coachDetail';
  /** CoachRegistrationActivity → coachRegistrationView */
  static readonly COACH_REGISTRATION: string = 'coachRegistration';
  /** CommunicationRecordsActivity → communicationView */
  static readonly COMMUNICATION_RECORDS: string = 'communication';
  /** ConsentPrivacyActivity → consentPrivacyView */
  static readonly CONSENT_PRIVACY: string = 'consentPrivacy';
  /** ConstitutionTestActivity → constitutionTestView */
  static readonly CONSTITUTION_TEST: string = 'constitutionTest';
  /** ConsultationChatActivity → consultationDetailView */
  static readonly CONSULTATION_CHAT: string = 'consultationDetail';
  /** DailyGuidanceActivity → guidanceView */
  static readonly DAILY_GUIDANCE: string = 'guidance';
  /** DailyReportActivity → dailyReportView */
  static readonly DAILY_REPORT: string = 'dailyReport';
  /** DeviceCapabilitiesActivity → deviceCapabilitiesView */
  static readonly DEVICE_CAPABILITIES: string = 'deviceCaps';
  /** DevicePwdSetupActivity → devicePwdView */
  static readonly DEVICE_PWD_SETUP: string = 'devicePwd';
  /** DevicesActivity → devicesView */
  static readonly DEVICES: string = 'devices';
  /** DialectActivity → dialectView */
  static readonly DIALECT: string = 'dialect';
  /** DiseaseStrategyActivity → diseaseStrategyView */
  static readonly DISEASE_STRATEGY: string = 'diseaseStrategy';
  /** EcgMeasureActivity → ecgView */
  static readonly ECG_MEASURE: string = 'ecg';
  /** ElderLocationActivity → elderLocationView */
  static readonly ELDER_LOCATION: string = 'elderLocation';
  /** ElderLocationHomeActivity → elderLocationView */
  static readonly ELDER_LOCATION_HOME: string = 'elderLocation';
  /** ElderLocationRecordsActivity → elderLocationView */
  static readonly ELDER_LOCATION_RECORDS: string = 'elderLocation';
  /** ExtraMetricDetailActivity → metricDetailView */
  static readonly EXTRA_METRIC_DETAIL: string = 'metricDetail';
  /** FamilyCareActivity → familyCareView */
  static readonly FAMILY_CARE: string = 'familyCare';
  /** FamilyJoinRequestsActivity → inviteReviewView */
  static readonly FAMILY_JOIN_REQUESTS: string = 'inviteReview';
  /** FirstCheckActivity → firstCheckView */
  static readonly FIRST_CHECK: string = 'firstCheck';
  /** FollowUpPlanActivity → followUpPlanView */
  static readonly FOLLOW_UP_PLAN: string = 'followUpPlan';
  /** GeofenceActivity → geofenceView */
  static readonly GEOFENCE: string = 'geofence';
  /** GoalsTasksActivity → goalsView */
  static readonly GOALS_TASKS: string = 'goals';
  /** HealthAnalysisActivity → healthAnalysisView */
  static readonly HEALTH_ANALYSIS: string = 'healthAnalysis';
  /** HealthArchiveActivity → archiveView */
  static readonly HEALTH_ARCHIVE: string = 'archive';
  /** HealthStatusActivity → healthStatusView */
  static readonly HEALTH_STATUS: string = 'healthStatus';
  /** HistoryActivity → historyView */
  static readonly HISTORY: string = 'history';
  /** InstallPromptActivity → installHelpView */
  static readonly INSTALL_PROMPT: string = 'installHelp';
  /** InviteFamilyActivity → inviteLandingView */
  static readonly INVITE_FAMILY: string = 'inviteLanding';
  /** JoinFamilyActivity → inviteJoinView */
  static readonly JOIN_FAMILY: string = 'inviteJoin';
  /** LiveLocationActivity → liveLocationView */
  static readonly LIVE_LOCATION: string = 'liveLocation';
  /** LoginActivity → loginView */
  static readonly LOGIN: string = 'login';
  /** MainActivity → homeView */
  static readonly MAIN: string = 'home';
  /** MedicationRecordActivity → medicationRecordView */
  static readonly MEDICATION_RECORD: string = 'medicationRecord';
  /** MedicineConsultActivity → medicineConsultView */
  static readonly MEDICINE_CONSULT: string = 'medicineConsult';
  /** MembershipActivity → membershipView */
  static readonly MEMBERSHIP: string = 'membership';
  /** MetricDetailActivity → metricDetailView */
  static readonly METRIC_DETAIL: string = 'metricDetail';
  /** MyCareActivity → myCareView */
  static readonly MY_CARE: string = 'myCare';
  /** OnboardingActivity → onboardingView */
  static readonly ONBOARDING: string = 'onboarding';
  /** OtherServicesActivity → otherServicesView */
  static readonly OTHER_SERVICES: string = 'otherServices';
  /** PendingApprovalActivity → pendingHomeView */
  static readonly PENDING_APPROVAL: string = 'pendingHome';
  /** PermissionSetupActivity → permissionSetupView */
  static readonly PERMISSION_SETUP: string = 'permissionSetup';
  /** PrivacyActivity → consentPrivacyView */
  static readonly PRIVACY: string = 'consentPrivacy';
  /** PrivateKbActivity → privateKbView */
  static readonly PRIVATE_KB: string = 'privateKb';
  /** RealtimeVoiceActivity → realtimeVoiceView */
  static readonly REALTIME_VOICE: string = 'realtimeVoice';
  /** RecordsCenterActivity → familyRecordsView */
  static readonly RECORDS_CENTER: string = 'familyRecords';
  /** ReferralActivity → referralView */
  static readonly REFERRAL: string = 'referral';
  /** RegisterActivity → registerView */
  static readonly REGISTER: string = 'register';
  /** RobotBindActivity → robotBindView */
  static readonly ROBOT_BIND: string = 'robotBind';
  /** ServiceHubActivity → serviceHubView */
  static readonly SERVICE_HUB: string = 'serviceHub';
  /** SettingsActivity → settingsView */
  static readonly SETTINGS: string = 'settings';
  /** ShareCardActivity → shareCardView */
  static readonly SHARE_CARD: string = 'shareCard';
  /** SosActivity → sosView */
  static readonly SOS: string = 'sos';
  /** TokenCenterActivity → tokenCenterView */
  static readonly TOKEN_CENTER: string = 'tokenCenter';
  /** TongueActivity → tongueView */
  static readonly TONGUE: string = 'tongue';
  /** UnifiedCoachActivity → unifiedCoachView */
  static readonly UNIFIED_COACH: string = 'unifiedCoach';
  /** UnifiedUserActivity → unifiedUserView */
  static readonly UNIFIED_USER: string = 'unifiedUser';
  /** UserConsultationsActivity → coachConsultationsView */
  static readonly USER_CONSULTATIONS: string = 'coachConsultations';
  /** UserEscalationActivity → escalationListView */
  static readonly USER_ESCALATION: string = 'escalations';
  /** VoiceActivity → chatView */
  static readonly VOICE: string = 'chat';
  /** VoiceHistoryActivity → voiceHistoryView */
  static readonly VOICE_HISTORY: string = 'voiceHistory';
  /** VoiceRobotActivity → voiceRobotView */
  static readonly VOICE_ROBOT: string = 'voiceRobot';
  /** WakePhraseActivity → wakePhraseView */
  static readonly WAKE_PHRASE: string = 'wakePhrase';
  /** WeeklyStoryActivity → weeklyStoryView */
  static readonly WEEKLY_STORY: string = 'weeklyStory';
  /** WomenHealthActivity → womenView */
  static readonly WOMEN_HEALTH: string = 'women';
  /** XiaozhiBindActivity → xiaozhiBindView */
  static readonly XIAOZHI_BIND: string = 'xiaozhiBind';
  /** YuchengRingActivity → ringView */
  static readonly YUCHENG_RING: string = 'ring';

  /** Android 页面名 → 鸿蒙路由 */
  static readonly ANDROID_TO_ROUTE: Record<string, string> = {
    'AnomalyAlertActivity': 'anomalyAlert',
    'AvatarCropActivity': 'avatarCrop',
    'BackgroundSettingsActivity': 'monitor',
    'BurnoutActivity': 'burnout',
    'CaregiverScriptsActivity': 'caregiverScripts',
    'CheckInActivity': 'checkIn',
    'ClinicalToolsActivity': 'clinicalTools',
    'CloudVoiceActivity': 'voiceFull',
    'CoachConsultationsActivity': 'coachConsultations',
    'CoachEscalationsActivity': 'coachEscalations',
    'CoachListActivity': 'coaches',
    'CoachMainActivity': 'coachMain',
    'CoachProfileActivity': 'coachDetail',
    'CoachRegistrationActivity': 'coachRegistration',
    'CommunicationRecordsActivity': 'communication',
    'ConsentPrivacyActivity': 'consentPrivacy',
    'ConstitutionTestActivity': 'constitutionTest',
    'ConsultationChatActivity': 'consultationDetail',
    'DailyGuidanceActivity': 'guidance',
    'DailyReportActivity': 'dailyReport',
    'DeviceCapabilitiesActivity': 'deviceCaps',
    'DevicePwdSetupActivity': 'devicePwd',
    'DevicesActivity': 'devices',
    'DialectActivity': 'dialect',
    'DiseaseStrategyActivity': 'diseaseStrategy',
    'EcgMeasureActivity': 'ecg',
    'ElderLocationActivity': 'elderLocation',
    'ElderLocationHomeActivity': 'elderLocation',
    'ElderLocationRecordsActivity': 'elderLocation',
    'ExtraMetricDetailActivity': 'metricDetail',
    'FamilyCareActivity': 'familyCare',
    'FamilyJoinRequestsActivity': 'inviteReview',
    'FirstCheckActivity': 'firstCheck',
    'FollowUpPlanActivity': 'followUpPlan',
    'GeofenceActivity': 'geofence',
    'GoalsTasksActivity': 'goals',
    'HealthAnalysisActivity': 'healthAnalysis',
    'HealthArchiveActivity': 'archive',
    'HealthStatusActivity': 'healthStatus',
    'HistoryActivity': 'history',
    'InstallPromptActivity': 'installHelp',
    'InviteFamilyActivity': 'inviteLanding',
    'JoinFamilyActivity': 'inviteJoin',
    'LiveLocationActivity': 'liveLocation',
    'LoginActivity': 'login',
    'MainActivity': 'home',
    'MedicationRecordActivity': 'medicationRecord',
    'MedicineConsultActivity': 'medicineConsult',
    'MembershipActivity': 'membership',
    'MetricDetailActivity': 'metricDetail',
    'MyCareActivity': 'myCare',
    'OnboardingActivity': 'onboarding',
    'OtherServicesActivity': 'otherServices',
    'PendingApprovalActivity': 'pendingHome',
    'PermissionSetupActivity': 'permissionSetup',
    'PrivacyActivity': 'consentPrivacy',
    'PrivateKbActivity': 'privateKb',
    'RealtimeVoiceActivity': 'realtimeVoice',
    'RecordsCenterActivity': 'familyRecords',
    'ReferralActivity': 'referral',
    'RegisterActivity': 'register',
    'RobotBindActivity': 'robotBind',
    'ServiceHubActivity': 'serviceHub',
    'SettingsActivity': 'settings',
    'ShareCardActivity': 'shareCard',
    'SosActivity': 'sos',
    'TokenCenterActivity': 'tokenCenter',
    'TongueActivity': 'tongue',
    'UnifiedCoachActivity': 'unifiedCoach',
    'UnifiedUserActivity': 'unifiedUser',
    'UserConsultationsActivity': 'coachConsultations',
    'UserEscalationActivity': 'escalations',
    'VoiceActivity': 'chat',
    'VoiceHistoryActivity': 'voiceHistory',
    'VoiceRobotActivity': 'voiceRobot',
    'WakePhraseActivity': 'wakePhrase',
    'WeeklyStoryActivity': 'weeklyStory',
    'WomenHealthActivity': 'women',
    'XiaozhiBindActivity': 'xiaozhiBind',
    'YuchengRingActivity': 'ring',
  };
}
