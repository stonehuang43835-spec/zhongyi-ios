import { common, bundleManager, Want } from '@kit.AbilityKit';
import { i18n } from '@kit.LocalizationKit';
import { promptAction, componentSnapshot } from '@kit.ArkUI';
import { picker, fileIo } from '@kit.CoreFileKit';
import { ble } from '@kit.ConnectivityKit';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { wantAgent } from '@kit.AbilityKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { pasteboard } from '@kit.BasicServicesKit';
import { SpeechInput } from '../services/Speech';
import { BackBridge } from '../services/BackBridge';
import { localizeError } from '../services/L10nErrors';
import { RingSdk, RingFreeMetrics, RingSyncSnapshot } from '../services/RingSdk';
import { RingSync, RingSyncResult } from '../services/RingSync';
import { Tts } from '../services/Tts';
import { CloudVoice } from '../services/CloudVoice';
import { ElderLocationTracker } from '../services/ElderLocationTracker';
import { geoLocationManager } from '@kit.LocationKit';
import { SystemReminder, SystemReminderItem, PublishedSystemReminder } from '../services/SystemReminder';
import { image } from '@kit.ImageKit';
import { cameraPicker, camera } from '@kit.CameraKit';
import { generateBarcode, scanCore } from '@kit.ScanKit';
import { systemShare } from '@kit.ShareKit';
import { Notify } from '../services/Notify';
import { PendingNav } from '../services/PendingNav';
import { BpCalibration, BpCalibrationData } from '../services/BpCalibration';
import {
  BleDevice,
  EcgPushEvent,
  EcgPushEventKind,
  EcgSecondMeasurement,
  EcgDiagnosis,
  EcgWaveformData,
  WomenResult,
  WomenSetting,
  BloodPressureResult,
  BodyTempMeasurement
} from '@veepoo/vpble-sdk';
import {
  GuidanceAdvice,
  GuidanceSlot,
  ConsentStatus,
  ApiClient,
  AppVersionManifest,
  Checkup,
  CheckupItem,
  ChatAttachment,
  ChatData,
  ChatMessage,
  ConversationItem,
  ConversationMessage,
  EscalationTicket,
  ProviderConfigItem,
  InviteInfo,
  InviteValidation,
  InviteRequestItem,
  MyInviteRequestItem,
  InviteRedeemResult,
  DailyCareMorning,
  ReminderItem,
  DailyReport,
  DailyReportInput,
  DailyReportMeals,
  DailyReportActivity,
  DailyReportSymptom,
  TodayRemindersData,
  ReferralSummary,
  ReferralInvitee,
  DailyGuidance,
  CheckupAnalysis,
  MembershipQuota,
  MembershipFeatures,
  MembershipFeatureUsage,
  CheckupItemAnalysis,
  CheckupRiskDetailItem,
  ScoreRiskCap,
  ScoreRiskEvidence,
  ScoreDataAdequacy,
  MemberArchive,
  FamilyAlertItem,
  TongueHistoryItem,
  ProviderApiKeyVerify,
  VerifyResult,
  ModelConfigInput,
  Dossier,
  HealthDocument,
  HealthOverview,
  HealthOverviewAi,
  CareModeState,
  CareModeOption,
  HealthDimension,
  HealthAbnormalItem,
  WearablesSummary,
  WearableTypeSummary,
  WearableBloodPressure,
  WearableMetricItem,
  DeviceInterpretInput,
  DeviceInterpretResult,
  HealthEventInput,
  RingIngestMetric,
  CoachConsultation,
  CoachDetail,
  CoachListItem,
  CoachMessage,
  ConsultationRecord,
  DeviceInfo,
  FamilyInfo,
  FamilyMemberInfo,
  LocationSettingData,
  HealthGoal,
  MembershipPlan,
  MembershipStatus,
  VoiceRobotData,
  VoicePreset,
  ModelItem,
  ModelProviderItem,
  ModelSetting,
  MedicationSafetyData,
  PreventiveItem,
  QuestionnaireResult,
  TongueAnalysis,
  TongueDatasetStat,
  TongueDatasetStats,
  TongueSampleItem,
  TongueSamplePage,
  TongueBenchmark,
  TongueBenchmarkDataset,
  TriageResult,
  HealthTask,
  RebuildGoalsResult,
  WeeklyReport,
  HistoryItem,
  MemberPersona,
  PersonaPatch,
  PersonaGoalItem,
  PersonaConcern,
  ProfileUpdate,
  TimelineItem,
  TrendIndicator,
  TrendsData,
  ProfileItem,
  ProfileItemInput,
  ProfilePatch,
  BasicInfoPatch,
  LifestylePatch,
  ProfileArrayReplace,
  Member,
  MemberProfile,
  OnboardingData,
  OnboardingPersonal,
  OnboardingHistoryItem,
  VoiceUtteranceItem,
  SessionStore,
  getBaseUrl,
  setBaseUrl
} from '../services/Api';
import { RingAutoSync, RingAutoSyncHooks } from '../services/RingAutoSync';
import { fetchWeather, WeatherInfo } from '../services/WeatherService';
import { VoiceCommand, VoiceCommandInput, VoiceCommandResult } from '../services/VoiceCommand';
import { clinicalTools, serviceHubSections, CatalogEntry, CatalogSection } from '../services/PageCatalog';
import { ConsentApi, ConsentVersion, ConsentHistoryItem } from '../services/ConsentApi';
import { AvatarApi, AvatarUploadResult } from '../services/AvatarApi';
import { TokenApi, TokenProduct, TokenStatus, TokenOrder, TokenLedgerItem,
  tokenPacksFallback, isTokenRequiredError, parseTokenRequired, tokenFeaturePoints } from '../services/TokenApi';
import { membershipValidityText, membershipQuotaRows, membershipSeatsText, membershipNoQuotaHint, QuotaRow } from '../services/MembershipUi';
import { ProfessionalApi, ProfessionalProfile, ProfessionalConsultation, ProfessionalMessage, ProfessionalConsultationDetail, EscalationStats, EscalationDetail, EscalationNote } from '../services/ProfessionalApi';
import { RealtimeVoice, RealtimeEvent } from '../services/RealtimeVoice';
import { WakeWordService } from '../services/WakeWordService';

// ===== 1.2.18：全局主题 token 对齐 Android res/values/colors.xml（care_*）=====
const COLOR_BG: string = '#F6F5FD';
const COLOR_CARD: string = '#FFFFFF';
interface CareDialectData {
  dialect?: string;
  label?: string;
}

interface CareEnvelopeDialect {
  Data?: CareDialectData;
  data?: CareDialectData;
}

interface CarePrivacyLocation {
  enabled?: boolean;
}

interface CarePrivacyData {
  location?: CarePrivacyLocation;
}

interface CareEnvelopePrivacy {
  Data?: CarePrivacyData;
  data?: CarePrivacyData;
}

interface CareBurnoutQuestion {
  id?: string;
  text?: string;
}

interface CareBurnoutOption {
  value?: number;
  label?: string;
}

interface CareBurnoutLast {
  score?: number;
  level?: string;
}

interface CareBurnoutData {
  questions?: CareBurnoutQuestion[];
  options?: CareBurnoutOption[];
  max_score?: number;
  last?: CareBurnoutLast;
}

interface CareEnvelopeBurnout {
  Data?: CareBurnoutData;
  data?: CareBurnoutData;
}

interface CareReferralSection {
  title?: string;
  lines?: string[];
}

interface CareReferralData {
  title?: string;
  sections?: CareReferralSection[];
}

interface CareEnvelopeReferral {
  Data?: CareReferralData;
  data?: CareReferralData;
}

interface FirstCheckData {
  summary?: string;
  images?: FirstCheckImages;
}

interface FirstCheckImages {
  face?: string;
  tongue?: string;
}

interface FirstCheckEnvelope {
  Data?: FirstCheckData;
  data?: FirstCheckData;
}

interface FirstCheckHistoryItem {
  id?: string;
  check_date?: string;
  summary?: string;
}

interface FirstCheckHistoryData {
  items?: FirstCheckHistoryItem[];
}

interface FirstCheckHistoryEnvelope {
  Data?: FirstCheckHistoryData;
  data?: FirstCheckHistoryData;
}

interface CareWeeklyData {
  headline?: string;
  one_line?: string;
  items?: string[];
  suggestion?: string;
}

interface CareEnvelopeWeekly {
  Data?: CareWeeklyData;
  data?: CareWeeklyData;
}

interface CareMessageItem {
  content?: string;
  sender_name?: string;
}

interface CareMessagesData {
  items?: CareMessageItem[];
}

interface CareEnvelopeMessages {
  Data?: CareMessagesData;
  data?: CareMessagesData;
}

interface CareCelebrationItem {
  title?: string;
  date?: string;
  days_until?: number;
  text?: string;
}

interface CareCelebrationsData {
  items?: CareCelebrationItem[];
}

interface CareEnvelopeCelebrations {
  Data?: CareCelebrationsData;
  data?: CareCelebrationsData;
}

const COLOR_INK: string = '#20212F';
const COLOR_SUB: string = '#73758A';
const COLOR_MUTED: string = '#A6A8BA';
const COLOR_PURPLE: string = '#6C5CE7';
const COLOR_PURPLE_DEEP: string = '#5140C8';
const COLOR_LAVENDER: string = '#EEECFF';
const COLOR_BORDER: string = '#E9E7F5';
const COLOR_SOFT: string = '#F9F8FF';
const COLOR_MINT: string = '#DFF2EA';
const COLOR_GREEN: string = '#2E6B57';
const COLOR_ONLINE_GREEN: string = '#42B883';
const COLOR_PEACH: string = '#FFF0E6';
const COLOR_ORANGE: string = '#F39A5C';
const COLOR_RED: string = '#C8554B';
const COLOR_HERMES: string = '#F37021';
const COLOR_RISK_HIGH: string = '#B3261E';
const COLOR_RISK_MEDIUM: string = '#F37021';
const COLOR_RISK_LOW: string = '#6E8A7D';
const COLOR_RISK_UNKNOWN: string = '#8A87A0';
const FAMILY_ALERT_POLL_MS: number = 8000;
const FAMILY_ALERT_LIMIT: number = 30;
const ARCHIVE_CACHE_MS: number = 600000;
const TONGUE_MAX_EDGE: number = 1280;
const TONGUE_HISTORY_PAGE_SIZE: number = 20;

interface StrategyDisease {
  system?: string;
  disease?: string;
  indicators?: string;
  frequency?: string;
  warning_signs?: string;
  empathy_forbidden?: string;
}

interface StrategyRedFlag {
  signal?: string;
  possible?: string;
  action?: string;
  window?: string;
}

interface StrategyMatrixFile {
  diseases?: StrategyDisease[];
  red_flags?: StrategyRedFlag[];
}

interface PrivacyPayload {
  counts?: Record<string, number>;
  deleted?: Record<string, number>;
  audit_retained?: number;
}

interface PrivacyData extends PrivacyPayload {
  Data?: PrivacyPayload;
  data?: PrivacyPayload;
}

interface BleDeviceInfo {
  deviceId: string;
  name: string;
  rssi: number;
  services: string;
}

interface HomeMetricCell {
  type: string;
  label: string;
  value: string;
  unit: string;
  time: string;
  extra: string;
  abnormal: boolean;
}

interface RecentCacheEntry {
  item?: WearableMetricItem;
  at: number;
}

interface LastKnownPayload {
  data?: string;
  at?: number;
}

interface LastKnownResult {
  data: string;
  at: number;
}

interface HomeCachePayload {
  summary?: WearablesSummary;
  metrics?: WearableMetricItem[];
}

interface HealthCachePayload {
  overview?: HealthOverview;
  ai?: HealthOverviewAi;
}

interface TongueCachePayload {
  items?: TongueHistoryItem[];
  total?: number;
}

interface DedupeInfo {
  merged_count?: number;
  duplicate_count?: number;
  dedupe_group_size?: number;
}

interface CheckupView extends Checkup, DedupeInfo {
  dedupe_group_size?: number;
  merged_count?: number;
  duplicate_count?: number;
  is_ui_artifact?: boolean;
}

interface HealthDocumentView extends HealthDocument, DedupeInfo {
  analysis?: CheckupAnalysis;
  dedupe_group_size?: number;
  merged_count?: number;
}

interface TimelineItemView extends TimelineItem, DedupeInfo {
  evidence?: string;
  cohort_summary?: string;
  cohort_disclaimer?: string;
  dedupe_group_size?: number;
  merged_count?: number;
}

interface HistoryItemView extends HistoryItem, DedupeInfo {
  dedupe_group_size?: number;
  merged_count?: number;
}

interface ExtraMetricCard {
  type: string;
  label: string;
  value: string;
  unit: string;
  time: string;
}

interface ProfessionalForm {
  display_name: string;
  title: string;
  specialties: string[];
  introduction: string;
  price_cents: number;
}

interface EscalationStatusBody {
  status: string;
}

interface EscalationNoteBody {
  content: string;
}

interface HealthRiskRow {
  label: string;
  value: string;
  level: string;
  metric: string;
}

interface MetricPointRow {
  time: string;
  value: string;
}

interface ExtraMetricDefinition {
  type: string;
  label: string;
  unit: string;
  decimals: number;
}

interface ChartDayRow {
  label: string;
  valueText: string;
  percent: number;
}


/**
 * 「正在加载/解析/分析」统一提示：爱马仕橙 + 动态百分比（5→92% ease-out ≈25s，完成 100%）。
 * running=false 时隐藏；running 由 true→false 时先展示 100% 约 400ms 再隐藏（完成态可见）。
 * 兼容旧用法：不传 running 时默认 true（挂载即开始，卸载自动清理）。
 */
@Component
struct AiProgressRow {
  @Prop @Watch('onRunningChange') running: boolean = true;
  @Prop template: string = '';
  @State visible: boolean = false;
  @State percent: number = 5;
  private timer: number = -1;
  private hideTimer: number = -1;
  private startedAt: number = 0;

  aboutToAppear(): void {
    if (this.running) {
      this.begin();
    }
  }

  onRunningChange(): void {
    if (this.running) {
      this.begin();
    } else {
      this.finish();
    }
  }

  aboutToDisappear(): void {
    this.clearTimers();
  }

  private begin(): void {
    this.clearTimers();
    this.visible = true;
    this.percent = 5;
    this.startedAt = Date.now();
    this.timer = setInterval(() => {
      const elapsed = Date.now() - this.startedAt;
      const t = Math.min(1, elapsed / 25000);
      const eased = 1 - (1 - t) * (1 - t);
      const target = 5 + Math.round(87 * eased);
      if (target > this.percent) {
        this.percent = target;
      }
    }, 300);
  }

  private finish(): void {
    if (!this.visible) return;
    this.clearTimers();
    this.percent = 100;
    this.hideTimer = setTimeout(() => {
      this.visible = false;
      this.percent = 5;
    }, 400);
  }

  private clearTimers(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
    if (this.hideTimer >= 0) {
      clearTimeout(this.hideTimer);
      this.hideTimer = -1;
    }
  }

  build() {
    if (this.visible) {
      Column({ space: 6 }) {
        Text(this.template.replace('{0}', `${this.percent}`))
          .fontSize(11).fontColor(COLOR_HERMES)
        Progress({ value: this.percent, total: 100, type: ProgressType.Linear })
          .width('100%').height(6).color(COLOR_HERMES)
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ top: 4, bottom: 4 })
    }
  }
}

/** 聊天/AI 对话「正在思考」+ 3 点跳动动画（定时器循环，组件卸载即清理）。 */
@Component
struct ThinkingDots {
  @Prop label: string = '';
  @State phase: number = 0;
  private timer: number = -1;

  aboutToAppear(): void {
    this.timer = setInterval(() => {
      this.phase = (this.phase + 1) % 4;
    }, 320);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  @Builder
  private dot(index: number): void {
    Text('.').fontSize(16).fontWeight(FontWeight.Bold)
      .fontColor(this.phase === index ? COLOR_HERMES : '#D8D5EE')
      .offset({ y: this.phase === index ? -3 : 0 })
  }

  build() {
    Row({ space: 2 }) {
      Text(this.label).fontSize(11).fontColor(COLOR_HERMES)
      this.dot(1)
      this.dot(2)
      this.dot(3)
    }
    .alignItems(VerticalAlign.Center)
    .padding({ top: 2, bottom: 2 })
  }
}

@Component
struct HealthRadarView {
  @Prop values: number[] = [];
  @Prop labels: string[] = [];
  @Prop accent: string = '#6C5CE7';
  private ctx: CanvasRenderingContext2D =
    new CanvasRenderingContext2D(new RenderingContextSettings(true));

  build() {
    Canvas(this.ctx)
      .width(250).height(220)
      .onReady(() => { this.draw(); })
  }

  private draw(): void {
    const cx = 125;
    const cy = 105;
    const radius = 76;
    const count = 6;
    this.ctx.clearRect(0, 0, 250, 220);
    // 网格
    for (let ring = 1; ring <= 4; ring++) {
      const r = radius * ring / 4;
      this.ctx.beginPath();
      for (let i = 0; i < count; i++) {
        const angle = -Math.PI / 2 + i * 2 * Math.PI / count;
        const x = cx + r * Math.cos(angle);
        const y = cy + r * Math.sin(angle);
        if (i === 0) this.ctx.moveTo(x, y); else this.ctx.lineTo(x, y);
      }
      this.ctx.closePath();
      this.ctx.strokeStyle = '#E7E3F6';
      this.ctx.lineWidth = 1;
      this.ctx.stroke();
    }
    // 轴线
    for (let i = 0; i < count; i++) {
      const angle = -Math.PI / 2 + i * 2 * Math.PI / count;
      this.ctx.beginPath();
      this.ctx.moveTo(cx, cy);
      this.ctx.lineTo(cx + radius * Math.cos(angle), cy + radius * Math.sin(angle));
      this.ctx.strokeStyle = '#E7E3F6';
      this.ctx.stroke();
    }
    // 数据多边形
    this.ctx.beginPath();
    for (let i = 0; i < count; i++) {
      const value = Math.max(0, Math.min(100, this.values[i] ?? 0));
      const r = radius * value / 100;
      const angle = -Math.PI / 2 + i * 2 * Math.PI / count;
      const x = cx + r * Math.cos(angle);
      const y = cy + r * Math.sin(angle);
      if (i === 0) this.ctx.moveTo(x, y); else this.ctx.lineTo(x, y);
    }
    this.ctx.closePath();
    this.ctx.fillStyle = this.accent + '33';
    this.ctx.fill();
    this.ctx.strokeStyle = this.accent;
    this.ctx.lineWidth = 2;
    this.ctx.stroke();
    // 标签
    this.ctx.font = '10px sans-serif';
    this.ctx.fillStyle = this.accent;
    for (let i = 0; i < count; i++) {
      const angle = -Math.PI / 2 + i * 2 * Math.PI / count;
      const x = cx + (radius + 20) * Math.cos(angle);
      const y = cy + (radius + 20) * Math.sin(angle);
      const label = this.labels[i] ?? ['睡眠', '活动', '血氧', '体温', '心率', '恢复'][i];
      this.ctx.fillText(label, x - 12, y + 4);
    }
  }
}

@Entry
@Component
struct Index {
  @State page: string = 'home';
  @State appVersionName: string = '1.0.0';
  @State appVersionCode: number = 0;
  // 1.2.16 版本更新 / 安装帮助
  @State updatePromptVisible: boolean = false;
  @State updateLatestVersion: string = '';
  @State updateCheckLoading: boolean = false;
  private updateCheckStarted: boolean = false;
  @State language: string = 'zh-CN';
  @State ringDevices: BleDevice[] = [];
  @State ringScanning: boolean = false;
  @State ringStatus: string = '';
  @State ringManualMac: string = '';
  @State ringBattery: number = -1;
  @State ringMetrics: RingFreeMetrics | null = null;
  private languageCodes: string[] = ['zh-CN', 'en', 'th-TH', 'vi-VN', 'id-ID', 'ms-MY', 'fil-PH', 'km-KH', 'lo-LA', 'my-MM'];
  private languageLabels: string[] = ['简体中文', 'English', 'ภาษาไทย', 'Tiếng Việt', 'Bahasa Indonesia', 'Bahasa Melayu', 'Filipino', 'ភាសាខ្មែរ', 'ພາສາລາວ', 'မြန်မာ'];
  @State loading: boolean = true;
  @State submitting: boolean = false;
  @State error: string = '';
  @State phone: string = '';
  @State password: string = '';
  // 1.2.18 登录页 1:1 对齐 Android LoginActivity
  @State loginRole: string = 'user';
  @State loginShowServer: boolean = false;
  @State loginServer: string = 'https://tend.ldityun.com';
  @State loginLangVisible: boolean = false;
  @State loginAccountFocus: boolean = false;
  @State loginPasswordFocus: boolean = false;
  @State loginPasswordVisible: boolean = false;
  @State accountName: string = '';
  @State memberId: string = '';
  @State familyName: string = '';
  @State dossier: Dossier = {};
  @State checkups: Checkup[] = [];
  @State checkupsBackPage: string = 'records';
  @State documentsBackPage: string = 'records';
  @State recordsTargetMemberId: string = '';
  @State strategyDiseases: StrategyDisease[] = [];
  @State strategyRedFlags: StrategyRedFlag[] = [];
  @State strategyLoading: boolean = false;
  @State privacyBusy: boolean = false;
  @State privacyMessage: string = '';
  @State documents: HealthDocument[] = [];
  @State detailLoading: boolean = false;
  @State editName: string = '';
  @State editGender: string = '';
  @State editBirth: string = '';
  @State editRelation: string = '';
  @State editBloodType: string = '';
  @State editMemberPhone: string = '';
  @State editHeight: string = '';
  @State editWeight: string = '';
  @State editAddress: string = '';
  @State editOccupation: string = '';
  @State editMarital: string = '';
  @State editEmergencyContact: string = '';
  @State editEmergencyPhone: string = '';
  @State editConstitution: string = '';
  @State editNotes: string = '';
  @State editTags: string = '';
  @State editAllergies: string = '';
  @State editMedications: string = '';
  @State editPast: string = '';
  @State editFamily: string = '';
  @State editSurgeries: string = '';
  @State editVaccinations: string = '';
  @State editSupplements: string = '';
  @State editSleep: string = '';
  @State editDiet: string = '';
  @State editExercise: string = '';
  @State editSmoking: string = '';
  @State editAlcohol: string = '';
  @State editMood: string = '';
  @State persona: MemberPersona = {};
  @State personaLoading: boolean = false;
  @State personaSummary: string = '';
  @State personaLiteracy: string = 'medium';
  @State personaAdherence: string = '60';
  @State personaGoalsText: string = '';
  @State personaRiskTags: string = '';
  @State personaEditing: boolean = false;
  @State tongueStats: TongueDatasetStats = {};
  @State tongueSamples: TongueSampleItem[] = [];
  @State tongueSampleTotal: number = 0;
  @State tongueBenchmark: TongueBenchmark = {};
  @State tongueDatasetLoading: boolean = false;
  @State tongueDatasetOffset: number = 0;
  @State selectedConsultationRecord: ConsultationRecord = {};
  @State consultationMarkdown: string = '';
  @State weeklyReport: WeeklyReport = {};
  @State goalRebuilding: boolean = false;
  @State saving: boolean = false;
  @State onboardingNeeded: boolean = false;
  @State regUsername: string = '';
  @State regPhone: string = '';
  @State regPassword: string = '';
  @State regInviteCode: string = '';
  @State inviteValidation: InviteValidation = {};
  @State inviteChecking: boolean = false;
  @State inviteLandingCode: string = '';
  @State inviteLandingResult: InviteValidation = {};
  @State inviteLandingChecking: boolean = false;
  // 家庭邀请闭环（1.2.3）
  @State inviteRequests: InviteRequestItem[] = [];
  @State inviteRequestsLoading: boolean = false;
  @State inviteRequestsError: string = '';
  @State inviteReviewBusy: string = '';
  @State myInviteRequests: MyInviteRequestItem[] = [];
  @State myInviteLoading: boolean = false;
  @State joinCode: string = '';
  @State joinSubmitting: boolean = false;
  @State joinStatusText: string = '';
  @State joinStatusTone: string = '';
  // 每日康养陪伴 / 推荐有礼 / 日期选择（1.2.4）
  @State morning: DailyCareMorning = {};
  @State showMorningGreeting: boolean = false;
  @State morningLoading: boolean = false;
  @State guidanceBoundaryTimer: number = -1;
  @State morningVoiceEnabled: boolean = true;
  @State morningPreviewBusy: boolean = false;
  @State dailyReminders: ReminderItem[] = [];
  @State remindersLoading: boolean = false;
  // ===== 1.2.17 今日情况上报 / 久坐提醒 =====
  @State todayRemindersData: TodayRemindersData = {};
  @State reminderTips: ReminderItem[] = [];
  @State reminderExpanded: boolean = false;
  @State sedentaryMinutes: number = 0;
  @State sedentaryShouldRemind: boolean = false;
  @State sedentaryMessage: string = '';
  @State dailyReport: DailyReport = {};
  @State dailyReportLoading: boolean = false;
  @State dailyReportSaving: boolean = false;
  @State drReportSummary: string = '';
  @State drAutoVoice: boolean = false;
  @State drBreakfast: string = '';
  @State drLunch: string = '';
  @State drDinner: string = '';
  @State drSnacks: string = '';
  @State drActivityTags: string[] = [];
  @State drSymptomTags: string[] = [];
  @State drSeverity: string = '';
  @State drMood: string = '';
  @State drSleepFeeling: string = '';
  @State drNotes: string = '';
  @State drDuration: number = 30;
  @State drWellness: string[] = [];
  @State dailyReportBackPage: string = 'home';
  @State drVoiceListening: boolean = false;
  private sedentaryTimer: number = -1;
  private lastSedentaryNotifyAt: number = 0;
  private lastActivityAt: number = 0;
  @State sleepModeToday: boolean = false;
  @State napDetected: boolean = false;
  @State referral: ReferralSummary = {};
  @State referralInvitees: ReferralInvitee[] = [];
  @State referralLoading: boolean = false;
  @State regReferralCode: string = '';
  @State showDatePicker: boolean = false;
  @State datePickerTarget: string = '';
  @State pickerYears: string[] = [];
  @State pickerMonths: string[] = [];
  @State pickerDays: string[] = [];
  @State pickerValue: string[] = [];
  @State pendingFamilyName: string = '';
  @State viewingOtherMember: boolean = false;
  @State primaryMemberId: string = '';
  @State guidance: DailyGuidance = {};
  @State guidanceLoading: boolean = false;
  @State guidanceError: string = '';
  @State guidanceNotice: string = '';
  @State guidanceBackPage: string = 'dailyCare';
  @State membershipPlanType: string = 'personal';
  @State membershipTier: number = 0;
  @State checkupAnalysis: CheckupAnalysis = {};
  @State checkupAnalysisTitle: string = '';
  @State showCheckupAnalysis: boolean = false;
  @State referralQr: image.PixelMap | undefined = undefined;
  @State shareBusy: boolean = false;
  @State shareTab: string = 'daily';
  @State shareMaskName: boolean = true;
  @State shareMaskMetrics: boolean = false;
  @State shareSaving: boolean = false;
  @State systemReminderStatus: string = '';
  @State usingSystemReminders: boolean = false;
  private reminderTimers: number[] = [];
  private systemReminders: PublishedSystemReminder[] = [];
  @State agreed: boolean = false;
  @State onbStep: number = 0;
  @State onbName: string = '';
  @State onbHistory: string = '';
  @State onbGender: string = '';
  @State onbBirth: string = '';
  @State onbHeight: string = '';
  @State onbWeight: string = '';
  @State onbCity: string = '';
  @State historyItems: HistoryItem[] = [];
  @State goals: HealthGoal[] = [];
  @State tasks: HealthTask[] = [];
  @State timelineItems: TimelineItem[] = [];
  @State profileUpdates: ProfileUpdate[] = [];
  @State trendsData: TrendsData = {};
  @State devices: DeviceInfo[] = [];
  @State membership: MembershipStatus = {};
  @State membershipPlans: MembershipPlan[] = [];
  @State voiceRobot: VoiceRobotData = {};
  @State voiceRobotLoading: boolean = false;
  @State voiceRobotSaving: boolean = false;
  @State voicePreviewing: boolean = false;
  @State voicePackBusy: boolean = false;
  @State voicePackDone: number = 0;
  @State voicePackTotal: number = 0;
  @State voicePackMessage: string = '';
  @State voiceOffline: boolean = false;
  @State voiceSampleBusy: boolean = false;
  @State voiceSampleNote: string = '';
  @State elderLocMembers: FamilyMemberInfo[] = [];
  @State elderLocMemberIndex: number = 0;
  @State elderLocSetting: LocationSettingData = {};
  @State elderLocEnabled: boolean = false;
  @State elderLocAddress: string = '';
  @State elderLocRadius: string = '300';
  @State elderLocMinAge: string = '65';
  @State elderLocInterval: string = '30';
  @State elderLocHomeLat: number = 0;
  @State elderLocHomeLng: number = 0;
  @State elderLocBusy: boolean = false;
  @State elderLocStatus: string = '';
  @State elderLocLoading: boolean = false;  @State coaches: CoachListItem[] = [];
  @State selectedCoach: CoachDetail = {};
  @State coachQuestion: string = '';
  @State coachSubmitting: boolean = false;
  @State myConsultations: CoachConsultation[] = [];
  @State selectedConsultation: CoachConsultation = {};
  @State coachMessageText: string = '';
  @State membershipBusy: boolean = false;
  // task-86：TOKEN 加油包（UI 本地 mock，数据层 harmony-1211 接口就绪后切换）
  @State tokBalance: number = 0;
  @State tokPurchased: number = 0;
  @State tokUsed: number = 0;
  @State tokLedger: string[][] = [];
  @State tokOrders: string[][] = [];
  @State tokenReqVisible: boolean = false;
  @State tokenReqFeature: string = '';
  @State tokenReqRequired: number = 0;
  @State tokBuyingCode: string = '';
  @State tokProducts: TokenProduct[] = [];
  @State tokStatusData: TokenStatus = {};
  @State tokOrdersData: TokenOrder[] = [];
  @State tokLoading: boolean = false;
  @State tokError: string = '';
  @State tokPendingChatText: string = '';
  @State membershipSeats: string = '1';
  @State bleDevices: BleDeviceInfo[] = [];
  @State bleScanning: boolean = false;
  @State bleStatus: string = '';
  @State bleConnectedName: string = '';
  @State bleHeartRate: string = '';
  @State bleDeviceRecordId: string = '';
  @State bleLastSync: number = 0;
  @State bleBloodPressure: string = '';
  @State bleSpo2: string = '';
  @State bleWeight: string = '';
  @State bleTemperature: string = '';
  @State bleGlucose: string = '';
  @State families: FamilyInfo[] = [];
  @State familyMembers: FamilyMemberInfo[] = [];
  @State rcMemberId: string = '';
  @State rcMemberName: string = '';
  @State rcCheckups: Checkup[] = [];
  @State rcDocuments: HealthDocument[] = [];
  @State rcTimeline: TimelineItem[] = [];
  @State rcLoading: boolean = false;
  @State rcError: string = '';
  @State rcFilter: string = 'all';
  @State rcDocFilter: string = 'all';
  @State rcUploadType: string = 'exam';
  @State rcExpandedDailyId: string = '';
  @State familyNameValue: string = '';
  @State selectedFamilyId: string = '';
  @State showFamilyCreate: boolean = false;
  @State familyCreateName: string = '';
  @State familyCreateRemark: string = '';
  @State showMemberCreate: boolean = false;
  @State memberCreateName: string = '';
  @State memberCreateRelation: string = 'child';
  @State memberCreateGender: string = '';
  @State memberCreateBirth: string = '';
  @State inviteCode: string = '';
  @State inviteShareUrl: string = '';
  @State showFamilyEdit: boolean = false;
  @State familyEditName: string = '';
  @State familyEditRemark: string = '';
  @State tongueUri: string = '';
  @State tongueResult: TongueAnalysis = {};
  @State tongueLoading: boolean = false;
  @State modelProvider: string = '';
  @State modelId: string = '';
  @State modelName: string = '';
  @State modelProviders: ModelProviderItem[] = [];
  @State chatSessions: ConversationItem[] = [];
  @State chatSessionsLoading: boolean = false;
  @State chatSearch: string = '';
  @State showChatSessions: boolean = false;
  @State chatMemberPicker: boolean = false;
  @State showChatHealth: boolean = false;
  // 1.2.18 问询页 1:1：更多功能面板 / 附件菜单 / 气泡长按操作
  @State chatMoreOpen: boolean = false;
  @State chatAttachOpen: boolean = false;
  @State chatActionIndex: number = -1;
  @State hpCareTab: string = 'checkup';
  @State meQuery: string = '';
  @State meRecent: string[] = [];
  private meSearchEntries: Array<Array<string>> = [['会员充值','membership'],['推荐有礼','referral'],['健康档案','archive'],['记录中心','records'],['我的慢病策略','disease'],['复检计划','followup'],['每日问候语','morning'],['定义唤醒词','wake'],['语音机器人','voiceRobot'],['设备与数据','devices'],['智能穿戴','ring'],['老人外出定位','elderLocation'],['安全边界与能力说明','safety'],['知情同意','consent'],['语言','language'],['长辈模式','elderMode'],['关于','about'],['全部服务','serviceHub'],['退出登录','logout']];
  @State speechListening: boolean = false;
  // 长辈模式（简化首页/1.4x 字号/≥56dp 大按钮/高对比）
  @StorageLink('elderlyMode') elderlyMode: boolean = false;
  // 语音指令：按住说话 → 解析卡片 → 存档确认/撤销
  @State voiceHold: boolean = false;
  @State voiceParsing: boolean = false;
  @State voiceResultReady: boolean = false;
  @State voiceConfirmText: string = '';
  @State voiceResultRows: string[][] = [];
  @State voiceMock: boolean = false;
  @State wakePhraseValue: string = '你好小安';
  @State wakeEndValue: string = '本轮结束';
  /** 后台语音唤醒开关（默认开启；设置页可关）。 */
  @State wakeEnabled: boolean = true;
  @State voiceHistoryItems: VoiceUtteranceItem[] = [];
  @State voiceHistoryLoading: boolean = false;
  // 实时语音（/voice/realtime WebSocket）：16k PCM 上行 + 按句 mp3 下行
  @State realtimeStatus: string = '';
  @State realtimeAsr: string = '';
  @State realtimeReply: string = '';
  private realtimeVoice: RealtimeVoice = new RealtimeVoice();
  @State lastSyncVersion: string = '';
  syncTimer: number = -1;
  // 知情同意（真实接口：consentStatus/consentAccept/consentRevoke；history 待 Api 就绪）
  @State consentStatusData: ConsentStatus = {};
  @State consentBusy: boolean = false;
  @State consentLoaded: boolean = false;
  @State consentVersionsList: ConsentVersion[] = [];
  @State consentHistoryList: ConsentHistoryItem[] = [];
  @State consentHistoryError: string = '';
  // 康养师注册 / 工单（ProfessionalApi）
  @State profProfile: ProfessionalProfile = {};
  @State profName: string = '';
  @State profTitle: string = '';
  @State profSpecialties: string = '';
  @State profIntro: string = '';
  @State profPrice: string = '';
  @State profBusy: boolean = false;
  @State profError: string = '';
  @State profConsults: ProfessionalConsultation[] = [];
  @State profEscStats: EscalationStats = {};
  @State coachMainBusy: boolean = false;
  @State coachMainError: string = '';
  @State selectedProConsultation: ProfessionalConsultation = {};
  @State proConsultDetail: ProfessionalConsultationDetail = {};
  @State proConsultBusy: boolean = false;
  @State proConsultError: string = '';
  @State proReplyText: string = '';
  @State proFinalAdvice: string = '';
  @State profLoaded: boolean = false;
  @State escList: EscalationTicket[] = [];
  @State escDetail: EscalationDetail = {};
  @State escSelectedId: string = '';
  @State escNoteText: string = '';
  @State escBusy: boolean = false;
  @State escError: string = '';
  @State ucTab: string = 'dashboard';
  @State uuView: string = 'dashboard';
  // 头像裁剪（选择/旋转/缩放/保存取消；上传待 Api 就绪）
  @State avatarUri: string = '';
  @State avatarRotate: number = 0;
  @State avatarScale: number = 1;
  // 语音指令时间戳/幂等 ID（提交 /voice/command 用）
  voiceSpokenAt: string = '';
  voiceEndedAt: string = '';
  voiceUtteranceId: string = '';
  voiceLastUtteranceId: string = '';
  @State enableThinking: boolean = false;
  @State escalations: EscalationTicket[] = [];
  @State escalationLevel: string = 'urgent';
  @State escalationReason: string = '';
  @State escalationContact: string = '';
  @State escalationLoading: boolean = false;
  @State showEscalation: boolean = false;
  @State providerConfigs: ProviderConfigItem[] = [];
  @State modelManageBusy: boolean = false;
  @State modelApiKey: string = '';
  @State modelBaseUrl: string = '';
  @State modelVerifyMessage: string = '';
  @State modelManageProvider: string = '';
  @State modelManageName: string = '';
  @State modelManageType: string = 'llm';
  @State modelManageLabel: string = '';
  @State editingModelId: string = '';
  @State providerNewName: string = '';
  @State providerNewLabel: string = '';
  @State providerNewBase: string = '';
  @State modelManageMode: string = 'choose';
  @State modelTemperature: string = '';
  @State modelTopP: string = '';
  @State modelMaxTokens: string = '';
  private gattClient: ble.GattClientDevice | null = null;
  private bleStateCallback = (state: ble.BLEConnectionChangeState): void => {
    if (state.state === 2) {
      this.bleStatus = '已连接';
      this.discoverGattServices();
    } else if (state.state === 0) {
      this.bleStatus = '设备已断开';
      this.bleConnectedName = '';
    }
  };
  private bleCharacteristicCallback = (characteristic: ble.BLECharacteristic): void => {
    if (characteristic.characteristicUuid.toLowerCase().includes('2a37')) {
      const bytes = new Uint8Array(characteristic.characteristicValue);
      if (bytes.length < 2) {
        return;
      }
      const flags = bytes[0];
      const bpm = (flags & 0x01) !== 0 ? (bytes[1] | (bytes[2] << 8)) : bytes[1];
      this.bleHeartRate = `${bpm} bpm`;
      this.bleStatus = this.tpl($r('app.string.tpl_msg_000'), [`${bpm}`]);
      this.syncBleMetric('heart_rate', bpm, 'bpm', '');
    } else if (characteristic.characteristicUuid.toLowerCase().includes('2a35')) {
      const bytes = new Uint8Array(characteristic.characteristicValue);
      if (bytes.length >= 7) {
        const flags = bytes[0];
        const factor = (flags & 0x01) !== 0 ? 7.50062 : 1.0;
        const systolic = Math.round(this.bleSfloat(bytes[1] | (bytes[2] << 8)) * factor);
        const diastolic = Math.round(this.bleSfloat(bytes[3] | (bytes[4] << 8)) * factor);
        if (systolic > 0 && diastolic > 0) {
          const text = `${systolic}/${diastolic}`;
          this.bleBloodPressure = `${text} mmHg`;
          this.bleStatus = this.tpl($r('app.string.tpl_msg_001'), [`${text}`]);
          this.syncBleMetric('blood_pressure', systolic, 'mmHg', text);
        }
      }
    } else if (characteristic.characteristicUuid.toLowerCase().includes('2a5e') ||
      characteristic.characteristicUuid.toLowerCase().includes('2a5f')) {
      const bytes = new Uint8Array(characteristic.characteristicValue);
      if (bytes.length >= 5) {
        const spo2 = Math.round(this.bleSfloat(bytes[1] | (bytes[2] << 8)));
        const pulse = Math.round(this.bleSfloat(bytes[3] | (bytes[4] << 8)));
        if (spo2 > 0) {
          this.bleSpo2 = `${spo2}%`;
          this.bleStatus = this.tpl($r('app.string.tpl_msg_002'), [`${spo2}`]);
          this.syncBleMetric('spo2', spo2, '%', '');
        }
      }
    } else if (characteristic.characteristicUuid.toLowerCase().includes('2a9d')) {
      const bytes = new Uint8Array(characteristic.characteristicValue);
      if (bytes.length >= 3) {
        const flags = bytes[0];
        const imperial = (flags & 0x01) !== 0;
        const raw = bytes[1] | (bytes[2] << 8);
        if (raw !== 0xffff) {
          const kg = imperial ? raw * 0.01 * 0.45359237 : raw * 0.005;
          if (kg > 0) {
            this.bleWeight = `${kg.toFixed(2)} kg`;
            this.syncBleMetric('weight', kg, 'kg', '');
          }
        }
      }
    } else if (characteristic.characteristicUuid.toLowerCase().includes('2a1c')) {
      const bytes = new Uint8Array(characteristic.characteristicValue);
      if (bytes.length >= 5) {
        const flags = bytes[0];
        let temp = this.bleFloat32(bytes, 1);
        if ((flags & 0x01) !== 0) {
          temp = (temp - 32) * 5 / 9;
        }
        if (temp > 0 && temp < 50) {
          this.bleTemperature = `${temp.toFixed(1)} °C`;
          this.syncBleMetric('temperature', temp, '°C', '');
        }
      }
    } else if (characteristic.characteristicUuid.toLowerCase().includes('2a18')) {
      const bytes = new Uint8Array(characteristic.characteristicValue);
      if (bytes.length >= 13) {
        const flags = bytes[0];
        const offset = 10;
        const raw = bytes[offset] | (bytes[offset + 1] << 8);
        const glucose = this.bleSfloat(raw);
        if (glucose > 0) {
          const mmol = (flags & 0x01) !== 0 ? glucose * 1000 : glucose * 1000 / 0.180156;
          this.bleGlucose = `${mmol.toFixed(1)} mmol/L`;
          this.syncBleMetric('glucose', mmol, 'mmol/L', '');
        }
      }
    }
  };
  private bleCallback = (results: ble.ScanResult[]): void => {
    const next = this.bleDevices.slice();
    results.forEach((result: ble.ScanResult) => {
      const uuidList = result.serviceUuids ?? [];
      const label = this.bleServiceLabel(uuidList);
      const name = result.deviceName && result.deviceName.length > 0 ? result.deviceName : '未命名设备';
      const index = next.findIndex((item: BleDeviceInfo) => item.deviceId === result.deviceId);
      const device: BleDeviceInfo = {
        deviceId: result.deviceId,
        name: name,
        rssi: result.rssi,
        services: label
      };
      if (index >= 0) {
        next[index] = device;
      } else {
        next.push(device);
      }
    });
    this.bleDevices = next;
    this.bleStatus = this.tpl($r('app.string.tpl_msg_003'), [`${this.bleDevices.length}`]);
  };
  @State consentAccepted: boolean = false;
  @State consentLoading: boolean = false;
  @State triageText: string = '';
  @State triageResult: TriageResult = {};
  @State medText: string = '';
  @State medResult: MedicationSafetyData = {};
  @State preventiveItems: PreventiveItem[] = [];
  @State clinicalAge: string = '60';
  @State clinicalSex: string = '女';
  @State clinicalLoading: boolean = false;
  @State mentalInstrument: string = 'PHQ-9';
  @State mentalAnswers: number[] = [0, 0, 0, 0, 0, 0, 0, 0, 0];
  @State mentalResult: QuestionnaireResult = {};
  @State newGoalTitle: string = '';
  @State newGoalTarget: string = '';
  @State newGoalUnit: string = '';
  @State newTaskTitle: string = '';
  @State selectedGoalId: string = '';
  @State goalProgress: string = '';
  @State soapChief: string = '';
  @State soapPresent: string = '';
  @State soapPast: string = '';
  @State soapFamily: string = '';
  @State soapAge: string = '';
  @State soapSex: string = '';
  @State soapResult: ConsultationRecord = {};
  @State consultations: ConsultationRecord[] = [];
  @State selectedCheckup: Checkup = {};
  @State selectedDocument: HealthDocument = {};
  @State checkupDetailBackPage: string = 'checkups';
  @State documentDetailBackPage: string = 'documents';
  @State uploading: boolean = false;
  @State docParsing: boolean = false;
  @State uploadText: string = '';
  @State showCheckupForm: boolean = false;
  @State checkupDateInput: string = '';
  @State checkupInstitutionInput: string = '';
  @State checkupSummaryInput: string = '';
  @State checkupItemName: string = '';
  @State checkupItemValue: string = '';
  @State checkupItemUnit: string = '';
  @State completeness: number = 0;
  @State missing: string[] = [];
  @State chatMessages: ChatMessage[] = [];
  @State input: string = '';
  @State chatLoading: boolean = false;
  @State safetyNotice: string = '';
  @State attachmentUrl: string = '';
  @State attachmentName: string = '';
  @State attachmentType: string = '';
  @State chatTongueAnalysis: TongueAnalysis = {};
  @State conversationId: string = '';
  // 可穿戴 / 健康状态（对齐 Android 1.5.110 首页健康数据卡、健康状态页、更多指标）
  @State homeSummary: WearablesSummary = {};
  @State homeMetricsItems: WearableMetricItem[] = [];
  @State homeSummaryLoading: boolean = false;
  @State homeSummaryError: string = '';
  @State homeUpdatedLabel: string = '';
  @State weatherLoaded: boolean = false;
  @State weatherCity: string = '';
  @State weatherTemp: string = '';
  @State weatherDesc: string = '';
  @State weatherMeta: string = '';
  @State weatherAdvice: string = '';
  @State weatherUpdated: string = '';
  private weatherTimer: number = -1;
  @State extraExpanded: boolean = false;
  @State healthOverview: HealthOverview = {};
  @State healthOverviewLoading: boolean = false;
  @State healthOverviewError: string = '';
  @State healthAi: HealthOverviewAi = {};
  @State careMode: CareModeState = {};
  @State careModeBusy: boolean = false;
  @State healthAiLoading: boolean = false;
  @State healthAiError: string = '';
  @State showBrief: boolean = false;
  @State pendingOpenBrief: boolean = false;
  @State ringConnected: boolean = false;
  @State ringCurrentMac: string = '';
  @State ringCurrentName: string = '';
  // 心电图测量
  @State ecgMeasuring: boolean = false;
  @State ecgProgress: number = 0;
  @State ecgHr: number = 0;
  @State ecgHrv: number = 0;
  @State ecgQtc: number = 0;
  @State ecgResp: number = 0;
  @State ecgSamples: number[] = [];
  @State ecgResultText: string = '';
  @State ecgAiReply: string = '';
  @State ecgAiLoading: boolean = false;
  @State ecgError: string = '';
  // 生理期
  @State womenStatusText: string = '';
  @State womenDetailText: string = '';
  @State womenLoading: boolean = false;
  // 指标详情（常规 + 后端额外指标共用）
  @State extraMetricType: string = '';
  @State extraMetricLabel: string = '';
  @State extraMetricUnit: string = '';
  @State extraMetricRows: MetricPointRow[] = [];
  @State extraMetricStats: string = '';
  @State extraMetricLatest: string = '';
  @State extraMetricLatestAt: string = '';
  @State extraMetricAdvice: string = '';
  @State extraMetricLoading: boolean = false;
  @State metricDetailBackPage: string = 'home';
  // 戒指数据上报 / 实测血压体温 / 异常通知 / 后台监测（1.2.0）
  @State ringSyncing: boolean = false;
  @State ringSyncStatus: string = '';
  @State ringSyncAt: string = '';
  @State bpMeasuring: boolean = false;
  @State bpProgress: number = 0;
  @State bpReading: string = '';
  @State bpResult: string = '';
  @State tempMeasuring: boolean = false;
  @State tempProgress: number = 0;
  @State tempReading: string = '';
  @State tempResult: string = '';
  @State notifyEnabled: boolean = false;
  @State bgRunning: boolean = false;
  @State monitorStatus: string = '';
  private monitorTimer: number = -1;
  @State chartDays: number = 7;
  @State chartRows: ChartDayRow[] = [];
  @State chartStats: string = '';
  @State chartDelta: string = '';
  @State chartDaily: number[] = [];
  @State chartSys: number[] = [];
  @State chartDia: number[] = [];
  @State chartLoading: boolean = false;
  private chartCtx: CanvasRenderingContext2D =
    new CanvasRenderingContext2D(new RenderingContextSettings(true));
  @State bpCalib: BpCalibrationData | null = null;
  @State calibRefSys: string = '';
  @State calibRefDia: string = '';
  @State calibSaving: boolean = false;
  // ===== 历史健康档案 / 家庭健康预警 / 舌象增强（1.2.11） =====
  @State archivePeriod: string = 'day';
  @State archive: MemberArchive = {};
  @State archiveLoading: boolean = false;
  @State archiveError: string = '';
  @State archiveUpdatedLabel: string = '';
  @State archiveDailyItems: TimelineItem[] = [];
  @State archiveBackPage: string = 'me';
  @State careHeadline: string = '';
  @State careOneLine: string = '';
  @State careItems: string[] = [];
  @State careSuggestion: string = '';
  @State careMessages: string[] = [];
  @State careCelebrations: string[] = [];
  @State careLoading: boolean = false;
  @State careLoaded: boolean = false;
  @State careDialect: string = 'mandarin';
  @State careLocationEnabled: boolean = true;
  @State careBurnoutIds: string[] = [];
  @State careBurnoutQuestions: string[] = [];
  @State careBurnoutAnswers: number[] = [];
  @State careBurnoutLast: string = '';
  @State careReferralTitle: string = '';
  @State careReferralLines: string[] = [];
  @State firstCheckFace: string = '';
  @State firstCheckTongue: string = '';
  @State firstCheckSummary: string = '';
  @State firstCheckBusy: boolean = false;
  @State firstCheckHistory: string[] = [];
  private archiveFetchedAt: number = 0;
  private archiveFetchedPeriod: string = '';
  private archiveTimer: number = -1;
  @State familyAlerts: FamilyAlertItem[] = [];
  @State familyAlertLoading: boolean = false;
  @State familyAlertError: string = '';
  @State familyAlertCount: number = 0;
  private familyAlertTimer: number = -1;
  private familyAlertSeenId: string = '';
  @State tongueProgress: number = 0;
  @State tongueProcessing: boolean = false;
  @State tongueHistory: TongueHistoryItem[] = [];
  @State tongueHistoryLoading: boolean = false;
  @State tongueHistoryPage: number = 1;
  @State tongueHasMore: boolean = false;
  private tongueTimer: number = -1;
  // ===== 评分新口径 / 数据兜底 / 舌象详情（1.2.12） =====
  @State homeRecent: Record<string, WearableMetricItem | undefined> = {};
  private recentCache: Record<string, RecentCacheEntry> = {};
  private cachedMemberId: string = '';
  @State tongueExpandedId: string = '';
  @State tongueBackPage: string = 'clinical';
  @State tongueNotSaved: boolean = false;
  @State tongueTotal: number = 0;
  // 1.2.14 last-known：各页最近一次成功数据的本地缓存时间标签
  @State healthUpdatedLabel: string = '';
  @State checkupsUpdatedLabel: string = '';
  @State documentsUpdatedLabel: string = '';
  @State checkupFilter: string = 'all';
  @State documentFilter: string = 'all';
  @State listError: string = '';
  @State historyUpdatedLabel: string = '';
  @State timelineUpdatedLabel: string = '';
  @State devicesUpdatedLabel: string = '';
  @State devicePairCode: string = '';
  @State devicePairExpires: string = '';
  @State devicePairInput: string = '';
  @State devicePairName: string = '小智语音设备';
  @State devicePairBusy: boolean = false;
  @State tongueUpdatedLabel: string = '';
  private ecgContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private api: ApiClient = new ApiClient();

  aboutToAppear(): void {
    BackBridge.handler = (): boolean => this.handleSystemBack();
    PendingNav.handler = (): void => {
      this.consumePendingNav();
    };
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.appVersionName = info.versionName ?? '1.0.0';
      this.appVersionCode = info.versionCode ?? 0;
    } catch (e) {
      this.appVersionName = '1.0.0';
      this.appVersionCode = 0;
    }
    this.restoreLanguage();
    CloudVoice.init(this.context(), this.api);
    Tts.setCloudHandler((text: string, language: string) => CloudVoice.speak(text, language));
    Tts.setCloudStopHandler(() => CloudVoice.stop());
    this.restoreElderLocationTracking();
    this.restoreElderMode();
    this.restoreSession();
    this.restoreConversationId();
    this.loadWeather();
    if (this.weatherTimer >= 0) clearInterval(this.weatherTimer);
    this.weatherTimer = setInterval(() => {
      if (this.page === 'home') this.loadWeather();
    }, 30 * 60 * 1000);
    this.restoreLoginServer();
    this.ringConnected = RingSdk.isConnected();
    Notify.isEnabled().then((enabled: boolean) => {
      this.notifyEnabled = enabled;
    });
    this.initMorningPrefs();
    // 1.2.17：前台每分钟刷新久坐状态
    this.sedentaryTimer = setInterval(() => {
      if (this.memberId.length > 0 && this.page === 'home') {
        this.updateSedentaryState();
      }
    }, 60000);
  }

  private async loadWakePhrases(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'wake_phrases');
      this.wakePhraseValue = await store.get('wake', '你好小安') as string;
      this.wakeEndValue = await store.get('end', '本轮结束') as string;
      this.wakeEnabled = await store.get('enabled', true) as boolean;
      try {
        const cloud = await this.api.preferences();
        if ((cloud.wake_word ?? '').length >= 2) this.wakePhraseValue = cloud.wake_word ?? this.wakePhraseValue;
        if ((cloud.end_phrase ?? '').length >= 2) this.wakeEndValue = cloud.end_phrase ?? this.wakeEndValue;
        await store.put('wake', this.wakePhraseValue);
        await store.put('end', this.wakeEndValue);
        await store.flush();
      } catch (e) {
        // 离线保留本机
      }
      if (this.wakePhraseValue.length === 0) this.wakePhraseValue = '你好小安';
      if (this.wakeEndValue.length === 0) this.wakeEndValue = '本轮结束';
    } catch (e) {
      this.wakePhraseValue = '你好小安';
      this.wakeEndValue = '本轮结束';
    }
    this.syncWakeWordService();
  }

  /** 按开关/唤醒词同步后台语音唤醒；实时语音页暂停，由页面自己恢复。 */
  private syncWakeWordService(): void {
    if (this.page === 'realtimeVoice') return;
    if (!this.wakeEnabled) {
      WakeWordService.stop();
      return;
    }
    WakeWordService.start(this.context(), this.wakePhraseValue, this.language)
      .catch(() => {
        // 权限/后台任务失败已在服务内记录，不阻塞页面
      });
  }

  private async ensureWakePermission(): Promise<void> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      await atManager.requestPermissionsFromUser(this.context(), ['ohos.permission.MICROPHONE']);
    } catch (e) {
      // 用户拒绝时保持关闭状态，页面不谎称已开启
    }
  }

  private async setWakeEnabled(value: boolean): Promise<void> {
    this.wakeEnabled = value;
    try {
      const store = await preferences.getPreferences(this.context(), 'wake_phrases');
      await store.put('enabled', value);
      await store.flush();
    } catch (e) {
      // 保存失败不影响当前会话，下一次进入设置页会重读
    }
    if (!value) {
      WakeWordService.stop();
      return;
    }
    await this.ensureWakePermission();
    this.syncWakeWordService();
  }

  private async saveWakePhrases(): Promise<void> {
    const wake = this.wakePhraseValue.trim();
    const end = this.wakeEndValue.trim();
    if (wake.length < 2) {
      promptAction.showToast({ message: '唤醒词至少 2 个字' });
      return;
    }
    if (end.length < 2) {
      promptAction.showToast({ message: '结束语至少 2 个字' });
      return;
    }
    try {
      const store = await preferences.getPreferences(this.context(), 'wake_phrases');
      await store.put('wake', wake);
      await store.put('end', end);
      await store.put('enabled', this.wakeEnabled);
      await store.flush();
      this.wakePhraseValue = wake;
      this.wakeEndValue = end;
      this.syncWakeWordService();
      promptAction.showToast({ message: `已保存：${wake} / ${end}` });
      this.page = 'me';
    } catch (e) {
      promptAction.showToast({ message: '保存失败，请重试' });
    }
  }

  private startSyncPolling(): void {
    if (this.syncTimer >= 0) return;
    this.syncTimer = setInterval(async () => {
      if (this.memberId.length === 0) return;
      try {
        const version = await this.api.syncState();
        if (version.length === 0) return;
        if (this.lastSyncVersion.length === 0) {
          this.lastSyncVersion = version;
          return;
        }
        if (version !== this.lastSyncVersion) {
          this.lastSyncVersion = version;
          this.refreshCurrentPageForSync();
        }
      } catch (e) {
        // 断网保留当前数据
      }
    }, 5000);
  }

  private refreshCurrentPageForSync(): void {
    if (this.page === 'home') {
      this.loadHomeSummary();
      this.loadGuidance(true);
    } else if (this.page === 'records' || this.page === 'healthStatus') {
      this.loadHealthStatus(true);
    } else if (this.page === 'archive') {
      this.loadMemberArchive(true);
    }
  }

  onPageShow(): void {
    this.loadWakePhrases();
    this.startSyncPolling();
    this.setupRingAutoSync();
    const savedMac = AppStorage.get<string>('ring_last_mac');
    if (this.ringCurrentMac.length === 0 && savedMac !== undefined && savedMac.length > 0) {
      this.ringCurrentMac = savedMac;
    }
    RingAutoSync.scheduleOnForeground(this.context(), this.memberId);
    RingAutoSync.startPeriodic(this.context(), this.memberId);
    if (!this.loading && this.memberId.length > 0) {
      // 回到前台/重新进入页面时刷新计划并重建系统提醒；失败保留旧计划
      this.loadTodayReminders();
      // 家庭健康预警：回前台立即补拉一次（定时轮询间隔内）
      this.pollFamilyAlerts(false);
      // 1.2.15：设备数据可能已在后台更新——按当前页面强制刷新最新记录
      if (this.page === 'home') {
        // 1.2.18：每次进入首页拉最新 summary（保留旧数据不闪空）+ 时段准则静默刷新
        this.ringConnected = RingSdk.isConnected();
        this.loadHomeSummary();
        this.loadGuidance(true);
      } else if (this.page === 'records') {
        this.loadHealthStatus(false);
      } else if (this.page === 'healthStatus') {
        this.loadHealthStatus(true);
      } else if (this.page === 'archive') {
        this.loadMemberArchive(true);
      }
    }
  }

  aboutToDisappear(): void {
    RingAutoSync.stopPeriodic();
    if (this.weatherTimer >= 0) {
      clearInterval(this.weatherTimer);
      this.weatherTimer = -1;
    }
    if (this.syncTimer >= 0) {
      clearInterval(this.syncTimer);
      this.syncTimer = -1;
    }
    this.stopFamilyAlertPolling();
    this.stopArchiveAutoRefresh();
    this.stopTongueProgress();
    if (this.guidanceBoundaryTimer >= 0) {
      clearTimeout(this.guidanceBoundaryTimer);
      this.guidanceBoundaryTimer = -1;
    }
    if (this.sedentaryTimer >= 0) {
      clearInterval(this.sedentaryTimer);
      this.sedentaryTimer = -1;
    }
  }

  private async restoreLanguage(): Promise<void> {
    try {
      const session = await SessionStore.load(this.context());
      this.language = session.language && session.language.length > 0 ? session.language : 'zh-CN';
      i18n.System.setAppPreferredLanguage(this.language);
      this.api.setLanguage(this.language);
      SpeechInput.setLanguage(this.language);
    } catch (e) {
      this.language = 'zh-CN';
    }
  }

  private applyElderFontScale(enabled: boolean): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      ctx.getApplicationContext().setFontSizeScale(enabled ? 1.2 : 1.0);
    } catch (e) {
      // 旧系统/不支持时只保留状态切换
    }
  }

  private async restoreElderMode(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'elder_mode');
      this.elderlyMode = await store.get('enabled', false) as boolean;
      this.applyElderFontScale(this.elderlyMode);
    } catch (e) {
      // 读取失败保持默认关闭
    }
  }

  private async setElderMode(enabled: boolean): Promise<void> {
    this.elderlyMode = enabled;
    this.applyElderFontScale(enabled);
    try {
      const store = await preferences.getPreferences(this.context(), 'elder_mode');
      await store.put('enabled', enabled);
      await store.flush();
    } catch (e) {
      // 持久化失败不影响本次切换
    }
  }

  private async selectLanguage(code: string): Promise<void> {
    this.language = code;
    i18n.System.setAppPreferredLanguage(code);
    this.api.setLanguage(code);
    SpeechInput.setLanguage(code);
    try {
      await SessionStore.saveLanguage(this.context(), code);
      await this.api.updateLanguage(code);
      promptAction.showToast({ message: $r('app.string.hmsg_d2e621643d22') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_004'), [`${e}`]);
    }
  }

  /** 系统返回：子页面回首页；首页/登录/引导返回 false，交给 UIAbility 弹退出确认。 */
  private handleSystemBack(): boolean {
    if (this.page === 'home' || this.page === 'login' || this.page === 'register' ||
      this.page === 'onboarding' || this.page === 'inviteLanding') {
      return false;
    }
    if (this.page === 'ecg' && this.ecgMeasuring) {
      this.stopEcgMeasure();
    }
    if (this.page === 'ring') {
      if (this.bpMeasuring) {
        this.stopBpMeasure();
      }
      if (this.tempMeasuring) {
        this.stopTempMeasure();
      }
    }
    this.showBrief = false;
    if (this.page === 'archive') {
      this.stopArchiveAutoRefresh();
    }
    if (this.page === 'inviteJoin' || this.page === 'inviteReview') {
      this.page = 'family';
    } else if (this.page === 'referral' || this.page === 'morningSettings' ||
      this.page === 'archive' || this.page === 'familyAlerts' ||
      this.page === 'installHelp' || this.page === 'wakePhrase' || this.page === 'voiceHistory') {
      this.page = 'me';
    } else if (this.page === 'guidance') {
      this.page = 'dailyCare';
    } else {
      this.page = 'home';
    }
    return true;
  }

  private context(): common.UIAbilityContext {
    return getContext(this) as common.UIAbilityContext;
  }

  private async restoreSession(): Promise<void> {
    let loggedIn = false;
    try {
      const session = await SessionStore.load(this.context());
      if (session.token && session.token.length > 0) {
        this.phone = session.phone;
        this.accountName = session.name;
        this.api.setToken(session.token);
        await this.loadProfile();
        loggedIn = true;
      }
    } catch (e) {
      // 首次启动没有会话，正常进入登录
    } finally {
      if (!loggedIn) {
        if (PendingNav.inviteCode.length > 0) {
          this.inviteLandingCode = PendingNav.inviteCode;
          this.regInviteCode = PendingNav.inviteCode;
          PendingNav.inviteCode = '';
          this.page = 'inviteLanding';
        } else {
          this.page = 'login';
        }
      }
      this.loading = false;
    }
  }

  /** 1.2.18：恢复「连接设置」里自定义的服务地址（对齐 Android SessionStore.server()）。 */
  private async restoreLoginServer(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'lingdong_login');
      const server = await store.get('server', '') as string;
      if (server.length > 0) {
        this.loginServer = server;
        setBaseUrl(server);
      }
    } catch (e) {
      // ignore
    }
  }

  private async saveLoginServer(server: string): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'lingdong_login');
      await store.put('server', server);
      await store.flush();
    } catch (e) {
      // ignore
    }
  }

  private async login(): Promise<void> {
    if (this.submitting) return;
    if (this.phone.trim().length === 0) {
      this.error = this.textOf($r('app.string.lp_error_account_required'));
      return;
    }
    if (this.password.length < 6) {
      this.error = this.textOf($r('app.string.lp_error_password_short'));
      return;
    }
    // 连接设置：自定义服务地址优先（对齐 Android LoginActivity.doLogin）。
    const serverInput = this.loginServer.trim();
    if (serverInput.length > 0) {
      const normalized = (serverInput.startsWith('http://') || serverInput.startsWith('https://'))
        ? serverInput : `http://${serverInput}`;
      setBaseUrl(normalized);
      await this.saveLoginServer(normalized);
    }
    this.submitting = true;
    this.error = '';
    try {
      console.info(`[Login] request start server=${getBaseUrl()} phone=${this.phone.trim()}`);
      const loginPromise = this.api.login(this.phone.trim(), this.password);
      const timeoutPromise = new Promise<never>((_, reject) => {
        setTimeout(() => reject(new Error('登录请求超时，请检查网络后重试')), 15000);
      });
      const login = await Promise.race([loginPromise, timeoutPromise]);
      console.info(`[Login] request ok token=${this.api.getToken().length > 0 ? 'yes' : 'no'}`);
      let name = this.phone;
      await SessionStore.save(this.context(), this.phone.trim(), this.api.getToken(), name);
      try {
        const prefs = await this.api.preferences();
        if (prefs.language && prefs.language.length > 0) {
          this.language = prefs.language;
          i18n.System.setAppPreferredLanguage(this.language);
          this.api.setLanguage(this.language);
          await SessionStore.saveLanguage(this.context(), this.language);
        }
      } catch (ignored) {
      }
      this.accountName = name;
      if (this.loginRole === 'coach') {
        // 专业端账号：不强制走用户端 4 步向导，直接进入康养师工作台。
        this.page = 'coachMain';
        await this.loadCoachMainData();
        return;
      }
      await this.loadProfile();
    } catch (e) {
      const raw = `${e}`.replace('Error: ', '');
      if (raw.includes('超时') || raw.toLowerCase().includes('timeout')) {
        this.error = '登录超时，请检查网络后重试';
      } else if (raw.includes('NotFound') || raw.includes('账号不存在') || raw.includes('404')) {
        this.error = '账号不存在，请先注册新账号';
      } else if (raw.includes('ValidationError') || raw.includes('手机号/邮箱或密码错误')) {
        this.error = '手机号或密码错误，请重新输入';
      } else {
        this.error = raw;
      }
    } finally {
      this.submitting = false;
    }
  }

  private async resolveMemberId(): Promise<string> {
    if (this.memberId.length > 0) return this.memberId;
    const fallback = await this.fallbackMemberId();
    if (fallback.length > 0) this.memberId = fallback;
    return this.memberId;
  }

  /** onboarding 没有 member_id 时，从家庭列表解析一个可用成员。 */
  private async fallbackMemberId(): Promise<string> {
    try {
      const families = await this.api.families();
      for (const family of families) {
        const id = family.id ?? '';
        if (id.length === 0) continue;
        if (family.default_member_id && family.default_member_id.length > 0) {
          return family.default_member_id;
        }
        const detail = await this.api.family(id);
        const members = detail.members ?? [];
        for (const member of members) {
          if (member.id && member.id.length > 0) return member.id;
        }
      }
    } catch (e) {
      console.warn(`[Member] fallback failed: ${e}`);
    }
    return '';
  }

  private async loadProfile(): Promise<void> {
    try {
      const status: OnboardingData = await this.api.onboarding();
      this.memberId = status.member_id ?? '';
      if (this.memberId.length === 0) {
        // 兼容测试账号/老账号：onboarding 未返回 member_id 时，从家庭列表解析默认成员。
        this.memberId = await this.fallbackMemberId();
      }
      if (this.cachedMemberId !== this.memberId) {
        this.cachedMemberId = this.memberId;
        this.checkups = [];
        this.documents = [];
        this.devices = [];
        this.healthOverview = {};
        this.healthAi = {};
        this.archive = {};
        this.tongueHistory = [];
        this.tongueTotal = 0;
        this.homeSummary = {};
        this.homeMetricsItems = [];
        this.homeUpdatedLabel = '';
        this.healthUpdatedLabel = '';
        this.archiveUpdatedLabel = '';
      }
      this.familyName = status.family_name ?? '';
      this.onboardingNeeded = status.completed === false;
      // 新注册/未完成资料：先进入向导，不能被后续会员/档案接口异常或首页逻辑覆盖。
      if (this.onboardingNeeded) {
        this.page = 'onboarding';
        return;
      }
      if (this.memberId.length > 0) {
        const data = await this.api.dossier(this.memberId);
        this.dossier = data;
        const member = data.member;
        if (member && member.name && member.name.length > 0) {
          this.accountName = member.name;
          await SessionStore.save(this.context(), this.phone, this.api.getToken(), this.accountName);
        }
        this.calculateCompleteness(data);
        this.consentLoading = true;
        try {
          this.consentAccepted = (await this.api.consentStatus()).accepted === true;
        } finally {
          this.consentLoading = false;
        }
        this.membership = await this.api.membershipStatus();
        this.membershipPlans = await this.api.membershipPlans();
        this.syncMembershipSelection();
        this.loadHomeSummary();
      }
      this.page = this.onboardingNeeded ? 'onboarding' : 'home';
      if (this.primaryMemberId.length === 0 && this.memberId.length > 0) {
        this.primaryMemberId = this.memberId;
      }
      if (this.primaryMemberId.length > 0) {
        this.viewingOtherMember = this.memberId !== this.primaryMemberId;
      }
      this.ringConnected = RingSdk.isConnected();
      if (this.ringConnected) {
        this.syncRingData(false);
      }
      this.checkInviteRequestsAndNotify();
      this.checkMyInviteStatusAndNotify();
      this.startFamilyAlertPolling();
      this.pollFamilyAlerts(false);
      this.initSedentaryTracking();
      this.consumePendingNav();
      this.resolveStartPage();
      this.loadTodayReminders();
      this.checkNapDetection();
      if (this.page === 'home') {
        this.maybeShowMorningGreeting(false);
      }
      // 1.2.16：启动后检查 app-version 清单（仅提示，不自动下载）
      if (!this.onboardingNeeded) {
        this.maybeCheckAppUpdate();
      }
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_005'), [`${e}`]);
    }
  }

  private async registerAndLogin(): Promise<void> {
    if (this.regUsername.trim().length < 2 || this.regPhone.trim().length < 6 || this.regPassword.length < 6) {
      this.error = '用户名至少 2 位、手机号有效、密码至少 6 位';
      return;
    }
    this.submitting = true;
    this.error = '';
    try {
      const invite = this.regInviteCode.trim().toUpperCase();
      await this.api.register(this.regUsername.trim(), this.regPhone.trim(), this.regPassword, invite,
        this.regReferralCode.trim().toUpperCase());
      this.phone = this.regPhone.trim();
      this.password = this.regPassword;
      await this.login();
      // 注册后强制重新拉 onboarding 状态：新账号必须立即进入资料向导。
      try {
        const status: OnboardingData = await this.api.onboarding();
        this.onboardingNeeded = status.completed === false;
        if (this.onboardingNeeded) {
          this.page = 'onboarding';
          return;
        }
      } catch (e) {
        // loadProfile 已处理主要状态；这里失败不回退到首页
      }
      if (invite.length > 0) {
        this.openInviteJoin(invite);
      }
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_006'), [`${e}`]);
    } finally {
      this.submitting = false;
    }
  }

  private async submitOnboarding(): Promise<void> {
    if (this.onbName.trim().length === 0) {
      this.error = '请填写姓名';
      return;
    }
    this.submitting = true;
    this.error = '';
    try {
      const personal: OnboardingPersonal = {
        name: this.onbName.trim(),
        gender: this.onbGender.trim(),
        birth_date: this.onbBirth.trim(),
        phone: this.phone
      };
      if (this.onbHeight.trim().length > 0) personal.height_cm = this.onbHeight.trim();
      if (this.onbWeight.trim().length > 0) personal.weight_kg = this.onbWeight.trim();
      if (this.onbCity.trim().length > 0) personal.city = this.onbCity.trim();
      const history: OnboardingHistoryItem[] = [];
      const lines = this.onbHistory.split('\n');
      for (let i = 0; i < lines.length; i++) {
        const condition = lines[i].trim();
        if (condition.length > 0) history.push({ condition: condition });
      }
      await this.api.completeOnboarding(personal, history);
      await this.loadProfile();
      this.page = 'home';
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_007'), [`${e}`]);
    } finally {
      this.submitting = false;
    }
  }

  private async openTrends(): Promise<void> {
    this.page = 'trends';
    this.detailLoading = true;
    try {
      this.trendsData = await this.api.trends(this.memberId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_008'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private bleServiceLabel(uuids: string[]): string {
    const labels: string[] = [];
    const lower = uuids.map((item: string) => item.toLowerCase());
    if (lower.some((item: string) => item.includes('180d'))) labels.push('心率');
    if (lower.some((item: string) => item.includes('1810'))) labels.push('血压');
    if (lower.some((item: string) => item.includes('181d'))) labels.push('体重');
    if (lower.some((item: string) => item.includes('1822'))) labels.push('血氧');
    if (lower.some((item: string) => item.includes('1809'))) labels.push('体温');
    if (lower.some((item: string) => item.includes('1808'))) labels.push('血糖');
    return labels.length > 0 ? labels.join(' / ') : '未知服务';
  }

  private async startBleScan(): Promise<void> {
    if (this.bleScanning) {
      this.stopBleScan();
      return;
    }
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const result = await atManager.requestPermissionsFromUser(this.context(), ['ohos.permission.ACCESS_BLUETOOTH']);
      if (result.authResults.some((code: number) => code !== 0)) {
        this.bleStatus = '蓝牙权限未授权';
        return;
      }
      this.bleDevices = [];
      this.bleStatus = '正在扫描标准蓝牙健康设备…';
      ble.on('BLEDeviceFind', this.bleCallback);
      const filter: ble.ScanFilter = {};
      ble.startBLEScan([filter]);
      this.bleScanning = true;
      setTimeout(() => { this.stopBleScan(); }, 12000);
    } catch (e) {
      this.bleScanning = false;
      this.bleStatus = this.tpl($r('app.string.tpl_err_009'), [`${e}`]);
    }
  }

  private stopBleScan(): void {
    if (!this.bleScanning) {
      return;
    }
    this.bleScanning = false;
    try {
      ble.stopBLEScan();
      ble.off('BLEDeviceFind', this.bleCallback);
    } catch (ignored) {
    }
    this.bleStatus = this.bleDevices.length === 0 ? '没有发现标准蓝牙设备' : '扫描结束，选择设备查看服务';
  }

  private bleFloat32(bytes: Uint8Array, offset: number): number {
    const raw = bytes[offset] | (bytes[offset + 1] << 8) | (bytes[offset + 2] << 16) | (bytes[offset + 3] << 24);
    let mantissa = raw & 0x00ffffff;
    let exponent = (raw >> 24) & 0xff;
    if (exponent >= 128) {
      exponent -= 256;
    }
    if (mantissa >= 0x00800000) {
      mantissa -= 0x01000000;
    }
    return mantissa * Math.pow(10, exponent);
  }

  private bleSfloat(raw: number): number {
    let mantissa = raw & 0x0fff;
    let exponent = (raw >> 12) & 0x0f;
    if (exponent >= 8) {
      exponent -= 16;
    }
    if (mantissa >= 0x0800) {
      mantissa -= 0x1000;
    }
    return mantissa * Math.pow(10, exponent);
  }

  private async syncBleMetric(type: string, value: number, unit: string, valueText: string): Promise<void> {
    if (this.memberId.length === 0) {
      return;
    }
    const now = Date.now();
    if (now - this.bleLastSync < 5000) {
      return;
    }
    this.bleLastSync = now;
    try {
      if (this.bleDeviceRecordId.length === 0) {
        this.bleDeviceRecordId = await this.api.createDevice(
          this.memberId, this.bleConnectedName.length > 0 ? this.bleConnectedName : 'BLE 健康设备'
        );
      }
      if (this.bleDeviceRecordId.length > 0) {
        await this.api.syncMetric(this.bleDeviceRecordId, type, value, unit, valueText);
        this.bleStatus = this.tpl($r('app.string.tpl_msg_010'), [`${type}`]);
      }
    } catch (e) {
      this.bleStatus = this.tpl($r('app.string.tpl_err_011'), [`${e}`]);
    }
  }

  private async connectBle(device: BleDeviceInfo): Promise<void> {
    try {
      this.bleStatus = this.tpl($r('app.string.tpl_msg_012'), [`${device.name}`]);
      this.bleConnectedName = device.name;
      this.gattClient = ble.createGattClientDevice(device.deviceId);
      this.gattClient.on('BLEConnectionStateChange', this.bleStateCallback);
      this.gattClient.on('BLECharacteristicChange', this.bleCharacteristicCallback);
      this.gattClient.connect();
    } catch (e) {
      this.bleStatus = this.tpl($r('app.string.tpl_err_013'), [`${e}`]);
    }
  }

  private async discoverGattServices(): Promise<void> {
    if (!this.gattClient) {
      return;
    }
    try {
      const services = await this.gattClient.getServices();
      let heartRateFound = false;
      for (const service of services) {
        for (const characteristic of service.characteristics) {
          const uuid = characteristic.characteristicUuid.toLowerCase();
          if (uuid.includes('2a37') || uuid.includes('2a35') || uuid.includes('2a5e') ||
            uuid.includes('2a5f') || uuid.includes('2a9d') || uuid.includes('2a1c') || uuid.includes('2a18')) {
            await this.gattClient.setCharacteristicChangeNotification(characteristic, true);
            heartRateFound = true;
          }
        }
      }
      this.bleStatus = heartRateFound ? '已连接，等待标准健康数据…' : '已连接，未发现标准健康服务';
    } catch (e) {
      this.bleStatus = this.tpl($r('app.string.tpl_err_014'), [`${e}`]);
    }
  }

  private async loadDevices(): Promise<void> {
    await this.loadDevicesCache();
    this.detailLoading = true;
    let fetched = false;
    try {
      this.devices = await this.api.devices(this.memberId);
      fetched = true;
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_015'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
    if (fetched) {
      await this.saveDevicesCache();
    }
  }

  private async openDevices(): Promise<void> {
    this.page = 'ring';
    await this.loadDevices();
  }

  private async openTimeline(): Promise<void> {
    this.page = 'timeline';
    this.listError = '';
    this.detailLoading = true;
    try {
      this.timelineItems = await this.api.timeline(this.memberId);
      this.profileUpdates = await this.api.updates(this.memberId);
      this.timelineUpdatedLabel = this.lastKnownLabel(Date.now());
    } catch (e) {
      this.listError = this.textOf($r('app.string.arc_error'));
    } finally {
      this.detailLoading = false;
    }
  }

  private async openSoap(): Promise<void> {
    this.page = 'soap';
    this.clinicalLoading = true;
    try {
      this.consultations = await this.api.consultations();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_017'), [`${e}`]);
    } finally {
      this.clinicalLoading = false;
    }
  }

  private async submitSoap(): Promise<void> {
    if (this.soapChief.trim().length === 0) {
      this.error = '请填写主诉';
      return;
    }
    this.clinicalLoading = true;
    try {
      this.soapResult = await this.api.createConsultation(
        this.soapChief.trim(), this.soapPresent.trim(), this.soapPast.trim(),
        this.soapFamily.trim(), this.soapAge.trim(), this.soapSex.trim()
      );
      this.consultations = await this.api.consultations();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_018'), [`${e}`]);
    } finally {
      this.clinicalLoading = false;
    }
  }

  private mentalQuestions(): string[] {
    if (this.mentalInstrument === 'GAD-7') {
      return [
        '感到紧张、焦虑或急切',
        '不能停止或控制担忧',
        '对各种各样的事情担忧过多',
        '很难放松下来',
        '由于不安而无法静坐',
        '变得容易烦恼或急躁',
        '感到似乎将有可怕的事情发生'
      ];
    }
    return [
      '做事时提不起劲或没有兴趣',
      '感到心情低落、沮丧或绝望',
      '入睡困难、睡不安稳或睡眠过多',
      '感觉疲倦或没有活力',
      '食欲不振或吃太多',
      '觉得自己很糟，或觉得自己很失败',
      '对事物专注有困难',
      '动作或说话速度缓慢，或烦躁不安',
      '有不如死掉或用某种方式伤害自己的念头'
    ];
  }

  private setMentalAnswer(index: number, score: number): void {
    const next: number[] = [];
    for (let i = 0; i < this.mentalAnswers.length; i++) {
      next.push(i === index ? score : this.mentalAnswers[i]);
    }
    this.mentalAnswers = next;
  }

  private switchInstrument(instrument: string): void {
    this.mentalInstrument = instrument;
    this.mentalResult = {};
    const count = instrument === 'GAD-7' ? 7 : 9;
    const answers: number[] = [];
    for (let i = 0; i < count; i++) {
      answers.push(0);
    }
    this.mentalAnswers = answers;
  }

  private async submitMental(): Promise<void> {
    this.clinicalLoading = true;
    try {
      this.mentalResult = await this.api.questionnaire(this.mentalInstrument, this.mentalAnswers, this.memberId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_019'), [`${e}`]);
    } finally {
      this.clinicalLoading = false;
    }
  }

  private async runTriage(): Promise<void> {
    if (this.triageText.trim().length === 0) {
      return;
    }
    this.clinicalLoading = true;
    try {
      this.triageResult = await this.api.triage(this.triageText.trim(), this.memberId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_021'), [`${e}`]);
    } finally {
      this.clinicalLoading = false;
    }
  }

  private async runMedication(): Promise<void> {
    const drugs = this.medText.split(',').map((item: string) => item.trim()).filter((item: string) => item.length > 0);
    if (drugs.length === 0) {
      return;
    }
    this.clinicalLoading = true;
    try {
      this.medResult = await this.api.checkMedication(drugs, this.memberId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_022'), [`${e}`]);
    } finally {
      this.clinicalLoading = false;
    }
  }

  private async loadPreventive(): Promise<void> {
    const age = Number(this.clinicalAge);
    if (!Number.isFinite(age) || age <= 0) {
      return;
    }
    this.clinicalLoading = true;
    try {
      this.preventiveItems = await this.api.preventive(age, this.clinicalSex);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_023'), [`${e}`]);
    } finally {
      this.clinicalLoading = false;
    }
  }

  private async consentRevokeAction(): Promise<void> {
    this.consentLoading = true;
    try {
      await this.api.revokeConsent();
      this.consentAccepted = false;
      promptAction.showToast({ message: $r('app.string.hmsg_0c8a5dcdd48b') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_024'), [`${e}`]);
    } finally {
      this.consentLoading = false;
    }
  }

  private async acceptConsent(): Promise<void> {
    this.consentLoading = true;
    try {
      await this.api.acceptConsent();
      this.consentAccepted = true;
      promptAction.showToast({ message: $r('app.string.hmsg_c29032031db5') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_025'), [`${e}`]);
    } finally {
      this.consentLoading = false;
    }
  }

  private async deleteGoal(goalId: string): Promise<void> {
    try {
      await this.api.deleteGoal(goalId);
      await this.openGoals();
      promptAction.showToast({ message: $r('app.string.hmsg_9ab47e3824cc') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_026'), [`${e}`]);
    }
  }

  private async cancelTask(taskId: string): Promise<void> {
    try {
      await this.api.cancelTask(taskId);
      await this.openGoals();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_027'), [`${e}`]);
    }
  }

  private async updateTask(taskId: string, complete: boolean): Promise<void> {
    try {
      if (complete) {
        await this.api.completeTask(taskId);
      } else {
        await this.api.skipTask(taskId);
      }
      await this.openGoals();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_028'), [`${e}`]);
    }
  }

  private async applyProfileUpdate(updateId: string): Promise<void> {
    if (!this.guardWritable()) return;
    try {
      await this.api.applyUpdate(updateId);
      await this.openTimeline();
      promptAction.showToast({ message: $r('app.string.hmsg_462dc8bcfe23') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_029'), [`${e}`]);
    }
  }

  private async openCoachDetail(coachId: string): Promise<void> {
    this.page = 'coachDetail';
    this.detailLoading = true;
    try {
      this.selectedCoach = await this.api.coachDetail(coachId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_030'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private membershipTiers(): number[] {
    const tiers: number[] = [];
    for (const plan of this.membershipPlans) {
      if ((plan.plan_type ?? 'personal') !== this.membershipPlanType) continue;
      const tier = plan.tier_yuan ?? 0;
      if (tier > 0 && tiers.indexOf(tier) < 0) tiers.push(tier);
    }
    tiers.sort((a: number, b: number) => a - b);
    return tiers;
  }

  private syncMembershipSelection(): void {
    if ((this.membership.plan_type ?? '') === 'family') {
      this.membershipPlanType = 'family';
    }
    const tiers = this.membershipTiers();
    if (tiers.length === 0) return;
    const statusTier = this.membership.tier_yuan ?? 0;
    if (statusTier > 0 && tiers.indexOf(statusTier) >= 0) {
      this.membershipTier = statusTier;
    } else if (tiers.indexOf(this.membershipTier) < 0) {
      this.membershipTier = tiers[0];
    }
  }

  private selectedPlanTier(): number {
    const tiers = this.membershipTiers();
    return tiers.indexOf(this.membershipTier) >= 0 ? this.membershipTier : (tiers.length > 0 ? tiers[0] : 0);
  }


  private selectedPlan(): MembershipPlan | null {
    const tier = this.selectedPlanTier();
    for (const plan of this.membershipPlans) {
      if ((plan.plan_type ?? 'personal') !== this.membershipPlanType) continue;
      if ((plan.tier_yuan ?? 0) === tier) return plan;
    }
    return null;
  }

  private selectedPlanFeatureLimit(feature: string): number {
    const features = this.selectedPlan()?.quota?.features;
    if (features === undefined) return 0;
    if (feature === 'ai_chat') return features.ai_chat?.limit ?? 0;
    if (feature === 'report_parse') return features.report_parse?.limit ?? 0;
    if (feature === 'health_analysis') return features.health_analysis?.limit ?? 0;
    return 0;
  }

  private selectedPlanUnitCents(): number {
    const tier = this.selectedPlanTier();
    for (const plan of this.membershipPlans) {
      if ((plan.plan_type ?? 'personal') !== this.membershipPlanType) continue;
      if ((plan.tier_yuan ?? 0) === tier) {
        return plan.unit_price_cents ?? tier * 100;
      }
    }
    return tier * 100;
  }

  private hasQuotaFeature(feature: string): boolean {
    const usage = this.quotaFeature(feature);
    return usage.limit !== undefined || usage.used !== undefined || usage.remaining !== undefined
      || (usage.label ?? '').length > 0;
  }

  private hasAnyQuotaFeature(): boolean {
    return this.hasQuotaFeature('ai_chat') || this.hasQuotaFeature('report_parse')
      || this.hasQuotaFeature('health_analysis');
  }

  private quotaFeature(feature: string): MembershipFeatureUsage {
    const quota = this.membership.quota;
    const features = quota?.features ?? this.membership.usage;
    if (features === undefined) return {};
    if (feature === 'ai_chat') return features.ai_chat ?? {};
    if (feature === 'report_parse') return features.report_parse ?? {};
    if (feature === 'health_analysis') return features.health_analysis ?? {};
    return {};
  }

  private quotaFeatureLabel(feature: string): string {
    const usage = this.quotaFeature(feature);
    if ((usage.label ?? '').length > 0) return usage.label ?? '';
    if (feature === 'ai_chat') return this.textOf($r('app.string.m_feature_ai'));
    if (feature === 'report_parse') return this.textOf($r('app.string.m_feature_report'));
    return this.textOf($r('app.string.m_feature_analysis'));
  }

  private quotaLine(feature: string): string {
    const usage = this.quotaFeature(feature);
    const limit = usage.limit ?? 0;
    if (limit > 0) {
      return this.tpl($r('app.string.m_quota_line'),
        [`${usage.used ?? 0}`, `${usage.remaining ?? 0}`, `${limit}`]);
    }
    return this.tpl($r('app.string.m_quota_line_short'),
      [`${usage.used ?? 0}`, `${usage.remaining ?? 0}`]);
  }

  private membershipSummaryLine(): string {
    const tier = this.membership.tier_yuan ?? this.selectedPlanTier();
    const ai = this.quotaFeature('ai_chat').remaining ?? 0;
    const report = this.quotaFeature('report_parse').remaining ?? 0;
    const analysis = this.quotaFeature('health_analysis').remaining ?? 0;
    return this.tpl($r('app.string.m_my_membership'),
      [`${tier}`, `${ai}`, `${report}`, `${analysis}`]);
  }

  private normalizeRiskLevel(raw: string): string {
    const level = raw.trim().toLowerCase();
    if (level === 'high' || level === 'critical' || level === 'danger' || level === 'severe') return 'high';
    if (level === 'medium' || level === 'warning' || level === 'warn' || level === 'moderate') return 'medium';
    if (level === 'low' || level === 'normal' || level === 'none' || level === 'mild') return 'low';
    return 'unknown';
  }

  private riskLevelOf(analysis: CheckupAnalysis): string {
    return this.normalizeRiskLevel(analysis.risk_level ?? '');
  }

  /** 报告风险描述：risk_detail 优先，risk_summary 兜底（对齐 Android）。 */
  private checkupRiskText(analysis: CheckupAnalysis): string {
    const detail = (analysis.risk_detail ?? '').trim();
    if (detail.length > 0) return detail;
    return (analysis.risk_summary ?? '').trim();
  }

  private riskLabelOf(analysis: CheckupAnalysis): string {
    const label = analysis.risk_label ?? '';
    if (label.length > 0) return label;
    return this.textOf($r('app.string.c_risk_pending'));
  }

  private riskColorOf(analysis: CheckupAnalysis): string {
    return this.riskLevelColor(this.riskLevelOf(analysis));
  }

  private openCheckupAnalysis(title: string, analysis?: CheckupAnalysis): void {
    this.checkupAnalysisTitle = title;
    this.checkupAnalysis = analysis ?? {};
    this.showCheckupAnalysis = true;
  }

  private async readGuidanceCache(): Promise<string> {
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_guidance_cache');
      return await store.get(`data_${this.memberId}`, '') as string;
    } catch (e) {
      return '';
    }
  }

  private async saveGuidanceCache(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_guidance_cache');
      const data = this.guidance;
      await store.put(`data_${this.memberId}`, JSON.stringify(data));
      await store.flush();
    } catch (e) {
      // ignore
    }
  }

  private async guidanceAttemptedToday(): Promise<boolean> {
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_guidance_cache');
      const date = await store.get(`attempt_${this.memberId}`, '') as string;
      return date === this.todayKey();
    } catch (e) {
      return false;
    }
  }

  private async markGuidanceAttempt(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_guidance_cache');
      await store.put(`attempt_${this.memberId}`, this.todayKey());
      await store.flush();
    } catch (e) {
      // ignore
    }
  }

  private async morningGreetedToday(): Promise<boolean> {
    try {
      const store = await preferences.getPreferences(this.context(), 'morning_greeting');
      const date = await store.get('last_date', '') as string;
      return date === this.todayKey();
    } catch (e) {
      return false;
    }
  }

  private async openVoiceRobot(): Promise<void> {
    this.page = 'voiceRobot';
    this.voiceOffline = CloudVoice.isOfflinePreferred();
    this.voicePackMessage = '';
    await this.loadVoiceRobot();
    this.refreshVoicePackCount();
  }

  private async loadVoiceRobot(): Promise<void> {
    this.voiceRobotLoading = true;
    try {
      this.voiceRobot = await this.api.voiceRobot();
      CloudVoice.setVoiceId(this.voiceRobot.voice_id ?? '');
    } catch (e) {
      this.voicePackMessage = `读取音色失败：${e}`;
    } finally {
      this.voiceRobotLoading = false;
    }
  }

  private async chooseVoicePreset(voiceId: string): Promise<void> {
    if (this.voiceRobotSaving) return;
    this.voiceRobotSaving = true;
    try {
      this.voiceRobot = await this.api.selectVoice(voiceId);
      CloudVoice.setVoiceId(this.voiceRobot.voice_id ?? voiceId);
      this.refreshVoicePackCount();
    } catch (e) {
      promptAction.showToast({ message: `保存音色失败：${e}` });
    } finally {
      this.voiceRobotSaving = false;
    }
  }

  private async previewCurrentVoice(): Promise<void> {
    if (this.voicePreviewing) return;
    this.voicePreviewing = true;
    try {
      const data = await this.api.previewVoice('你好，我是小安。今天感觉怎么样？',
        this.voiceRobot.voice_id ?? '101002');
      const ok = await CloudVoice.playPreview(data);
      if (!ok) promptAction.showToast({ message: '试听播放失败，请检查网络或音色服务' });
    } catch (e) {
      promptAction.showToast({ message: `试听失败：${e}` });
    } finally {
      this.voicePreviewing = false;
    }
  }

  private async pickVoiceSample(): Promise<void> {
    if (this.voiceSampleBusy) return;
    this.voiceSampleBusy = true;
    this.voiceSampleNote = '';
    try {
      const documentPicker = new picker.DocumentViewPicker(this.context());
      const uris = await documentPicker.select();
      if (uris.length === 0) return;
      const uri = uris[0];
      const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      let buffer: ArrayBuffer;
      try {
        const stat = fileIo.statSync(file.fd);
        if (stat.size < 1024) {
          this.voiceSampleNote = '样本太短，请上传至少 5 秒的清晰录音';
          return;
        }
        if (stat.size > 8 * 1024 * 1024) {
          this.voiceSampleNote = '样本超过 8MB，请压缩后再上传';
          return;
        }
        buffer = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buffer);
      } finally {
        fileIo.closeSync(file);
      }
      const parts = uri.split('/');
      const fileName = parts.length > 0 ? parts[parts.length - 1] : 'voice_sample.m4a';
      const base64 = new util.Base64Helper().encodeToStringSync(new Uint8Array(buffer));
      const result = await this.api.uploadVoiceSample(base64, fileName);
      if (result.voice_robot !== undefined) {
        this.voiceRobot = result.voice_robot;
        CloudVoice.setVoiceId(this.voiceRobot.voice_id ?? '');
      }
      this.voiceSampleNote = result.note ?? result.clone_status ?? '样本已保存';
      promptAction.showToast({ message: '声音样本已上传' });
    } catch (e) {
      this.voiceSampleNote = `上传失败：${e}`;
    } finally {
      this.voiceSampleBusy = false;
    }
  }

  private async toggleVoiceOffline(): Promise<void> {
    this.voiceOffline = !this.voiceOffline;
    await CloudVoice.setOfflinePreferred(this.voiceOffline);
  }

  private refreshVoicePackCount(): void {
    const prompts = CloudVoice.packPrompts();
    let done = 0;
    for (const text of prompts) {
      if (CloudVoice.hasCached(text)) done++;
    }
    this.voicePackDone = done;
    this.voicePackTotal = prompts.length;
  }

  private async downloadVoicePack(): Promise<void> {
    if (this.voicePackBusy) return;
    this.voicePackBusy = true;
    this.voicePackDone = 0;
    this.voicePackTotal = CloudVoice.packPrompts().length;
    this.voicePackMessage = '正在下载常用语离线包…';
    try {
      const done = await CloudVoice.downloadPack(CloudVoice.packPrompts(), (done: number, total: number) => {
        this.voicePackDone = done;
        this.voicePackTotal = total;
      });
      this.voicePackMessage = `离线包已就绪：${done}/${this.voicePackTotal} 条常用语`;
    } catch (e) {
      this.voicePackMessage = `离线包下载失败：${e}`;
    } finally {
      this.voicePackBusy = false;
    }
  }

  private async previewOfflinePack(): Promise<void> {
    const prompts = CloudVoice.packPrompts();
    for (const text of prompts) {
      if (CloudVoice.hasCached(text)) {
        const ok = await CloudVoice.playCached(text);
        if (!ok) promptAction.showToast({ message: '离线常用语播放失败' });
        return;
      }
    }
    promptAction.showToast({ message: '离线包还没有下载' });
  }

  private async restoreElderLocationTracking(): Promise<void> {
    if (this.memberId.length === 0) return;
    try {
      const setting = await this.api.locationSetting(this.memberId);
      if (setting.enabled) {
        await ElderLocationTracker.start(this.context(), this.api, this.memberId,
          setting.member_name ?? '老人', setting);
      }
    } catch (e) {
      // 未开启/无权限时忽略
    }
  }

  private async openElderLocation(): Promise<void> {
    this.page = 'elderLocation';
    this.elderLocLoading = true;
    this.elderLocStatus = '';
    try {
      const families = await this.api.families();
      if (families.length === 0 || (families[0].id ?? '').length === 0) {
        this.elderLocMembers = [];
        this.elderLocStatus = '还没有家庭，请先创建家庭';
        return;
      }
      const detail = await this.api.family(families[0].id ?? '');
      this.elderLocMembers = detail.members ?? [];
      let index = 0;
      for (let i = 0; i < this.elderLocMembers.length; i++) {
        if ((this.elderLocMembers[i].id ?? '') === this.memberId) {
          index = i;
          break;
        }
      }
      this.elderLocMemberIndex = index;
      await this.loadElderLocationSetting(index);
    } catch (e) {
      this.elderLocStatus = `读取家庭失败：${e}`;
    } finally {
      this.elderLocLoading = false;
    }
  }

  private elderLocationMember(): FamilyMemberInfo {
    if (this.elderLocMemberIndex < 0 || this.elderLocMemberIndex >= this.elderLocMembers.length) return {};
    return this.elderLocMembers[this.elderLocMemberIndex];
  }

  private elderLocationAge(member: FamilyMemberInfo): number {
    if (member.age !== undefined && member.age > 0) return member.age;
    const birth = member.birth_date ?? '';
    if (birth.length < 10) return -1;
    const parts = birth.substring(0, 10).split('-');
    if (parts.length !== 3) return -1;
    const year = Number(parts[0]);
    const month = Number(parts[1]);
    const day = Number(parts[2]);
    if (year < 1900) return -1;
    const now = new Date();
    let age = now.getFullYear() - year;
    if (now.getMonth() + 1 < month || (now.getMonth() + 1 === month && now.getDate() < day)) age--;
    return age;
  }

  private async loadElderLocationSetting(index: number): Promise<void> {
    this.elderLocMemberIndex = index;
    const member = this.elderLocationMember();
    const memberId = member.id ?? '';
    if (memberId.length === 0) return;
    this.elderLocLoading = true;
    try {
      const data = await this.api.locationSetting(memberId);
      this.elderLocSetting = data;
      this.elderLocEnabled = data.enabled ?? false;
      this.elderLocAddress = data.home_address ?? '';
      this.elderLocRadius = `${data.radius_m ?? 300}`;
      this.elderLocMinAge = `${data.min_age ?? 65}`;
      this.elderLocInterval = `${data.interval_minutes ?? 30}`;
      this.elderLocHomeLat = data.home_lat ?? 0;
      this.elderLocHomeLng = data.home_lng ?? 0;
      const age = this.elderLocationAge(member);
      const minAge = data.min_age ?? 65;
      const eligible = data.eligible ?? age >= minAge;
      this.elderLocStatus = eligible
        ? (data.can_edit === false ? '只有家庭创建者或本人可修改' : '离开家庭位置并移动时，按设置间隔记录并通知全家')
        : `未达到年龄门槛（${minAge} 岁）或年龄未填，请先在档案填写出生日期`;
    } catch (e) {
      this.elderLocStatus = `读取设置失败：${e}`;
    } finally {
      this.elderLocLoading = false;
    }
  }

  private async useElderCurrentLocation(): Promise<void> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const result = await atManager.requestPermissionsFromUser(this.context(),
        ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION']);
      if (result.authResults.some((code: number) => code !== 0)) {
        this.elderLocStatus = '定位权限未授权';
        return;
      }
      const location = await geoLocationManager.getCurrentLocation({
        priority: geoLocationManager.LocationRequestPriority.ACCURACY,
        timeoutMs: 20000,
        maxAccuracy: 200
      });
      this.elderLocHomeLat = location.latitude;
      this.elderLocHomeLng = location.longitude;
      this.elderLocStatus = `已取当前位置：${location.latitude.toFixed(5)}, ${location.longitude.toFixed(5)}`;
    } catch (e) {
      this.elderLocStatus = `获取位置失败：${e}`;
    }
  }

  private async saveElderLocation(): Promise<void> {
    if (this.elderLocBusy) return;
    const member = this.elderLocationMember();
    const memberId = member.id ?? '';
    if (memberId.length === 0) return;
    if (this.elderLocEnabled && this.elderLocHomeLat === 0 && this.elderLocHomeLng === 0) {
      promptAction.showToast({ message: '请先设置家庭位置' });
      return;
    }
    this.elderLocBusy = true;
    try {
      let radius = Number(this.elderLocRadius);
      if (!Number.isFinite(radius)) radius = 300;
      let minAge = Number(this.elderLocMinAge);
      if (!Number.isFinite(minAge)) minAge = 65;
      let interval = Number(this.elderLocInterval);
      if (!Number.isFinite(interval)) interval = 30;
      const input: LocationSettingData = {
        enabled: this.elderLocEnabled,
        notify_family: true,
        home_lat: this.elderLocHomeLat,
        home_lng: this.elderLocHomeLng,
        home_address: this.elderLocAddress,
        radius_m: Math.max(50, Math.min(5000, Math.round(radius))),
        interval_minutes: Math.max(10, Math.min(120, Math.round(interval))),
        min_age: Math.max(0, Math.min(120, Math.round(minAge)))
      };
      const saved = await this.api.saveLocationSetting(memberId, input);
      this.elderLocSetting = saved;
      const isSelf = memberId === this.memberId;
      if (isSelf && this.elderLocEnabled) {
        const atManager = abilityAccessCtrl.createAtManager();
        // 后台定位（LOCATION_IN_BACKGROUND）是受限 ACL 权限：
        // 必须先拿到 LOCATION，再申请后台权限；ACL 还需在 AGC Profile 中申请通过。
        const authResults = await atManager.requestPermissionsFromUser(this.context(), [
          'ohos.permission.LOCATION',
          'ohos.permission.LOCATION_IN_BACKGROUND'
        ]);
        let granted = true;
        for (let i = 0; i < authResults.authResults.length; i++) {
          if (authResults.authResults[i] !== 0) {
            granted = false;
          }
        }
        if (!granted) {
          this.elderLocEnabled = false;
          this.elderLocStatus = '未获得后台定位权限：请在系统设置中允许“始终允许”定位，或到 AGC 申请后台定位 ACL 后重新安装';
          promptAction.showToast({ message: '缺少后台定位权限，已关闭老人外出定位' });
          return;
        }
        await ElderLocationTracker.start(this.context(), this.api, memberId,
          member.name ?? '老人', saved);
        this.elderLocStatus = '已开启：按设置间隔检查，移动时通知家人';
      } else {
        if (isSelf) ElderLocationTracker.stop();
        this.elderLocStatus = this.elderLocEnabled ? `已为 ${member.name ?? '老人'} 开启` : '已关闭';
      }
      promptAction.showToast({ message: '设置已保存' });
    } catch (e) {
      this.elderLocStatus = `保存失败：${e}`;
    } finally {
      this.elderLocBusy = false;
    }
  }

  private async purchasePlan(planType: string): Promise<void> {
    const tier = this.selectedPlanTier();
    if (tier <= 0) {
      return;
    }
    const familyCount = this.dossier.family?.member_count ?? 1;
    const seats = planType === 'family' ? Math.max(1, familyCount) : 1;
    let familyId = this.selectedFamilyId;
    if (planType === 'family' && familyId.length === 0) {
      try {
        this.families = await this.api.families();
        if (this.families.length > 0) {
          this.selectedFamilyId = this.families[0].id ?? '';
          familyId = this.selectedFamilyId;
        }
      } catch (ignored) {
      }
    }
    if (this.membershipBusy) {
      return;
    }
    this.membershipBusy = true;
    try {
      const order = await this.api.createMembershipOrder(planType, seats, familyId, tier);
      if (order.id) {
        await this.api.payMembershipOrder(order.id);
        this.membership = await this.api.membershipStatus();
        this.membershipPlans = await this.api.membershipPlans();
        this.syncMembershipSelection();
        promptAction.showToast({ message: $r('app.string.hmsg_c44f306a10b2') });
      }
    } catch (e) {
      const message = `${e}`;
      if (message.indexOf('400') >= 0 || message.indexOf('额度') >= 0 || message.indexOf('quota') >= 0) {
        promptAction.showToast({ message: $r('app.string.m_quota_exceeded') });
      } else {
        this.error = this.tpl($r('app.string.tpl_err_031'), [message]);
      }
    } finally {
      this.membershipBusy = false;
    }
  }

  private async saveGoalProgress(): Promise<void> {
    if (this.selectedGoalId.length === 0 || this.goalProgress.trim().length === 0) {
      return;
    }
    try {
      await this.api.updateGoal(this.selectedGoalId, this.goalProgress.trim());
      this.selectedGoalId = '';
      this.goalProgress = '';
      await this.openGoals();
      promptAction.showToast({ message: $r('app.string.hmsg_14bd8135122a') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_032'), [`${e}`]);
    }
  }

  private async addGoal(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.newGoalTitle.trim().length === 0) {
      return;
    }
    try {
      await this.api.createGoal(this.memberId, this.newGoalTitle.trim(), this.newGoalTarget.trim(), this.newGoalUnit.trim());
      this.newGoalTitle = '';
      this.newGoalTarget = '';
      this.newGoalUnit = '';
      await this.openGoals();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_033'), [`${e}`]);
    }
  }

  private async addTask(): Promise<void> {
    if (this.newTaskTitle.trim().length === 0) {
      return;
    }
    try {
      await this.api.createTask(this.memberId, this.newTaskTitle.trim());
      this.newTaskTitle = '';
      await this.openGoals();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_034'), [`${e}`]);
    }
  }

  private async openMyConsultations(): Promise<void> {
    this.page = 'coachConsultations';
    this.detailLoading = true;
    try {
      this.myConsultations = await this.api.myCoachConsultations();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_035'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async openConsultation(id: string): Promise<void> {
    this.page = 'coachConsultationDetail';
    this.detailLoading = true;
    try {
      this.selectedConsultation = await this.api.coachConsultation(id);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_036'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async sendCoachMessage(): Promise<void> {
    const content = this.coachMessageText.trim();
    if (content.length === 0 || !this.selectedConsultation.id) {
      return;
    }
    try {
      await this.api.sendCoachMessage(this.selectedConsultation.id, content);
      this.coachMessageText = '';
      this.selectedConsultation = await this.api.coachConsultation(this.selectedConsultation.id);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_037'), [`${e}`]);
    }
  }

  private async submitCoachQuestion(): Promise<void> {
    if (!this.selectedCoach.accountId || this.coachQuestion.trim().length === 0) {
      return;
    }
    this.coachSubmitting = true;
    try {
      await this.api.createCoachConsultation(this.selectedCoach.accountId, this.memberId, this.coachQuestion.trim());
      promptAction.showToast({ message: $r('app.string.hmsg_adbd70ad912a') });
      this.coachQuestion = '';
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_038'), [`${e}`]);
    } finally {
      this.coachSubmitting = false;
    }
  }

  private async openCoaches(): Promise<void> {
    this.page = 'coaches';
    this.detailLoading = true;
    try {
      this.coaches = await this.api.coaches();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_030'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async rebuildGoalsFromPersona(): Promise<void> {
    this.goalRebuilding = true;
    try {
      const result = await this.api.rebuildGoals(this.memberId);
      promptAction.showToast({ message: this.tpl($r('app.string.tpl_persona_created'), [`${result.created ?? 0}`]) });
      await this.openGoals();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_039'), [`${e}`]);
    } finally {
      this.goalRebuilding = false;
    }
  }

  private async loadWeeklyReport(): Promise<void> {
    try {
      this.weeklyReport = await this.api.weeklyReport(this.memberId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_040'), [`${e}`]);
    }
  }

  private async openGoals(): Promise<void> {
    this.page = 'goals';
    this.detailLoading = true;
    try {
      this.goals = await this.api.goals(this.memberId);
      this.tasks = await this.api.tasks(this.memberId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_041'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async openHistory(): Promise<void> {
    this.page = 'history';
    this.listError = '';
    this.detailLoading = true;
    try {
      this.historyItems = await this.api.history(this.memberId);
      this.historyUpdatedLabel = this.lastKnownLabel(Date.now());
    } catch (e) {
      this.listError = this.textOf($r('app.string.arc_error'));
    } finally {
      this.detailLoading = false;
    }
  }

  private openCheckupDetail(checkup: Checkup): void {
    if (this.page !== 'checkupDetail') {
      this.checkupDetailBackPage = this.page;
    }
    this.selectedCheckup = checkup;
    this.page = 'checkupDetail';
  }

  private async openDocumentDetail(documentId: string): Promise<void> {
    if (this.page !== 'documentDetail') {
      this.documentDetailBackPage = this.page;
    }
    this.page = 'documentDetail';
    this.detailLoading = true;
    try {
      this.selectedDocument = await this.api.document(documentId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_043'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async parseSelectedDocument(): Promise<void> {
    if (!this.guardWritable()) return;
    if (!this.selectedDocument.id) {
      return;
    }
    try {
      this.uploadText = '';
      this.docParsing = true;
      await this.api.parseDocument(this.selectedDocument.id);
      this.selectedDocument = await this.api.document(this.selectedDocument.id);
      promptAction.showToast({ message: $r('app.string.hmsg_85752ec40caa') });
    } catch (e) {
      this.uploadText = this.tpl($r('app.string.tpl_err_044'), [`${e}`]);
    } finally {
      this.docParsing = false;
    }
  }

  private async openFamily(): Promise<void> {
    this.page = 'family';
    this.detailLoading = true;
    try {
      this.families = await this.api.families();
      if (this.families.length > 0) {
        const target = this.families.find((item: FamilyInfo) =>
          (item.id ?? '') === this.selectedFamilyId) ?? this.families[0];
        this.selectedFamilyId = target.id ?? '';
        if (target.id) {
          const detail = await this.api.family(target.id);
          this.familyMembers = detail.members ?? [];
          this.familyNameValue = detail.name ?? target.name ?? '我的家庭';
        }
      }
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_045'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
    this.checkInviteRequestsAndNotify();
    this.loadMyInviteRequests();
  }

  private async selectFamily(family: FamilyInfo): Promise<void> {
    if (!family.id) return;
    this.selectedFamilyId = family.id;
    this.detailLoading = true;
    try {
      const detail = await this.api.family(family.id);
      this.familyMembers = detail.members ?? [];
      this.familyNameValue = detail.name ?? family.name ?? '我的家庭';
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_045'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async editFamilyAction(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.selectedFamilyId.length === 0) return;
    if (this.familyEditName.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_299eaf8e797e') });
      return;
    }
    this.detailLoading = true;
    try {
      await this.api.updateFamily(this.selectedFamilyId, this.familyEditName.trim(), this.familyEditRemark.trim());
      this.showFamilyEdit = false;
      await this.openFamily();
      promptAction.showToast({ message: $r('app.string.hmsg_58e5ee1c84d7') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_046'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async createFamilyAction(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.familyCreateName.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_072c94a0318a') });
      return;
    }
    this.detailLoading = true;
    try {
      const family = await this.api.createFamily(this.familyCreateName.trim(), this.familyCreateRemark.trim());
      this.selectedFamilyId = family.id ?? '';
      this.familyCreateName = '';
      this.familyCreateRemark = '';
      this.showFamilyCreate = false;
      await this.openFamily();
      promptAction.showToast({ message: $r('app.string.hmsg_b08423d86650') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_047'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async addFamilyMemberAction(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.selectedFamilyId.length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_65e9636d7b79') });
      return;
    }
    if (this.memberCreateName.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_ea19f8eecc88') });
      return;
    }
    this.detailLoading = true;
    try {
      await this.api.createMember(this.selectedFamilyId, this.memberCreateName.trim(),
        this.memberCreateRelation, this.memberCreateGender, this.memberCreateBirth);
      this.memberCreateName = '';
      this.memberCreateBirth = '';
      this.showMemberCreate = false;
      await this.openFamily();
      promptAction.showToast({ message: $r('app.string.hmsg_63a87380d452') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_048'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async inviteFamilyAction(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.selectedFamilyId.length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_65e9636d7b79') });
      return;
    }
    this.detailLoading = true;
    try {
      const info = await this.api.inviteFamily(this.selectedFamilyId);
      this.inviteCode = info.code ?? info.invite_code ?? '';
      this.inviteShareUrl = info.share_url ?? '';
      promptAction.showToast({ message: $r('app.string.hmsg_8db82a330b77') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_049'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async deleteFamilyAction(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.selectedFamilyId.length === 0) return;
    this.detailLoading = true;
    try {
      await this.api.deleteFamily(this.selectedFamilyId);
      this.selectedFamilyId = '';
      await this.openFamily();
      promptAction.showToast({ message: $r('app.string.hmsg_b03c4a661ec9') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_050'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async switchFamilyMember(memberId: string): Promise<void> {
    this.detailLoading = true;
    try {
      await this.api.setDefaultMember(memberId);
      await this.loadProfile();
      await this.openFamily();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_051'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async addCheckup(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.checkupSummaryInput.trim().length === 0 && this.checkupItemName.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_94edf469ed65') });
      return;
    }
    this.detailLoading = true;
    try {
      await this.api.createCheckup(this.memberId, this.checkupDateInput, this.checkupInstitutionInput,
        this.checkupSummaryInput, this.checkupItemName, this.checkupItemValue, this.checkupItemUnit);
      this.checkupDateInput = '';
      this.checkupInstitutionInput = '';
      this.checkupSummaryInput = '';
      this.checkupItemName = '';
      this.checkupItemValue = '';
      this.checkupItemUnit = '';
      this.showCheckupForm = false;
      await this.openCheckups();
      promptAction.showToast({ message: $r('app.string.hmsg_03007f529597') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_052'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async loadStrategyMatrix(): Promise<void> {
    if (this.strategyDiseases.length > 0 || this.strategyLoading) return;
    this.strategyLoading = true;
    try {
      const buffer = await getContext(this).resourceManager.getRawFileContent('strategy_matrix_v1.json');
      const text = new util.TextDecoder('utf-8').decode(new Uint8Array(buffer));
      const data = JSON.parse(text) as StrategyMatrixFile;
      this.strategyDiseases = data.diseases ?? [];
      this.strategyRedFlags = data.red_flags ?? [];
    } catch (e) {
      promptAction.showToast({ message: `慢病策略加载失败：${e}` });
    } finally {
      this.strategyLoading = false;
    }
  }

  private openDiseaseStrategy(): void {
    this.page = 'diseaseStrategy';
    this.loadStrategyMatrix();
  }

  private matchedStrategyDiseases(): StrategyDisease[] {
    const tags: string[] = [];
    for (const item of this.dossier.profile?.past_history ?? []) {
      const name = (item.name ?? '').trim();
      if (name.length >= 2) tags.push(name);
    }
    const constitution = this.dossier.profile?.constitution ?? '';
    if (constitution.length >= 2) tags.push(constitution);
    if (tags.length === 0) return [];
    return this.strategyDiseases.filter((d: StrategyDisease) => {
      const name = d.disease ?? '';
      if (name.length === 0) return false;
      return tags.some((tag: string) => name.includes(tag) || tag.includes(name));
    });
  }

  @Builder
  private diseaseStrategyView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text('MY DISEASE STRATEGY').fontSize(9).fontColor(COLOR_SUB)
            Text('我的慢病策略').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
        }.width('100%').padding({ top: 14 })
        Text('按《慢病与大病全域康养策略矩阵 V1.0》匹配档案：关键指标、复查节奏、恶化信号与沟通边界。'
          + '这是康养信息，不替代医生诊断、处方或预后判断。')
          .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        if (this.strategyLoading) {
          AiProgressRow({ running: true, template: '正在加载策略矩阵…' })
        } else if (this.matchedStrategyDiseases().length === 0) {
          Column({ space: 5 }) {
            Text('档案里还没有匹配到明确的慢病诊断').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text('完善档案中的既往史/慢病标签后，这里会自动显示对应疾病卡；也可以先看下面的通用红旗自查。')
              .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
          }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(20)
        } else {
          ForEach(this.matchedStrategyDiseases(), (card: StrategyDisease) => {
            Column({ space: 4 }) {
              Text(card.system ?? '').fontSize(9).fontColor(COLOR_PURPLE)
              Text(card.disease ?? '').fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              Text(`关键指标：${card.indicators ?? '--'}`).fontSize(10).fontColor(COLOR_INK).lineHeight(16)
              Text(`复查/自测：${card.frequency ?? '--'}`).fontSize(10).fontColor(COLOR_INK).lineHeight(16)
              Text(`恶化信号：${card.warning_signs ?? '--'}`).fontSize(10).fontColor('#B42318').lineHeight(16)
              Text(`沟通边界：${card.empathy_forbidden ?? '--'}`).fontSize(10).fontColor(COLOR_SUB).lineHeight(15)
            }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(20)
          }, (card: StrategyDisease, index: number) => `strategy-${index}`)
        }
        Column({ space: 4 }) {
          Text('通用红旗 · 立即就医/拨打 120').fontSize(14).fontWeight(FontWeight.Bold).fontColor('#B42318')
          ForEach(this.strategyRedFlags, (flag: StrategyRedFlag) => {
            Text(`· ${flag.signal ?? ''} → ${flag.possible ?? ''}｜${flag.action ?? ''}（${flag.window ?? ''}）`)
              .fontSize(10).fontColor(COLOR_INK).lineHeight(16)
          }, (flag: StrategyRedFlag, index: number) => `flag-${index}`)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Text('以上为康养信息与风险提示，不构成诊断或处方；用药与治疗以医生意见为准。')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
      }.padding({ left: 16, right: 16, bottom: 90 })
    }.width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  private async openFollowUpPlan(): Promise<void> {
    this.page = 'followUpPlan';
    this.listError = '';
    await this.loadCheckupsCache();
    this.detailLoading = true;
    try {
      this.checkups = await this.api.checkups(this.memberId);
      this.checkupsUpdatedLabel = this.lastKnownLabel(Date.now());
    } catch (e) {
      this.listError = this.textOf($r('app.string.arc_error'));
    } finally {
      this.detailLoading = false;
    }
  }

  @Builder
  private followUpPlanView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text('FOLLOW-UP PLAN').fontSize(9).fontColor(COLOR_SUB)
            Text('复检计划').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
        }.width('100%').padding({ top: 14 })
        Text('按最近几次报告整理医生给出的复查建议与计划；具体复查时间、项目以医生意见为准。')
          .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        if (this.detailLoading && this.checkups.length === 0) {
          AiProgressRow({ running: true, template: '正在读取最近报告…' })
        } else if (this.listError.length > 0 && this.checkups.length === 0) {
          Text(this.listError).fontSize(11).fontColor(COLOR_HERMES)
          Button('重试').height(36).fontSize(11).backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.openFollowUpPlan(); })
        } else if (this.checkups.length === 0) {
          Column({ space: 6 }) {
            Text('还没有体检/检查报告').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text('上传报告后，这里会显示医生建议的复查时间与项目。')
              .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
            Button('去看体检记录').height(36).width('100%').fontSize(11)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.openCheckups(); })
          }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(20)
        } else {
          ForEach(this.checkups, (c: Checkup) => {
            Column({ space: 5 }) {
              Row() {
                Text(c.checkup_date ?? '日期未知').fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
                Text(c.analysis?.risk_label ?? c.analysis?.risk_level ?? '待解读')
                  .fontSize(9).fontColor(c.analysis?.risk_level === 'high' ? '#B42318' : COLOR_PURPLE)
              }.width('100%')
              Text(c.institution ?? '体检/检查报告').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              Text((c.analysis?.follow_up ?? '').length > 0
                ? c.analysis?.follow_up ?? ''
                : '该报告未给出明确复查建议；如医生已安排复查，请按医嘱执行。')
                .fontSize(10).fontColor(COLOR_INK).lineHeight(16)
              if ((c.analysis?.risk_summary ?? '').length > 0) {
                Text(c.analysis?.risk_summary ?? '').fontSize(9).fontColor(COLOR_SUB).lineHeight(14)
              }
            }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(16)
          }, (c: Checkup, index: number) => c.id ?? `follow-${index}`)
          Button('查看全部体检记录').height(40).width('100%').fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.openCheckups(); })
        }
        Text('复检计划仅作康养复查安排参考，不替代医生意见；出现急症请立即就医。')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
      }.padding({ left: 16, right: 16, bottom: 90 })
    }.width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  private async openFamilyRecords(): Promise<void> {
    this.page = 'familyRecords';
    if (this.familyMembers.length === 0) {
      try {
        this.families = await this.api.families();
        if (this.families.length > 0 && this.families[0].id) {
          const detail = await this.api.family(this.families[0].id);
          this.familyMembers = detail.members ?? [];
        }
      } catch (e) {
        promptAction.showToast({ message: `家庭成员加载失败：${e}` });
      }
    }
    const self = this.familyMembers.find((m: FamilyMemberInfo) => m.id === this.memberId)
      ?? this.familyMembers[0];
    if (self !== undefined) {
      this.loadFamilyRecordCenter(self);
    }
  }

  private async loadFamilyRecordCenter(member: FamilyMemberInfo): Promise<void> {
    const id = member.id ?? '';
    if (id.length === 0) return;
    this.rcMemberId = id;
    this.rcMemberName = member.name ?? '家庭成员';
    this.rcLoading = true;
    this.rcError = '';
    try {
      this.rcCheckups = await this.api.checkups(id);
      this.rcDocuments = await this.api.documents(id);
      const timeline = await this.api.timeline(id);
      this.rcTimeline = timeline
        .filter((item: TimelineItem) => item.event_type === 'daily_summary')
        .slice(0, 10);
    } catch (e) {
      this.rcError = `记录加载失败：${e}`;
    } finally {
      this.rcLoading = false;
    }
  }

  private async uploadFamilyRecord(): Promise<void> {
    if (this.rcMemberId.length === 0 || this.uploading) return;
    try {
      const documentPicker = new picker.DocumentViewPicker(this.context());
      const uris = await documentPicker.select();
      if (uris.length === 0) return;
      const uri = uris[0];
      const parts = uri.split('/');
      const fileName = parts.length > 0 ? parts[parts.length - 1] : '健康报告';
      this.uploading = true;
      this.uploadText = '正在上传…';
      const document = await this.api.uploadDocument(this.rcMemberId, uri, fileName, this.rcUploadType);
      if ((this.rcUploadType === 'exam' || this.rcUploadType === 'report')
        && (document.id ?? '').length > 0) {
        this.uploadText = '已上传，正在解析报告…';
        try {
          await this.api.parseDocument(document.id ?? '');
        } catch (parseError) {
          this.uploadText = `上传成功，解析失败：${parseError}`;
        }
      }
      this.uploadText = '上传成功，正在刷新…';
      const member: FamilyMemberInfo = { id: this.rcMemberId, name: this.rcMemberName };
      await this.loadFamilyRecordCenter(member);
      promptAction.showToast({ message: '上传成功' });
    } catch (e) {
      this.uploadText = `上传失败：${e}`;
    } finally {
      this.uploading = false;
    }
  }

  private filteredRcCheckups(): Checkup[] {
    if (this.rcFilter === 'risk') {
      return this.rcCheckups.filter((c: Checkup) => c.analysis?.risk_level === 'high'
        || c.analysis?.risk_level === 'medium');
    }
    if (this.rcFilter === 'abnormal') {
      return this.rcCheckups.filter((c: Checkup) =>
        (c.items ?? []).some((item: CheckupItem) => item.abnormal === true || item.flag === 'high' || item.flag === 'low'));
    }
    return this.rcCheckups;
  }

  private filteredRcDocuments(): HealthDocument[] {
    if (this.rcDocFilter === 'parsed') {
      return this.rcDocuments.filter((d: HealthDocument) =>
        d.status === 'completed' || d.status === 'success' || d.status === 'parsed' || d.status === 'ready');
    }
    if (this.rcDocFilter === 'pending') {
      return this.rcDocuments.filter((d: HealthDocument) =>
        d.status === 'pending' || d.status === 'uploaded' || d.status === 'parsing' || (d.status ?? '').length === 0);
    }
    if (this.rcDocFilter === 'failed') {
      return this.rcDocuments.filter((d: HealthDocument) =>
        d.status === 'failed' || d.status === 'error' || (d.error ?? '').length > 0);
    }
    return this.rcDocuments;
  }

  private rcDailyKey(item: TimelineItem): string {
    return (item.id ?? '').length > 0 ? (item.id ?? '')
      : `${item.event_time ?? ''}|${item.title ?? ''}`;
  }

  @Builder
  private familyRecordsView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text('FAMILY RECORDS').fontSize(9).fontColor(COLOR_SUB)
            Text('家庭健康档案').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Text('老人定位').fontSize(11).fontColor(COLOR_PURPLE).margin({ right: 12 })
            .onClick(() => { this.openElderLocation(); })
          Text('家庭管理').fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.page = 'family'; })
        }.width('100%').padding({ top: 14 })
        Text('查看家庭成员的健康档案、体检记录与日常汇总；切换成员后进入档案页。')
          .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        if (this.familyMembers.length === 0) {
          Column({ space: 6 }) {
            Text('还没有家庭成员').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text('先在家庭管理中创建/加入家庭，再回来查看家庭健康档案。')
              .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
            Button('去家庭管理').height(38).width('100%').fontSize(11)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .onClick(() => { this.page = 'family'; })
          }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(20)
        } else {
          ForEach(this.familyMembers, (member: FamilyMemberInfo) => {
            Row() {
              Column({ space: 2 }) {
                Text(member.name ?? '家庭成员').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
                Text(`${member.relation ?? ''}${(member.role_label ?? '').length > 0 ? ' · ' + member.role_label : ''}`)
                  .fontSize(9).fontColor(COLOR_SUB)
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Text(this.rcMemberId === (member.id ?? '') ? '已选' : '查看记录').fontSize(10)
                .fontColor(this.rcMemberId === (member.id ?? '') ? COLOR_GREEN : COLOR_PURPLE)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .backgroundColor('#F4F2FF').borderRadius(14)
                .onClick(() => { this.loadFamilyRecordCenter(member); })
            }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)
          }, (member: FamilyMemberInfo, index: number) => `fm-${index}`)
        }
        if (this.rcLoading) {
          AiProgressRow({ running: true, template: '正在读取成员记录…' })
        } else if (this.rcError.length > 0) {
          Text(this.rcError).fontSize(10).fontColor(COLOR_HERMES)
        } else if (this.rcMemberId.length > 0) {
          Row({ space: 6 }) {
            Button('体检报告').height(32).layoutWeight(1).fontSize(10)
              .backgroundColor(this.rcUploadType === 'exam' ? COLOR_PURPLE : '#F4F2FF')
              .fontColor(this.rcUploadType === 'exam' ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.rcUploadType = 'exam'; })
            Button('检查报告').height(32).layoutWeight(1).fontSize(10)
              .backgroundColor(this.rcUploadType === 'report' ? COLOR_PURPLE : '#F4F2FF')
              .fontColor(this.rcUploadType === 'report' ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.rcUploadType = 'report'; })
            Button('健康文档').height(32).layoutWeight(1).fontSize(10)
              .backgroundColor(this.rcUploadType === 'record' ? COLOR_PURPLE : '#F4F2FF')
              .fontColor(this.rcUploadType === 'record' ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.rcUploadType = 'record'; })
          }.width('100%')
          Button(this.uploading ? '上传中…' : `为 ${this.rcMemberName} 上传报告/文档`)
            .height(40).width('100%').fontSize(11)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.uploading)
            .onClick(() => { this.uploadFamilyRecord(); })
          if (this.uploadText.length > 0) {
            Text(this.uploadText).fontSize(9).fontColor(COLOR_SUB)
          }
          Row({ space: 8 }) {
            Button('查看全部体检').height(36).layoutWeight(1).fontSize(10)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.openCheckups(this.rcMemberId, 'familyRecords'); })
            Button('查看全部文档').height(36).layoutWeight(1).fontSize(10)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.openDocuments(this.rcMemberId, 'familyRecords'); })
          }.width('100%')
          Column({ space: 5 }) {
            Text(`${this.rcMemberName} · 体检记录（${this.filteredRcCheckups().length}）`)
              .fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Row({ space: 6 }) {
              Text('全部').fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14).fontColor(this.rcFilter === 'all' ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(this.rcFilter === 'all' ? COLOR_PURPLE : '#F4F2FF')
                .onClick(() => { this.rcFilter = 'all'; })
              Text('高风险').fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14).fontColor(this.rcFilter === 'risk' ? '#FFFFFF' : '#B3261E')
                .backgroundColor(this.rcFilter === 'risk' ? '#B3261E' : '#FDEBE9')
                .onClick(() => { this.rcFilter = 'risk'; })
              Text('异常项').fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14).fontColor(this.rcFilter === 'abnormal' ? '#FFFFFF' : COLOR_ORANGE)
                .backgroundColor(this.rcFilter === 'abnormal' ? COLOR_ORANGE : '#FFF4EC')
                .onClick(() => { this.rcFilter = 'abnormal'; })
            }.width('100%')
            if (this.filteredRcCheckups().length === 0) {
              Text('该筛选下暂无体检/检查报告').fontSize(10).fontColor(COLOR_SUB)
            }
            ForEach(this.filteredRcCheckups().slice(0, 5), (c: Checkup) => {
              Text(`${c.checkup_date ?? '日期未知'} · ${c.institution ?? '未标注机构'} · ${c.analysis?.risk_label ?? c.analysis?.risk_level ?? '待解读'}`)
                .fontSize(10).fontColor(COLOR_INK)
                .onClick(() => { this.openCheckupDetail(c); })
            }, (c: Checkup, index: number) => `rc-check-${index}`)
          }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(16)
          Column({ space: 5 }) {
            Text(`${this.rcMemberName} · 健康文档（${this.filteredRcDocuments().length}）`)
              .fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Row({ space: 6 }) {
              Text('全部').fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14).fontColor(this.rcDocFilter === 'all' ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(this.rcDocFilter === 'all' ? COLOR_PURPLE : '#F4F2FF')
                .onClick(() => { this.rcDocFilter = 'all'; })
              Text('已解析').fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14).fontColor(this.rcDocFilter === 'parsed' ? '#FFFFFF' : COLOR_GREEN)
                .backgroundColor(this.rcDocFilter === 'parsed' ? COLOR_GREEN : '#E9F8F2')
                .onClick(() => { this.rcDocFilter = 'parsed'; })
              Text('待解析').fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14).fontColor(this.rcDocFilter === 'pending' ? '#FFFFFF' : COLOR_ORANGE)
                .backgroundColor(this.rcDocFilter === 'pending' ? COLOR_ORANGE : '#FFF4EC')
                .onClick(() => { this.rcDocFilter = 'pending'; })
              Text('失败').fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14).fontColor(this.rcDocFilter === 'failed' ? '#FFFFFF' : '#B3261E')
                .backgroundColor(this.rcDocFilter === 'failed' ? '#B3261E' : '#FDEBE9')
                .onClick(() => { this.rcDocFilter = 'failed'; })
            }.width('100%')
            if (this.filteredRcDocuments().length === 0) {
              Text('暂无健康文档').fontSize(10).fontColor(COLOR_SUB)
            }
            ForEach(this.filteredRcDocuments().slice(0, 5), (d: HealthDocument) => {
              Text(`${d.title ?? d.file_name ?? '未命名文档'} · ${d.status ?? ''}`)
                .fontSize(10).fontColor(COLOR_INK)
                .onClick(() => { this.openDocumentDetail(d.id ?? ''); })
            }, (d: HealthDocument, index: number) => `rc-doc-${index}`)
          }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(16)
          Column({ space: 5 }) {
            Text(`${this.rcMemberName} · 每日健康记录（${this.rcTimeline.length}）`)
              .fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            if (this.rcTimeline.length === 0) {
              Text('暂无每日汇总；当天记录会在 23:50 汇总后出现。')
                .fontSize(10).fontColor(COLOR_SUB)
            }
            ForEach(this.rcTimeline, (item: TimelineItem) => {
              Column({ space: 3 }) {
                Text(`${item.event_time ?? ''} · ${item.title ?? '每日健康记录'}`)
                  .fontSize(10).fontColor(COLOR_INK)
                if (this.rcExpandedDailyId === this.rcDailyKey(item)) {
                  Text((item.summary ?? '').length > 0 ? (item.summary ?? '') : '暂无摘要')
                    .fontSize(9).fontColor(COLOR_SUB).lineHeight(14)
                }
              }.alignItems(HorizontalAlign.Start).width('100%').padding({ top: 3, bottom: 3 })
              .onClick(() => {
                this.rcExpandedDailyId = this.rcExpandedDailyId === this.rcDailyKey(item)
                  ? '' : this.rcDailyKey(item);
              })
            }, (item: TimelineItem, index: number) => `rc-day-${index}`)
          }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(16)
        }
        Text('家庭成员健康数据按授权范围展示；切换成员会同步当前账号的默认成员。')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
      }.padding({ left: 16, right: 16, bottom: 90 })
    }.width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  private async openCheckups(targetMemberId: string = '', backPage: string = 'records'): Promise<void> {
    this.page = 'checkups';
    this.checkupsBackPage = backPage;
    this.recordsTargetMemberId = targetMemberId;
    this.listError = '';
    const target = targetMemberId.length > 0 ? targetMemberId : this.memberId;
    if (target === this.memberId) {
      // 先展示 last-known 报告列表，后台刷新原地更新
      await this.loadCheckupsCache();
    } else {
      this.checkups = [];
    }
    this.detailLoading = true;
    let fetched = false;
    try {
      this.checkups = await this.api.checkups(target);
      this.checkupsUpdatedLabel = this.lastKnownLabel(Date.now());
      fetched = true;
    } catch (e) {
      this.listError = this.textOf($r('app.string.arc_error'));
    } finally {
      this.detailLoading = false;
    }
    if (fetched && target === this.memberId) {
      await this.saveCheckupsCache();
    }
  }

  private async pickAndUpload(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.uploading) {
      return;
    }
    try {
      const documentPicker = new picker.DocumentViewPicker(this.context());
      const uris = await documentPicker.select();
      if (uris.length === 0) {
        return;
      }
      const uri = uris[0];
      const parts = uri.split('/');
      const fileName = parts.length > 0 ? parts[parts.length - 1] : '体检报告';
      this.uploading = true;
      this.uploadText = '正在上传…';
      await this.api.uploadDocument(this.memberId, uri, fileName);
      this.uploadText = '上传成功，正在刷新…';
      await this.openDocuments();
      promptAction.showToast({ message: $r('app.string.hmsg_d41e8d2e5bd6') });
    } catch (e) {
      this.uploadText = this.tpl($r('app.string.tpl_err_054'), [`${e}`]);
    } finally {
      this.uploading = false;
    }
  }

  private async parseDocument(documentId: string): Promise<void> {
    try {
      this.uploadText = '';
      this.docParsing = true;
      await this.api.parseDocument(documentId);
      await this.openDocuments();
      promptAction.showToast({ message: $r('app.string.hmsg_2a96e01672c0') });
    } catch (e) {
      this.uploadText = this.tpl($r('app.string.tpl_err_044'), [`${e}`]);
    } finally {
      this.docParsing = false;
    }
  }

  private async openDocuments(targetMemberId: string = '', backPage: string = 'records'): Promise<void> {
    this.page = 'documents';
    this.documentsBackPage = backPage;
    this.recordsTargetMemberId = targetMemberId;
    this.listError = '';
    const target = targetMemberId.length > 0 ? targetMemberId : this.memberId;
    if (target === this.memberId) {
      await this.loadDocumentsCache();
    } else {
      this.documents = [];
    }
    this.detailLoading = true;
    let fetched = false;
    try {
      this.documents = await this.api.documents(target);
      this.documentsUpdatedLabel = this.lastKnownLabel(Date.now());
      fetched = true;
    } catch (e) {
      this.listError = this.textOf($r('app.string.arc_error'));
    } finally {
      this.detailLoading = false;
    }
    if (fetched && target === this.memberId) {
      await this.saveDocumentsCache();
    }
  }

  private openProfileEdit(): void {
    if (!this.guardWritable()) return;
    const member = this.dossier.member ?? {};
    const profile = this.dossier.profile ?? {};
    const basic = profile.basic_info ?? {};
    this.editName = member.name ?? '';
    this.editGender = member.gender ?? '';
    this.editBirth = member.birth_date ?? '';
    this.editRelation = member.relation ?? '';
    this.editBloodType = member.blood_type ?? '';
    this.editMemberPhone = member.phone ?? '';
    this.editHeight = basic.height_cm === undefined ? '' : `${basic.height_cm}`;
    this.editWeight = basic.weight_kg === undefined ? '' : `${basic.weight_kg}`;
    this.editAddress = basic.address ?? '';
    this.editOccupation = basic.occupation ?? '';
    this.editMarital = basic.marital_status ?? '';
    this.editEmergencyContact = basic.emergency_contact ?? '';
    this.editEmergencyPhone = basic.emergency_phone ?? '';
    this.editConstitution = profile.constitution ?? '';
    this.editNotes = profile.notes ?? '';
    this.editTags = (profile.tags ?? []).join('、');
    this.editAllergies = this.itemsToLines(profile.allergies ?? []);
    this.editMedications = this.itemsToLines(profile.medications ?? []);
    this.editPast = this.itemsToLines(profile.past_history ?? []);
    this.editFamily = this.itemsToLines(profile.family_history ?? []);
    this.editSurgeries = this.itemsToLines(profile.surgeries ?? []);
    this.editVaccinations = this.itemsToLines(profile.vaccinations ?? []);
    this.editSupplements = this.itemsToLines(profile.supplements ?? []);
    const lifestyle = profile.lifestyle ?? {};
    this.editSleep = lifestyle.sleep ?? '';
    this.editDiet = lifestyle.diet ?? '';
    this.editExercise = lifestyle.exercise ?? '';
    this.editSmoking = lifestyle.smoking ?? '';
    this.editAlcohol = lifestyle.alcohol ?? '';
    this.editMood = lifestyle.mood ?? '';
    this.page = 'profileEdit';
  }

  private itemsToLines(items: ProfileItem[]): string {
    const values: string[] = [];
    items.forEach((item: ProfileItem) => {
      const text = item.name ?? item.drug ?? item.value ?? '';
      if (text.length > 0) {
        values.push(text);
      }
    });
    return values.join('\n');
  }

  private linesToItems(text: string): ProfileItemInput[] {
    const items: ProfileItemInput[] = [];
    text.split('\n').forEach((line: string) => {
      const value = line.trim();
      if (value.length > 0) {
        const item: ProfileItemInput = { name: value, value: value };
        items.push(item);
      }
    });
    return items;
  }

  private splitTags(text: string): string[] {
    const values: string[] = [];
    text.split(/[,，、]/).forEach((item: string) => {
      const value = item.trim();
      if (value.length > 0) values.push(value);
    });
    return values;
  }

  private async saveProfileEdit(): Promise<void> {
    if (!this.guardWritable()) return;
    if (this.memberId.length === 0) {
      return;
    }
    this.saving = true;
    this.error = '';
    try {
      await this.api.patchMember(this.memberId, {
        name: this.editName.trim(),
        relation: this.editRelation.trim(),
        gender: this.editGender.trim(),
        birth_date: this.editBirth.trim(),
        blood_type: this.editBloodType.trim(),
        phone: this.editMemberPhone.trim()
      });
      const basicPatch: BasicInfoPatch = {
        height_cm: this.editHeight.trim(),
        weight_kg: this.editWeight.trim(),
        address: this.editAddress.trim(),
        occupation: this.editOccupation.trim(),
        marital_status: this.editMarital.trim(),
        emergency_contact: this.editEmergencyContact.trim(),
        emergency_phone: this.editEmergencyPhone.trim()
      };
      const lifestylePatch: LifestylePatch = {
        sleep: this.editSleep.trim(),
        diet: this.editDiet.trim(),
        exercise: this.editExercise.trim(),
        smoking: this.editSmoking.trim(),
        alcohol: this.editAlcohol.trim(),
        mood: this.editMood.trim()
      };
      const arrays: ProfileArrayReplace = {
        tags: this.splitTags(this.editTags),
        allergies: this.linesToItems(this.editAllergies),
        medications: this.linesToItems(this.editMedications),
        past_history: this.linesToItems(this.editPast),
        family_history: this.linesToItems(this.editFamily),
        surgeries: this.linesToItems(this.editSurgeries),
        vaccinations: this.linesToItems(this.editVaccinations),
        supplements: this.linesToItems(this.editSupplements)
      };
      const profilePatch: ProfilePatch = {
        constitution: this.editConstitution.trim(),
        notes: this.editNotes.trim(),
        basic_info: basicPatch,
        lifestyle: lifestylePatch,
        replace: arrays
      };
      await this.api.patchProfile(this.memberId, profilePatch);
      await this.loadProfile();
      this.page = 'records';
      promptAction.showToast({ message: $r('app.string.hmsg_f60c1c741c30') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_056'), [`${e}`]);
    } finally {
      this.saving = false;
    }
  }

  private calculateCompleteness(data: Dossier): void {
    const profile: MemberProfile = data.profile ?? {};
    const member: Member = data.member ?? {};
    const basic = profile.basic_info ?? {};
    const checks: boolean[] = [
      !!(member.name && (member.gender || member.birth_date) && (basic.height_cm || basic.weight_kg || basic.address)),
      !!(profile.constitution && profile.constitution.length > 0),
      (profile.allergies ?? []).length > 0,
      (profile.medications ?? []).length > 0,
      (profile.past_history ?? []).length > 0,
      (profile.family_history ?? []).length > 0,
      (profile.surgeries ?? []).length > 0,
      (profile.vaccinations ?? []).length > 0,
      !!profile.lifestyle && Object.keys(profile.lifestyle).length > 0,
      (profile.supplements ?? []).length > 0,
      !!(profile.notes && profile.notes.length > 0),
      (data.checkups ?? []).length > 0,
      (data.documents ?? []).length > 0
    ];
    const labels: string[] = [
      '基本信息', '康养体质', '过敏史', '用药情况', '既往史', '家族史',
      '手术史', '疫苗接种', '生活方式', '补充剂', '档案备注', '体检报告', '健康文档'
    ];
    let filled = 0;
    const missing: string[] = [];
    checks.forEach((value: boolean, index: number) => {
      if (value) {
        filled++;
      } else {
        missing.push(labels[index]);
      }
    });
    this.missing = missing;
    this.completeness = Math.round(filled / checks.length * 100);
  }

  private async openConsultationRecord(record: ConsultationRecord): Promise<void> {
    if (!record.id) return;
    this.page = 'consultationDetail';
    this.detailLoading = true;
    try {
      this.selectedConsultationRecord = await this.api.consultationDetail(record.id);
    } catch (e) {
      this.selectedConsultationRecord = record;
      this.error = this.tpl($r('app.string.tpl_err_035'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async exportSelectedConsultation(): Promise<void> {
    if (!this.selectedConsultationRecord.id) return;
    this.detailLoading = true;
    try {
      this.consultationMarkdown = await this.api.exportConsultation(this.selectedConsultationRecord.id);
      promptAction.showToast({ message: $r('app.string.hmsg_5b71afbd9259') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_057'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async startVoiceInput(): Promise<void> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Array<Permissions> = ['ohos.permission.MICROPHONE'];
      const grant = await atManager.requestPermissionsFromUser(this.context(), permissions);
      if (grant.authResults.length === 0 || grant.authResults[0] !== 0) {
        promptAction.showToast({ message: $r('app.string.hmsg_f40a93705786') });
        return;
      }
      this.speechListening = true;
      await SpeechInput.start((text: string) => {
        const handled: boolean = this.handleVoiceIntent(text);
        if (!handled) {
          this.input = text;
        }
      }, (message: string) => {
        this.speechListening = false;
        this.error = message;
      });
    } catch (e) {
      this.speechListening = false;
      this.error = this.tpl($r('app.string.tpl_err_058'), [`${e}`]);
    }
  }

  private stopVoiceInput(): void {
    SpeechInput.stop();
    this.speechListening = false;
  }

  private async copyMessageText(text: string): Promise<void> {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      promptAction.showToast({ message: $r('app.string.hmsg_e381a5763d5f') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_059'), [`${e}`]);
    }
  }

  private quoteMessageText(text: string): void {
    this.input = `引用：${text}\n`;
  }

  private nowChatTime(): string {
    const now = new Date();
    const pad = (value: number): string => `${value}`.padStart(2, '0');
    return `${pad(now.getMonth() + 1)}-${pad(now.getDate())} ${pad(now.getHours())}:${pad(now.getMinutes())}`;
  }

  private serverChatTime(value: string | undefined): string {
    if (!value) return '';
    const raw = value.endsWith('Z') ? value : `${value}Z`;
    const date = new Date(raw);
    if (Number.isNaN(date.getTime())) return '';
    const pad = (n: number): string => `${n}`.padStart(2, '0');
    return `${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`;
  }


  // ===================== 今日情况上报 + 久坐/个性化提醒（1.2.17） =====================

  private splitI18nTags(resource: Resource): string[] {
    const text = this.textOf(resource);
    return text.length > 0 ? text.split('|') : [];
  }

  private drMealTags(): string[] {
    return this.splitI18nTags($r('app.string.dr_meal_tags'));
  }

  private drActivityLabels(): string[] {
    return this.splitI18nTags($r('app.string.dr_activity_tags'));
  }

  private drActivityCanonical(): string[] {
    return ['walk', 'brisk_walk', 'jog', 'tai_chi', 'baduanjin', 'square_dance', 'housework', 'cycling', 'stretch'];
  }

  private drSymptomLabels(): string[] {
    return this.splitI18nTags($r('app.string.dr_symptom_tags'));
  }

  private drSymptomCanonical(): string[] {
    return ['fatigue', 'dizzy', 'poor_sleep', 'joint_pain', 'bloating', 'cough', 'palpitations', 'low_mood', 'other'];
  }

  private drSeverityLabels(): string[] {
    return this.splitI18nTags($r('app.string.dr_severity_tags'));
  }

  private drSeverityCanonical(): string[] {
    return ['light', 'moderate', 'severe'];
  }

  private drMoodLabels(): string[] {
    return this.splitI18nTags($r('app.string.dr_mood_tags'));
  }

  private drMoodCanonical(): string[] {
    return ['好', '一般', '低落'];
  }

  private drSleepLabels(): string[] {
    return this.splitI18nTags($r('app.string.dr_sleep_tags'));
  }

  private drSleepCanonical(): string[] {
    return ['好', '一般', '差'];
  }

  private toggleTag(list: string[], value: string): string[] {
    const next: string[] = [];
    let removed = false;
    for (const item of list) {
      if (item === value) {
        removed = true;
      } else {
        next.push(item);
      }
    }
    if (!removed) {
      next.push(value);
    }
    return next;
  }

  private drReportHasContent(): boolean {
    if (this.drBreakfast.trim().length > 0 || this.drLunch.trim().length > 0 ||
      this.drDinner.trim().length > 0 || this.drSnacks.trim().length > 0) return true;
    if (this.drActivityTags.length > 0 || this.drSymptomTags.length > 0) return true;
    if (this.drMood.length > 0 || this.drSleepFeeling.length > 0) return true;
    return this.drNotes.trim().length > 0;
  }

  private drReportDone(): boolean {
    return (this.dailyReport.id ?? '').length > 0 || this.drReportHasContent();
  }

  private todayDateString(): string {
    const now = new Date();
    return `${now.getFullYear()}-${this.pad2(now.getMonth() + 1)}-${this.pad2(now.getDate())}`;
  }

  private buildReportInput(): DailyReportInput {
    const meals: DailyReportMeals = {
      breakfast: this.drBreakfast.trim(),
      lunch: this.drLunch.trim(),
      dinner: this.drDinner.trim(),
      snacks: this.drSnacks.trim()
    };
    const activities: DailyReportActivity[] = [];
    if (this.drActivityTags.length > 0) {
      const activity: DailyReportActivity = {
        name: this.drActivityTags.join('+'),
        duration_min: this.drDuration
      };
      activities.push(activity);
    }
    const symptoms: DailyReportSymptom[] = [];
    for (const name of this.drSymptomTags) {
      const symptom: DailyReportSymptom = { name: name, severity: this.drSeverity };
      symptoms.push(symptom);
    }
    const input: DailyReportInput = {
      report_date: this.todayDateString(),
      meals: meals,
      activities: activities,
      wellness: this.drWellness,
      symptoms: symptoms,
      mood: this.drMood,
      sleep_feel: this.drSleepFeeling,
      notes: this.drNotes.trim(),
      source: 'manual'
    };
    return input;
  }

  private applyDailyReport(report: DailyReport): void {
    this.dailyReport = report;
    const meals = report.meals;
    if (meals !== undefined) {
      this.drBreakfast = meals.breakfast ?? '';
      this.drLunch = meals.lunch ?? '';
      this.drDinner = meals.dinner ?? '';
      this.drSnacks = meals.snacks ?? '';
    }
    const activities = report.activities ?? [];
    const activityNames: string[] = [];
    let duration = 0;
    for (const activity of activities) {
      const name = (activity.name ?? '').trim();
      if (name.length > 0) {
        const index = this.drActivityLabels().indexOf(name);
        activityNames.push(index >= 0 ? this.drActivityCanonical()[index] : name);
      }
      const minutes = activity.duration_min ?? 0;
      if (minutes > duration) duration = minutes;
    }
    this.drActivityTags = this.matchCanonical(this.drActivityCanonical(), activityNames);
    if (duration > 0) this.drDuration = duration;
    this.drWellness = report.wellness ?? [];
    const symptoms = report.symptoms ?? [];
    const symptomNames: string[] = [];
    for (const symptom of symptoms) {
      const name = (symptom.name ?? '').trim();
      if (name.length > 0) {
        const index = this.drSymptomLabels().indexOf(name);
        symptomNames.push(index >= 0 ? this.drSymptomCanonical()[index] : name);
      }
      if (this.drSeverity.length === 0 && (symptom.severity ?? '').length > 0) {
        const raw = symptom.severity ?? '';
        this.drSeverity = raw === '轻' ? 'light' : raw === '中' ? 'moderate' : raw === '重' ? 'severe' : raw;
      }
    }
    this.drSymptomTags = this.matchCanonical(this.drSymptomCanonical(), symptomNames);
    this.drMood = report.mood ?? '';
    this.drSleepFeeling = report.sleep_feel ?? '';
    this.drNotes = report.notes ?? '';
  }

  /** 后端返回的 tags 可能一个字段含多个（用 + 连接），映射回规范 tag。 */
  private matchCanonical(canonical: string[], names: string[]): string[] {
    const picked: string[] = [];
    for (const name of names) {
      const parts = name.split('+');
      for (const part of parts) {
        const key = part.trim();
        for (const item of canonical) {
          if (item === key) picked.push(item);
        }
      }
    }
    return picked;
  }

  private buildReportSummary(): string {
    const chips: string[] = [];
    let meals = 0;
    if (this.drBreakfast.trim().length > 0) meals++;
    if (this.drLunch.trim().length > 0) meals++;
    if (this.drDinner.trim().length > 0) meals++;
    if (this.drSnacks.trim().length > 0) meals++;
    if (meals > 0) chips.push(this.tpl($r('app.string.dr_chip_meals'), [`${meals}`]));
    if (this.drActivityTags.length > 0) {
      chips.push(this.tpl($r('app.string.dr_chip_activity'), [`${this.drDuration}`]));
    }
    const realSymptoms = this.drSymptomTags.filter((name: string) => name !== 'none' && name !== '无不适');
    if (realSymptoms.length > 0) {
      chips.push(this.tpl($r('app.string.dr_chip_symptom'), [`${realSymptoms.length}`]));
    } else if (this.drSymptomTags.length > 0) {
      chips.push(this.textOf($r('app.string.dr_chip_nosymptom')));
    }
    return chips.join(' · ');
  }

  private async loadDailyReport(): Promise<void> {
    if (this.memberId.length === 0) return;
    this.dailyReportLoading = true;
    try {
      const report = await this.api.dailyReportToday(this.memberId);
      this.applyDailyReport(report);
      this.drReportSummary = this.buildReportSummary();
      if (this.drReportSummary.length === 0) {
        const server = this.healthOverview.daily_report;
        if (server !== undefined) this.drReportSummary = server.today_summary ?? '';
      }
    } catch (e) {
      // 读取失败：尝试本地草稿
      const draft = await this.loadReportDraft();
      if (draft !== null) {
        this.applyReportInput(draft);
      }
    } finally {
      this.dailyReportLoading = false;
    }
  }

  private applyReportInput(input: DailyReportInput): void {
    const report: DailyReport = {
      report_date: input.report_date,
      meals: input.meals,
      activities: input.activities,
      symptoms: input.symptoms,
      mood: input.mood,
      sleep_feel: input.sleep_feel,
      notes: input.notes,
      source: input.source
    };
    this.applyDailyReport(report);
  }

  private resetDailyReportForm(): void {
    this.drBreakfast = '';
    this.drLunch = '';
    this.drDinner = '';
    this.drSnacks = '';
    this.drActivityTags = [];
    this.drDuration = 30;
    this.drWellness = [];
    this.drSymptomTags = [];
    this.drSeverity = '';
    this.drMood = '';
    this.drSleepFeeling = '';
    this.drNotes = '';
  }

  private async openDailyReport(autoVoice: boolean): Promise<void> {
    if (this.page !== 'dailyReport') {
      this.dailyReportBackPage = this.page;
    }
    this.resetDailyReportForm();
    this.drAutoVoice = autoVoice;
    this.drVoiceListening = false;
    this.page = 'dailyReport';
    await this.loadDailyReport();
    this.updateSedentaryState();
  }

  private async saveDailyReportNow(): Promise<void> {
    if (this.dailyReportSaving || this.memberId.length === 0) return;
    if (!this.drReportHasContent()) {
      promptAction.showToast({ message: $r('app.string.dr_summary_none') });
      return;
    }
    if (this.drVoiceListening) {
      this.stopDailyReportVoice();
    }
    this.dailyReportSaving = true;
    const input = this.buildReportInput();
    try {
      const saved = await this.api.saveDailyReport(this.memberId, input);
      this.dailyReport = saved;
      this.drReportSummary = this.buildReportSummary();
      await this.clearReportDraft();
      promptAction.showToast({ message: $r('app.string.dr_saved') });
      // 数据集成：刷新 overview(force) + 首页最新记录；档案页如打开则强制刷新
      try {
        this.healthOverview = await this.api.healthOverview(this.memberId, true);
        const server = this.healthOverview.daily_report;
        if (server !== undefined && (server.today_summary ?? '').length > 0) {
          this.drReportSummary = server.today_summary ?? this.drReportSummary;
        }
      } catch (e) {
        // overview 刷新失败不影响已保存的上报
      }
      await this.loadHomeSummary();
      this.lastActivityAt = Date.now();
      await this.persistLastActive(this.lastActivityAt);
      this.updateSedentaryState();
      if (this.page === 'archive') {
        await this.loadMemberArchive(true);
      }
      this.page = this.dailyReportBackPage || 'home';
    } catch (e) {
      await this.saveReportDraft(input);
      promptAction.showToast({ message: $r('app.string.dr_save_failed') });
    } finally {
      this.dailyReportSaving = false;
    }
  }

  // ---------- 草稿（离线保留，联网重试） ----------
  private async saveReportDraft(input: DailyReportInput): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_report_draft');
      await store.put(this.memberId, JSON.stringify(input));
      await store.flush();
    } catch (e) {
      // ignore
    }
  }

  private async loadReportDraft(): Promise<DailyReportInput | null> {
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_report_draft');
      const raw = await store.get(this.memberId, '') as string;
      if (raw.length === 0) return null;
      return JSON.parse(raw) as DailyReportInput;
    } catch (e) {
      return null;
    }
  }

  private async clearReportDraft(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_report_draft');
      await store.delete(this.memberId);
      await store.flush();
    } catch (e) {
      // ignore
    }
  }

  // ---------- 语音上报（Core Speech Kit；不可用则提示键盘语音键） ----------
  private async startDailyReportVoice(): Promise<void> {
    if (this.drVoiceListening) {
      this.stopDailyReportVoice();
      return;
    }
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Array<Permissions> = ['ohos.permission.MICROPHONE'];
      const grant = await atManager.requestPermissionsFromUser(this.context(), permissions);
      if (grant.authResults.length === 0 || grant.authResults[0] !== 0) {
        promptAction.showToast({ message: $r('app.string.dr_voice_unavailable') });
        return;
      }
      this.drVoiceListening = true;
      await SpeechInput.start((text: string) => {
        this.drNotes = this.drNotes.trim().length > 0 ? `${this.drNotes.trim()} ${text}` : text;
      }, (message: string) => {
        this.drVoiceListening = false;
        promptAction.showToast({ message: $r('app.string.dr_voice_unavailable') });
      });
    } catch (e) {
      this.drVoiceListening = false;
      promptAction.showToast({ message: $r('app.string.dr_voice_unavailable') });
    }
  }

  private stopDailyReportVoice(): void {
    SpeechInput.stop();
    this.drVoiceListening = false;
  }

  // ---------- 久坐状态（前台计算 + 本地通知） ----------
  private async initSedentaryTracking(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'sedentary_tracking');
      const stored = await store.get('last_active', 0) as number;
      this.lastActivityAt = stored > 0 ? stored : Date.now();
    } catch (e) {
      this.lastActivityAt = Date.now();
    }
    this.refreshSedentaryFromSummary();
    this.updateSedentaryState();
  }

  private async persistLastActive(ts: number): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'sedentary_tracking');
      await store.put('last_active', ts);
      await store.put('last_steps', this.typeTotal('steps'));
      await store.flush();
    } catch (e) {
      // ignore
    }
  }

  /** 步数最新记录时间/步数增量 → 更新最近活动时间（低置信兜底）。 */
  private refreshSedentaryFromSummary(): void {
    const item = this.summaryType('steps');
    let candidate = 0;
    if (item !== undefined) {
      const iso = item.latest_at ?? '';
      candidate = this.timeValue(iso);
      const latestValue = item.value ?? item.latest ?? item.total ?? 0;
      if (latestValue > 0 && this.lastActivityAt > 0 && candidate <= 0) {
        candidate = Date.now();
      }
    }
    if (candidate > this.lastActivityAt) {
      this.lastActivityAt = candidate;
      this.persistLastActive(candidate);
    }
    this.updateSedentaryState();
  }

  private updateSedentaryState(): void {
    if (this.memberId.length === 0 || this.lastActivityAt <= 0) return;
    const now = new Date();
    const hour = now.getHours();
    const minute = now.getMinutes();
    const daytime = hour >= 8 && (hour < 21 || (hour === 21 && minute < 30));
    let minutes = Math.floor((Date.now() - this.lastActivityAt) / 60000);
    if (minutes < 0) minutes = 0;
    let should = daytime && minutes >= 90;
    let message = '';
    const server = this.todayRemindersData.sedentary;
    if (server !== undefined && server.should_remind === true) {
      const serverMinutes = server.inactive_minutes ?? 0;
      if (serverMinutes > minutes) minutes = serverMinutes;
      should = daytime;
      message = server.message ?? '';
    }
    this.sedentaryMinutes = minutes;
    this.sedentaryShouldRemind = should;
    if (should) {
      this.sedentaryMessage = message.length > 0 ? message :
        this.tpl($r('app.string.rem_sedentary'), [`${minutes}`]);
      const gap = Date.now() - this.lastSedentaryNotifyAt;
      if (this.notifyEnabled && gap > 1800000) {
        this.lastSedentaryNotifyAt = Date.now();
        Notify.publishAlert(this.textOf($r('app.string.rem_title')),
          this.sedentaryMessage, 'home');
      }
    } else {
      this.sedentaryMessage = '';
    }
  }

  private markSedentaryMoved(): void {
    this.lastActivityAt = Date.now();
    this.persistLastActive(this.lastActivityAt);
    this.lastSedentaryNotifyAt = 0;
    this.updateSedentaryState();
    promptAction.showToast({ message: $r('app.string.rem_moved') });
  }

  private drChipBackground(selected: boolean): string {
    return selected ? COLOR_HERMES : '#F4F2FF';
  }

  private drChipColor(selected: boolean): string {
    return selected ? '#FFFFFF' : COLOR_PURPLE;
  }

  // ===================== 版本更新 / 鸿蒙安装帮助（1.2.16） =====================

  private maybeCheckAppUpdate(): void {
    if (this.updateCheckStarted) return;
    this.updateCheckStarted = true;
    this.checkAppUpdate(false);
  }

  /** 检查 app-version 清单：仅提示，不自动下载（HAP 需 hdc / 应用市场安装）。 */
  private async checkAppUpdate(manual: boolean): Promise<void> {
    if (this.updateCheckLoading) return;
    this.updateCheckLoading = true;
    try {
      const manifest: AppVersionManifest = await this.api.appVersionManifest();
      const latestCode = manifest.harmonyVersionCode ?? 0;
      const latestVersion = (manifest.harmonyVersion ?? '').trim();
      let newer = latestCode > this.appVersionCode;
      if (!newer && latestCode === 0 && latestVersion.length > 0) {
        newer = latestVersion !== this.appVersionName;
      }
      if (newer && latestVersion.length > 0) {
        this.updateLatestVersion = latestVersion;
        this.updatePromptVisible = true;
      } else if (manual) {
        promptAction.showToast({ message: $r('app.string.upd_up_to_date') });
      }
    } catch (e) {
      if (manual) {
        promptAction.showToast({ message: $r('app.string.upd_check_failed') });
      }
    } finally {
      this.updateCheckLoading = false;
    }
  }

  private openInstallHelp(): void {
    this.updatePromptVisible = false;
    this.page = 'installHelp';
    this.fetchLatestVersion();
  }

  /** 静默获取最新版本号（供安装帮助页命令/版本展示，不弹窗）。 */
  private async fetchLatestVersion(): Promise<void> {
    try {
      const manifest: AppVersionManifest = await this.api.appVersionManifest();
      const latestVersion = (manifest.harmonyVersion ?? '').trim();
      const latestCode = manifest.harmonyVersionCode ?? 0;
      if (latestVersion.length > 0 && latestCode >= this.appVersionCode) {
        this.updateLatestVersion = latestVersion;
      }
    } catch (e) {
      // 静默失败：安装帮助页仍可用当前版本命令
    }
  }

  private installHelpUrl(): string {
    return 'https://tend.ldityun.com/downloads/harmony-install.html';
  }

  private installCommand(): string {
    // 优先使用检查到的最新版本号（旧版本用户打开的帮助页命令应指向新包）
    const target = this.updateLatestVersion.length > 0 ? this.updateLatestVersion : this.appVersionName;
    return this.tpl($r('app.string.ih_cmd'), [`${target}`]);
  }

  private openExternalUrl(url: string): void {
    try {
      const want: Want = { action: 'ohos.want.action.viewData', uri: url };
      this.context().startAbility(want).catch(() => {
        promptAction.showToast({ message: url });
      });
    } catch (e) {
      promptAction.showToast({ message: url });
    }
  }

  private async copyInstallCommand(): Promise<void> {
    await this.copyMessageText(this.installCommand());
  }

  private async copyInstallHelpUrl(): Promise<void> {
    await this.copyMessageText(this.installHelpUrl());
  }

  private async regenerateLastReply(): Promise<void> {
    if (this.chatLoading || this.chatMessages.length === 0) return;
    let lastUser = -1;
    for (let i = this.chatMessages.length - 1; i >= 0; i--) {
      if (this.chatMessages[i].role === 'user') {
        lastUser = i;
        break;
      }
    }
    if (lastUser < 0) return;
    const text = this.chatMessages[lastUser].text;
    this.chatMessages = this.chatMessages.slice(0, lastUser);
    this.input = text;
    await this.sendChat();
  }

  private async deleteChatMessageAction(messageId: string): Promise<void> {
    if (messageId.length === 0) return;
    try {
      await this.api.deleteChatMessage(messageId);
      this.chatMessages = this.chatMessages.filter((message: ChatMessage) => message.id !== messageId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_060'), [`${e}`]);
    }
  }

  private async openTongueDatasets(): Promise<void> {
    this.page = 'tongueDatasets';
    this.tongueDatasetLoading = true;
    this.tongueDatasetOffset = 0;
    try {
      this.tongueStats = await this.api.tongueDatasetStats();
      const samples = await this.api.tongueDatasetSamples(12, 0);
      this.tongueSamples = samples.items ?? [];
      this.tongueSampleTotal = samples.total ?? 0;
      this.tongueBenchmark = await this.api.tongueDatasetBenchmark();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_061'), [`${e}`]);
    } finally {
      this.tongueDatasetLoading = false;
    }
  }

  private async loadTongueSamplePage(next: boolean): Promise<void> {
    const offset = next ? this.tongueDatasetOffset + 12 : Math.max(0, this.tongueDatasetOffset - 12);
    this.tongueDatasetLoading = true;
    try {
      const samples = await this.api.tongueDatasetSamples(12, offset);
      this.tongueSamples = samples.items ?? [];
      this.tongueSampleTotal = samples.total ?? this.tongueSampleTotal;
      this.tongueDatasetOffset = offset;
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_062'), [`${e}`]);
    } finally {
      this.tongueDatasetLoading = false;
    }
  }

  private tongueImageUrl(value: string): string {
    if (value.startsWith('http://') || value.startsWith('https://')) return value;
    if (value.startsWith('/')) return 'https://tend.ldityun.com' + value;
    return 'https://tend.ldityun.com/uploads/' + value;
  }

  private tongueBenchmarkNames(): string[] {
    const datasets = this.tongueBenchmark.datasets;
    if (!datasets) return [];
    return Object.keys(datasets);
  }

  private customProviders(): ProviderConfigItem[] {
    return this.providerConfigs.filter((provider: ProviderConfigItem) => provider.is_builtin === false);
  }

  private tongueDatasetNames(): string[] {
    const datasets = this.tongueStats.datasets;
    if (!datasets) {
      return [];
    }
    return Object.keys(datasets);
  }

  private async openUpdates(): Promise<void> {
    this.page = 'updates';
    this.detailLoading = true;
    try {
      this.profileUpdates = await this.api.updates(this.memberId);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_063'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async openPersona(): Promise<void> {
    this.page = 'persona';
    this.personaLoading = true;
    try {
      this.persona = await this.api.persona(this.memberId);
      this.personaSummary = this.persona.summary ?? '';
      this.personaLiteracy = this.persona.health_literacy ?? 'medium';
      this.personaAdherence = `${Math.round((this.persona.adherence ?? 0.6) * 100)}`;
      const goalNames: string[] = [];
      (this.persona.goals ?? []).forEach((item: PersonaGoalItem) => {
        if ((item.name ?? '').length > 0) goalNames.push(item.name ?? '');
      });
      this.personaGoalsText = goalNames.join('\n');
      this.personaRiskTags = (this.persona.risk_tags ?? []).join('、');
      this.personaEditing = false;
    } catch (e) {
      this.persona = {};
      this.error = this.tpl($r('app.string.tpl_err_064'), [`${e}`]);
    } finally {
      this.personaLoading = false;
    }
  }

  private async rebuildPersona(): Promise<void> {
    if (!this.guardWritable()) return;
    this.personaLoading = true;
    try {
      this.persona = await this.api.rebuildPersona(this.memberId);
      promptAction.showToast({ message: this.tpl($r('app.string.tpl_persona_rebuilt'), [`${this.persona.version ?? 1}`]) });
      await this.openPersona();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_065'), [`${e}`]);
    } finally {
      this.personaLoading = false;
    }
  }

  private async savePersona(): Promise<void> {
    if (!this.guardWritable()) return;
    const adherence = Number(this.personaAdherence);
    if (Number.isNaN(adherence) || adherence < 0 || adherence > 100) {
      promptAction.showToast({ message: $r('app.string.hmsg_376b5a4ac3b9') });
      return;
    }
    if (this.personaSummary.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_78afcd9f3f0f') });
      return;
    }
    this.personaLoading = true;
    try {
      const goals: PersonaGoalItem[] = [];
      this.personaGoalsText.split('\n').forEach((line: string) => {
        const name = line.trim();
        if (name.length > 0) goals.push({ name: name, source: 'manual', priority: 2 });
      });
      const tags: string[] = [];
      this.personaRiskTags.split(/[,，、]/).forEach((tag: string) => {
        const value = tag.trim();
        if (value.length > 0) tags.push(value);
      });
      const patch: PersonaPatch = {
        health_literacy: this.personaLiteracy,
        adherence: adherence / 100,
        goals: goals,
        risk_tags: tags,
        summary: this.personaSummary.trim()
      };
      this.persona = await this.api.updatePersona(this.memberId, patch);
      this.personaEditing = false;
      promptAction.showToast({ message: $r('app.string.hmsg_c61f90f657bf') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_066'), [`${e}`]);
    } finally {
      this.personaLoading = false;
    }
  }

  private async openModelSettings(): Promise<void> {
    this.page = 'modelSettings';
    await this.refreshModelData();
  }

  private async refreshModelData(): Promise<void> {
    try {
      this.modelProviders = await this.api.modelProviders();
      this.providerConfigs = await this.api.providersFiltered();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_067'), [`${e}`]);
    }
  }

  private chooseProviderForConfig(provider: ModelProviderItem): void {
    this.modelManageProvider = provider.id ?? provider.name ?? '';
    this.editingModelId = '';
    this.modelManageMode = 'config';
    this.modelVerifyMessage = '';
    const existing = this.providerConfigs.find((item: ProviderConfigItem) =>
      (item.id ?? item.name ?? '') === this.modelManageProvider);
    this.modelApiKey = existing?.api_key ?? '';
    this.modelBaseUrl = existing?.base_url ?? '';
  }

  private async saveProviderConfig(): Promise<void> {
    if (this.modelManageProvider.length === 0) return;
    this.modelManageBusy = true;
    try {
      await this.api.updateProvider(this.modelManageProvider, this.modelApiKey, this.modelBaseUrl);
      this.modelVerifyMessage = 'API Key 已保存';
      await this.refreshModelData();
    } catch (e) {
      this.modelVerifyMessage = this.tpl($r('app.string.tpl_err_056'), [`${e}`]);
    } finally {
      this.modelManageBusy = false;
    }
  }

  private async verifyProviderKey(): Promise<void> {
    this.modelManageBusy = true;
    this.modelVerifyMessage = '正在验证…';
    try {
      const payload: ProviderApiKeyVerify = {
        provider_id: this.modelManageProvider,
        api_key: this.modelApiKey,
        base_url: this.modelBaseUrl,
        model_name: this.modelId
      };
      const result = await this.api.verifyApiKey(payload);
      const data = (result.Data ?? result.data) as VerifyResult | null;
      const valid = data?.valid === true;
      const message = `${data?.message ?? ''}`;
      this.modelVerifyMessage = valid ? this.tpl($r('app.string.tpl_msg_068'), [`${message.length > 0 ? '：' + message : ''}`]) :
        this.tpl($r('app.string.tpl_err_069'), [`${message.length > 0 ? '：' + message : ''}`]);
    } catch (e) {
      this.modelVerifyMessage = this.tpl($r('app.string.tpl_err_070'), [`${e}`]);
    } finally {
      this.modelManageBusy = false;
    }
  }

  private editCustomModel(model: ModelItem): void {
    this.editingModelId = model.model_config_id ?? '';
    this.modelManageName = model.model_name ?? model.model_id ?? model.name ?? '';
    this.modelManageLabel = model.name ?? model.model_name ?? '';
    this.modelManageType = model.model_type ?? 'llm';
    this.modelManageMode = 'config';
  }

  private async createCustomModel(): Promise<void> {
    if (this.modelManageProvider.length === 0 || this.modelManageName.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_2c7a2823ac26') });
      return;
    }
    this.modelManageBusy = true;
    try {
      if (this.editingModelId.length > 0) {
        await this.api.updateModelConfig(this.editingModelId,
          this.modelManageLabel.trim().length > 0 ? this.modelManageLabel.trim() : this.modelManageName.trim(),
          this.modelManageName.trim(), this.modelApiKey, this.modelBaseUrl);
        promptAction.showToast({ message: $r('app.string.hmsg_488b763fbf1e') });
      } else {
        const payload: ModelConfigInput = {
          provider_id: this.modelManageProvider,
          model_type: this.modelManageType,
          model_name: this.modelManageName.trim(),
          label: this.modelManageLabel.trim().length > 0 ? this.modelManageLabel.trim() : this.modelManageName.trim(),
          api_key: this.modelApiKey,
          base_url: this.modelBaseUrl,
          is_enabled: true
        };
        await this.api.createModelConfig(payload);
        promptAction.showToast({ message: $r('app.string.hmsg_b0f838c3dee9') });
      }
      this.modelManageName = '';
      this.modelManageLabel = '';
      this.editingModelId = '';
      await this.refreshModelData();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_071'), [`${e}`]);
    } finally {
      this.modelManageBusy = false;
    }
  }

  private async deleteCustomProvider(provider: ModelProviderItem): Promise<void> {
    const id = provider.id ?? provider.name ?? '';
    if (id.length === 0) return;
    this.modelManageBusy = true;
    try {
      await this.api.deleteProvider(id);
      await this.refreshModelData();
      promptAction.showToast({ message: $r('app.string.hmsg_3e50704d1db0') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_072'), [`${e}`]);
    } finally {
      this.modelManageBusy = false;
    }
  }

  private async deleteCustomModel(model: ModelItem): Promise<void> {
    const id = model.model_config_id ?? '';
    if (id.length === 0) return;
    this.modelManageBusy = true;
    try {
      await this.api.deleteModelConfig(id);
      await this.refreshModelData();
      promptAction.showToast({ message: $r('app.string.hmsg_b16386c8a910') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_073'), [`${e}`]);
    } finally {
      this.modelManageBusy = false;
    }
  }

  private async createCustomProvider(): Promise<void> {
    if (this.providerNewName.trim().length === 0 || this.providerNewBase.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_ad1e48b46c6e') });
      return;
    }
    this.modelManageBusy = true;
    try {
      await this.api.createProvider(this.providerNewName.trim(),
        this.providerNewLabel.trim().length > 0 ? this.providerNewLabel.trim() : this.providerNewName.trim(),
        this.providerNewBase.trim());
      this.providerNewName = '';
      this.providerNewLabel = '';
      this.providerNewBase = '';
      await this.refreshModelData();
      promptAction.showToast({ message: $r('app.string.hmsg_6bb2f5e96403') });
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_074'), [`${e}`]);
    } finally {
      this.modelManageBusy = false;
    }
  }

  private selectModel(provider: ModelProviderItem, model: ModelItem): void {
    this.modelProvider = provider.id ?? '';
    this.modelId = model.model_id ?? model.id ?? '';
    this.modelName = model.model_name ?? model.name ?? '';
    promptAction.showToast({ message: $r('app.string.hmsg_cc3c9b7eab3f') });
  }

  private currentModelSetting(): ModelSetting | null {
    if (this.modelProvider.length > 0 && this.modelId.length > 0 && this.modelName.length > 0) {
      const setting: ModelSetting = {
        provider_id: this.modelProvider,
        model_id: this.modelId,
        model_name: this.modelName
      };
      if (this.modelTemperature.trim().length > 0) setting.temperature = Number(this.modelTemperature);
      if (this.modelTopP.trim().length > 0) setting.top_p = Number(this.modelTopP);
      if (this.modelMaxTokens.trim().length > 0) setting.max_tokens = Number(this.modelMaxTokens);
      return setting;
    }
    return null;
  }

  private async chatWithFallback(
    text: string, attachments: ChatAttachment[], tongue: TongueAnalysis | null,
    onSentence: (sentence: string) => void
  ): Promise<ChatData> {
    const timeout = new Promise<ChatData>((resolve: (value: ChatData) => void, reject: (reason: Error) => void) => {
      setTimeout(() => { reject(new Error('stream timeout')); }, 18000);
    });
    try {
      return await Promise.race([
        this.api.chatStream(text, this.memberId, this.conversationId, attachments,
          this.currentModelSetting(), tongue, onSentence, this.enableThinking),
        timeout
      ]);
    } catch (e) {
      return await this.api.chat(text, this.memberId, this.conversationId, this.enableThinking);
    }
  }

  private async pickChatImage(): Promise<void> {
    try {
      const photoPicker = new picker.PhotoViewPicker();
      const result = await photoPicker.select();
      if (result.photoUris.length === 0) {
        return;
      }
      const uri = result.photoUris[0];
      const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      let buffer: ArrayBuffer;
      try {
        const stat = fileIo.statSync(file.fd);
        buffer = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buffer);
      } finally {
        fileIo.closeSync(file);
      }
      const base64 = new util.Base64Helper().encodeToStringSync(new Uint8Array(buffer));
      this.attachmentUrl = 'data:image/jpeg;base64,' + base64;
      this.attachmentName = '舌象/健康图片';
      this.attachmentType = 'image';
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_075'), [`${e}`]);
    }
  }

  private async pickChatFile(): Promise<void> {
    try {
      const documentPicker = new picker.DocumentViewPicker(this.context());
      const uris = await documentPicker.select();
      if (uris.length === 0) {
        return;
      }
      const uri = uris[0];
      const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      let buffer: ArrayBuffer;
      try {
        const stat = fileIo.statSync(file.fd);
        buffer = new ArrayBuffer(stat.size);
        fileIo.readSync(file.fd, buffer);
      } finally {
        fileIo.closeSync(file);
      }
      const base64 = new util.Base64Helper().encodeToStringSync(new Uint8Array(buffer));
      const nameParts = uri.split('/');
      const fileName = nameParts[nameParts.length - 1] ?? '附件';
      this.attachmentUrl = 'data:application/octet-stream;base64,' + base64;
      this.attachmentName = fileName;
      this.attachmentType = 'file';
      this.chatTongueAnalysis = {};
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_076'), [`${e}`]);
    }
  }

  private async sendChat(): Promise<void> {
    const text = this.input.trim();
    if ((text.length === 0 && this.attachmentUrl.length === 0) || this.chatLoading) {
      return;
    }
    this.chatMessages.push({
      role: 'user',
      text: text.length > 0 ? text : (this.attachmentType === 'file' ? '[文件]' : '[图片]'),
      time: this.nowChatTime()
    });
    if (this.attachmentUrl.length > 0 && this.attachmentType === 'image' &&
      (this.chatTongueAnalysis.analysis ?? '').length === 0) {
      try {
        this.chatTongueAnalysis = await this.api.analyzeTongue(this.attachmentUrl, '');
      } catch (ignored) {
      }
    }
    const attachments: ChatAttachment[] = [];
    if (this.attachmentUrl.length > 0) {
      attachments.push({
        type: this.attachmentType,
        url: this.attachmentUrl,
        name: this.attachmentName
      });
    }
    const aiIndex = this.chatMessages.length;
    this.chatMessages.push({ role: 'ai', text: '…', time: this.nowChatTime() });
    this.input = '';
    this.chatLoading = true;
    try {
      const data = await this.api.chatTurn(text, this.memberId, this.conversationId, attachments,
        this.currentModelSetting(),
        (this.chatTongueAnalysis.analysis ?? '').length > 0 ? this.chatTongueAnalysis : null,
        this.enableThinking);
      this.conversationId = data.conversation_id ?? this.conversationId;
      if (this.conversationId.length > 0) await this.saveConversationId(this.conversationId);
      const reply = data.reply ?? '暂时没有返回内容';
      this.chatMessages = this.chatMessages.map((message: ChatMessage, index: number) => {
        if (index === aiIndex) {
          const updated: ChatMessage = { role: 'ai', text: reply, time: message.time ?? this.nowChatTime() };
          return updated;
        }
        return message;
      });
      this.attachmentUrl = '';
      this.attachmentName = '';
      this.chatTongueAnalysis = {};
      if (reply.includes('急症预警') || reply.includes('心理危机') || reply.includes('立即就医') || reply.includes('120')) {
        this.safetyNotice = '安全提示：回复中出现急症/心理危机警示，请优先联系急救或专业机构，不要只依赖在线建议。';
      } else if (reply.includes('用药安全阻断') || reply.includes('用药安全提示')) {
        this.safetyNotice = '用药安全提示：请核对正在使用的药物，必要时咨询医生或药师。';
      }
    } catch (e) {
      if (isTokenRequiredError(e)) {
        const info = parseTokenRequired(e);
        this.tokenReqFeature = info.feature ?? 'chat';
        this.tokenReqRequired = (info.required_tokens ?? 0) > 0
          ? (info.required_tokens ?? 0) : tokenFeaturePoints('chat');
        this.tokPendingChatText = text;
        this.tokenReqVisible = true;
        this.chatMessages = this.chatMessages.filter((message: ChatMessage, index: number) => index !== aiIndex);
      } else if (this.maybeShowTokenRequired(`${e}`, 'chat')) {
        this.tokPendingChatText = text;
        this.chatMessages = this.chatMessages.filter((message: ChatMessage, index: number) => index !== aiIndex);
      } else {
        const errorText = this.tpl($r('app.string.tpl_msg_077'), [`${e}`]);
        this.chatMessages = this.chatMessages.map((message: ChatMessage, index: number) => {
          if (index === aiIndex) {
            const updated: ChatMessage = { role: 'ai', text: errorText, time: message.time ?? this.nowChatTime() };
            return updated;
          }
          return message;
        });
      }
    } finally {
      this.chatLoading = false;
      if (this.speechListening) {
        this.stopVoiceInput();
      }
    }
  }

  private async openChat(): Promise<void> {
    this.page = 'chat';
    await this.loadChatSessions();
    if (this.familyMembers.length === 0) {
      try {
        this.families = await this.api.families();
        if (this.families.length > 0 && this.families[0].id) {
          const detail = await this.api.family(this.families[0].id);
          this.familyMembers = detail.members ?? [];
        }
      } catch (ignored) {
      }
    }
  }

  private async loadChatSessions(): Promise<void> {
    this.chatSessionsLoading = true;
    try {
      this.chatSessions = await this.api.conversations();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_078'), [`${e}`]);
    } finally {
      this.chatSessionsLoading = false;
    }
  }

  private visibleChatSessions(): ConversationItem[] {
    const keyword = this.chatSearch.trim().toLowerCase();
    if (keyword.length === 0) return this.chatSessions;
    return this.chatSessions.filter((item: ConversationItem) =>
      (item.title ?? '').toLowerCase().includes(keyword));
  }

  private chatMonthOf(item: ConversationItem): string {
    const raw = `${item.created_at ?? item.updated_at ?? ''}`;
    if (raw.length >= 7) {
      const month = Number(raw.substring(5, 7));
      if (!Number.isNaN(month)) return `${raw.substring(0, 4)}年${month}月`;
    }
    return '更早';
  }

  private chatMonthChanged(index: number): boolean {
    const list = this.visibleChatSessions();
    if (index <= 0) return true;
    return this.chatMonthOf(list[index]) !== this.chatMonthOf(list[index - 1]);
  }

  private sessionId(item: ConversationItem): string {
    return `${item.conversation_id ?? item.id ?? ''}`;
  }

  private async openChatSession(item: ConversationItem): Promise<void> {
    const id = this.sessionId(item);
    if (id.length === 0) return;
    this.chatLoading = true;
    this.showChatSessions = false;
    try {
      const messages = await this.api.conversationMessages(id);
      const converted: ChatMessage[] = [];
      messages.forEach((message: ConversationMessage) => {
        const role = message.role === 'user' ? 'user' : 'ai';
        const text = message.content ?? '';
        if (text.length > 0) {
          converted.push({
            role: role,
            text: text,
            id: `${message.id ?? message.message_id ?? ''}`,
            time: this.serverChatTime(message.created_at)
          });
        }
      });
      this.chatMessages = converted;
      this.conversationId = id;
    await this.saveConversationId(id);
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_079'), [`${e}`]);
    } finally {
      this.chatLoading = false;
    }
  }

  private newChat(): void {
    this.conversationId = '';
    this.chatMessages = [];
    this.attachmentUrl = '';
    this.attachmentName = '';
    this.input = '';
    this.showChatSessions = false;
    this.saveConversationId('');
  }

  /** 冷启动/视图重建后恢复当前问询会话，避免追问被后端当成新会话。 */
  private async restoreConversationId(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'chat_session');
      const saved = await store.get('conversation_id', '') as string;
      if (saved.length > 0 && this.conversationId.length === 0) {
        this.conversationId = saved;
      }
    } catch (e) {
      console.warn(`[Chat] restore conversation failed: ${e}`);
    }
  }

  private async saveConversationId(id: string): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'chat_session');
      await store.put('conversation_id', id);
      await store.flush();
    } catch (e) {
      console.warn(`[Chat] save conversation failed: ${e}`);
    }
  }

  private confirmRemoveChatSession(item: ConversationItem): void {
    AlertDialog.show({
      title: this.textOf($r('app.string.h2_chat_delete_title')),
      message: this.textOf($r('app.string.h2_chat_delete_message')),
      primaryButton: {
        value: this.textOf($r('app.string.h2_common_cancel')),
        action: () => {}
      },
      secondaryButton: {
        value: this.textOf($r('app.string.h2_common_delete')),
        fontColor: '#D95F1A',
        action: () => { this.removeChatSession(item); }
      }
    });
  }

  private async removeChatSession(item: ConversationItem): Promise<void> {
    const id = this.sessionId(item);
    if (id.length === 0) return;
    try {
      await this.api.deleteConversation(id);
      if (this.conversationId === id) this.newChat();
      await this.loadChatSessions();
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_080'), [`${e}`]);
    }
  }

  private async switchChatMember(member: FamilyMemberInfo): Promise<void> {
    if (!member.id || member.id === this.memberId) return;
    this.detailLoading = true;
    try {
      await this.api.setDefaultMember(member.id);
      this.memberId = member.id;
      this.familyName = member.name ?? this.familyName;
      this.accountName = member.name ?? this.accountName;
      const dossier = await this.api.dossier(member.id);
      this.dossier = dossier;
      this.memberId = dossier.member?.id ?? member.id;
      this.accountName = dossier.member?.name ?? member.name ?? this.accountName;
      this.conversationId = '';
      this.chatMessages = [];
      this.chatMemberPicker = false;
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_051'), [`${e}`]);
    } finally {
      this.detailLoading = false;
    }
  }

  private async openEscalation(): Promise<void> {
    this.showEscalation = true;
    this.escalationReason = this.escalationReason.length > 0 ? this.escalationReason : this.input;
    try {
      this.escalations = await this.api.escalations();
    } catch (ignored) {
    }
  }

  private async submitEscalation(): Promise<void> {
    if (this.escalationReason.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_ff99ad181cf7') });
      return;
    }
    this.escalationLoading = true;
    try {
      await this.api.createEscalation(this.escalationLevel, this.escalationReason.trim(),
        this.conversationId, this.memberId, this.escalationContact.trim());
      promptAction.showToast({ message: $r('app.string.hmsg_a76a174a6d77') });
      this.escalations = await this.api.escalations();
      this.escalationReason = '';
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_081'), [`${e}`]);
    } finally {
      this.escalationLoading = false;
    }
  }

  private openInviteLanding(): void {
    this.page = 'inviteLanding';
    this.inviteLandingResult = {};
  }

  private async validateLandingInvite(): Promise<void> {
    const code = this.inviteLandingCode.trim().toUpperCase();
    if (code.length === 0) {
      promptAction.showToast({ message: $r('app.string.hmsg_a80f75eb65e9') });
      return;
    }
    this.inviteLandingChecking = true;
    try {
      this.inviteLandingResult = await this.api.validateInvite(code);
      if (this.inviteLandingResult.valid !== true) {
        promptAction.showToast({ message: this.inviteLandingResult.message ?? this.textOf($r('app.string.w_invite_invalid')) });
      }
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_082'), [`${e}`]);
    } finally {
      this.inviteLandingChecking = false;
    }
  }

  private async checkInviteCode(): Promise<void> {
    if (this.regInviteCode.trim().length === 0) return;
    this.inviteChecking = true;
    try {
      this.inviteValidation = await this.api.validateInvite(this.regInviteCode.trim());
      if (this.inviteValidation.valid !== true) {
        promptAction.showToast({ message: this.inviteValidation.message ?? this.textOf($r('app.string.w_invite_invalid')) });
      }
    } catch (e) {
      this.error = this.tpl($r('app.string.tpl_err_082'), [`${e}`]);
    } finally {
      this.inviteChecking = false;
    }
  }

  private logout(): void {
    AlertDialog.show({
      title: '退出登录',
      message: '退出后本机登录状态将清除；云端健康数据不会删除，可重新登录恢复。',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '退出登录',
        action: () => { this.performLogout(); }
      }
    });
  }

  private async performLogout(): Promise<void> {
    ElderLocationTracker.stop();
    this.stopFamilyAlertPolling();
    this.stopArchiveAutoRefresh();
    this.stopTongueProgress();
    await SessionStore.clear(this.context());
    this.api.setToken('');
    this.page = 'login';
    this.dossier = {};
    this.chatMessages = [];
    this.familyAlerts = [];
    this.familyAlertCount = 0;
    this.familyAlertSeenId = '';
  }

  private latestCheckup(): Checkup | undefined {
    const checkups = this.dossier.checkups ?? [];
    return checkups.length > 0 ? checkups[0] : undefined;
  }

  private memberLabel(): string {
    const member = this.dossier.member ?? {};
    const relation = member.relation === 'self' ? '本人' : (member.relation ?? '成员');
    const age = member.age ? this.tpl($r('app.string.tpl_msg_083'), [`${member.age}`]) : '年龄未填';
    const constitution = (this.dossier.profile?.constitution ?? '').length > 0
      ? this.dossier.profile?.constitution : '体质未评估';
    return `${relation} · ${age} · ${constitution}`;
  }

  // ===================== 可穿戴数据 / 首页健康数据卡（对齐 Android 1.5.110） =====================

  private tpl(resource: Resource, args: Array<string | number>): string {
    let text = this.textOf(resource);
    for (let i = 0; i < args.length; i++) {
      const value = `${args[i]}`;
      text = text.replace(`{${i}}`, value);
    }
    return text;
  }

  private textOf(resource: Resource): string {
    try {
      return getContext(this).resourceManager.getStringSync(resource.id);
    } catch (e) {
      return '';
    }
  }

  private pad2(value: number): string {
    return value < 10 ? `0${value}` : `${value}`;
  }

  private fixed(value: number, decimals: number): string {
    if (!Number.isFinite(value)) return '--';
    return value.toFixed(decimals);
  }

  private sameLocalDay(left: Date, right: Date): boolean {
    return left.getFullYear() === right.getFullYear() &&
      left.getMonth() === right.getMonth() &&
      left.getDate() === right.getDate();
  }

  /** 后端 UTC 裸时间 → 本地「今天 HH:mm / 昨天 HH:mm / MM-dd HH:mm」。 */
  private formatMetricTime(raw: string): string {
    if (raw.length === 0) return '';
    const parsed = this.parseBackendTime(raw);
    if (parsed === null) return '';
    const date = parsed;
    const now = new Date();
    const clock = `${this.pad2(date.getHours())}:${this.pad2(date.getMinutes())}`;
    if (this.sameLocalDay(date, now)) return this.tpl($r('app.string.tpl_msg_084'), [`${clock}`]);
    const yesterday = new Date(now.getTime() - 86400000);
    if (this.sameLocalDay(date, yesterday)) return this.tpl($r('app.string.tpl_msg_085'), [`${clock}`]);
    return `${this.pad2(date.getMonth() + 1)}-${this.pad2(date.getDate())} ${clock}`;
  }

  private summaryType(type: string): WearableTypeSummary | undefined {
    const types = this.homeSummary.types;
    if (!types) return undefined;
    const item: WearableTypeSummary | undefined = types[type];
    return item;
  }

  private typeValue(type: string): number {
    const item = this.summaryType(type);
    if (item === undefined) return 0;
    return item.latest ?? item.value ?? 0;
  }

  private typeTime(type: string): string {
    const item = this.summaryType(type);
    if (item === undefined) return '';
    return this.formatMetricTime(item.latest_at ?? '');
  }

  private typeValueText(type: string): string {
    const item = this.summaryType(type);
    if (item === undefined) return '';
    return item.latest_text ?? item.value_text ?? '';
  }

  /** summary 睡眠口径：昨晚整夜小时数；没有整夜返回 0。 */
  private typeSleepNight(type: string): number {
    const item = this.summaryType(type);
    if (item === undefined) return 0;
    return item.sleep_night_hours ?? 0;
  }

  /** summary 睡眠口径：今日午睡小时数；没有午睡返回 0。 */
  private typeSleepNap(type: string): number {
    const item = this.summaryType(type);
    if (item === undefined) return 0;
    return item.sleep_nap_hours ?? 0;
  }

  private typeSleepKind(type: string): string {
    const item = this.summaryType(type);
    if (item === undefined) return '';
    return item.sleep_kind ?? '';
  }

  private bpText(): string {
    const bp = this.homeSummary.blood_pressure_latest;
    if (bp) {
      const text = bp.value_text ?? '';
      if (text.length > 0) return text;
      const sys = bp.systolic ?? 0;
      const dia = bp.diastolic ?? 0;
      if (sys > 0) return `${sys}/${dia}`;
    }
    const item = this.summaryType('blood_pressure');
    if (item !== undefined) {
      const text = item.value_text ?? '';
      if (text.length > 0) return text;
      const value = item.value ?? item.latest ?? 0;
      if (value > 0) return `${Math.round(value)}`;
    }
    return '';
  }

  private bpTime(): string {
    const bp = this.homeSummary.blood_pressure_latest;
    if (bp) {
      const iso = bp.at ?? bp.latest_at ?? '';
      if (iso.length > 0) return this.formatMetricTime(iso);
    }
    return this.typeTime('blood_pressure');
  }

  private summaryLatestIso(summary: WearablesSummary): string {
    const types = summary.types;
    if (!types) return '';
    const keys: string[] = ['heart_rate', 'blood_pressure', 'spo2', 'hrv', 'stress',
      'temperature', 'sleep', 'steps', 'active_energy', 'distance'];
    let best = 0;
    let bestIso = '';
    for (const key of keys) {
      const item: WearableTypeSummary | undefined = types[key];
      if (item === undefined) continue;
      const iso = item.latest_at ?? '';
      if (iso.length === 0) continue;
      const time = new Date(iso).getTime();
      if (!Number.isNaN(time) && time > best) {
        best = time;
        bestIso = iso;
      }
    }
    const bp = summary.blood_pressure_latest;
    if (bp) {
      const iso = bp.at ?? bp.latest_at ?? '';
      if (iso.length > 0) {
        const time = new Date(iso).getTime();
        if (!Number.isNaN(time) && time > best) {
          best = time;
          bestIso = iso;
        }
      }
    }
    return bestIso;
  }

  /** 按本地「今天」汇总明细里的累计型指标（后端 summary 是 UTC 天，跨零点会混入昨晚）。 */
  private localDaySum(items: WearableMetricItem[], type: string, decimals: number): string {
    const now = new Date();
    let total = 0;
    let found = false;
    for (const item of items) {
      if ((item.metric_type ?? '') !== type) continue;
      const raw = item.measured_at ?? item.start_at ?? '';
      if (raw.length === 0) continue;
      const date = new Date(raw);
      if (Number.isNaN(date.getTime()) || !this.sameLocalDay(date, now)) continue;
      total += item.value ?? 0;
      found = true;
    }
    return found ? total.toFixed(decimals) : '';
  }

  private isAbnormalMetric(metric: string, valueText: string): boolean {
    if (valueText.length === 0 || valueText === '--') return false;
    if (metric === 'blood_pressure') {
      const parts = valueText.split('/');
      if (parts.length !== 2) return false;
      const sys = Number(parts[0]);
      const dia = Number(parts[1]);
      if (Number.isNaN(sys) || Number.isNaN(dia)) return false;
      return sys >= 140 || sys < 90 || dia >= 90 || dia < 60;
    }
    const value = Number(valueText);
    if (Number.isNaN(value) || value <= 0) return false;
    if (metric === 'heart_rate') return value < 50 || value > 110;
    if (metric === 'spo2') return value <= 93;
    if (metric === 'temperature') return value >= 37.3 || value < 36.0;
    if (metric === 'sleep') return value < 5;
    if (metric === 'hrv') return value < 15;
    if (metric === 'stress') return value > 80;
    return false;
  }

  private metricCell(type: string, label: string, value: number, decimals: number,
    unit: string, time: string, extra: string): HomeMetricCell {
    const shown = value > 0 ? this.fixed(value, decimals) : '--';
    const cell: HomeMetricCell = {
      type: type,
      label: label,
      value: shown,
      unit: unit,
      time: shown === '--' ? '' : time,
      extra: shown === '--' ? '' : extra,
      abnormal: this.isAbnormalMetric(type, shown)
    };
    return cell;
  }

  /** 单值指标：summary 优先；缺项回退「最近记录」并标注最近记录·时间。 */
  private latestValueCell(type: string, label: string, decimals: number, unit: string): HomeMetricCell {
    const value = this.typeValue(type);
    if (value > 0) {
      return this.metricCell(type, label, value, decimals, unit, this.typeTime(type), '');
    }
    const recent = this.recentOf(type);
    if (recent !== undefined) {
      const recentValue = recent.value ?? 0;
      return this.metricCell(type, label, recentValue, decimals, unit, this.recentLabel(recent), '');
    }
    return this.metricCell(type, label, 0, decimals, unit, '', '');
  }

  private homeMetricCells(): HomeMetricCell[] {
    const cells: HomeMetricCell[] = [];
    cells.push(this.latestValueCell('heart_rate', '心率', 0, 'bpm'));

    // 血压：summary value_text 优先；缺失回退最近一条 value_text；仍走个人校准展示。
    let bp = this.bpText();
    let bpTime = bp.length > 0 ? this.bpTime() : '';
    const bpRecent = this.recentOf('blood_pressure');
    if (bp.length === 0 && bpRecent !== undefined) {
      const text = (bpRecent.value_text ?? '').trim();
      const numValue = bpRecent.value ?? 0;
      bp = text.length > 0 ? text : (numValue > 0 ? `${Math.round(numValue)}` : '');
      bpTime = this.recentLabel(bpRecent);
    }
    if (bp.length > 0 && this.bpCalib !== null) {
      const parts = bp.split('/');
      if (parts.length === 2) {
        const sys = Number(parts[0]);
        const dia = Number(parts[1]);
        if (!Number.isNaN(sys) && !Number.isNaN(dia) && sys > 0) {
          bp = BpCalibration.apply(sys, dia, this.bpCalib).text;
        }
      }
    }
    const bpCell: HomeMetricCell = {
      type: 'blood_pressure',
      label: '血压',
      value: bp.length > 0 ? bp : '--',
      unit: 'mmHg',
      time: bp.length > 0 ? bpTime : '',
      extra: '',
      abnormal: this.isAbnormalMetric('blood_pressure', bp)
    };
    cells.push(bpCell);
    cells.push(this.latestValueCell('spo2', '血氧', 0, '%'));
    cells.push(this.latestValueCell('hrv', 'HRV', 0, 'ms'));
    cells.push(this.latestValueCell('temperature', '体温', 1, '℃'));
    cells.push(this.latestValueCell('stress', '压力', 0, '分'));

    // 睡眠：优先 summary「昨晚整夜」；有午睡但无整夜时明确标「今日午睡」，不能被午睡顶替整夜。
    const sleepNight = this.typeSleepNight('sleep');
    const sleepNap = this.typeSleepNap('sleep');
    const sleepKind = this.typeSleepKind('sleep');
    const sleepValueText = this.typeValueText('sleep');
    const sleepStage = sleepValueText.includes('快速眼动') || sleepValueText.includes('深睡')
      ? sleepValueText : '';
    let sleepHours = this.typeValue('sleep');
    let sleepExtra = sleepStage;
    if (sleepNight > 0) {
      sleepHours = sleepNight;
      sleepExtra = this.textOf($r('app.string.h2_sleep_night')) +
        (sleepStage.length > 0 ? ` · ${sleepStage}` : '');
    } else if (sleepKind === 'nap' && sleepNap > 0) {
      sleepHours = sleepNap;
      sleepExtra = this.textOf($r('app.string.h2_sleep_nap')) +
        (sleepStage.length > 0 ? ` · ${sleepStage}` : '');
    } else if (sleepKind === 'none' || sleepHours <= 0) {
      sleepExtra = this.textOf($r('app.string.h2_sleep_none'));
    }
    const sleepRecent = this.recentOf('sleep');
    if (sleepHours > 0) {
      cells.push(this.metricCell('sleep', '睡眠', sleepHours, 1, 'h', this.typeTime('sleep'), sleepExtra));
    } else if (sleepRecent !== undefined) {
      cells.push(this.metricCell('sleep', '睡眠', sleepRecent.value ?? 0, 1, 'h',
        this.recentLabel(sleepRecent), sleepRecent.value_text ?? ''));
    } else {
      cells.push(this.metricCell('sleep', '睡眠', 0, 1, 'h', '', sleepExtra));
    }

    // 累计指标：本地日明细 → summary total → 最近一条记录。
    const stepsSum = this.localDaySum(this.homeMetricsItems, 'steps', 0);
    const stepsRecent = this.recentOf('steps');
    let stepsValue = stepsSum.length > 0 ? Number(stepsSum) : this.typeTotal('steps');
    let stepsTime = this.typeTime('steps');
    if (stepsValue <= 0 && stepsRecent !== undefined) {
      stepsValue = stepsRecent.value ?? 0;
      stepsTime = this.recentLabel(stepsRecent);
    } else if (stepsSum.length > 0) {
      stepsTime = this.typeTime('steps');
    }
    cells.push(this.metricCell('steps', '步数', stepsValue, 0, '步', stepsTime, ''));

    const kcalSum = this.localDaySum(this.homeMetricsItems, 'active_energy', 0);
    const kcalRecent = this.recentOf('active_energy');
    let kcalValue = kcalSum.length > 0 ? Number(kcalSum) : this.typeTotal('active_energy');
    let kcalTime = this.typeTime('active_energy');
    if (kcalValue <= 0 && kcalRecent !== undefined) {
      kcalValue = kcalRecent.value ?? 0;
      kcalTime = this.recentLabel(kcalRecent);
    }
    cells.push(this.metricCell('active_energy', '卡路里', kcalValue, 0, 'kcal', kcalTime, ''));

    const distanceSum = this.localDaySum(this.homeMetricsItems, 'distance', 2);
    const distanceRecent = this.recentOf('distance');
    let distanceValue = distanceSum.length > 0 ? Number(distanceSum) : this.typeTotal('distance');
    let distanceTime = this.typeTime('distance');
    if (distanceValue <= 0 && distanceRecent !== undefined) {
      distanceValue = distanceRecent.value ?? 0;
      distanceTime = this.recentLabel(distanceRecent);
    }
    cells.push(this.metricCell('distance', '距离', distanceValue, 2, 'km', distanceTime, ''));
    return cells;
  }

  private extraMetricDefinitions(): ExtraMetricDefinition[] {
    const defs: ExtraMetricDefinition[] = [
      { type: 'met', label: '梅脱 MET', unit: 'MET', decimals: 1 },
      { type: 'glucose', label: '血糖', unit: 'mmol/L', decimals: 1 },
      { type: 'eda', label: '皮电 EDA', unit: 'µS', decimals: 1 },
      { type: 'body_fat', label: '体脂率', unit: '%', decimals: 1 },
      { type: 'body_water', label: '体水分', unit: '%', decimals: 1 },
      { type: 'muscle_mass', label: '肌肉量', unit: 'kg', decimals: 1 },
      { type: 'bone_mass', label: '骨量', unit: 'kg', decimals: 1 },
      { type: 'protein', label: '蛋白质', unit: 'kg', decimals: 1 },
      { type: 'respiratory_rate', label: '呼吸率', unit: '次/分', decimals: 0 },
      { type: 'sleep_apnea', label: '睡眠呼吸暂停', unit: '次', decimals: 0 },
      { type: 'ecg', label: '心电记录', unit: '', decimals: 0 }
    ];
    return defs;
  }

  private extraMetricCards(): ExtraMetricCard[] {
    const cards: ExtraMetricCard[] = [];
    for (const def of this.extraMetricDefinitions()) {
      const item = this.summaryType(def.type);
      if (item === undefined) continue;
      const value = item.value ?? item.latest ?? 0;
      if (value <= 0) continue;
      const card: ExtraMetricCard = {
        type: def.type,
        label: def.label,
        value: this.fixed(value, def.decimals),
        unit: def.unit,
        time: this.formatMetricTime(item.latest_at ?? '')
      };
      cards.push(card);
    }
    const ecgCard: ExtraMetricCard = {
      type: 'ecg_button', label: '心电图', value: '可测量', unit: '', time: '点击去测试'
    };
    cards.push(ecgCard);
    const womenCard: ExtraMetricCard = {
      type: 'women_button', label: '生理期', value: '查看', unit: '', time: '记录周期'
    };
    cards.push(womenCard);
    return cards;
  }

  private async loadHomeSummary(): Promise<void> {
    if (this.memberId.length === 0) return;
    // 1) 打开先展示最近一次成功数据（含时间戳），后台刷新原地更新
    await this.loadHomeCache();
    this.homeSummaryLoading = true;
    this.homeSummaryError = '';
    let fetched = false;
    try {
      const summary = await this.api.wearablesSummary(this.memberId, 1);
      // 1.2.15：只接受比现有更新（latest_at 更晚）的值，禁止旧记录覆盖新值
      const merged = this.preserveNewestSummary(summary, this.homeSummary);
      this.homeSummary = merged;
      fetched = true;
      // 新数据到达：失效 summary 缺项兜底缓存，强制重新取最新一条
      this.recentCache = {};
      const iso = this.summaryLatestIso(merged);
      if (iso.length > 0) {
        this.homeUpdatedLabel = this.tpl($r('app.string.tpl_msg_086'), [`${this.formatMetricTime(iso)}`]);
      }
    } catch (e) {
      // 刷新失败保留 last-known 数据，不用空态覆盖
      this.homeSummaryError = this.tpl($r('app.string.tpl_err_087'), [`${e}`]);
    } finally {
      this.homeSummaryLoading = false;
    }
    try {
      this.homeMetricsItems = await this.api.wearablesMetrics(this.memberId, 1, 300);
      fetched = true;
    } catch (e) {
      // 保留 last-known 明细，不清空
    }
    try {
      this.bpCalib = await BpCalibration.load(this.context());
    } catch (e) {
      this.bpCalib = null;
    }
    await this.loadMissingRecent();
    // 1.2.17：用最新步数记录时间/增量刷新久坐依据
    this.refreshSedentaryFromSummary();
    // 最新记录时间戳：取 summary 与兜底记录中的最大值（不使用更旧值）
    this.recomputeHomeUpdatedLabel();
    if (fetched) {
      await this.saveHomeCache();
    }
    this.checkAnomaliesAndNotify();
  }


  // ===================== 设备数据动态更新（1.2.15） =====================

  /** summary/明细允许的指标类型。 */
  private metricTypeKeys(): string[] {
    return ['heart_rate', 'blood_pressure', 'spo2', 'hrv', 'stress',
      'temperature', 'sleep', 'steps', 'active_energy', 'distance'];
  }

  private timeValue(raw: string): number {
    if (raw.length === 0) return 0;
    const parsed = this.parseBackendTime(raw);
    return parsed === null ? 0 : parsed.getTime();
  }

  /**
   * 只接受比现有值更新的类型：若现有 homeSummary 的 latest_at 更晚则保留现有，
   * 防止设备同步刷新时旧响应覆盖新值。
   */
  private preserveNewestSummary(incoming: WearablesSummary, current: WearablesSummary): WearablesSummary {
    const incomingTypes = incoming.types;
    if (incomingTypes === undefined) return incoming;
    const currentTypes = current.types;
    if (currentTypes !== undefined) {
      for (const type of this.metricTypeKeys()) {
        const cur: WearableTypeSummary | undefined = currentTypes[type];
        if (cur === undefined) continue;
        const inc: WearableTypeSummary | undefined = incomingTypes[type];
        if (inc === undefined) {
          incomingTypes[type] = cur;
        } else if (this.timeValue(cur.latest_at ?? '') > this.timeValue(inc.latest_at ?? '')) {
          incomingTypes[type] = cur;
        }
      }
    }
    const curBp = current.blood_pressure_latest;
    if (curBp !== undefined && curBp !== null) {
      const incBp = incoming.blood_pressure_latest;
      const curTime = this.timeValue(curBp.at ?? curBp.latest_at ?? '');
      const incTime = (incBp === undefined || incBp === null) ? 0 : this.timeValue(incBp.at ?? incBp.latest_at ?? '');
      if (curTime > incTime) {
        incoming.blood_pressure_latest = curBp;
      }
    }
    return incoming;
  }

  /** 首页/健康状态时间标签：取 summary + 兜底记录最新时间，失败时保留旧标签。 */
  private recomputeHomeUpdatedLabel(): void {
    let best = 0;
    let bestRaw = '';
    const types = this.homeSummary.types;
    if (types !== undefined) {
      for (const type of this.metricTypeKeys()) {
        const item: WearableTypeSummary | undefined = types[type];
        if (item === undefined) continue;
        const raw = item.latest_at ?? '';
        const time = this.timeValue(raw);
        if (time > best) {
          best = time;
          bestRaw = raw;
        }
      }
    }
    const bp = this.homeSummary.blood_pressure_latest;
    if (bp !== undefined && bp !== null) {
      const raw = bp.at ?? bp.latest_at ?? '';
      const time = this.timeValue(raw);
      if (time > best) {
        best = time;
        bestRaw = raw;
      }
    }
    for (const type of this.metricTypeKeys()) {
      const item: WearableMetricItem | undefined = this.homeRecent[type];
      if (item === undefined) continue;
      const raw = item.start_at ?? item.measured_at ?? '';
      const time = this.timeValue(raw);
      if (time > best) {
        best = time;
        bestRaw = raw;
      }
    }
    if (bestRaw.length > 0) {
      this.homeUpdatedLabel = this.tpl($r('app.string.tpl_msg_086'), [`${this.formatMetricTime(bestRaw)}`]);
    }
  }

  /** 设备数据更新后：只清当前成员的设备相关 last-known 快照与 5 分钟兜底缓存。 */
  private async invalidateDeviceDataCaches(): Promise<void> {
    this.recentCache = {};
    this.homeRecent = {};
    try {
      const store = await preferences.getPreferences(this.context(), 'last_known_cache');
      const keys: string[] = [`home_${this.memberId}`, `health_${this.memberId}`,
        `archive_${this.memberId}_day`, `archive_${this.memberId}_week`,
        `archive_${this.memberId}_month`, `archive_${this.memberId}_year`];
      for (const key of keys) {
        await store.delete(key);
      }
      await store.flush();
    } catch (e) {
      // 缓存清理失败不影响刷新
    }
  }

  /** 设备同步/手动实测成功后：清缓存并强制刷新首页、健康状态、历史档案。 */
  /**
   * RingAutoSync（自动同步）成功后的 UI 刷新入口（对齐 Android ACTION_RING_SYNCED）。
   * harmony-1211 的 AutoSync 服务就绪后，把其成功回调/EventHub 事件指向本方法即可；
   * 首页/档案/健康状态与「更新于」时间、电量、三小卡都会原地刷新，不闪空。
   */
  /** 注入 RingAutoSync 回调与 hooks（handler 成功后刷新首页/档案/健康状态）。 */
  private setupRingAutoSync(): void {
    RingAutoSync.handler = (): void => { this.onRingAutoSyncCompleted(); };
    const hooks: RingAutoSyncHooks = {
      hasBinding: (): boolean => this.ringCurrentMac.length > 0 || RingSdk.currentMac().length > 0,
      isConnected: (): boolean => RingSdk.isConnected(),
      reconnect: async (): Promise<boolean> => {
        const mac = this.ringCurrentMac.length > 0 ? this.ringCurrentMac : RingSdk.currentMac();
        if (mac.length === 0) return false;
        const ok = await RingSdk.reconnect(mac);
        if (ok) {
          this.ringConnected = true;
          this.ringCurrentMac = RingSdk.currentMac();
          this.ringCurrentName = RingSdk.currentName();
          AppStorage.setOrCreate('ring_last_mac', this.ringCurrentMac);
        }
        return ok;
      },
      connectAndSync: async (): Promise<boolean> => {
        await this.syncRingData(false);
        return this.ringConnected;
      },
      ringPageVisible: (): boolean => this.page === 'ring',
      manualSyncing: (): boolean => this.ringSyncing
    };
    RingAutoSync.hooks = hooks;
  }

  async onRingAutoSyncCompleted(): Promise<void> {
    this.ringConnected = RingSdk.isConnected();
    await this.refreshAfterDeviceDataChanged();
    if (this.page === 'home') {
      this.loadGuidance(false);
    }
  }

  private async refreshAfterDeviceDataChanged(): Promise<void> {
    await this.invalidateDeviceDataCaches();
    await this.loadHomeSummary();
    if (this.page === 'healthStatus') {
      await this.loadHealthStatus(true);
    }
    if (this.page === 'archive') {
      await this.loadMemberArchive(true);
    }
  }

  // ===================== 健康状态页（综合分 / 风险 / 维度 / AI / 指标速览 / 短板） =====================

  private async openConstitutionAnalysis(): Promise<void> {
    this.page = 'constitutionAnalysis';
    if (this.memberId.length > 0 && this.tongueHistory.length === 0) {
      this.loadTongueHistory(1);
    }
    await this.loadHealthStatus(false);
  }

  private async openHealthStatus(openBrief: boolean): Promise<void> {
    this.page = 'healthStatus';
    if (this.memberId.length > 0 && this.tongueHistory.length === 0) {
      this.loadTongueHistory(1);
    }
    // 先展示 last-known，再后台刷新（刷新中保留旧数据）
    await this.loadHealthCache();
    this.healthOverviewError = '';
    this.healthAiError = '';
    this.showBrief = false;
    this.pendingOpenBrief = openBrief;
    this.ringConnected = RingSdk.isConnected();
    await this.loadHealthStatus(true);
  }

  /** 只重试 AI 解读，不重拉 overview（对齐 Lead 修复要求）。 */
  private async refreshHealthAi(): Promise<void> {
    if (this.memberId.length === 0) return;
    this.healthAiLoading = true;
    this.healthAiError = '';
    const start = Date.now();
    try {
      const aiPromise = this.api.healthOverviewAi(this.memberId, this.language);
      const timeoutPromise = new Promise<HealthOverviewAi>((resolve) => {
        setTimeout(() => {
          const timeoutAi: HealthOverviewAi = { available: false, fallback: true, error: 'ai_timeout' };
          resolve(timeoutAi);
        }, 10000);
      });
      const ai = await Promise.race([aiPromise, timeoutPromise]);
      this.healthAi = ai;
      console.info(`[HealthOverview] ai_refresh_ms=${Date.now() - start} available=${ai.available === true} fallback=${ai.fallback === true}`);
      if (ai.available === true) {
        this.archiveHealthOverview();
      }
    } catch (e) {
      this.healthAiError = this.tpl($r('app.string.tpl_err_089'), [`${e}`]);
      console.info(`[HealthOverview] ai_refresh_ms=${Date.now() - start} status=error error=${`${e}`}`);
    } finally {
      this.healthAiLoading = false;
    }
  }

  private async loadHealthStatus(forceRefresh: boolean = false): Promise<void> {
    if (this.memberId.length === 0) {
      this.healthOverviewError = '未登录或未选择成员，无法生成健康状态';
      return;
    }
    void this.loadCareMode();
    console.info(`[HealthOverview] trigger member=${this.memberId} force=${forceRefresh}`);
    // 缓存读取失败不能中断概览渲染（否则整页会一直停在“正在生成概览…”）
    try {
      await this.loadHealthCache();
    } catch (e) {
      console.info(`[HealthOverview] cache_load_error=${`${e}`}`);
    }
    this.healthOverviewLoading = true;
    this.healthAiLoading = true;
    this.healthOverviewError = '';
    this.healthAiError = '';
    this.loadHomeSummary();
    let overviewFetched = false;
    const overviewStart = Date.now();
    try {
      this.healthOverview = await this.api.healthOverview(this.memberId, forceRefresh);
      overviewFetched = true;
      this.healthUpdatedLabel = this.lastKnownLabel(Date.now());
      console.info(`[HealthOverview] overview_ms=${Date.now() - overviewStart} score=${this.healthOverview.score ?? -1} status=ok`);
    } catch (e) {
      console.info(`[HealthOverview] overview_ms=${Date.now() - overviewStart} status=error error=${`${e}`}`);
      // 保留 last-known 概览；额度耗尽（402/TokenRequired）时弹 TOKEN 购买引导
      if (isTokenRequiredError(e)) {
        const info = parseTokenRequired(e);
        this.tokenReqFeature = info.feature ?? 'health_analysis';
        this.tokenReqRequired = (info.required_tokens ?? 0) > 0
          ? (info.required_tokens ?? 0) : tokenFeaturePoints('analysis');
        this.tokenReqVisible = true;
      } else if (!this.maybeShowTokenRequired(`${e}`, 'health_analysis')) {
        this.healthOverviewError = this.tpl($r('app.string.tpl_err_088'), [`${e}`]);
      }
    } finally {
      this.healthOverviewLoading = false;
    }
    const aiStart = Date.now();
    try {
      // AI 解读可能很慢（实测 35s+）：10s 超时兜底，不阻塞概览分数首帧渲染
      const aiPromise = this.api.healthOverviewAi(this.memberId, this.language);
      const timeoutPromise = new Promise<HealthOverviewAi>((resolve) => {
        setTimeout(() => {
          const timeoutAi: HealthOverviewAi = { available: false, fallback: true, error: 'ai_timeout' };
          resolve(timeoutAi);
        }, 10000);
      });
      const ai = await Promise.race([aiPromise, timeoutPromise]);
      this.healthAi = ai;
      console.info(`[HealthOverview] ai_ms=${Date.now() - aiStart} available=${ai.available === true} fallback=${ai.fallback === true} error=${ai.error ?? ''}`);
      if (ai.available === false) {
        this.healthAiError = ai.error === 'ai_timeout' ? '' : (ai.error ?? '未配置 AI 服务');
      } else {
        this.archiveHealthOverview();
      }
    } catch (e) {
      console.info(`[HealthOverview] ai_ms=${Date.now() - aiStart} status=error error=${`${e}`}`);
      // 保留 last-known AI 解读
      this.healthAiError = this.tpl($r('app.string.tpl_err_089'), [`${e}`]);
    } finally {
      this.healthAiLoading = false;
    }
    if (overviewFetched) {
      await this.saveHealthCache();
    }
    if (this.pendingOpenBrief) {
      this.pendingOpenBrief = false;
      this.showBrief = true;
    }
  }

  /** 康养陪伴方式：加载后端自动定位结果。 */
  private async loadCareMode(): Promise<void> {
    if (this.memberId.length === 0) return;
    try {
      this.careMode = await this.api.careMode(this.memberId, this.language);
    } catch (e) {
      console.info(`[CareMode] load_error=${`${e}`}`);
    }
  }

  private async saveCareMode(mode: string): Promise<void> {
    if (this.careModeBusy || mode.length === 0 || this.memberId.length === 0) return;
    this.careModeBusy = true;
    try {
      this.careMode = await this.api.updateCareMode(this.memberId, mode, this.language);
      promptAction.showToast({ message: this.textOf($r('app.string.hmsg_f60c1c741c30')) });
    } catch (e) {
      console.info(`[CareMode] save_error=${`${e}`}`);
    } finally {
      this.careModeBusy = false;
    }
  }

  /** 自动归档：把健康状态 AI 解读写入档案时间线（对齐 Android HealthArchiveAuto）。 */
  private async archiveHealthOverview(): Promise<void> {
    if (this.memberId.length === 0) return;
    const ai = this.healthAi;
    let summary = '';
    if ((ai.overall ?? '').length > 0) summary += this.tpl($r('app.string.tpl_msg_090'), [`${ai.overall}`]);
    if ((ai.body_quality ?? '').length > 0) summary += this.tpl($r('app.string.tpl_msg_091'), [`${ai.body_quality}`]);
    if ((ai.situation ?? '').length > 0) summary += this.tpl($r('app.string.tpl_msg_092'), [`${ai.situation}`]);
    for (const item of ai.key_findings ?? []) summary += `· ${item}\n`;
    for (const item of ai.suggestions ?? []) summary += this.tpl($r('app.string.tpl_msg_093'), [`${item}`]);
    if (summary.length === 0) return;
    const event: HealthEventInput = {
      event_type: 'health_overview',
      title: '健康状态综合解读',
      summary: summary.length > 1900 ? summary.substring(0, 1900) : summary,
      event_time: new Date().toISOString(),
      source_type: 'app_auto'
    };
    try {
      await this.api.createEvent(this.memberId, event);
    } catch (e) {
      // 自动归档失败不阻塞页面展示
    }
  }

  private generatedAtLabel(): string {
    const generated = this.healthOverview.generated_at ?? '';
    if (generated.length > 0) return this.tpl($r('app.string.tpl_msg_094'), [`${this.formatMetricTime(generated)}`]);
    return '基于当前档案与指标生成';
  }

  private scoreColor(): string {
    return this.toneTextColor(this.healthTone());
  }

  private dimensionColor(score: number): string {
    if (score >= 80) return COLOR_GREEN;
    if (score >= 55) return COLOR_ORANGE;
    return COLOR_RED;
  }

  private healthRiskRows(): HealthRiskRow[] {
    const rows: HealthRiskRow[] = [];
    for (const item of this.healthOverview.abnormal_items ?? []) {
      let value = item.value_text ?? '';
      if (value.length === 0 && item.value_num !== undefined) value = `${item.value_num}`;
      const unit = item.unit ?? '';
      if (unit.length > 0) value = `${value} ${unit}`;
      const row: HealthRiskRow = {
        label: item.name ?? '体检异常',
        value: value.length > 0 ? value : '--',
        level: item.flag ?? '异常',
        metric: item.metric_type ?? ''
      };
      rows.push(row);
    }
    const hr = this.typeValue('heart_rate');
    if (hr > 0 && (hr < 50 || hr > 110)) {
      const row: HealthRiskRow = {
        label: '心率', value: `${Math.round(hr)} bpm`, level: hr < 50 ? '偏低' : '偏高', metric: 'heart_rate'
      };
      rows.push(row);
    }
    const spo2 = this.typeValue('spo2');
    if (spo2 > 0 && spo2 <= 93) {
      const row: HealthRiskRow = {
        label: '血氧', value: `${Math.round(spo2)}%`, level: spo2 <= 90 ? '明显偏低' : '偏低', metric: 'spo2'
      };
      rows.push(row);
    }
    const temperature = this.typeValue('temperature');
    if (temperature > 0 && (temperature >= 37.3 || temperature < 36.0)) {
      const row: HealthRiskRow = {
        label: '体温', value: `${temperature.toFixed(1)} ℃`, level: temperature >= 38.5 ? '发热' : '低热',
        metric: 'temperature'
      };
      rows.push(row);
    }
    const sleep = this.typeValue('sleep');
    if (sleep > 0 && sleep < 5) {
      const row: HealthRiskRow = {
        label: '睡眠', value: `${sleep.toFixed(1)} h`, level: '偏短', metric: 'sleep'
      };
      rows.push(row);
    }
    const hrv = this.typeValue('hrv');
    if (hrv > 0 && hrv < 15) {
      const row: HealthRiskRow = {
        label: 'HRV', value: `${Math.round(hrv)} ms`, level: '偏低', metric: 'hrv'
      };
      rows.push(row);
    }
    const bp = this.bpText();
    if (this.isAbnormalMetric('blood_pressure', bp)) {
      let level = '需关注';
      const parts = bp.split('/');
      if (parts.length === 2) {
        const sys = Number(parts[0]);
        const dia = Number(parts[1]);
        if (sys >= 160 || dia >= 100) level = '明显偏高';
        else if (sys >= 140 || dia >= 90) level = '偏高';
        else level = '偏低';
      }
      const row: HealthRiskRow = {
        label: '血压', value: `${bp} mmHg`, level: level, metric: 'blood_pressure'
      };
      rows.push(row);
    }
    return rows;
  }

  private briefConclusion(): string {
    const ai = this.healthAi;
    let text = '';
    const score = this.healthOverview.score ?? 0;
    if (score > 0) text += this.tpl($r('app.string.tpl_msg_095'), [`${score}`, `${this.healthScoreLabel().length > 0 ? this.healthScoreLabel() : this.textOf($r('app.string.w_attention'))}`]);
    const overall = ai.overall ?? '';
    if (overall.length > 0) {
      text += overall;
    } else {
      const situation = ai.situation ?? '';
      if (situation.length > 0) {
        text += situation;
      } else {
        const summary = this.healthOverview.summary ?? '';
        text += summary.length > 0 ? summary : '当前档案数据有限，先看指标与档案短板。';
      }
    }
    return text;
  }

  private briefBasis(): string {
    const ai = this.healthAi;
    let text = '';
    const findings = ai.key_findings ?? [];
    for (let i = 0; i < findings.length && i < 4; i++) {
      const item = findings[i].trim();
      if (item.length > 0) text += `· ${item}\n`;
    }
    if (text.length === 0) {
      const quality = ai.body_quality ?? '';
      text = quality.length > 0 ? quality : '暂无明确依据，建议补充档案与体检记录。';
    }
    return text.trim();
  }

  private briefAction(): string {
    const ai = this.healthAi;
    let text = '';
    const suggestions = ai.suggestions ?? [];
    for (let i = 0; i < suggestions.length && i < 4; i++) {
      const item = suggestions[i].trim();
      if (item.length > 0) text += `${i + 1}. ${item}\n`;
    }
    const watch = ai.watch_items ?? [];
    if (watch.length > 0) {
      text += '重点盯：';
      for (let i = 0; i < watch.length && i < 3; i++) {
        text += `${watch[i]}${i === watch.length - 1 ? '' : '；'}`;
      }
    }
    if (text.trim().length === 0) text = '保持当前记录频率，异常指标及时复查。';
    return text.trim();
  }

  // ===================== 指标详情（常规 10 项 + 后端额外指标共用） =====================

  private async openMetricDetail(type: string, label: string, unit: string): Promise<void> {
    if (this.page !== 'metricDetail') {
      this.metricDetailBackPage = this.page;
    }
    this.page = 'metricDetail';
    this.extraMetricType = type;
    this.extraMetricLabel = label;
    this.extraMetricUnit = unit;
    this.extraMetricRows = [];
    this.extraMetricStats = '';
    this.extraMetricLatest = '';
    this.extraMetricLatestAt = '';
    this.extraMetricAdvice = '';
    this.extraMetricLoading = true;
    this.chartRows = [];
    this.chartStats = '';
    if (!this.dossier.member && this.memberId.length > 0) {
      try { this.dossier = await this.api.dossier(this.memberId); } catch (e) { /* 档案失败不阻塞详情 */ }
    }
    this.loadMetricChart(type, this.chartDays);
    if (type === 'blood_pressure') {
      this.loadBpCalibration();
    }
    if (this.memberId.length === 0) {
      this.extraMetricLoading = false;
      this.extraMetricStats = this.textOf($r('app.string.h2_no_member'));
      return;
    }
    try {
      const items = await this.api.wearablesMetrics(this.memberId, 30, 500);
      const rows: MetricPointRow[] = [];
      let total = 0;
      let count = 0;
      let max = 0;
      let min = 0;
      let latestRaw = '';
      let latestValue = 0;
      let latestText = '';
      for (let i = items.length - 1; i >= 0; i--) {
        const item = items[i];
        if ((item.metric_type ?? '') !== type) continue;
        const value = item.value ?? 0;
        const text = item.value_text ?? '';
        // 血压只有 value_text/systolic，没有 value；不能按 0 过滤，否则详情永远空。
        if (value <= 0 && text.length === 0) continue;
        const raw = item.start_at ?? item.measured_at ?? '';
        if (raw >= latestRaw) {
          latestRaw = raw;
          latestValue = value;
          latestText = text;
        }
        const numeric = value > 0 ? value : (item.systolic ?? 0);
        if (count === 0) {
          max = numeric;
          min = numeric;
        } else {
          if (numeric > max) max = numeric;
          if (numeric < min && numeric > 0) min = numeric;
        }
        total += numeric;
        count += 1;
        if (rows.length < 60) {
          const row: MetricPointRow = {
            time: this.formatMetricTime(raw),
            value: text.length > 0 ? text : `${this.fixed(numeric, type === 'distance' ? 2 : 0)} ${unit}`
          };
          rows.push(row);
        }
      }
      this.extraMetricRows = rows;
      this.extraMetricLatestAt = this.formatMetricTime(latestRaw);
      if (latestValue > 0 || latestText.length > 0) {
        this.extraMetricLatest = latestText.length > 0 ? latestText :
          `${this.fixed(latestValue, type === 'distance' ? 2 : type === 'temperature' ? 1 : 0)} ${unit}`;
        this.extraMetricAdvice = this.metricAdvice(type, latestValue, latestText);
      } else {
        this.extraMetricLatest = this.textOf($r('app.string.h2_chart_empty'));
        this.extraMetricAdvice = this.textOf($r('app.string.hp_metric_advice_empty'));
      }
      if (type === 'sleep') {
        const night = this.typeSleepNight('sleep');
        const nap = this.typeSleepNap('sleep');
        const stage = latestText;
        if (night > 0) {
          this.extraMetricLatest = `${this.fixed(night, 1)} h`;
          this.extraMetricAdvice = this.textOf($r('app.string.h2_sleep_night_advice')) +
            (stage.length > 0 ? ` 结构：${stage}` : '');
        } else if (nap > 0) {
          this.extraMetricLatest = `${this.fixed(nap, 1)} h`;
          this.extraMetricAdvice = this.textOf($r('app.string.h2_sleep_nap_advice')) +
            (stage.length > 0 ? ` 结构：${stage}` : '');
        }
      }
      if (count === 0) {
        this.extraMetricStats = this.textOf($r('app.string.h2_chart_empty'));
      } else {
        const decimals = type === 'distance' ? 2 : type === 'temperature' ? 1 : 0;
        this.extraMetricStats = this.tpl($r('app.string.tpl_msg_096'), [`${count}`, `${(total / count).toFixed(decimals)}`, `${unit}`]) +
          this.tpl($r('app.string.tpl_msg_097'), [`${this.fixed(min, decimals)}`, `${this.fixed(max, decimals)}`]);
      }
    } catch (e) {
      this.extraMetricStats = this.tpl($r('app.string.tpl_err_098'), [`${e}`]);
    } finally {
      this.extraMetricLoading = false;
    }
  }

  /** 指标详情的一句话分级/建议（与 Android 阈值对齐，完整多维分析后续补）。 */
  private metricAdvice(type: string, value: number, text: string): string {
    if (type === 'blood_pressure') {
      const parts = text.split('/');
      const sys = parts.length === 2 ? Number(parts[0]) : value;
      const dia = parts.length === 2 ? Number(parts[1]) : 0;
      if (sys >= 180 || dia >= 110) return '重度高血压范围，建议尽快就医。';
      if (sys >= 160 || dia >= 100) return '中度高血压范围，建议心内科评估。';
      if (sys >= 140 || dia >= 90) return '高血压范围，建议复测并就医评估。';
      if (sys >= 120 || dia >= 80) return '正常高值，继续监测。';
      if (sys < 90 || dia < 60) return '偏低，注意体位性头晕。';
      return '正常范围，继续保持。';
    }
    switch (type) {
      case 'heart_rate':
        if (value < 50) return '静息心率偏慢；若无症状可复测，伴头晕/乏力建议就医。';
        if (value > 100) return '静息心率偏快；先静息复测，持续偏快建议评估。';
        return '静息心率在常见范围（60–100 bpm）。';
      case 'spo2':
        if (value < 90) return '血氧偏低，建议立即复测并就医。';
        if (value < 95) return '血氧偏低，先复测；持续低于 95% 建议就医。';
        return '血氧在常见范围（≥95%）。';
      case 'temperature':
        if (value >= 37.3) return '体温偏高，先复测；持续偏高或伴症状建议就医。';
        if (value > 0 && value < 36.0) return '体温偏低，注意保暖复测。';
        return '体温在常见范围（36.0–37.2 ℃）。';
      case 'sleep':
        if (value > 0 && value < 6) return '睡眠偏短；今晚尽量提前入睡，连续偏短建议评估。';
        if (value > 9) return '睡眠偏长；关注白天困倦、打鼾等情况。';
        return '睡眠时长在常见范围（成人 7–9 小时）。';
      case 'steps':
        if (value < 3000) return '步数偏少，今天再安排 20–30 分钟轻中等活动。';
        return '步数已达到日常活动量，继续保持。';
      case 'stress':
        if (value >= 80) return '压力偏高，先做 5 分钟腹式呼吸，持续偏高注意休息。';
        if (value >= 60) return '压力偏高，安排短暂休息和放松。';
        return '压力水平不高，保持规律作息。';
      case 'hrv':
        if (value > 0 && value < 20) return 'HRV 偏低，可能与疲劳/压力有关，结合睡眠一起看。';
        return 'HRV 仅作趋势参考，单次值不用于诊断。';
      case 'active_energy':
        return '活动消耗不含基础代谢；重点看个人周/月趋势。';
      case 'distance':
        return '距离由步数和步幅估算，未佩戴时段不计入。';
      default:
        return '数据已同步；异常或持续不适请就医。';
    }
  }

  /** 档案标签（与 Android HealthContext/iOS HealthProfileContext 同口径）。 */
  private metricProfileTags(): string[] {
    const member = this.dossier.member ?? {};
    const profile = this.dossier.profile ?? {};
    const basic = profile.basic_info ?? {};
    const tags: string[] = [];
    const age = member.age ?? 0;
    if (age > 0) tags.push(`${age} 岁`);
    const height = Number(basic.height_cm ?? 0);
    const weight = Number(basic.weight_kg ?? 0);
    let bmi = 0;
    if (height > 0 && weight > 0) {
      bmi = weight / Math.pow(height / 100, 2);
      tags.push(`BMI ${bmi.toFixed(1)}${bmi >= 28 ? ' 肥胖' : bmi >= 24 ? ' 超重' : ''}`);
    }
    const conditions = (profile.past_history ?? []).map((item: ProfileItem) => item.name ?? '')
      .filter((name: string) => name.length > 0);
    const constitution = profile.constitution ?? '';
    const all = conditions.join(' ') + ' ' + constitution;
    if (all.includes('高血压')) tags.push('高血压');
    if (all.includes('糖尿病')) tags.push('糖尿病');
    if (all.includes('冠心病') || all.includes('心律失常') || all.includes('心衰')) tags.push('心脏疾病');
    if (all.includes('甲减') || all.includes('甲状腺功能减退')) tags.push('甲状腺功能减退');
    if (all.includes('高血脂') || all.includes('血脂')) tags.push('高血脂');
    if (all.includes('胃炎') || all.includes('胃溃疡') || all.includes('胃肠')) tags.push('胃肠敏感');
    if (all.includes('乙肝') || all.includes('肝功能')) tags.push('肝脏相关');
    if (all.includes('失眠') || all.includes('睡眠差') || all.includes('多梦') || all.includes('易醒')) tags.push('睡眠不佳');
    if (constitution.includes('脾虚') || constitution.includes('湿')) tags.push('脾虚湿困');
    if (constitution.includes('肝郁')) tags.push('肝郁');
    if (constitution.includes('阳虚') || constitution.includes('寒')) tags.push('阳虚/畏寒');
    if ((profile.medications ?? []).length > 0) tags.push(`长期用药 ${(profile.medications ?? []).length} 种`);
    if ((profile.allergies ?? []).length > 0) tags.push(`过敏 ${(profile.allergies ?? []).length} 项`);
    return tags;
  }

  /** 按指标追加档案提示；没有命中返回空。 */
  private metricProfileAdvice(type: string): string[] {
    const profile = this.dossier.profile ?? {};
    const conditions = (profile.past_history ?? []).map((item: ProfileItem) => item.name ?? '')
      .join(' ');
    const all = conditions + ' ' + (profile.constitution ?? '');
    const meds = (profile.medications ?? []).map((item: ProfileItem) => item.name ?? '').join(' ');
    const basic = profile.basic_info ?? {};
    const height = Number(basic.height_cm ?? 0);
    const weight = Number(basic.weight_kg ?? 0);
    const bmi = height > 0 && weight > 0 ? weight / Math.pow(height / 100, 2) : 0;
    const lines: string[] = [];
    if (all.includes('高血压')) {
      lines.push(type === 'blood_pressure'
        ? '有高血压史：家庭血压目标通常 <135/85 mmHg，建议固定时间复测并记录。'
        : '有高血压史：血压与心率/睡眠一起看，持续异常建议复诊。');
    }
    if (all.includes('糖尿病')) {
      if (type === 'steps' || type === 'active_energy') {
        lines.push('有糖尿病史：餐后轻中等活动有助血糖管理，避免空腹剧烈运动。');
      } else if (type === 'blood_pressure') {
        lines.push('有糖尿病史：血压管理目标通常更严格，按医生设定目标复测。');
      }
    }
    if (all.includes('冠心病') || all.includes('心律失常') || all.includes('心衰')) {
      if (type === 'heart_rate') lines.push('有心脏疾病史：静息心率持续偏快/偏慢或伴胸闷心悸，建议心内科评估。');
      if (type === 'hrv') lines.push('有心脏疾病史：HRV 只作趋势参考，不能替代心电图/动态心电监测。');
    }
    if (all.includes('甲减') || all.includes('甲状腺功能减退')) {
      if (type === 'heart_rate') lines.push('有甲减史：静息心率偏慢可能与甲状腺功能相关，结合复查结果看。');
      if (type === 'temperature') lines.push('有甲减史：怕冷/体温偏低可与甲状腺功能相关，持续明显建议复查。');
    }
    if (meds.includes('洛尔') && type === 'heart_rate') {
      lines.push('正在使用 β 受体阻滞剂：静息心率可能被药物压低，解读以医生目标为准。');
    }
    if (bmi >= 24) {
      if (type === 'steps' || type === 'active_energy') lines.push('BMI 偏高：从每天多走 1000–2000 步开始，循序渐进。');
      if (type === 'blood_pressure') lines.push('BMI 偏高：减重、限盐和规律运动有助血压管理。');
    }
    if ((all.includes('失眠') || all.includes('睡眠差')) && type === 'sleep') {
      lines.push('档案有睡眠不佳：固定起床时间、睡前减少屏幕/咖啡因，连续两周仍差建议评估。');
    }
    if ((all.includes('脾虚') || all.includes('湿')) && (type === 'steps' || type === 'active_energy')) {
      lines.push('体质偏脾虚湿：运动以微汗、次日不疲劳为度，避免突然大强度。');
    }
    return lines;
  }

  // ===================== 心电图测量（Veepoo ecgService） =====================
  private async openEcg(): Promise<void> {
    this.page = 'ecg';
    this.ringConnected = RingSdk.isConnected();
    this.ecgError = '';
    this.ecgResultText = '';
    this.ecgAiReply = '';
    this.ecgSamples = [];
    this.ecgProgress = 0;
  }

  private async startEcgMeasure(): Promise<void> {
    this.ecgError = '';
    this.ecgSamples = [];
    this.ecgProgress = 0;
    this.ecgHr = 0;
    this.ecgHrv = 0;
    this.ecgQtc = 0;
    this.ecgResp = 0;
    this.ecgResultText = '';
    this.ecgAiReply = '';
    this.ringConnected = RingSdk.isConnected();
    if (!this.ringConnected) {
      this.ecgError = '戒指未连接：请先在「我的 → 戒指连接」扫描并连接 IZ18。';
      return;
    }
    if (!RingSdk.supportsEcg()) {
      this.ecgError = '当前戒指未上报心电能力（能力位 ecgFunction=0），暂不能测量。';
      return;
    }
    this.ecgMeasuring = true;
    const started = await RingSdk.startEcg((event: EcgPushEvent) => {
      this.handleEcgEvent(event);
    });
    if (!started) {
      this.ecgMeasuring = false;
      this.ecgError = '启动心电测量失败：请确认戒指佩戴贴合并重试。';
    }
  }

  private async stopEcgMeasure(): Promise<void> {
    await RingSdk.stopEcg();
    this.ecgMeasuring = false;
  }

  private handleEcgEvent(event: EcgPushEvent): void {
    if (event.kind === EcgPushEventKind.WAVEFORM) {
      const waveform = event.data as EcgWaveformData;
      if (waveform && waveform.samples && waveform.samples.length > 0) {
        const merged = this.ecgSamples.concat(waveform.samples);
        this.ecgSamples = merged.length > 1200 ? merged.slice(merged.length - 1200) : merged;
        this.drawEcgWaveform();
      }
      return;
    }
    if (event.kind === EcgPushEventKind.PROGRESS) {
      const second = event.data as EcgSecondMeasurement;
      if (!second) return;
      this.ecgProgress = second.progress;
      if (second.hrPerMinute > 0) this.ecgHr = second.hrPerMinute;
      if (second.hrv > 0) this.ecgHrv = second.hrv;
      if (second.qtc > 0) this.ecgQtc = second.qtc;
      if (second.brPerMinute > 0) this.ecgResp = second.brPerMinute;
      return;
    }
    if (event.kind === EcgPushEventKind.RESULT) {
      const diagnosis = event.data as EcgDiagnosis;
      this.ecgMeasuring = false;
      this.ecgProgress = 100;
      if (!diagnosis) return;
      if (diagnosis.heartRate > 0) this.ecgHr = diagnosis.heartRate;
      if (diagnosis.hrv > 0) this.ecgHrv = diagnosis.hrv;
      if (diagnosis.qtc > 0) this.ecgQtc = diagnosis.qtc;
      if (diagnosis.respiratoryRate > 0) this.ecgResp = diagnosis.respiratoryRate;
      const positive: number[] = [];
      for (const code of diagnosis.diagnosticData ?? []) {
        if (code !== 0) positive.push(code);
      }
      const parts: string[] = [];
      parts.push(this.tpl($r('app.string.tpl_msg_099'), [`${Math.round(this.ecgHr)}`]));
      if (this.ecgHrv > 0) parts.push(`HRV ${Math.round(this.ecgHrv)} ms`);
      if (this.ecgQtc > 0) parts.push(`QTc ${Math.round(this.ecgQtc)} ms`);
      if (this.ecgResp > 0) parts.push(this.tpl($r('app.string.tpl_msg_100'), [`${Math.round(this.ecgResp)}`]));
      if (positive.length > 0) parts.push(this.tpl($r('app.string.tpl_msg_101'), [`${positive.join('、')}`]));
      const risk = diagnosis.riskInfo;
      if (risk && risk.diseaseRisk > 0) parts.push(this.tpl($r('app.string.tpl_msg_102'), [`${Math.round(risk.diseaseRisk)}`]));
      this.ecgResultText = parts.join(' · ');
      this.archiveEcg();
      return;
    }
    if (event.kind === EcgPushEventKind.FAILED) {
      this.ecgMeasuring = false;
      this.ecgError = '测量失败：电极接触不良或佩戴不稳，请用另一只手轻触戒指外侧后重试。';
      return;
    }
    if (event.kind === EcgPushEventKind.OVER) {
      this.ecgMeasuring = false;
    }
  }

  private drawEcgWaveform(): void {
    const context = this.ecgContext;
    const width = context.width;
    const height = context.height;
    if (width <= 0 || height <= 0) return;
    context.clearRect(0, 0, width, height);
    context.fillStyle = '#0F172A';
    context.fillRect(0, 0, width, height);
    context.strokeStyle = '#3B3363';
    context.lineWidth = 0.5;
    for (let i = 1; i < 4; i++) {
      const y = height * i / 4;
      context.beginPath();
      context.moveTo(0, y);
      context.lineTo(width, y);
      context.stroke();
    }
    const samples = this.ecgSamples;
    if (samples.length < 2) return;
    let min = samples[0];
    let max = samples[0];
    for (const sample of samples) {
      if (sample < min) min = sample;
      if (sample > max) max = sample;
    }
    const span = Math.max(1, max - min);
    context.strokeStyle = '#A78BFA';
    context.lineWidth = 1.5;
    context.beginPath();
    for (let i = 0; i < samples.length; i++) {
      const x = width * i / (samples.length - 1);
      const y = height - ((samples[i] - min) / span) * (height * 0.8) - height * 0.1;
      if (i === 0) {
        context.moveTo(x, y);
      } else {
        context.lineTo(x, y);
      }
    }
    context.stroke();
  }

  /** ECG 专用 AI 解读：走 /api/v1/device-interpret（非诊断、独立提示词）。 */
  private async requestEcgAi(): Promise<void> {
    if (this.memberId.length === 0) {
      this.ecgError = '未登录，无法做 AI 解读。';
      return;
    }
    if (this.ecgResultText.length === 0) {
      this.ecgError = '请先完成一次心电测量。';
      return;
    }
    this.ecgAiLoading = true;
    this.ecgError = '';
    try {
      const payload: DeviceInterpretInput = {
        device: 'Veepoo 灵动戒指 · HarmonyOS',
        metric_name: '静息节律记录',
        local_analysis: this.ecgResultText,
        measured_at: new Date().toISOString(),
        lang: this.language
      };
      if (this.ecgHr > 0) payload.hr = this.ecgHr;
      if (this.ecgHrv > 0) payload.hrv = this.ecgHrv;
      if (this.ecgResp > 0) payload.resp = this.ecgResp;
      if (this.ecgQtc > 0) payload.qt = this.ecgQtc;
      const result: DeviceInterpretResult = await this.api.deviceInterpret(payload);
      const text = result.interpretation ?? '';
      if (text.length > 0) {
        this.ecgAiReply = result.fallback === true ? this.tpl($r('app.string.tpl_msg_103'), [`${text}`]) : text;
      } else {
        this.ecgAiReply = 'AI 解读暂不可用，请以上方设备分析为参考。';
      }
      this.archiveEcgExplanation(this.ecgAiReply);
    } catch (e) {
      this.ecgAiReply = this.tpl($r('app.string.tpl_err_104'), [`${e}`]);
    } finally {
      this.ecgAiLoading = false;
    }
  }

  private async archiveEcg(): Promise<void> {
    if (this.memberId.length === 0 || this.ecgResultText.length === 0) return;
    const event: HealthEventInput = {
      event_type: 'ecg_measurement',
      title: '单导联节律记录',
      summary: this.ecgResultText,
      event_time: new Date().toISOString(),
      source_type: 'device'
    };
    try {
      await this.api.createEvent(this.memberId, event);
    } catch (e) {
      // 归档失败不阻塞测量结果展示
    }
  }

  private async archiveEcgExplanation(text: string): Promise<void> {
    if (this.memberId.length === 0 || text.length === 0) return;
    const event: HealthEventInput = {
      event_type: 'ecg_interpretation',
      title: '心电图 AI 解读',
      summary: text.length > 1900 ? text.substring(0, 1900) : text,
      event_time: new Date().toISOString(),
      source_type: 'app_auto'
    };
    try {
      await this.api.createEvent(this.memberId, event);
    } catch (e) {
      // ignore
    }
  }

  // ===================== 生理期（Veepoo womenService） =====================

  private async openWomen(): Promise<void> {
    this.page = 'women';
    this.womenStatusText = '';
    this.womenDetailText = '';
    this.ringConnected = RingSdk.isConnected();
    if (!this.ringConnected) {
      this.womenStatusText = '戒指未连接：请先在「我的 → 戒指连接」连接 IZ18。';
      return;
    }
    if (!RingSdk.supportsWomen()) {
      this.womenStatusText = '当前戒指未上报女性健康能力（能力位 femaleProject=0），无法读取周期设置。';
      return;
    }
    this.womenLoading = true;
    const result: WomenResult | null = await RingSdk.readWomen();
    this.womenLoading = false;
    if (!result || !result.success || !result.setting) {
      this.womenStatusText = '读取失败：戒指未佩戴或该功能暂不可用。';
      return;
    }
    const setting: WomenSetting = result.setting;
    this.womenStatusText = '已读取设备周期设置';
    let detail = '';
    detail += this.tpl($r('app.string.tpl_msg_105'), [`${this.womenStatusLabel(setting.womenStatus)}`]);
    detail += this.tpl($r('app.string.tpl_msg_106'), [`${setting.menseLength}`]);
    detail += this.tpl($r('app.string.tpl_msg_107'), [`${setting.menesInterval}`]);
    const last = setting.menesLasterday;
    if (last) detail += this.tpl($r('app.string.tpl_msg_108'), [`${last.year}`, `${this.pad2(last.month)}`, `${this.pad2(last.day)}`]);
    this.womenDetailText = detail;
  }

  private womenStatusLabel(status: number): string {
    if (status === 1) return '经期中';
    if (status === 2) return '经期前';
    if (status === 3) return '经期间隔';
    if (status === 4) return '备孕期';
    return '未设置';
  }

  // ===================== 语音意图映射（对齐 Android VoiceCommandRouter） =====================

  private containsAny(text: string, needles: string[]): boolean {
    for (const needle of needles) {
      if (text.includes(needle)) return true;
    }
    return false;
  }

  private handleVoiceIntent(raw: string): boolean {
    const text = raw.split(' ').join('').split('，').join('').split('。').join('');
    if (text.length === 0) return false;
    const reply = this.routeVoiceIntent(text);
    if (reply === null) return false;
    this.speechListening = false;
    SpeechInput.stop();
    if (reply.length > 0) promptAction.showToast({ message: reply });
    return true;
  }

  private routeVoiceIntent(text: string): string | null {
    if (this.containsAny(text, ['语音指令', '能做什么', '帮助', '怎么用', '指令列表'])) {
      return '可以直接说：打开健康状态、精简读要、更多指标、测心电图、测血压、测体温、' +
        '心率/血压/血氧/睡眠指标详情、连接戒指、同步数据、健康档案、异常提醒、后台监测、问询、我的、家庭、检查更新。';
    }
    if (this.containsAny(text, ['精简读要', '读要', '三句话', '简短总结', '精简总结', '结论依据行动'])) {
      this.openHealthStatus(true);
      return '已打开精简读要：结论、依据、行动。';
    }
    if (this.containsAny(text, ['健康状态', '健康分', '综合健康', '健康评分', '我的健康情况'])) {
      this.openHealthStatus(false);
      return '已打开健康状态。';
    }
    if (this.containsAny(text, ['更多指标', '更多健康指标', '其他指标', '全部指标', '扩展指标'])) {
      this.page = 'home';
      this.extraExpanded = true;
      return '已回到首页并展开更多健康指标。';
    }
    if (this.containsAny(text, ['心电图', '测心电', '心电测量', 'ECG'])) {
      this.openEcg();
      return '已打开心电图测量；连接戒指后点击开始测量。';
    }
    if (this.containsAny(text, ['测血压', '量血压', '血压测量'])) {
      this.page = 'ring';
      setTimeout(() => { this.startBpMeasure(); }, 800);
      return '已打开戒指页并开始静息血压测量。';
    }
    if (this.containsAny(text, ['测体温', '量体温', '体温测量'])) {
      this.page = 'ring';
      setTimeout(() => { this.startTempMeasure(); }, 800);
      return '已打开戒指页并开始体温测量；设备不支持时会明确提示。';
    }
    if (this.containsAny(text, ['心率'])) {
      this.openMetricDetail('heart_rate', '心率', 'bpm');
      return '已打开心率指标详情。';
    }
    if (this.containsAny(text, ['血压'])) {
      this.openMetricDetail('blood_pressure', '血压', 'mmHg');
      return '已打开血压指标详情；可在戒指页实测一次血压。';
    }
    if (this.containsAny(text, ['血氧'])) {
      this.openMetricDetail('spo2', '血氧', '%');
      return '已打开血氧指标详情。';
    }
    if (this.containsAny(text, ['体温'])) {
      this.openMetricDetail('temperature', '体温', '℃');
      return '已打开体温指标详情。';
    }
    if (this.containsAny(text, ['睡眠'])) {
      this.openMetricDetail('sleep', '睡眠', 'h');
      return '已打开睡眠指标详情。';
    }
    if (this.containsAny(text, ['hrv', 'HRV', 'Hrv'])) {
      this.openMetricDetail('hrv', 'HRV', 'ms');
      return '已打开 HRV 指标详情。';
    }
    if (this.containsAny(text, ['步数'])) {
      this.openMetricDetail('steps', '步数', '步');
      return '已打开步数指标详情。';
    }
    if (this.containsAny(text, ['压力'])) {
      this.openMetricDetail('stress', '压力', '分');
      return '已打开压力指标详情。';
    }
    if (this.containsAny(text, ['梅脱', 'MET', 'met'])) {
      this.openMetricDetail('met', '梅脱 MET', 'MET');
      return '已打开 MET 指标详情。';
    }
    if (this.containsAny(text, ['后台监测', '后台设置', '后台运行', '长时任务', '通知设置', '异常提醒', '打开通知'])) {
      this.page = 'monitor';
      return '已打开异常提醒与后台监测设置。';
    }
    if (this.containsAny(text, ['连接戒指', '连戒指', '同步数据', '同步戒指', '戒指同步', '连接设备', '绑定戒指'])) {
      this.page = 'ring';
      return '已打开戒指连接页，可以扫描并连接 IZ18。';
    }
    if (this.containsAny(text, ['健康档案', '档案中心', '我的档案', '档案'])) {
      this.page = 'records';
      return '已打开健康档案。';
    }
    if (this.containsAny(text, ['问诊记录', '咨询记录', '我的问诊'])) {
      this.page = 'coachConsultations';
      return '已打开问诊 / 咨询记录。';
    }
    if (this.containsAny(text, ['问询', '问诊', '聊天', '咨询', '对话'])) {
      this.page = 'chat';
      return '';
    }
    if (this.containsAny(text, ['家庭空间', '家庭', '家人', '邀请家人'])) {
      this.page = 'family';
      return '已打开家庭空间。';
    }
    if (this.containsAny(text, ['舌诊', '舌象', '拍舌头'])) {
      this.openTongue();
      return '已打开舌诊。';
    }
    if (this.containsAny(text, ['健康目标', '目标', '任务', '提醒'])) {
      this.page = 'goals';
      return '已打开健康目标与任务。';
    }
    if (this.containsAny(text, ['记录中心', '健康记录', '记录'])) {
      this.page = 'records';
      return '已打开健康档案。';
    }
    if (this.containsAny(text, ['会员', '订阅'])) {
      this.page = 'membership';
      return '已打开会员与家庭名额。';
    }
    if (this.containsAny(text, ['设备能力', '支持哪些设备', '设备与数据', '设备'])) {
      this.page = 'ring';
      return '已打开设备与数据页。';
    }
    if (this.containsAny(text, ['检查更新', '更新版本', '升级'])) {
      this.openUpdates();
      return '正在检查更新。';
    }
    if (this.containsAny(text, ['我的', '个人中心', '设置'])) {
      this.page = 'me';
      return '已打开我的页面。';
    }
    if (this.containsAny(text, ['首页', '今日', '回到首页'])) {
      this.page = 'home';
      return '已回到首页。';
    }
    return null;
  }

  // ===================== 戒指数据上报（对齐 Android RingSyncManager / RingAutoSync） =====================

  private nowClock(): string {
    const now = new Date();
    return `${this.pad2(now.getHours())}:${this.pad2(now.getMinutes())}`;
  }

  private async syncRingData(manual: boolean): Promise<void> {
    if (this.ringSyncing) return;
    if (this.memberId.length === 0) {
      this.memberId = await this.resolveMemberId();
    }
    if (this.memberId.length === 0) {
      this.ringSyncStatus = this.textOf($r('app.string.h2_no_member'));
      return;
    }
    this.ringConnected = RingSdk.isConnected();
    if (!this.ringConnected) {
      this.ringSyncStatus = this.textOf($r('app.string.h2_sync_no_ring'));
      if (manual) promptAction.showToast({ message: this.ringSyncStatus });
      return;
    }
    this.ringSyncing = true;
    console.info(`[RingSyncUI] start manual=${manual} member=${this.memberId} mac=${RingSdk.currentMac()}`);
    this.ringSyncStatus = this.textOf($r('app.string.h2_reading_ring_data'));
    try {
      const snapshot: RingSyncSnapshot | null = await RingSdk.readSyncSnapshot();
      if (!snapshot) {
        this.ringSyncStatus = this.textOf($r('app.string.h2_no_ring_data'));
        return;
      }
      this.ringSyncStatus = this.textOf($r('app.string.h2_uploading_health'));
      const mac = RingSdk.currentMac();
      const result: RingSyncResult =
        await RingSync.upload(this.context(), this.api, this.memberId, mac, snapshot, RingSdk.currentName());
      this.ringSyncStatus = this.ringSyncMessage(result);
      console.info(`[RingSyncUI] result ok=${result.ok} code=${result.code} inserted=${result.inserted} msg=${result.message}`);
      if (result.ok || result.inserted > 0) {
        this.ringSyncAt = this.tpl($r('app.string.tpl_msg_109'), [`${this.nowClock()}`]);
        // 1.2.15：设备数据已更新——失效本地缓存并强制刷新首页/健康状态/档案
        await this.refreshAfterDeviceDataChanged();
        await this.checkAnomaliesAndNotify();
      }
      if (manual) promptAction.showToast({ message: this.ringSyncStatus });
    } catch (e) {
      this.ringSyncStatus = this.textOf($r('app.string.h2_sync_failed_prefix')) + ' ' + e;
      if (manual) promptAction.showToast({ message: this.ringSyncStatus });
    } finally {
      this.ringSyncing = false;
    }
  }

  private ringSyncLabel(): string {
    if (this.ringSyncAt.length > 0) return this.ringSyncAt;
    if (this.ringSyncStatus.length > 0) return '';
    return this.ringConnected ? this.textOf($r('app.string.lk_empty')) :
      this.textOf($r('app.string.h2_ring_status_offline'));
  }

  // ===================== 静息血压实测（BloodPressureService） =====================

  private async startBpMeasure(): Promise<void> {
    if (this.bpMeasuring) return;
    this.ringConnected = RingSdk.isConnected();
    this.bpResult = '';
    this.bpProgress = 0;
    this.bpReading = '';
    if (!this.ringConnected) {
      this.bpResult = this.textOf($r('app.string.h2_no_ring_measure'));
      return;
    }
    if (!RingSdk.supportsBloodPressure()) {
      this.bpResult = this.textOf($r('app.string.h2_bp_no_capability'));
      return;
    }
    this.bpMeasuring = true;
    const started = await RingSdk.startBpMeasurement((result: BloodPressureResult) => {
      this.handleBpPush(result);
    });
    if (!started) {
      this.bpMeasuring = false;
      this.bpResult = this.textOf($r('app.string.h2_bp_start_failed'));
    }
  }

  private handleBpPush(result: BloodPressureResult): void {
    const data = result.data;
    if (!data) {
      this.bpMeasuring = false;
      this.bpResult = this.textOf($r('app.string.h2_measure_failed_prefix')) + ' ' +
        (result.errorMessage ?? this.textOf($r('app.string.h2_unknown_reason')));
      return;
    }
    this.bpProgress = data.progress;
    if (data.systolic > 0 && data.diastolic > 0) {
      this.bpReading = `${data.systolic}/${data.diastolic}`;
    }
    if (data.systolic >= 60 && data.systolic <= 260 && data.diastolic >= 30 &&
      data.diastolic <= 160 && data.systolic > data.diastolic) {
      this.bpResult = `${data.systolic}/${data.diastolic} mmHg`;
      this.bpMeasuring = false;
      this.bpProgress = 100;
      RingSdk.stopBpPush();
      this.uploadManualBp(data.systolic, data.diastolic);
    }
  }

  private async uploadManualBp(systolic: number, diastolic: number): Promise<void> {
    const metric: RingIngestMetric = {
      metric_type: 'blood_pressure',
      systolic: systolic,
      diastolic: diastolic,
      value_text: `${systolic}/${diastolic}`,
      unit: 'mmHg',
      start_at: new Date().toISOString(),
      source: 'bp_detect'
    };
    const result: RingSyncResult = await RingSync.uploadManual(this.context(), this.api,
      this.memberId, RingSdk.currentMac(), [metric]);
    if (result.ok) {
      promptAction.showToast({ message: $r('app.string.h2_bp_saved') });
      await this.refreshAfterDeviceDataChanged();
    } else {
      promptAction.showToast({ message: this.textOf($r('app.string.h2_upload_failed_prefix')) +
        ' ' + result.message });
    }
  }

  private async stopBpMeasure(): Promise<void> {
    await RingSdk.stopBpMeasurement();
    this.bpMeasuring = false;
  }

  // ===================== 体温实测（BodyTemperatureService；IZ18 能力位不支持时提示） =====================

  private async startTempMeasure(): Promise<void> {
    if (this.tempMeasuring) return;
    this.ringConnected = RingSdk.isConnected();
    this.tempResult = '';
    this.tempProgress = 0;
    this.tempReading = '';
    if (!this.ringConnected) {
      this.tempResult = this.textOf($r('app.string.h2_no_ring_measure'));
      return;
    }
    if (!RingSdk.supportsTemperature()) {
      this.tempResult = this.textOf($r('app.string.h2_temp_no_capability'));
      return;
    }
    this.tempMeasuring = true;
    const started = await RingSdk.startTempMeasurement((data: BodyTempMeasurement) => {
      this.handleTempPush(data);
    });
    if (!started) {
      this.tempMeasuring = false;
      this.tempResult = this.textOf($r('app.string.h2_temp_start_failed'));
    }
  }

  private handleTempPush(data: BodyTempMeasurement): void {
    this.tempProgress = data.progress;
    const value = data.bodyTemp > 30 && data.bodyTemp < 45 ? data.bodyTemp : data.surfaceTemp;
    if (value > 30 && value < 45) {
      this.tempReading = `${value.toFixed(1)} ℃`;
    }
    if ((data.progress >= 100 || data.ack === 1) && value > 30 && value < 45) {
      this.tempResult = `${value.toFixed(1)} ℃` +
        this.textOf($r('app.string.h2_temp_result_suffix'));
      this.tempMeasuring = false;
      RingSdk.stopTempPush();
      this.uploadManualTemp(value);
    }
  }

  private async uploadManualTemp(value: number): Promise<void> {
    const metric: RingIngestMetric = {
      metric_type: 'temperature',
      value: Math.round(value * 10) / 10,
      unit: '°C',
      start_at: new Date().toISOString(),
      source: 'temp_detect'
    };
    const result: RingSyncResult = await RingSync.uploadManual(this.context(), this.api,
      this.memberId, RingSdk.currentMac(), [metric]);
    if (result.ok) {
      promptAction.showToast({ message: $r('app.string.h2_temp_saved') });
      await this.refreshAfterDeviceDataChanged();
    } else {
      promptAction.showToast({ message: this.textOf($r('app.string.h2_upload_failed_prefix')) +
        ' ' + result.message });
    }
  }

  private async stopTempMeasure(): Promise<void> {
    await RingSdk.stopTempMeasurement();
    this.tempMeasuring = false;
  }

  // ===================== 异常通知（NotificationKit） =====================

  private wearableAnomalies(): HealthRiskRow[] {
    const known: string[] = ['heart_rate', 'spo2', 'temperature', 'sleep', 'hrv',
      'blood_pressure', 'stress'];
    const rows: HealthRiskRow[] = [];
    for (const row of this.healthRiskRows()) {
      if (known.includes(row.metric)) {
        rows.push(row);
      }
    }
    return rows;
  }

  private async checkAnomaliesAndNotify(): Promise<void> {
    try {
      this.notifyEnabled = await Notify.isEnabled();
      if (!this.notifyEnabled) return;
      const rows = this.wearableAnomalies();
      if (rows.length === 0) return;
      let signature = '';
      let text = '';
      for (const row of rows) {
        signature += `${row.label}:${row.value}:${row.level};`;
        text += `${row.label} ${row.value}（${row.level}）；`;
      }
      const store = await preferences.getPreferences(this.context(), 'lingdong_notify');
      const last = await store.get('last_sig', '') as string;
      if (last === signature) return;
      const sent = await Notify.publishAlert('健康异常提醒', text, 'healthStatus');
      if (sent) {
        await store.put('last_sig', signature);
        await store.flush();
      }
    } catch (e) {
      // 通知失败不影响主流程
    }
  }

  private async requestNotificationPermission(): Promise<void> {
    const granted = await Notify.requestPermission(this.context());
    this.notifyEnabled = granted;
    this.monitorStatus = granted ? this.textOf($r('app.string.h2_notify_on')) :
      this.textOf($r('app.string.h2_notify_off'));
    promptAction.showToast({ message: this.monitorStatus });
  }

  // ===================== 后台监测（continuousTask best-effort） =====================

  private async runMonitorTick(): Promise<void> {
    await this.loadHomeSummary();
    await this.checkAnomaliesAndNotify();
    await this.checkInviteRequestsAndNotify();
    await this.checkMyInviteStatusAndNotify();
  }

  private startMonitorLoop(): void {
    this.stopMonitorLoop();
    this.monitorTimer = setInterval(() => {
      this.runMonitorTick();
    }, 5 * 60 * 1000);
  }

  private stopMonitorLoop(): void {
    if (this.monitorTimer >= 0) {
      clearInterval(this.monitorTimer);
      this.monitorTimer = -1;
    }
  }

  private async toggleBackgroundMonitor(): Promise<void> {
    if (this.bgRunning) {
      try {
        await backgroundTaskManager.stopBackgroundRunning(this.context());
      } catch (e) {
        // ignore
      }
      this.bgRunning = false;
      this.stopMonitorLoop();
      this.monitorStatus = this.textOf($r('app.string.h2_bg_off'));
      return;
    }
    try {
      const info: wantAgent.WantAgentInfo = {
        wants: [{ bundleName: 'com.lingdong.kangyang.voice', abilityName: 'EntryAbility' }],
        actionType: wantAgent.OperationType.START_ABILITY,
        requestCode: 300,
        actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
      };
      const agent = await wantAgent.getWantAgent(info);
      await backgroundTaskManager.startBackgroundRunning(this.context(),
        backgroundTaskManager.BackgroundMode.DATA_TRANSFER, agent);
      this.bgRunning = true;
      this.monitorStatus = this.textOf($r('app.string.h2_bg_on'));
      this.startMonitorLoop();
    } catch (e) {
      this.bgRunning = false;
      this.monitorStatus = this.textOf($r('app.string.h2_bg_failed_prefix')) + ' ' + e +
        this.textOf($r('app.string.h2_bg_failed_suffix'));
    }
  }

  // ===================== 指标周/月聚合（对齐 Android MetricDetailActivity days=7/30） =====================

  private async loadMetricChart(type: string, days: number): Promise<void> {
    this.chartDays = days;
    this.chartLoading = true;
    this.chartRows = [];
    this.chartStats = '';
    this.chartDelta = '';
    this.chartDaily = [];
    if (this.memberId.length === 0) {
      this.chartLoading = false;
      return;
    }
    try {
      const items = await this.api.wearablesMetrics(this.memberId, days, 500);
      const labels: string[] = [];
      const sums: number[] = [];
      const counts: number[] = [];
      const bpSysSums: number[] = [];
      const bpSysCounts: number[] = [];
      const bpDiaSums: number[] = [];
      const bpDiaCounts: number[] = [];
      for (const item of items) {
        if ((item.metric_type ?? '') !== type) continue;
        let value = item.value ?? 0;
        if (value <= 0) {
          const text = (item.value_text ?? '').trim();
          const matched = text.match(/[0-9]+(\.[0-9]+)?/);
          if (matched !== null) {
            const parsed = Number(matched[0]);
            if (Number.isFinite(parsed)) value = parsed;
          }
        }
        if (value <= 0) continue;
        const raw = item.measured_at ?? item.start_at ?? '';
        if (raw.length === 0) continue;
        const date = new Date(raw);
        if (Number.isNaN(date.getTime())) continue;
        const label = `${this.pad2(date.getMonth() + 1)}-${this.pad2(date.getDate())}`;
        const index = labels.indexOf(label);
        if (index < 0) {
          labels.push(label);
          sums.push(value);
          counts.push(1);
          bpSysSums.push(0);
          bpSysCounts.push(0);
          bpDiaSums.push(0);
          bpDiaCounts.push(0);
        } else {
          sums[index] += value;
          counts[index] += 1;
        }
        if (type === 'blood_pressure') {
          const parts = (item.value_text ?? '').trim().split('/');
          const sys = item.systolic ?? Number(parts[0] ?? 0);
          const dia = item.diastolic ?? Number(parts[1] ?? 0);
          if (sys > 0 && dia > 0) {
            const pos = labels.indexOf(label);
            if (pos >= 0) {
              bpSysSums[pos] += sys;
              bpSysCounts[pos] += 1;
              bpDiaSums[pos] += dia;
              bpDiaCounts[pos] += 1;
            }
          }
        }
      }
      // 周/月趋势兜底：原始点不足 2 个时改用后端日聚合，保证有数据的日期能画出来。
      if (days > 1 && labels.length < 2) {
        try {
          const daily = await this.api.wearablesDaily(this.memberId, type, days);
          if (daily.length > 0) {
            labels.length = 0;
            sums.length = 0;
            counts.length = 0;
            for (const point of daily) {
              const value = point.value ?? 0;
              if (value <= 0) continue;
              const dateText = (point.date ?? '').trim();
              if (dateText.length < 10) continue;
              labels.push(`${dateText.substring(5, 7)}-${dateText.substring(8, 10)}`);
              sums.push(value);
              counts.push(1);
            }
          }
        } catch (e) {
          // 日聚合失败时保留原始点
        }
      }
      const cumulative = type === 'steps' || type === 'active_energy' ||
        type === 'distance';
      const daily: number[] = [];
      for (let i = 0; i < labels.length; i++) {
        daily.push(cumulative ? sums[i] : sums[i] / counts[i]);
      }
      const decimals = type === 'distance' ? 2 : type === 'steps' ? 0 : 1;
      let max = 0;
      let min = 0;
      let maxIndex = 0;
      let minIndex = 0;
      let total = 0;
      for (let i = 0; i < daily.length; i++) {
        if (i === 0 || daily[i] > max) {
          max = daily[i];
          maxIndex = i;
        }
        if (i === 0 || daily[i] < min) {
          min = daily[i];
          minIndex = i;
        }
        total += daily[i];
      }
      const rows: ChartDayRow[] = [];
      for (let i = 0; i < labels.length; i++) {
        const percent = max > 0 ? Math.max(2, Math.round(daily[i] / max * 100)) : 2;
        rows.push({ label: labels[i], valueText: this.fixed(daily[i], decimals), percent: percent });
      }
      this.chartRows = rows;
      this.chartDaily = daily;
      this.chartSys = labels.map((_: string, i: number) =>
        bpSysCounts[i] > 0 ? bpSysSums[i] / bpSysCounts[i] : 0);
      this.chartDia = labels.map((_: string, i: number) =>
        bpDiaCounts[i] > 0 ? bpDiaSums[i] / bpDiaCounts[i] : 0);
      this.drawMetricChart();
      this.chartDelta = '';
      if (daily.length >= 2) {
        const diff = daily[daily.length - 1] - daily[daily.length - 2];
        this.chartDelta = Math.abs(diff) < 0.05 ? this.textOf($r('app.string.h2_flat')) :
          `${diff > 0 ? '+' : ''}${this.fixed(diff, decimals)}`;
      }
      if (rows.length === 0) {
        this.chartStats = this.textOf($r('app.string.h2_chart_empty'));
      } else {
        this.chartStats = this.textOf($r('app.string.h2_chart_avg')) + ' ' +
          this.fixed(total / daily.length, decimals) +
          ' · ' + this.textOf($r('app.string.h2_chart_max')) + ' ' +
          this.fixed(max, decimals) + ' (' + labels[maxIndex] + ')' +
          ' · ' + this.textOf($r('app.string.h2_chart_min')) + ' ' +
          this.fixed(min, decimals) + ' (' + labels[minIndex] + ')' +
          ' · ' + this.textOf($r('app.string.h2_data_days')) + ' ' + `${rows.length}`;
      }
    } catch (e) {
      this.chartStats = `${e}`;
    } finally {
      this.chartLoading = false;
    }
  }

  /** 详情折线图（对齐 Android MetricChartView / iOS MetricLineChart）；血压双线。 */
  private drawMetricChart(): void {
    const ctx = this.chartCtx;
    const width = ctx.width;
    const height = ctx.height;
    if (width <= 0 || height <= 0) return;
    ctx.clearRect(0, 0, width, height);
    const isBp = this.extraMetricType === 'blood_pressure' &&
      this.chartSys.length > 0 && this.chartDia.length > 0;
    const primary = isBp ? this.chartSys : this.chartDaily;
    const secondary = isBp ? this.chartDia : [];
    if (primary.length === 0) return;
    const all = primary.concat(secondary);
    let min = all[0];
    let max = all[0];
    for (const value of all) {
      if (value < min) min = value;
      if (value > max) max = value;
    }
    const span = Math.max(max - min, 0.0001);
    ctx.strokeStyle = '#E9E7F5';
    ctx.lineWidth = 1;
    for (let i = 0; i <= 3; i++) {
      const y = height * i / 3;
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(width, y);
      ctx.stroke();
    }
    this.strokeMetricSeries(ctx, primary, COLOR_PURPLE, min, span, width, height);
    if (secondary.length > 0) {
      this.strokeMetricSeries(ctx, secondary, '#2E6B57', min, span, width, height);
    }
  }

  private strokeMetricSeries(ctx: CanvasRenderingContext2D, values: number[], color: string,
    min: number, span: number, width: number, height: number): void {
    if (values.length === 0) return;
    ctx.strokeStyle = color;
    ctx.lineWidth = 2;
    ctx.beginPath();
    for (let i = 0; i < values.length; i++) {
      const x = values.length <= 1 ? width / 2 : width * i / (values.length - 1);
      const y = height - ((values[i] - min) / span) * (height * 0.8) - height * 0.1;
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.stroke();
    ctx.fillStyle = color;
    for (let i = 0; i < values.length; i++) {
      const x = values.length <= 1 ? width / 2 : width * i / (values.length - 1);
      const y = height - ((values[i] - min) / span) * (height * 0.8) - height * 0.1;
      ctx.beginPath();
      ctx.arc(x, y, 2.5, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  // ===================== 血压个人校准（对齐 Android BpCalibrationStore 最小闭环） =====================

  private async loadBpCalibration(): Promise<void> {
    this.bpCalib = await BpCalibration.load(this.context());
    if (this.bpCalib !== null) {
      this.calibRefSys = `${this.bpCalib.refSys}`;
      this.calibRefDia = `${this.bpCalib.refDia}`;
    }
  }

  private rawBpParts(): number[] {
    const text = this.bpText();
    const parts = text.split('/');
    if (parts.length !== 2) return [0, 0];
    return [Number(parts[0]), Number(parts[1])];
  }

  private calibratedBpText(): string {
    const parts = this.rawBpParts();
    if (parts[0] <= 0) return '--';
    const estimate = BpCalibration.apply(parts[0], parts[1], this.bpCalib);
    return estimate.text;
  }

  private async applyBpCalibration(): Promise<void> {
    const parts = this.rawBpParts();
    if (parts[0] <= 0) {
      promptAction.showToast({ message: $r('app.string.h2_bp_calib_no_raw') });
      return;
    }
    const refSys = Number(this.calibRefSys);
    const refDia = Number(this.calibRefDia);
    if (Number.isNaN(refSys) || Number.isNaN(refDia) || refSys < 60 || refSys > 260 ||
      refDia < 30 || refDia > 160 || refSys <= refDia) {
      promptAction.showToast({ message: $r('app.string.h2_bp_calib_invalid') });
      return;
    }
    const data: BpCalibrationData = {
      sysOffset: refSys - parts[0],
      diaOffset: refDia - parts[1],
      refSys: refSys,
      refDia: refDia,
      ringSys: parts[0],
      ringDia: parts[1],
      samples: (this.bpCalib === null ? 0 : this.bpCalib.samples) + 1,
      at: Date.now()
    };
    this.calibSaving = true;
    const saved = await BpCalibration.save(this.context(), data);
    this.calibSaving = false;
    if (saved) {
      this.bpCalib = data;
      promptAction.showToast({ message: $r('app.string.h2_bp_calib_saved') });
      await this.loadHomeSummary();
    }
  }

  private async clearBpCalibration(): Promise<void> {
    await BpCalibration.clear(this.context());
    this.bpCalib = null;
    this.calibRefSys = '';
    this.calibRefDia = '';
    promptAction.showToast({ message: $r('app.string.h2_bp_calib_cleared') });
    await this.loadHomeSummary();
  }

  private ringSyncMessage(result: RingSyncResult): string {
    if (result.code === 'no_member') return this.textOf($r('app.string.h2_no_member'));
    if (result.code === 'no_new') return this.textOf($r('app.string.h2_no_new_metrics'));
    if (result.code === 'no_data') return this.textOf($r('app.string.h2_no_ring_data'));
    if (result.code === 'no_ring') return this.textOf($r('app.string.h2_sync_no_ring'));
    if (result.code === 'ok') {
      return this.textOf($r('app.string.h2_upload_ok_prefix')) + ` ${result.inserted}`;
    }
    if (result.code === 'rejected') {
      return this.textOf($r('app.string.h2_upload_rejected_prefix')) + ` ${result.invalid}`;
    }
    return this.textOf($r('app.string.h2_upload_failed_prefix')) + ' ' + result.message;
  }

  // ===================== 指标 AI 追问（对齐 Android MetricDetailActivity openAiChat） =====================

  private async openMetricAi(type: string, label: string): Promise<void> {
    let latest = '';
    for (const cell of this.homeMetricCells()) {
      if (cell.type === type) {
        latest = `${cell.value}${cell.unit.length > 0 && cell.value !== '--' ? ' ' + cell.unit : ''}`;
        break;
      }
    }
    let prompt = `请基于我的健康档案深度解读「${label}」指标：最新值 ${latest.length > 0 ? latest : '暂无'}（近 30 天可穿戴数据）。` +
      '请给出：1) 这个数值说明什么；2) 与我的档案/慢病风险的关联；3) 3 条可执行建议；并提示需要就医的信号。';
    if (type === 'blood_pressure' && this.bpCalib !== null) {
      prompt += `个人校准：收缩压偏移 ${this.bpCalib.sysOffset} mmHg、舒张压偏移 ` +
        `${this.bpCalib.diaOffset} mmHg；校准后估算 ${this.calibratedBpText()}。`;
    }
    this.input = prompt;
    this.page = 'chat';
    await this.sendChat();
  }

  // ===================== 家庭邀请闭环（1.2.3） =====================

  /** 消费通知/深链待跳转目标（App 前台 onNewWant 也会立刻触发）。 */
  private consumePendingNav(): void {
    if (this.loading) return;
    if (PendingNav.reminderAction.length > 0) {
      const action = PendingNav.reminderAction;
      const reminderId = PendingNav.reminderId;
      const checkinType = PendingNav.checkinType;
      PendingNav.reminderAction = '';
      PendingNav.reminderId = '';
      PendingNav.checkinType = '';
      this.handleReminderAction(action, reminderId, checkinType);
      return;
    }
    if (PendingNav.inviteCode.length > 0) {
      const code = PendingNav.inviteCode;
      PendingNav.inviteCode = '';
      this.openInviteJoin(code);
      return;
    }
    if (PendingNav.page.length > 0) {
      const target = PendingNav.page;
      PendingNav.page = '';
      if (target === 'healthStatus') {
        this.openHealthStatus(false);
      } else if (target === 'ecg') {
        this.openEcg();
      } else if (target === 'inviteReview') {
        this.openInviteReview();
      } else if (target === 'dailyCare') {
        this.openDailyCare();
      } else if (target === 'guidance') {
        this.openDailyGuidance();
      } else if (target === 'referral') {
        this.openReferral();
      } else if (target === 'morningSettings') {
        this.page = 'morningSettings';
      } else if (target === 'familyAlerts') {
        this.openFamilyAlerts();
      } else if (target === 'elderLocation') {
        this.openElderLocation();
      } else if (target === 'realtimeVoice') {
        // 后台唤醒：拉起 Ability 后直接进入实时语音，不再只切换空页面。
        this.startRealtimeVoice();
      } else if (target === 'archive') {
        this.openHealthArchive();
      } else if (target === 'monitor') {
        this.page = 'monitor';
      } else {
        // 未知通知目标：回预警列表，禁止进入空白页
        this.openFamilyAlerts();
      }
    }
  }

  // ===================== 通用 last-known 缓存（1.2.14） =====================

  /** 保存最近一次成功响应（preferences 持久化 + 时间戳），用于"打开先展示历史记录"。 */
  private async saveLastKnown(key: string, data: string): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'last_known_cache');
      const payload: LastKnownPayload = { data: data, at: Date.now() };
      await store.put(key, JSON.stringify(payload));
      await store.flush();
    } catch (e) {
      // 缓存失败不影响主流程
    }
  }

  private async readLastKnown(key: string): Promise<LastKnownResult> {
    const empty: LastKnownResult = { data: '', at: 0 };
    try {
      const store = await preferences.getPreferences(this.context(), 'last_known_cache');
      const raw = await store.get(key, '') as string;
      if (raw.length === 0) return empty;
      const payload = JSON.parse(raw) as LastKnownPayload;
      const result: LastKnownResult = { data: payload.data ?? '', at: payload.at ?? 0 };
      return result;
    } catch (e) {
      return empty;
    }
  }

  /** last-known 时间标签：「最近记录 · 今天 HH:mm / 昨天 HH:mm / MM-dd HH:mm」。 */
  private lastKnownLabel(at: number): string {
    if (at <= 0) return '';
    return this.tpl($r('app.string.wl_recent_record'),
      [this.formatMetricTime(new Date(at).toISOString())]);
  }

  private async loadHomeCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    if (this.homeSummary.types !== undefined || this.homeMetricsItems.length > 0) return;
    const cached = await this.readLastKnown(`home_${this.memberId}`);
    if (cached.data.length === 0) return;
    try {
      const payload = JSON.parse(cached.data) as HomeCachePayload;
      if (payload.summary !== undefined) this.homeSummary = payload.summary;
      if (payload.metrics !== undefined) this.homeMetricsItems = payload.metrics;
      if (this.homeUpdatedLabel.length === 0) this.homeUpdatedLabel = this.lastKnownLabel(cached.at);
    } catch (e) {
      // 旧缓存损坏忽略
    }
  }

  private async saveHomeCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    const payload: HomeCachePayload = { summary: this.homeSummary, metrics: this.homeMetricsItems };
    await this.saveLastKnown(`home_${this.memberId}`, JSON.stringify(payload));
  }

  private async loadHealthCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    if (this.healthOverview.score !== undefined) return;
    const cached = await this.readLastKnown(`health_${this.memberId}`);
    if (cached.data.length === 0) return;
    try {
      const payload = JSON.parse(cached.data) as HealthCachePayload;
      if (payload.overview !== undefined) this.healthOverview = payload.overview;
      if (payload.ai !== undefined) this.healthAi = payload.ai;
      if (this.healthUpdatedLabel.length === 0) this.healthUpdatedLabel = this.lastKnownLabel(cached.at);
    } catch (e) {
      // ignore
    }
  }

  private async saveHealthCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    const payload: HealthCachePayload = { overview: this.healthOverview, ai: this.healthAi };
    await this.saveLastKnown(`health_${this.memberId}`, JSON.stringify(payload));
  }

  private async loadArchiveCache(period: string): Promise<void> {
    if (this.memberId.length === 0) return;
    const cached = await this.readLastKnown(`archive_${this.memberId}_${period}`);
    if (cached.data.length === 0) return;
    try {
      this.archive = JSON.parse(cached.data) as MemberArchive;
      this.archiveUpdatedLabel = this.lastKnownLabel(cached.at);
    } catch (e) {
      // ignore
    }
  }

  private async saveArchiveCache(period: string): Promise<void> {
    if (this.memberId.length === 0) return;
    await this.saveLastKnown(`archive_${this.memberId}_${period}`, JSON.stringify(this.archive));
  }

  private async loadCheckupsCache(): Promise<void> {
    if (this.memberId.length === 0 || this.checkups.length > 0) return;
    const cached = await this.readLastKnown(`checkups_${this.memberId}`);
    if (cached.data.length === 0) return;
    try {
      this.checkups = JSON.parse(cached.data) as Checkup[];
      this.checkupsUpdatedLabel = this.lastKnownLabel(cached.at);
    } catch (e) {
      // ignore
    }
  }

  private async saveCheckupsCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    await this.saveLastKnown(`checkups_${this.memberId}`, JSON.stringify(this.checkups));
    this.checkupsUpdatedLabel = this.lastKnownLabel(Date.now());
  }

  private async loadDocumentsCache(): Promise<void> {
    if (this.memberId.length === 0 || this.documents.length > 0) return;
    const cached = await this.readLastKnown(`documents_${this.memberId}`);
    if (cached.data.length === 0) return;
    try {
      this.documents = JSON.parse(cached.data) as HealthDocument[];
      this.documentsUpdatedLabel = this.lastKnownLabel(cached.at);
    } catch (e) {
      // ignore
    }
  }

  private async saveDocumentsCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    await this.saveLastKnown(`documents_${this.memberId}`, JSON.stringify(this.documents));
    this.documentsUpdatedLabel = this.lastKnownLabel(Date.now());
  }

  private async loadDevicesCache(): Promise<void> {
    if (this.memberId.length === 0 || this.devices.length > 0) return;
    const cached = await this.readLastKnown(`devices_${this.memberId}`);
    if (cached.data.length === 0) return;
    try {
      this.devices = JSON.parse(cached.data) as DeviceInfo[];
      this.devicesUpdatedLabel = this.lastKnownLabel(cached.at);
    } catch (e) {
      // ignore
    }
  }

  private async saveDevicesCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    await this.saveLastKnown(`devices_${this.memberId}`, JSON.stringify(this.devices));
    this.devicesUpdatedLabel = this.lastKnownLabel(Date.now());
  }

  private async loadTongueCache(): Promise<void> {
    if (this.memberId.length === 0 || this.tongueHistory.length > 0) return;
    const cached = await this.readLastKnown(`tongue_${this.memberId}`);
    if (cached.data.length === 0) return;
    try {
      const payload = JSON.parse(cached.data) as TongueCachePayload;
      if ((payload.items ?? []).length > 0) {
        this.tongueHistory = payload.items ?? [];
        this.tongueTotal = payload.total ?? this.tongueHistory.length;
        this.tongueUpdatedLabel = this.lastKnownLabel(cached.at);
      }
    } catch (e) {
      // ignore
    }
  }

  private async saveTongueCache(): Promise<void> {
    if (this.memberId.length === 0) return;
    const payload: TongueCachePayload = { items: this.tongueHistory, total: this.tongueTotal };
    await this.saveLastKnown(`tongue_${this.memberId}`, JSON.stringify(payload));
    this.tongueUpdatedLabel = this.lastKnownLabel(Date.now());
  }

  // ===================== 评分新口径 / 最近记录兜底 / 舌象本地时间（1.2.12） =====================

  /** 后端裸时间按 UTC 解析（与 Android WearableFreshness 一致），返回本地 Date；无效返回 null。 */
  private parseBackendTime(raw: string): Date | null {
    const value = raw.trim();
    if (value.length === 0) return null;
    let iso = value.indexOf(' ') >= 0 ? value.replace(' ', 'T') : value;
    const hasZone = iso.endsWith('Z') || iso.indexOf('+') >= 0 || iso.lastIndexOf('-') > 9;
    if (!hasZone) {
      iso = iso.length <= 10 ? `${iso}T00:00:00Z` : `${iso}Z`;
    }
    const date = new Date(iso);
    return Number.isNaN(date.getTime()) ? null : date;
  }

  private localDayKey(date: Date): string {
    return `${date.getFullYear()}-${this.pad2(date.getMonth() + 1)}-${this.pad2(date.getDate())}`;
  }

  /** 后端中文 score_label → 当前语言；未知标签原样返回，不臆造等级。 */
  private localizedScoreLabel(raw: string): string {
    const label = raw.trim();
    if (label === '高风险优先处理') return this.textOf($r('app.string.sc_label_high_risk'));
    if (label === '数据不足，待完善') return this.textOf($r('app.string.sc_label_insufficient'));
    if (label === '今日数据未完整') return this.textOf($r('app.string.sc_label_partial_day'));
    if (label === '需关注') return this.textOf($r('app.string.sc_label_attention'));
    if (label === '优秀') return this.textOf($r('app.string.sc_label_excellent'));
    if (label === '良好') return this.textOf($r('app.string.sc_label_good'));
    if (label === '风险较高') return this.textOf($r('app.string.sc_label_risk_high'));
    return label;
  }

  /** 风险等级实心底色（高风险深红 / 中风险橙 / 低风险灰绿 / 未知灰）。 */
  private riskLevelColor(level: string): string {
    if (level === 'high') return COLOR_RISK_HIGH;
    if (level === 'medium') return COLOR_RISK_MEDIUM;
    if (level === 'low') return COLOR_RISK_LOW;
    return COLOR_RISK_UNKNOWN;
  }

  private toneTextColor(tone: string): string {
    if (tone === 'danger') return COLOR_RISK_HIGH;
    if (tone === 'warn') return COLOR_HERMES;
    if (tone === 'muted') return COLOR_MUTED;
    if (tone === 'good') return COLOR_GREEN;
    return COLOR_INK;
  }

  /** 无后端 tone 时按 risk_cap/充分性/分数保守推导。 */
  private deriveTone(score: number, riskCap: ScoreRiskCap | null | undefined, insufficient: boolean,
    partialDay: boolean): string {
    if (riskCap != null && (riskCap.level ?? '') === 'high') return 'danger';
    if (insufficient) return 'muted';
    if (riskCap != null && (riskCap.level ?? '') === 'medium') return 'warn';
    if (partialDay) return 'warn';
    if (score >= 80) return 'good';
    if (score >= 60) return 'warn';
    return 'danger';
  }

  private healthTone(): string {
    const tone = (this.healthOverview.tone ?? '').trim();
    if (tone.length > 0) return tone;
    return this.deriveTone(this.healthOverview.score ?? 0, this.healthOverview.risk_cap,
      this.healthOverview.score_insufficient === true,
      this.healthOverview.data_adequacy?.partial_day === true);
  }

  private healthScoreLabel(): string {
    const raw = (this.healthOverview.score_label ?? '').length > 0 ?
      (this.healthOverview.score_label ?? '') : (this.healthOverview.label ?? '');
    return this.localizedScoreLabel(raw);
  }

  private healthScoreNote(): string {
    return this.healthOverview.score_delta_note ?? '';
  }

  private healthRiskCapLabel(): string {
    const cap = this.healthOverview.risk_cap;
    if (cap === undefined) return '';
    const label = this.localizedScoreLabel(cap.label ?? '');
    return label.length > 0 ? label : this.textOf($r('app.string.sc_label_attention'));
  }

  private healthRiskCapLevel(): string {
    return this.healthOverview.risk_cap?.level ?? 'medium';
  }

  private healthRiskCapReason(): string {
    return this.healthOverview.risk_cap?.reason ?? '';
  }

  private healthEvidenceLines(): string[] {
    const lines: string[] = [];
    const cap = this.healthOverview.risk_cap;
    const evidence: ScoreRiskEvidence[] = cap?.evidence ?? this.healthOverview.risk_evidence ?? [];
    for (const item of evidence) {
      const title = (item.title ?? '').trim();
      const dateText = (item.date ?? '').substring(0, 10);
      if (title.length === 0 && dateText.length === 0) continue;
      lines.push(title.length > 0 && dateText.length > 0 ? `${title} · ${dateText}` :
        (title.length > 0 ? title : dateText));
      if (lines.length >= 3) break;
    }
    return lines;
  }

  private healthAdequacyHint(): string {
    const adequacy = this.healthOverview.data_adequacy;
    if (adequacy === undefined) return '';
    const partial = (adequacy.partial_reason ?? '').trim();
    if (partial.length > 0) return partial;
    if (adequacy.sufficient === false) {
      const reasons = adequacy.reasons ?? [];
      if (reasons.length > 0) return reasons[0];
      return this.textOf($r('app.string.sc_label_insufficient'));
    }
    return '';
  }

  private archiveTone(): string {
    const tone = (this.archive.tone ?? '').trim();
    if (tone.length > 0) return tone;
    return this.deriveTone(this.archive.score ?? 0, this.archive.risk_cap,
      this.archive.score_insufficient === true,
      this.archive.data_adequacy?.partial_day === true);
  }

  private archiveScoreLabel(): string {
    return this.localizedScoreLabel(this.archive.score_label ?? '');
  }

  private archiveRiskCapLabel(): string {
    const cap = this.archive.risk_cap;
    if (cap === undefined) return '';
    const label = this.localizedScoreLabel(cap.label ?? '');
    return label.length > 0 ? label : this.textOf($r('app.string.sc_label_attention'));
  }

  private archiveRiskCapLevel(): string {
    return this.archive.risk_cap?.level ?? 'medium';
  }

  private archiveRiskCapReason(): string {
    return this.archive.risk_cap?.reason ?? '';
  }

  private archiveEvidenceLines(): string[] {
    const lines: string[] = [];
    const cap = this.archive.risk_cap;
    const evidence: ScoreRiskEvidence[] = cap?.evidence ?? this.archive.risk_evidence ?? [];
    for (const item of evidence) {
      const title = (item.title ?? '').trim();
      const dateText = (item.date ?? '').substring(0, 10);
      if (title.length === 0 && dateText.length === 0) continue;
      lines.push(title.length > 0 && dateText.length > 0 ? `${title} · ${dateText}` :
        (title.length > 0 ? title : dateText));
      if (lines.length >= 3) break;
    }
    return lines;
  }

  private archiveAdequacyHint(): string {
    const adequacy = this.archive.data_adequacy;
    if (adequacy === undefined) return '';
    const partial = (adequacy.partial_reason ?? '').trim();
    if (partial.length > 0) return partial;
    if (adequacy.sufficient === false) {
      const reasons = adequacy.reasons ?? [];
      if (reasons.length > 0) return reasons[0];
      return this.textOf($r('app.string.sc_label_insufficient'));
    }
    return '';
  }

  private typeTotal(type: string): number {
    const item = this.summaryType(type);
    if (item === undefined) return 0;
    return item.total ?? 0;
  }

  private recentOf(type: string): WearableMetricItem | undefined {
    const item: WearableMetricItem | undefined = this.homeRecent[type];
    return item;
  }

  private recentLabel(item: WearableMetricItem): string {
    const raw = (item.start_at ?? item.measured_at ?? '');
    const time = this.formatMetricTime(raw);
    return this.tpl($r('app.string.wl_recent_record'), [time.length > 0 ? time : '--']);
  }

  private hasRecentFallback(): boolean {
    const types: string[] = ['heart_rate', 'blood_pressure', 'spo2', 'hrv', 'temperature',
      'stress', 'sleep', 'steps', 'active_energy', 'distance'];
    for (const type of types) {
      const item: WearableMetricItem | undefined = this.homeRecent[type];
      if (item !== undefined) return true;
    }
    return false;
  }

  /** summary 缺项清单（对齐 Android HomeFragment.renderHomeMetricsWithFallback）。 */
  private missingMetricTypes(): string[] {
    const missing: string[] = [];
    if (this.typeValue('heart_rate') <= 0) missing.push('heart_rate');
    if (this.bpText().length === 0) missing.push('blood_pressure');
    if (this.typeValue('spo2') <= 0) missing.push('spo2');
    if (this.typeValue('hrv') <= 0) missing.push('hrv');
    if (this.typeValue('temperature') <= 0) missing.push('temperature');
    if (this.typeValue('stress') <= 0) missing.push('stress');
    if (this.typeValue('sleep') <= 0) missing.push('sleep');
    if (this.localDaySum(this.homeMetricsItems, 'steps', 0).length === 0 &&
      this.typeTotal('steps') <= 0) missing.push('steps');
    if (this.localDaySum(this.homeMetricsItems, 'active_energy', 0).length === 0 &&
      this.typeTotal('active_energy') <= 0) missing.push('active_energy');
    if (this.localDaySum(this.homeMetricsItems, 'distance', 2).length === 0 &&
      this.typeTotal('distance') <= 0) missing.push('distance');
    return missing;
  }

  /** 缺失指标回退 /wearables/metrics?metric_type=X&days=7&limit=1，内存缓存 5 分钟（含负结果）。 */
  private async loadMissingRecent(): Promise<void> {
    if (this.memberId.length === 0) return;
    const missing = this.missingMetricTypes();
    if (missing.length === 0) {
      this.homeRecent = {};
      return;
    }
    const next: Record<string, WearableMetricItem | undefined> = {};
    const now = Date.now();
    for (const type of missing) {
      const cached: RecentCacheEntry | undefined = this.recentCache[type];
      if (cached !== undefined && now - cached.at < 300000) {
        if (cached.item !== undefined) {
          next[type] = cached.item;
        }
        continue;
      }
      try {
        const item = await this.api.wearableLatest(this.memberId, type);
        const entry: RecentCacheEntry = { item: item, at: now };
        this.recentCache[type] = entry;
        if (item !== undefined) {
          next[type] = item;
        }
      } catch (e) {
        // 1.2.15：失败保留上一次已知最新记录，不回退更旧/不清空
        const previous: WearableMetricItem | undefined = this.homeRecent[type];
        const failed: RecentCacheEntry = { item: previous, at: now };
        this.recentCache[type] = failed;
        if (previous !== undefined) {
          next[type] = previous;
        }
      }
    }
    this.homeRecent = next;
    if (this.homeUpdatedLabel.length === 0) {
      let best = 0;
      let bestRaw = '';
      for (const type of missing) {
        const item: WearableMetricItem | undefined = next[type];
        if (item === undefined) continue;
        const raw = (item.start_at ?? item.measured_at ?? '');
        const parsed = this.parseBackendTime(raw);
        if (parsed !== null && parsed.getTime() > best) {
          best = parsed.getTime();
          bestRaw = raw;
        }
      }
      if (bestRaw.length > 0) {
        this.homeUpdatedLabel = this.tpl($r('app.string.tpl_msg_086'),
          [`${this.formatMetricTime(bestRaw)}`]);
      }
    }
  }

  // ===================== 历史健康档案（1.2.11） =====================

  private openHealthArchive(): void {
    if (this.page !== 'archive') {
      this.archiveBackPage = this.page;
    }
    this.page = 'archive';
    if (this.memberId.length === 0) {
      this.archiveError = this.textOf($r('app.string.arc_no_member'));
      return;
    }
    // 1.2.15：进入档案页强制刷新（设备同步后立即看到最新数据）
    this.loadMemberArchive(true);
    this.loadArchiveDaily();
    this.startArchiveAutoRefresh();
  }

  private async loadArchiveDaily(): Promise<void> {
    if (this.memberId.length === 0) return;
    try {
      const items = await this.api.timeline(this.memberId);
      this.archiveDailyItems = items
        .filter((item: TimelineItem) => item.event_type === 'daily_summary')
        .slice(0, 7);
    } catch (e) {
      this.archiveDailyItems = [];
    }
  }

  private async reloadArchivePeriod(period: string): Promise<void> {
    this.archivePeriod = period;
    // 1.2.15：切换日/周/月/年强制刷新
    await this.loadMemberArchive(true);
  }

  /** 历史档案：本地 600 秒缓存（同周期切换页面不重复请求），force=true 时强制拉取。 */
  private async loadMemberArchive(force: boolean): Promise<void> {
    if (this.memberId.length === 0) {
      this.archiveError = this.textOf($r('app.string.arc_no_member'));
      return;
    }
    const now = Date.now();
    const cacheValid = this.archive.period === this.archivePeriod &&
      this.archiveFetchedPeriod === this.archivePeriod &&
      (now - this.archiveFetchedAt) < ARCHIVE_CACHE_MS;
    if (!force && cacheValid) {
      this.updateArchiveUpdatedLabel();
      return;
    }
    const targetPeriod = this.archivePeriod;
    // 切换周期时先展示该周期的 last-known 记录
    if ((this.archive.period ?? '') !== targetPeriod) {
      await this.loadArchiveCache(targetPeriod);
    }
    this.archiveLoading = true;
    this.archiveError = '';
    try {
      this.archive = await this.api.memberArchive(this.memberId, targetPeriod, force);
      this.archiveFetchedAt = Date.now();
      this.archiveFetchedPeriod = targetPeriod;
      this.updateArchiveUpdatedLabel();
      await this.saveArchiveCache(targetPeriod);
    } catch (e) {
      // 保留 last-known 档案，不用空态覆盖
      this.archiveError = this.textOf($r('app.string.arc_error'));
    } finally {
      this.archiveLoading = false;
    }
  }

  private startArchiveAutoRefresh(): void {
    this.stopArchiveAutoRefresh();
    this.archiveTimer = setInterval(() => {
      if (this.page !== 'archive') return;
      this.loadMemberArchive(true);
    }, ARCHIVE_CACHE_MS);
  }

  private stopArchiveAutoRefresh(): void {
    if (this.archiveTimer >= 0) {
      clearInterval(this.archiveTimer);
      this.archiveTimer = -1;
    }
  }

  private updateArchiveUpdatedLabel(): void {
    const raw = this.archive.updated_at ?? '';
    this.archiveUpdatedLabel = raw.length > 0 ? this.formatMetricTime(raw) : '';
  }

  private archivePeriodLabel(period: string): string {
    if (period === 'week') return this.textOf($r('app.string.arc_period_week'));
    if (period === 'month') return this.textOf($r('app.string.arc_period_month'));
    if (period === 'year') return this.textOf($r('app.string.arc_period_year'));
    return this.textOf($r('app.string.arc_period_day'));
  }

  private archiveScoreColor(): string {
    return this.toneTextColor(this.archiveTone());
  }

  private archiveMetricsEmpty(): boolean {
    const metrics = this.archive.metrics;
    const total = (metrics?.sleep_hours ?? 0) + (metrics?.steps ?? 0) +
      (metrics?.heart_rate ?? 0) + ((metrics?.blood_pressure ?? '').length > 0 ? 1 : 0);
    return total === 0;
  }

  private archiveEmpty(): boolean {
    const counts = this.archive.counts;
    const countTotal = (counts?.events ?? 0) + (counts?.checkups ?? 0) + (counts?.documents ?? 0);
    return countTotal === 0 && this.archiveMetricsEmpty();
  }

  // ===================== 家庭健康异常预警（1.2.11） =====================

  private openFamilyAlerts(): void {
    this.page = 'familyAlerts';
    this.pollFamilyAlerts(true);
  }

  /** 前台轮询：每 8 秒拉取家庭预警（含本人和全部家庭成员）。 */
  private startFamilyAlertPolling(): void {
    this.stopFamilyAlertPolling();
    if (this.memberId.length === 0) return;
    this.familyAlertTimer = setInterval(() => {
      this.pollFamilyAlerts(false);
    }, FAMILY_ALERT_POLL_MS);
  }

  private stopFamilyAlertPolling(): void {
    if (this.familyAlertTimer >= 0) {
      clearInterval(this.familyAlertTimer);
      this.familyAlertTimer = -1;
    }
  }

  private async pollFamilyAlerts(manual: boolean): Promise<void> {
    if (this.memberId.length === 0) {
      if (manual) {
        this.familyAlertError = this.textOf($r('app.string.arc_no_member'));
      }
      return;
    }
    if (manual) {
      this.familyAlertLoading = true;
      this.familyAlertError = '';
    }
    try {
      const items = await this.api.familyAlerts(FAMILY_ALERT_LIMIT);
      this.familyAlerts = items;
      this.familyAlertCount = items.length;
      await this.notifyNewFamilyAlerts(items);
    } catch (e) {
      if (manual) {
        this.familyAlertError = this.textOf($r('app.string.fa_error'));
      }
    } finally {
      if (manual) {
        this.familyAlertLoading = false;
      }
    }
  }

  /** 按「最后已见 alert id」去重：首次进入只建列表不弹历史；新预警逐条本地通知（唯一 id）。 */
  private async notifyNewFamilyAlerts(items: FamilyAlertItem[]): Promise<void> {
    if (items.length === 0) return;
    const newest = items[0];
    const newestId = newest.id ?? '';
    if (newestId.length === 0) return;
    try {
      const store = await preferences.getPreferences(this.context(), 'family_alert_store');
      if (this.familyAlertSeenId.length === 0) {
        this.familyAlertSeenId = await store.get('last_seen_id', '') as string;
      }
      // 首次使用（本地无记录）：以当前最新一条为基线，避免历史存量全部弹通知
      if (this.familyAlertSeenId.length === 0) {
        this.familyAlertSeenId = newestId;
        await store.put('last_seen_id', newestId);
        await store.flush();
        return;
      }
      if (newestId === this.familyAlertSeenId) return;
      const fresh: FamilyAlertItem[] = [];
      for (const item of items) {
        const id = item.id ?? '';
        if (id === this.familyAlertSeenId) break;
        if (id.length > 0) fresh.push(item);
      }
      this.familyAlertSeenId = newestId;
      await store.put('last_seen_id', newestId);
      await store.flush();
      if (fresh.length === 0) return;
      this.notifyEnabled = await Notify.isEnabled();
      if (!this.notifyEnabled) return;
      const limit = fresh.length > 3 ? 3 : fresh.length;
      for (let i = 0; i < limit; i++) {
        const alert = fresh[i];
        const name = (alert.member_name ?? '').length > 0 ? (alert.member_name ?? '') :
          this.textOf($r('app.string.fa_member'));
        const title = (alert.title ?? '').length > 0 ? (alert.title ?? '') :
          this.textOf($r('app.string.fa_notify_title'));
        const detail = (alert.body ?? '').length > 0 ? (alert.body ?? '') : title;
        const body = this.tpl($r('app.string.fa_alert_body'), [name, detail]);
        const type = (alert.alert_type ?? '').toLowerCase();
        let page = 'familyAlerts';
        if (type === 'first_check') page = 'dailyCare';
        else if (type === 'location' || type === 'geofence') page = 'elderLocation';
        else if (type === 'report') page = 'archive';
        else if (type === 'wearable' || type === 'health' || type === 'anomaly') page = 'healthStatus';
        await Notify.publishFamilyAlert(title, body, alert.id ?? `${name}-${i}`, page);
      }
    } catch (e) {
      // 通知失败不影响预警列表
    }
  }

  private familyAlertSeverityLabel(severity: string): string {
    const level = severity.toLowerCase();
    if (level === 'high' || level === 'critical' || level === 'danger') {
      return this.textOf($r('app.string.fa_severity_high'));
    }
    if (level === 'medium' || level === 'warning') {
      return this.textOf($r('app.string.fa_severity_medium'));
    }
    if (level === 'low') {
      return this.textOf($r('app.string.fa_severity_low'));
    }
    return this.textOf($r('app.string.fa_severity_info'));
  }

  private familyAlertSeverityColor(severity: string): string {
    const level = severity.toLowerCase();
    if (level === 'high' || level === 'critical' || level === 'danger') return COLOR_RED;
    if (level === 'medium' || level === 'warning') return COLOR_ORANGE;
    if (level === 'low') return COLOR_GREEN;
    return COLOR_PURPLE;
  }

  private familyAlertTime(item: FamilyAlertItem): string {
    return this.formatMetricTime(item.created_at ?? '');
  }

  private async enableFamilyAlertNotify(): Promise<void> {
    const granted = await Notify.requestPermission(this.context());
    this.notifyEnabled = granted;
    promptAction.showToast({
      message: granted ? this.textOf($r('app.string.fa_notify_on')) :
        this.textOf($r('app.string.fa_notify_off'))
    });
  }

  // ===================== 舌象增强：拍照 / EXIF 方向 / 1280 压缩 / 历史（1.2.11） =====================

  private openTongue(): void {
    if (this.page !== 'tongue') {
      this.tongueBackPage = this.page;
    }
    this.page = 'tongue';
    this.error = '';
    this.tongueExpandedId = '';
    // 每次进入都刷新：避免"今日记录不出现"（分析写入/后端列表延迟，对齐 Android onResume）。
    this.loadTongueHistory(1);
  }

  private async pickTonguePhoto(fromCamera: boolean): Promise<void> {
    if (this.tongueLoading || this.tongueProcessing) return;
    this.error = '';
    try {
      let uri = '';
      if (fromCamera) {
        const profile: cameraPicker.PickerProfile = {
          cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK
        };
        const result = await cameraPicker.pick(this.context(),
          [cameraPicker.PickerMediaType.PHOTO], profile);
        if (result.resultCode !== 0 || result.resultUri.length === 0) {
          return;
        }
        uri = result.resultUri;
      } else {
        const photoPicker = new picker.PhotoViewPicker();
        const picked = await photoPicker.select();
        if (picked.photoUris.length === 0) {
          return;
        }
        uri = picked.photoUris[0];
      }
      this.tongueUri = uri;
      await this.analyzeTonguePhoto(uri);
    } catch (e) {
      this.error = this.tpl(fromCamera ? $r('app.string.tg_camera_failed') :
        $r('app.string.tg_pick_failed'), [`${e}`]);
    }
  }

  private async analyzeTonguePhoto(uri: string): Promise<void> {
    this.tongueLoading = true;
    this.tongueProcessing = true;
    this.tongueResult = {};
    this.tongueNotSaved = false;
    this.tongueProgress = 5;
    this.error = '';
    this.startTongueProgress();
    try {
      let dataUrl = '';
      try {
        dataUrl = await this.compressTongueImage(uri);
      } catch (e) {
        dataUrl = await this.readTongueBase64(uri);
        promptAction.showToast({ message: $r('app.string.tg_compress_failed') });
      }
      if (dataUrl.length > 9 * 1024 * 1024) {
        this.error = this.textOf($r('app.string.tg_too_large'));
        return;
      }
      this.tongueProcessing = false;
      if (this.tongueProgress < 35) {
        this.tongueProgress = 35;
      }
      this.tongueResult = await this.api.analyzeTongue(dataUrl, '', this.memberId);
      this.stopTongueProgress();
      this.tongueProgress = 100;
      if ((this.tongueResult.analysis ?? '').length === 0) {
        this.error = this.textOf($r('app.string.tg_empty_result'));
      }
      if (this.tongueResult.saved === false) {
        this.tongueNotSaved = true;
      } else {
        this.tongueNotSaved = false;
        await this.loadTongueHistory(1);
      }
    } catch (e) {
      this.error = this.tpl($r('app.string.tg_analyze_failed'), [`${e}`]);
    } finally {
      this.tongueProcessing = false;
      this.tongueLoading = false;
      this.stopTongueProgress();
    }
  }

  /** 橙色进度：压缩阶段 5%→30%，分析阶段 35%→92%（对齐 Android 5→92 节奏），完成 100%。 */
  private startTongueProgress(): void {
    this.stopTongueProgress();
    this.tongueTimer = setInterval(() => {
      if (!this.tongueLoading) return;
      if (this.tongueProcessing) {
        if (this.tongueProgress < 30) {
          this.tongueProgress += 2;
        }
      } else if (this.tongueProgress < 92) {
        this.tongueProgress = Math.min(92, this.tongueProgress + 3);
      }
    }, 300);
  }

  private stopTongueProgress(): void {
    if (this.tongueTimer >= 0) {
      clearInterval(this.tongueTimer);
      this.tongueTimer = -1;
    }
  }

  private async readTongueBase64(uri: string): Promise<string> {
    const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    let buffer: ArrayBuffer;
    try {
      const stat = fileIo.statSync(file.fd);
      buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
    } finally {
      fileIo.closeSync(file);
    }
    const base64 = new util.Base64Helper().encodeToStringSync(new Uint8Array(buffer));
    return 'data:image/jpeg;base64,' + base64;
  }

  /** EXIF 方向修正 + 最长边 1280 + JPEG(85) 压缩，返回 data URL（失败由调用方回退原图）。 */
  private async compressTongueImage(uri: string): Promise<string> {
    const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    let buffer: ArrayBuffer;
    try {
      const stat = fileIo.statSync(file.fd);
      buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
    } finally {
      fileIo.closeSync(file);
    }
    const source = image.createImageSource(buffer);
    try {
      const info = await source.getImageInfo();
      const rawWidth = info.size.width;
      const rawHeight = info.size.height;
      if (rawWidth <= 0 || rawHeight <= 0) {
        throw new Error('invalid image size');
      }
      const longest = Math.max(rawWidth, rawHeight);
      let targetWidth = rawWidth;
      let targetHeight = rawHeight;
      if (longest > TONGUE_MAX_EDGE) {
        const scale = TONGUE_MAX_EDGE / longest;
        targetWidth = Math.max(1, Math.round(rawWidth * scale));
        targetHeight = Math.max(1, Math.round(rawHeight * scale));
      }
      const orientation = await this.tongueOrientation(source);
      // 先按原始宽高比缩放到最长边 1280，再按 EXIF 方向旋转/镜像（旋转后最长边仍为 1280）
      const pixelMap = await source.createPixelMap({
        desiredSize: { width: targetWidth, height: targetHeight },
        editable: true
      });
      try {
        await this.applyTongueOrientation(pixelMap, orientation);
        const packer = image.createImagePacker();
        try {
          const packed = await packer.packToData(pixelMap, { format: 'image/jpeg', quality: 85 });
          const base64 = new util.Base64Helper().encodeToStringSync(new Uint8Array(packed));
          return 'data:image/jpeg;base64,' + base64;
        } finally {
          await packer.release();
        }
      } finally {
        await pixelMap.release();
      }
    } finally {
      await source.release();
    }
  }

  /** EXIF Orientation → 1..8（未知/异常按 1 不旋转）。 */
  private async tongueOrientation(source: image.ImageSource): Promise<number> {
    try {
      const raw = await source.getImageProperty(image.PropertyKey.ORIENTATION);
      if (raw === 'Top-left') return 1;
      if (raw === 'Top-right') return 2;
      if (raw === 'Bottom-right') return 3;
      if (raw === 'Bottom-left') return 4;
      if (raw === 'Left-top') return 5;
      if (raw === 'Right-top') return 6;
      if (raw === 'Right-bottom') return 7;
      if (raw === 'Left-bottom') return 8;
      const parsed = Number(raw);
      return Number.isNaN(parsed) ? 1 : Math.round(parsed);
    } catch (e) {
      return 1;
    }
  }

  private async applyTongueOrientation(pixelMap: image.PixelMap, orientation: number): Promise<void> {
    if (orientation === 2) {
      await pixelMap.flip(true, false);
    } else if (orientation === 3) {
      await pixelMap.rotate(180);
    } else if (orientation === 4) {
      await pixelMap.flip(false, true);
    } else if (orientation === 5) {
      await pixelMap.flip(true, false);
      await pixelMap.rotate(270);
    } else if (orientation === 6) {
      await pixelMap.rotate(90);
    } else if (orientation === 7) {
      await pixelMap.flip(true, false);
      await pixelMap.rotate(90);
    } else if (orientation === 8) {
      await pixelMap.rotate(270);
    }
  }

  private async loadTongueHistory(page: number): Promise<void> {
    if (page <= 1) {
      await this.loadTongueCache();
    }
    this.tongueHistoryLoading = true;
    let fetched = false;
    try {
      const result = await this.api.tongueHistory(page, TONGUE_HISTORY_PAGE_SIZE);
      const items = result.items ?? [];
      if (page <= 1) {
        this.tongueHistory = items;
        this.tongueUpdatedLabel = this.lastKnownLabel(Date.now());
      } else {
        this.tongueHistory = this.tongueHistory.concat(items);
      }
      this.tongueHistoryPage = page;
      this.tongueTotal = result.total ?? this.tongueHistory.length;
      this.tongueHasMore = this.tongueHistory.length < this.tongueTotal;
      fetched = page <= 1;
    } catch (e) {
      // 保留 last-known 历史；仅从未有记录时提示
      if (page <= 1 && this.tongueHistory.length === 0) {
        this.error = this.textOf($r('app.string.tg_history_empty'));
      }
    } finally {
      this.tongueHistoryLoading = false;
    }
    if (fetched) {
      await this.saveTongueCache();
    }
  }

  private async loadMoreTongueHistory(): Promise<void> {
    if (this.tongueHistoryLoading || !this.tongueHasMore) return;
    await this.loadTongueHistory(this.tongueHistoryPage + 1);
  }

  private tongueHistoryDates(): string[] {
    const dates: string[] = [];
    for (const item of this.tongueHistory) {
      const date = this.parseBackendTime(item.created_at ?? '');
      if (date === null) continue;
      const key = this.localDayKey(date);
      if (dates.indexOf(key) < 0) {
        dates.push(key);
      }
    }
    return dates;
  }

  private tongueHistoryOfDate(day: string): TongueHistoryItem[] {
    return this.tongueHistory.filter((item: TongueHistoryItem) => {
      const date = this.parseBackendTime(item.created_at ?? '');
      return date !== null && this.localDayKey(date) === day;
    });
  }

  private tongueGroupLabel(day: string): string {
    const today = new Date();
    if (day === this.localDayKey(today)) return this.textOf($r('app.string.tg_group_today'));
    const yesterday = new Date(today.getTime() - 86400000);
    if (day === this.localDayKey(yesterday)) return this.textOf($r('app.string.tg_group_yesterday'));
    return day.length >= 10 ? day.substring(5) : day;
  }

  private tongueHistoryTime(raw: string): string {
    const date = this.parseBackendTime(raw);
    if (date === null) return '';
    return `${this.pad2(date.getHours())}:${this.pad2(date.getMinutes())}`;
  }

  private tongueHistoryFullTime(raw: string): string {
    const date = this.parseBackendTime(raw);
    if (date === null) return raw;
    return `${this.localDayKey(date)} ${this.pad2(date.getHours())}:${this.pad2(date.getMinutes())}`;
  }

  private tongueAnalyzedAt(item: TongueHistoryItem): string {
    const raw = (item.analyzed_at ?? '').length > 0 ? (item.analyzed_at ?? '') : (item.created_at ?? '');
    return this.tongueHistoryFullTime(raw);
  }

  private toggleTongueItem(id: string): void {
    this.tongueExpandedId = this.tongueExpandedId === id ? '' : id;
  }

  private isTongueExpanded(item: TongueHistoryItem): boolean {
    return this.tongueExpandedId === (item.id ?? '') && (item.id ?? '').length > 0;
  }

  // ===================== 家庭角色：创建者 / 家庭成员（1.2.12） =====================

  private isFamilyCreator(member: FamilyMemberInfo): boolean {
    if (member.is_creator === true) return true;
    const role = (member.role ?? '').trim().toLowerCase();
    if (role === 'creator' || role === 'owner') return true;
    return false;
  }

  private familyRoleLabel(member: FamilyMemberInfo): string {
    const raw = (member.role_label ?? '').trim();
    if (raw === '创建者') return this.textOf($r('app.string.fr_creator'));
    if (raw === '家庭成员') return this.textOf($r('app.string.fr_member'));
    if (raw.length > 0) return raw;
    return this.isFamilyCreator(member) ? this.textOf($r('app.string.fr_creator')) :
      this.textOf($r('app.string.fr_member'));
  }

  // ===================== 会员：家庭 AI 对话 +30 / 按座位展开（1.2.11） =====================

  private membershipFamilySeats(): number {
    const count = this.dossier.family?.member_count ?? 0;
    if (count > 0) return count;
    return this.familyMembers.length > 0 ? this.familyMembers.length : 1;
  }

  private planAiChatLimit(planType: string, tier: number): number {
    for (const plan of this.membershipPlans) {
      if ((plan.plan_type ?? 'personal') !== planType) continue;
      if ((plan.tier_yuan ?? 0) !== tier) continue;
      return plan.quota?.features?.ai_chat?.limit ?? 0;
    }
    return 0;
  }

  private membershipFamilyBonusLine(): string {
    const tier = this.selectedPlanTier();
    if (tier <= 0) return '';
    const familyLimit = this.planAiChatLimit('family', tier);
    const personalLimit = this.planAiChatLimit('personal', tier);
    if (familyLimit <= 0) return '';
    const bonus = Math.max(0, familyLimit - personalLimit);
    return this.tpl($r('app.string.m_family_bonus_line'),
      [`${familyLimit}`, `${personalLimit}`, `${bonus}`]);
  }

  private membershipFamilyTotalLine(): string {
    const tier = this.selectedPlanTier();
    if (tier <= 0) return '';
    const perMember = this.planAiChatLimit('family', tier);
    if (perMember <= 0) return '';
    const seats = this.membershipFamilySeats();
    return this.tpl($r('app.string.m_family_total_line'),
      [`${perMember * seats}`, `${seats}`, `${perMember}`]);
  }

  private membershipQuotaNote(): string {
    const quota = this.membership.quota;
    const note = quota?.note ?? '';
    if (note.length > 0) return note;
    const text = this.textOf($r('app.string.m_quota_note'));
    const year = quota?.year ?? 0;
    return year > 0 ? `${year} · ${text}` : text;
  }

  private async openInviteJoin(code: string): Promise<void> {
    this.page = 'inviteJoin';
    if (code.length > 0) {
      this.joinCode = code.toUpperCase();
    }
    this.joinStatusText = '';
    this.joinStatusTone = '';
    this.myInviteRequests = [];
    await this.loadMyInviteRequests();
    this.checkInviteRequestsAndNotify();
  }

  private async loadMyInviteRequests(): Promise<void> {
    this.myInviteLoading = true;
    try {
      this.myInviteRequests = await this.api.myInviteRequests();
      if (this.myInviteRequests.length > 0) {
        const status = this.myInviteRequests[0].status ?? '';
        if (status === 'approved') {
          this.joinStatusText = this.textOf($r('app.string.h3_join_approved'));
          this.joinStatusTone = 'ok';
        } else if (status === 'rejected') {
          this.joinStatusText = this.textOf($r('app.string.h3_join_rejected'));
          this.joinStatusTone = 'error';
        } else if (status === 'pending') {
          this.joinStatusText = this.textOf($r('app.string.h3_join_pending'));
          this.joinStatusTone = 'warn';
        }
      }
    } catch (e) {
      // 没有申请或网络异常时不打扰
    } finally {
      this.myInviteLoading = false;
    }
  }

  private async submitJoinRequest(): Promise<void> {
    const code = this.joinCode.trim().toUpperCase();
    if (code.length === 0) {
      promptAction.showToast({ message: $r('app.string.h3_code_required') });
      return;
    }
    this.joinSubmitting = true;
    this.joinStatusText = '';
    try {
      const result: InviteRedeemResult = await this.api.redeemInvite(code);
      if (result.pending === true || result.status === 'pending') {
        this.joinStatusText = this.textOf($r('app.string.h3_join_pending'));
        this.joinStatusTone = 'warn';
        promptAction.showToast({ message: $r('app.string.h3_join_pending') });
      } else if (result.status === 'approved') {
        this.joinStatusText = this.textOf($r('app.string.h3_join_approved'));
        this.joinStatusTone = 'ok';
        await this.refreshFamilyContext();
      } else {
        const message = result.message ?? '';
        this.joinStatusText = message.length > 0 ? message :
          this.textOf($r('app.string.h3_join_failed_prefix'));
        this.joinStatusTone = 'error';
      }
      await this.loadMyInviteRequests();
    } catch (e) {
      this.joinStatusText = this.textOf($r('app.string.h3_join_failed_prefix')) + ' ' + e;
      this.joinStatusTone = 'error';
    } finally {
      this.joinSubmitting = false;
    }
  }

  private async openInviteReview(): Promise<void> {
    this.page = 'inviteReview';
    this.inviteRequests = [];
    this.inviteRequestsError = '';
    await this.loadInviteRequests();
  }

  private async loadInviteRequests(): Promise<void> {
    this.inviteRequestsLoading = true;
    this.inviteRequestsError = '';
    try {
      this.inviteRequests = await this.api.inviteRequests();
    } catch (e) {
      this.inviteRequestsError = this.textOf($r('app.string.h3_review_load_failed')) + ' ' + e;
    } finally {
      this.inviteRequestsLoading = false;
    }
  }

  private async reviewInvite(requestId: string, approve: boolean): Promise<void> {
    if (requestId.length === 0) return;
    this.inviteReviewBusy = requestId;
    try {
      await this.api.reviewInviteRequest(requestId, approve, '');
      promptAction.showToast({
        message: approve ? $r('app.string.h3_review_approved_toast') :
          $r('app.string.h3_review_rejected_toast')
      });
      await this.loadInviteRequests();
    } catch (e) {
      promptAction.showToast({
        message: this.textOf($r('app.string.h3_review_failed_prefix')) + ' ' + e
      });
    } finally {
      this.inviteReviewBusy = '';
    }
  }

  private async refreshFamilyContext(): Promise<void> {
    try {
      this.families = await this.api.families();
      const status = await this.api.onboarding();
      this.familyName = status.family_name ?? this.familyName;
      if ((status.member_id ?? '').length > 0) {
        this.memberId = status.member_id ?? this.memberId;
        const data = await this.api.dossier(this.memberId);
        this.dossier = data;
        this.calculateCompleteness(data);
      }
    } catch (e) {
      // ignore
    }
  }

  /** 创建者巡检：有待审申请时发通知（按 request_id 去重，点击直达审核页）。 */
  private async checkInviteRequestsAndNotify(): Promise<void> {
    if (this.memberId.length === 0) return;
    try {
      this.inviteRequests = await this.api.inviteRequests();
      if (this.inviteRequests.length === 0) return;
      let signature = '';
      for (const request of this.inviteRequests) {
        signature += `${request.request_id ?? ''};`;
      }
      const store = await preferences.getPreferences(this.context(), 'lingdong_invite_notify');
      const last = await store.get('creator_sig', '') as string;
      if (last === signature) return;
      this.notifyEnabled = await Notify.isEnabled();
      if (!this.notifyEnabled) return;
      const body = this.textOf($r('app.string.h3_notify_creator_body')) + ` ${this.inviteRequests.length}`;
      const sent = await Notify.publishAlert(
        this.textOf($r('app.string.h3_notify_creator_title')), body, 'inviteReview');
      if (sent) {
        await store.put('creator_sig', signature);
        await store.flush();
      }
    } catch (e) {
      // ignore
    }
  }

  /** 申请人巡检：审核结果变化时发通知（按 request_id+status 去重，点击进家庭页）。 */
  private async checkMyInviteStatusAndNotify(): Promise<void> {
    if (this.memberId.length === 0) return;
    try {
      const requests = await this.api.myInviteRequests();
      this.myInviteRequests = requests;
      if (requests.length === 0) return;
      const store = await preferences.getPreferences(this.context(), 'lingdong_invite_notify');
      let newestApproved: MyInviteRequestItem | null = null;
      let newestRejected: MyInviteRequestItem | null = null;
      for (const request of requests) {
        const requestId = request.request_id ?? '';
        if (requestId.length === 0) continue;
        const status = request.status ?? '';
        const stored = await store.get(`my_${requestId}`, '') as string;
        if (stored !== status && (status === 'approved' || status === 'rejected')) {
          if (status === 'approved') {
            newestApproved = request;
          } else {
            newestRejected = request;
          }
        }
        if (stored !== status) {
          await store.put(`my_${requestId}`, status);
        }
      }
      await store.flush();
      const target = newestApproved !== null ? newestApproved : newestRejected;
      if (target === null) return;
      const approved = newestApproved !== null;
      if (approved) {
        await this.refreshFamilyContext();
        if (this.page === 'pendingHome') {
          this.page = 'home';
        }
      }
      this.notifyEnabled = await Notify.isEnabled();
      if (this.notifyEnabled) {
        let body = this.textOf(approved ? $r('app.string.h3_notify_applicant_approved') :
          $r('app.string.h3_notify_applicant_rejected'));
        const family = target.family_name ?? '';
        if (family.length > 0) {
          body += ' ' + this.textOf($r('app.string.h3_notify_applicant_family')) + family;
        }
        await Notify.publishAlert(
          this.textOf($r('app.string.h3_notify_applicant_title')), body, 'family');
      }
    } catch (e) {
      // ignore
    }
  }

  private inviteStatusLabel(status: string): string {
    if (status === 'approved') return this.textOf($r('app.string.h3_status_approved'));
    if (status === 'rejected') return this.textOf($r('app.string.h3_status_rejected'));
    if (status === 'pending') return this.textOf($r('app.string.h3_status_pending'));
    return this.textOf($r('app.string.h3_status_unknown'));
  }

  private inviteStatusColor(status: string): string {
    if (status === 'approved') return COLOR_GREEN;
    if (status === 'rejected') return COLOR_RED;
    if (status === 'pending') return COLOR_ORANGE;
    return COLOR_SUB;
  }

  private inviteRequestMeta(request: InviteRequestItem): string {
    let text = this.textOf($r('app.string.h3_relation')) + ': ' + (request.relation ?? '--');
    text += ' · ' + this.textOf($r('app.string.h3_gender')) + ': ' + (request.gender ?? '--');
    const phone = request.phone ?? '';
    if (phone.length > 0) {
      text += ' · ' + this.textOf($r('app.string.h3_phone')) + ': ' + phone;
    }
    return text;
  }

  private inviteRequestTime(request: InviteRequestItem): string {
    const raw = request.created_at ?? '';
    const timeText = raw.length > 0 ? this.formatMetricTime(raw) : '--';
    return this.textOf($r('app.string.h3_applied_at')) + ': ' + timeText;
  }

  // ===================== 完整康养准则 / 系统提醒 / 推荐分享（1.2.5） =====================

  private async openDailyGuidance(): Promise<void> {
    if (this.page !== 'guidance') {
      this.guidanceBackPage = this.page;
    }
    this.page = 'guidance';
    this.guidanceNotice = '';
    await this.loadGuidance(false);
  }

  private async loadGuidance(forceRefresh: boolean): Promise<void> {
    if (this.memberId.length === 0) {
      this.guidanceError = this.textOf($r('app.string.h2_no_member'));
      return;
    }
    this.guidanceError = '';
    this.guidanceNotice = '';
    if (!forceRefresh) {
      const raw = await this.readGuidanceCache();
      if (raw.length > 0) {
        try {
          const cached = JSON.parse(raw) as DailyGuidance;
          const validUntil = cached.valid_until ? Date.parse(cached.valid_until) : 0;
          const today = this.todayKey();
          const cacheDate = cached.date ?? '';
          // 旧版缓存（无 slot/valid_until）直接失效，避免首页只显示“时段康养建议”没有具体时段。
          if (validUntil > Date.now() && cached.slot !== undefined && ((cached.slot.label ?? '').length > 0)) {
            this.guidance = cached;
            return;
          }
        } catch (e) {
          // ignore broken cache
        }
      }
      const hour = new Date().getHours();
      const greeted = await this.morningGreetedToday();
      const eligible = hour >= 7 || (hour >= 5 && greeted);
      if (!eligible) {
        this.guidanceNotice = this.textOf($r('app.string.g_wait_0700'));
        return;
      }
      // 每次只由后端按 07/12/16/20 生成一条并缓存；客户端不再用“每日一次”拦截，
      // 否则跨过固定时点后仍显示旧记录。
      this.guidanceNotice = this.textOf($r('app.string.g_generating'));
    }
    this.guidanceLoading = true;
    try {
      this.guidance = await this.api.dailyGuidance(this.memberId, this.language, forceRefresh);
      this.guidanceNotice = '';
      await this.saveGuidanceCache();
      this.scheduleGuidanceBoundary();
    } catch (e) {
      this.guidanceError = this.textOf($r('app.string.g_failed_daily'));
    } finally {
      this.guidanceLoading = false;
    }
  }

  /** 12 个 2 小时时段：00–02 … 22–24（与 Android GuidanceSlot 一致）。 */
  private guidanceSlotIndex(): number {
    return Math.max(0, Math.min(11, Math.floor(new Date().getHours() / 2)));
  }

  /** 每 30s 检查是否到下一个偶数小时边界前 60s；到点前预生成下一时段并预取 AI。 */
  private scheduleGuidanceBoundary(): void {
    if (this.guidanceBoundaryTimer >= 0) {
      clearTimeout(this.guidanceBoundaryTimer);
      this.guidanceBoundaryTimer = -1;
    }
    this.guidanceBoundaryTimer = setTimeout(() => {
      this.checkGuidanceBoundary();
    }, 30000);
  }

  private async checkGuidanceBoundary(): Promise<void> {
    if (this.guidanceBoundaryTimer < 0) return;
    this.guidanceBoundaryTimer = -1;
    if (this.page !== 'home' || this.memberId.length === 0) {
      this.scheduleGuidanceBoundary();
      return;
    }
    const now = new Date();
    const boundary = new Date(now.getTime());
    const slot = this.guidanceSlotIndex();
    boundary.setHours((slot + 1) * 2, 0, 0, 0);
    if (boundary.getTime() <= now.getTime()) {
      boundary.setDate(boundary.getDate() + 1);
      boundary.setHours(0, 0, 0, 0);
    }
    if (boundary.getTime() - now.getTime() <= 60000) {
      await this.prefetchNextGuidance();
      await this.prefetchHealthAiAtBoundary();
    }
    this.scheduleGuidanceBoundary();
  }

  private async prefetchNextGuidance(): Promise<void> {
    if (this.memberId.length === 0 || this.guidanceLoading) return;
    try {
      // 强制规则：每个时段问候前先更新穿戴实时数据。
      await RingAutoSync.maybeAutoSync(this.context(), this.memberId, true);
    } catch (e) {
      // 同步失败也继续生成，但内容会标注无实时数据
    }
    const next = (this.guidanceSlotIndex() + 1) % 12;
    this.guidanceLoading = true;
    try {
      this.guidance = await this.api.dailyGuidance(this.memberId, this.language, true, next);
      this.guidanceNotice = '';
      await this.saveGuidanceCache();
    } catch (e) {
      this.guidanceError = this.textOf($r('app.string.g_failed_daily'));
    } finally {
      this.guidanceLoading = false;
    }
  }

  /** 2 小时边界预取健康概览 + AI，写入 last-known 缓存；失败保留旧缓存。 */
  private async prefetchHealthAiAtBoundary(): Promise<void> {
    if (this.memberId.length === 0) return;
    try {
      const results = await Promise.all([
        this.api.healthOverview(this.memberId, true),
        this.api.healthOverviewAi(this.memberId, this.language)
      ]);
      const payload: HealthCachePayload = { overview: results[0], ai: results[1] };
      await this.saveLastKnown(`health_${this.memberId}`, JSON.stringify(payload));
    } catch (e) {
      console.info(`[AiBoundaryPrefetch] failed member=${this.memberId}`);
    }
  }

  private async publishSystemReminders(): Promise<void> {
    await SystemReminder.cancelAll();
    this.systemReminders = [];
    const items: SystemReminderItem[] = [];
    for (const reminder of this.dailyReminders) {
      const parts = (reminder.time ?? '').split(':');
      if (parts.length < 2) continue;
      const hour = Number(parts[0]);
      const minute = Number(parts[1]);
      if (Number.isNaN(hour) || Number.isNaN(minute)) continue;
      items.push({
        id: reminder.id ?? `${hour}-${minute}`,
        hour: hour,
        minute: minute,
        title: reminder.title ?? '',
        content: reminder.body ?? ''
      });
    }
    const published = await SystemReminder.publishAll(items,
      this.textOf($r('app.string.h6_snooze')));
    this.systemReminders = published;
    this.usingSystemReminders = published.length > 0;
    if (published.length > 0) {
      this.systemReminderStatus = this.textOf($r('app.string.s_system_on'));
    } else {
      this.systemReminderStatus = this.textOf($r('app.string.s_system_off'));
    }
  }

  private async cancelSystemReminder(reminderId: string): Promise<void> {
    const keep: PublishedSystemReminder[] = [];
    for (const entry of this.systemReminders) {
      if (entry.reminderId === reminderId) {
        await SystemReminder.cancel(entry.systemId);
      } else {
        keep.push(entry);
      }
    }
    this.systemReminders = keep;
  }

  private async cancelAllSystemReminders(): Promise<void> {
    await SystemReminder.cancelAll();
    this.systemReminders = [];
    this.usingSystemReminders = false;
  }

  private async shareReferral(): Promise<void> {
    if (this.shareBusy) return;
    this.shareBusy = true;
    const code = this.referral.code ?? '';
    const url = this.referral.share_url ?? '';
    const text = `${this.textOf($r('app.string.f_share_text'))} ${code}\n${url}`;
    try {
      const record: systemShare.SharedRecord = {
        utd: 'general.plain-text',
        title: this.textOf($r('app.string.h6_referral_title')),
        content: text,
        description: url
      };
      const data = new systemShare.SharedData(record);
      const controller = new systemShare.ShareController(data);
      const options: systemShare.ShareControllerOptions = {};
      await controller.show(this.context(), options);
    } catch (e) {
      await this.copyReferral();
      promptAction.showToast({ message: $r('app.string.f_share_fail') });
    } finally {
      this.shareBusy = false;
    }
  }

  private async generateReferralQr(): Promise<void> {
    const url = this.referral.share_url ?? '';
    if (url.length === 0) return;
    try {
      const options: generateBarcode.CreateOptions = {
        scanType: scanCore.ScanType.QR_CODE,
        height: 360,
        width: 360,
        margin: 2,
        level: generateBarcode.ErrorCorrectionLevel.LEVEL_M
      };
      this.referralQr = await generateBarcode.createBarcode(url, options);
    } catch (e) {
      this.referralQr = undefined;
    }
  }

  private guardWritable(): boolean {
    if (this.viewingOtherMember) {
      promptAction.showToast({ message: $r('app.string.h6_readonly_toast') });
      return false;
    }
    return true;
  }

  // ===================== 每日康养陪伴 / 推荐有礼 / 日期选择（1.2.4） =====================

  private async initMorningPrefs(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context(), 'morning_greeting');
      const voice = await store.get('voice_enabled', true) as boolean;
      this.morningVoiceEnabled = voice;
    } catch (e) {
      this.morningVoiceEnabled = true;
    }
  }

  private buildMorningVoiceText(): string {
    let text = (this.morning.greeting ?? '') + ' ' + (this.morning.member_name ?? '');
    for (const line of this.morning.status_lines ?? []) text += ' ' + line;
    for (const line of this.morning.advice ?? []) text += ' ' + line;
    return text.trim();
  }

  private async maybeShowMorningGreeting(force: boolean): Promise<void> {
    if (!force && this.showMorningGreeting) return;
    const hour = new Date().getHours();
    if (!force && (hour < 5 || hour > 11)) return;
    try {
      const store = await preferences.getPreferences(this.context(), 'morning_greeting');
      const lastDate = await store.get('last_date', '') as string;
      if (!force && lastDate === this.todayKey()) return;
      this.morningLoading = true;
      // 强制规则：晨起问候前先同步可穿戴实时数据，再结合数据+知识库生成问候。
      if (this.memberId.length > 0) {
        try {
          await RingAutoSync.maybeAutoSync(this.context(), this.memberId, true);
        } catch (e) {
          // 同步失败不阻塞问候，后续文案会提示无实时数据
        }
      }
      this.morning = await this.api.morningCare();
      this.morningLoading = false;
      this.showMorningGreeting = true;
      if (!force) {
        await store.put('last_date', this.todayKey());
        await store.flush();
      }
      if (this.morningVoiceEnabled) {
        const voiceText = this.morning.voice_text ?? '';
        const text = voiceText.length > 0 ? voiceText : this.buildMorningVoiceText();
        Tts.speak(text, this.language);
      }
    } catch (e) {
      this.morningLoading = false;
    }
  }

  private closeMorningGreeting(): void {
    this.showMorningGreeting = false;
    Tts.stop();
  }

  private async setMorningVoice(enabled: boolean): Promise<void> {
    this.morningVoiceEnabled = enabled;
    try {
      const store = await preferences.getPreferences(this.context(), 'morning_greeting');
      await store.put('voice_enabled', enabled);
      await store.flush();
    } catch (e) {
      // ignore
    }
    if (!enabled) Tts.stop();
  }

  private async previewMorningVoice(): Promise<void> {
    this.morningPreviewBusy = true;
    try {
      const data = await this.api.morningCare();
      const voiceText = (data.voice_text ?? '').length > 0 ? (data.voice_text ?? '') : (data.greeting ?? '');
      await Tts.speak(voiceText, this.language);
    } catch (e) {
      // ignore
    }
    this.morningPreviewBusy = false;
  }

  private async openDailyCare(): Promise<void> {
    this.page = 'dailyCare';
    await this.loadTodayReminders();
    this.checkNapDetection();
  }

  private todayKey(): string {
    const now = new Date();
    return `${now.getFullYear()}-${this.pad2(now.getMonth() + 1)}-${this.pad2(now.getDate())}`;
  }

  private async isSleepModeToday(): Promise<boolean> {
    try {
      const store = await preferences.getPreferences(this.context(), 'reminder_store');
      const date = await store.get('sleep_date', '') as string;
      return date === this.todayKey();
    } catch (e) {
      return false;
    }
  }

  private cancelReminderTimers(): void {
    for (const timer of this.reminderTimers) {
      clearTimeout(timer);
    }
    this.reminderTimers = [];
  }

  private async loadTodayReminders(): Promise<void> {
    this.remindersLoading = true;
    try {
      const lastActiveIso = this.lastActivityAt > 0 ? new Date(this.lastActivityAt).toISOString() : '';
      const data = await this.api.remindersToday(this.memberId, this.language, lastActiveIso,
        this.sedentaryMinutes);
      this.todayRemindersData = data;
      this.dailyReminders = data.items ?? [];
      const tips = data.tips ?? [];
      this.reminderTips = tips.length > 0 ? tips : this.dailyReminders;
      this.updateSedentaryState();
      this.sleepModeToday = await this.isSleepModeToday();
      await this.publishSystemReminders();
      if (this.usingSystemReminders) {
        // 系统日程提醒已接管：关闭 App 内 setTimeout 避免同一条提醒弹两次
        this.cancelReminderTimers();
      } else {
        this.scheduleReminders();
      }
    } catch (e) {
      // ignore
    } finally {
      this.remindersLoading = false;
    }
  }

  private scheduleReminders(): void {
    this.cancelReminderTimers();
    if (this.sleepModeToday) return;
    const now = new Date();
    for (const item of this.dailyReminders) {
      const parts = (item.time ?? '').split(':');
      if (parts.length < 2) continue;
      const hour = Number(parts[0]);
      const minute = Number(parts[1]);
      if (Number.isNaN(hour) || Number.isNaN(minute)) continue;
      const fireAt = new Date(now.getFullYear(), now.getMonth(), now.getDate(), hour, minute, 0, 0);
      const delay = fireAt.getTime() - now.getTime();
      if (delay <= 0 || delay > 86400000) continue;
      const timer = setTimeout(() => {
        this.fireReminder(item);
      }, delay);
      this.reminderTimers.push(timer);
    }
  }

  private async fireReminder(item: ReminderItem): Promise<void> {
    if (await this.isSleepModeToday()) return;
    const kind = item.kind ?? '';
    const sleepLike = kind === 'sleep' || kind === 'wind_down';
    this.notifyEnabled = await Notify.isEnabled();
    if (!this.notifyEnabled) return;
    const title = this.textOf($r('app.string.h6_reminder_notify_title'));
    const bodyText = `${item.title ?? ''} ${item.body ?? ''}`.trim();
    const body = bodyText.length > 0 ? bodyText : (item.title ?? '');
    await Notify.publishReminder(title, body, item.id ?? '', item.checkin ?? '', sleepLike,
      this.textOf($r('app.string.h6_done')), this.textOf($r('app.string.h6_snooze')),
      this.textOf($r('app.string.h6_sleep_toggle')), this.textOf($r('app.string.h6_ignore')),
      this.reminderPage(item.kind ?? '', item.title ?? ''));
  }

  /** 通知与内容页对应：血压/心率/睡眠/血氧 → 健康状态；饮食/用药/自定义 → 今日方案。 */
  private reminderPage(kind: string, title: string): string {
    const key = `${kind} ${title}`.toLowerCase();
    if (key.includes('bp') || key.includes('blood') || key.includes('血压')
      || key.includes('heart') || key.includes('心率') || key.includes('sleep') || key.includes('睡眠')
      || key.includes('spo2') || key.includes('血氧') || key.includes('step') || key.includes('步数')) {
      return 'healthStatus';
    }
    return 'dailyCare';
  }

  private async fireReminderById(reminderId: string): Promise<void> {
    for (const item of this.dailyReminders) {
      if ((item.id ?? '') === reminderId) {
        await this.fireReminder(item);
        return;
      }
    }
  }

  private async doCheckin(checkinType: string): Promise<void> {
    try {
      await this.api.postCheckin(checkinType);
    } catch (e) {
      // ignore
    }
  }

  private async handleReminderAction(action: string, reminderId: string,
    checkinType: string): Promise<void> {
    if (action === 'done') {
      if (checkinType.length > 0) {
        await this.doCheckin(checkinType);
      }
      await this.cancelSystemReminder(reminderId);
      promptAction.showToast({ message: $r('app.string.h6_checkin_done') });
    } else if (action === 'ignore') {
      await this.cancelSystemReminder(reminderId);
    } else if (action === 'sleep') {
      this.sleepModeToday = true;
      this.cancelReminderTimers();
      await this.cancelAllSystemReminders();
      try {
        const store = await preferences.getPreferences(this.context(), 'reminder_store');
        await store.put('sleep_date', this.todayKey());
        await store.flush();
      } catch (e) {
        // ignore
      }
      promptAction.showToast({ message: $r('app.string.h6_sleep_on') });
    } else if (action === 'snooze') {
      await this.cancelSystemReminder(reminderId);
      const timer = setTimeout(() => {
        this.fireReminderById(reminderId);
      }, 15 * 60 * 1000);
      this.reminderTimers.push(timer);
      promptAction.showToast({ message: $r('app.string.h6_snooze_set') });
    }
  }

  private async checkNapDetection(): Promise<void> {
    const hour = new Date().getHours();
    if (hour < 13 || hour > 17) return;
    try {
      const store = await preferences.getPreferences(this.context(), 'daily_care_monitor');
      const date = await store.get('nap_date', '') as string;
      if (date === this.todayKey()) {
        this.napDetected = true;
        return;
      }
      const detected = await this.api.napStatus();
      if (detected) {
        this.napDetected = true;
        await store.put('nap_date', this.todayKey());
        await store.flush();
        promptAction.showToast({ message: $r('app.string.h6_nap_detected') });
      }
    } catch (e) {
      // ignore
    }
  }

  private async openReferral(): Promise<void> {
    this.page = 'referral';
    await this.loadReferral();
  }

  private async loadReferral(): Promise<void> {
    this.referralLoading = true;
    try {
      this.referral = await this.api.referralSummary();
      this.referralInvitees = await this.api.referralInvitees();
      await this.generateReferralQr();
    } catch (e) {
      this.referral = {};
      this.referralInvitees = [];
    } finally {
      this.referralLoading = false;
    }
  }

  private async copyReferral(): Promise<void> {
    const code = this.referral.code ?? '';
    const url = this.referral.share_url ?? '';
    const text = `${this.textOf($r('app.string.h6_referral_code'))}: ${code}
` +
      `${this.textOf($r('app.string.h6_referral_link'))}: ${url}`;
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      promptAction.showToast({ message: $r('app.string.h6_referral_copied') });
    } catch (e) {
      // ignore
    }
  }

  private openDatePicker(target: string): void {
    this.datePickerTarget = target;
    let current = '';
    if (target === 'onbBirth') current = this.onbBirth;
    else if (target === 'editBirth') current = this.editBirth;
    else if (target === 'checkup') current = this.checkupDateInput;
    else if (target === 'memberBirth') current = this.memberCreateBirth;
    const now = new Date();
    let year = now.getFullYear();
    let month = now.getMonth() + 1;
    let day = now.getDate();
    if (current.length >= 8) {
      const parts = current.split('-');
      if (parts.length === 3) {
        const y = Number(parts[0]);
        const m = Number(parts[1]);
        const d = Number(parts[2]);
        if (!Number.isNaN(y) && !Number.isNaN(m) && !Number.isNaN(d)) {
          year = y;
          month = m;
          day = d;
        }
      }
    }
    this.buildPickerRanges(year, month);
    const maxDay = this.pickerDays.length;
    if (day > maxDay) day = maxDay;
    this.pickerValue = [year.toString(), this.pad2(month), this.pad2(day)];
    this.showDatePicker = true;
  }

  private buildPickerRanges(year: number, month: number): void {
    const now = new Date();
    const years: string[] = [];
    for (let y = 1920; y <= now.getFullYear(); y++) {
      years.push(y.toString());
    }
    const months: string[] = [];
    for (let m = 1; m <= 12; m++) {
      months.push(this.pad2(m));
    }
    const days: string[] = [];
    const maxDay = new Date(year, month, 0).getDate();
    for (let d = 1; d <= maxDay; d++) {
      days.push(this.pad2(d));
    }
    this.pickerYears = years;
    this.pickerMonths = months;
    this.pickerDays = days;
  }

  private confirmDatePicker(): void {
    if (this.pickerValue.length < 3) {
      this.showDatePicker = false;
      return;
    }
    const formatted = `${this.pickerValue[0]}-${this.pickerValue[1]}-${this.pickerValue[2]}`;
    if (this.datePickerTarget === 'onbBirth') this.onbBirth = formatted;
    else if (this.datePickerTarget === 'editBirth') this.editBirth = formatted;
    else if (this.datePickerTarget === 'checkup') this.checkupDateInput = formatted;
    else if (this.datePickerTarget === 'memberBirth') this.memberCreateBirth = formatted;
    this.showDatePicker = false;
  }

  /** 无 member 的邀请用户先停在「待审核首页」，不要进引导/首页。 */
  private async resolveStartPage(): Promise<void> {
    if (this.loading) return;
    if (this.memberId.length > 0) return;
    try {
      const requests = await this.api.myInviteRequests();
      for (const request of requests) {
        if ((request.status ?? '') === 'pending') {
          this.pendingFamilyName = request.family_name ?? '';
          this.page = 'pendingHome';
          return;
        }
      }
      if (this.onboardingNeeded) {
        this.page = 'onboarding';
      }
    } catch (e) {
      // ignore
    }
  }

  // ===== 1.2.18：登录页 1:1 复刻 Android LoginActivity（activity_login.xml / LoginActivity.java）=====

  private loginRoleIsCoach(): boolean {
    return this.loginRole === 'coach';
  }

  private loginAccountHintText(): string {
    return this.loginRoleIsCoach()
      ? this.textOf($r('app.string.lp_coach_hint')) : this.textOf($r('app.string.lp_account_hint'));
  }

  private loginAccountFloat(): boolean {
    return this.phone.length > 0 || this.loginAccountFocus;
  }

  private loginPasswordFloat(): boolean {
    return this.password.length > 0 || this.loginPasswordFocus;
  }

  private openRegister(): void {
    this.error = '';
    if (this.loginRoleIsCoach()) {
      promptAction.showToast({ message: $r('app.string.lp_coach_unavailable') });
      return;
    }
    this.page = 'register';
  }

  @Builder
  private loginRoleChip(label: string, coach: boolean): void {
    Row() {
      Text(label).fontSize(11).fontWeight(FontWeight.Medium)
        .fontColor(this.loginRole === (coach ? 'coach' : 'user') ? '#FFFFFF' : COLOR_SUB)
    }
    .layoutWeight(1).height(44).justifyContent(FlexAlign.Center).borderRadius(24)
    .backgroundColor(this.loginRole === (coach ? 'coach' : 'user') ? COLOR_PURPLE : '#FFFFFF')
    .border({
      width: 1,
      color: this.loginRole === (coach ? 'coach' : 'user') ? COLOR_PURPLE : '#E6E3F4'
    })
    .onClick(() => {
      this.loginRole = coach ? 'coach' : 'user';
      this.error = '';
    })
  }

  @Builder
  private loginLanguageSheet(): void {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor('rgba(23,24,38,0.45)')
        .onClick(() => { this.loginLangVisible = false; })
      Column() {
        Text($r('app.string.lp_language'))
          .fontSize(16).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          .width('100%').textAlign(TextAlign.Center).padding({ top: 18, bottom: 10 })
        Scroll() {
          Column() {
            ForEach(this.languageCodes, (code: string, index: number) => {
              Row() {
                Text(this.languageLabels[index]).fontSize(14)
                  .fontColor(this.language === code ? COLOR_PURPLE : COLOR_INK)
                  .fontWeight(this.language === code ? FontWeight.Medium : FontWeight.Normal)
                  .layoutWeight(1).textAlign(TextAlign.Start)
                if (this.language === code) {
                  Text('✓').fontSize(14).fontColor(COLOR_PURPLE)
                }
              }
              .width('100%').height(46).padding({ left: 22, right: 22 })
              .onClick(() => {
                this.selectLanguage(code);
                this.loginLangVisible = false;
              })
            }, (code: string) => code)
          }.width('100%')
        }
        .constraintSize({ maxHeight: 414 })
        .scrollBar(BarState.Off)
        Row() {
          Text($r('app.string.h6_cancel')).fontSize(14).fontColor(COLOR_SUB)
        }
        .width('100%').height(52).justifyContent(FlexAlign.Center)
        .border({ width: { top: 1 }, color: '#F0EEF8' })
        .onClick(() => { this.loginLangVisible = false; })
      }
      .width('100%')
      .backgroundColor('#FFFFFF')
      .borderRadius({ topLeft: 24, topRight: 24 })
      .constraintSize({ maxHeight: '75%' })
    }
    .width('100%').height('100%')
  }

  @Builder
  private loginView(): void {
    Stack({ alignContent: Alignment.Bottom }) {
      Scroll() {
        Column() {
          // 头像：72 圆形渐变 + 38 叶形 logo（bg_avatar + ic_logo_leaf，tint care_purple_deep）
          Stack() {
            Image($r('app.media.ic_logo_leaf')).width(38).height(38).objectFit(ImageFit.Contain)
              .draggable(false)
          }
          .width(72).height(72).borderRadius(36)
          .linearGradient({
            angle: 0,
            colors: [['#DCD5FF', 0.0], ['#C9C0FF', 1.0]]
          })
          // 品牌：22sp medium + CARE CLOUD 9sp letterSpacing 0.22em
          Text($r('app.string.lp_brand')).fontSize(22).fontWeight(FontWeight.Medium)
            .letterSpacing(0.44).fontColor(COLOR_INK).margin({ top: 16 })
          Text($r('app.string.lp_brand_en')).fontSize(9).fontWeight(FontWeight.Medium)
            .letterSpacing(1.98).fontColor(COLOR_MUTED).margin({ top: 4 })
          // 标题：34sp medium 两行，行距 2dp（Noto 行高 1.448em + 2dp ≈ 51）
          Text($r('app.string.lp_title')).fontSize(34).fontWeight(FontWeight.Medium)
            .lineHeight(51).fontColor(COLOR_INK).width('100%').textAlign(TextAlign.Start)
            .margin({ top: 30 })
          // 副标题：13sp，行距 5dp（13*1.448+5 ≈ 24）
          Text($r('app.string.lp_sub')).fontSize(13).lineHeight(24).fontColor(COLOR_SUB)
            .width('100%').textAlign(TextAlign.Start).margin({ top: 10 })
          // 角色 chip：用户端 / 康养师端（等宽、44 高、圆角 24）
          Row({ space: 8 }) {
            this.loginRoleChip(this.textOf($r('app.string.lp_role_user')), false)
            this.loginRoleChip(this.textOf($r('app.string.lp_role_coach')), true)
          }
          .width('100%').height(44).margin({ top: 20 })
          // 登录卡片：白底 / 圆角 28 / 1dp care_border / padding 20
          Column() {
            Text($r('app.string.lp_welcome_back')).fontSize(9).fontWeight(FontWeight.Medium)
              .letterSpacing(1.44).fontColor(COLOR_PURPLE)
            Text($r('app.string.lp_card_title')).fontSize(20).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK).margin({ top: 4 })
            // 账号（outlined + 浮动 label）
            Stack({ alignContent: Alignment.TopStart }) {
              TextInput({
                placeholder: this.loginAccountFloat() ? '' : this.loginAccountHintText(),
                text: this.phone
              })
                .type(InputType.Normal)
                .fontSize(14).fontColor(COLOR_INK)
                .placeholderColor(COLOR_MUTED).placeholderFont({ size: 14 })
                .height(56).width('100%')
                .padding({ left: 16, right: 16 })
                .backgroundColor('#FFFFFF')
                .border({
                  width: this.loginAccountFocus ? 2 : 1,
                  color: this.loginAccountFocus ? COLOR_PURPLE : '#949494',
                  radius: 18
                })
                .caretColor(COLOR_PURPLE)
                .enterKeyType(EnterKeyType.Next)
                .onChange((value: string) => { this.phone = value; })
                .onFocus(() => { this.loginAccountFocus = true; })
                .onBlur(() => { this.loginAccountFocus = false; })
              if (this.loginAccountFloat()) {
                Text(this.loginAccountHintText()).fontSize(12)
                  .fontColor(this.loginAccountFocus ? COLOR_PURPLE : COLOR_SUB)
                  .backgroundColor('#FFFFFF').padding({ left: 4, right: 4 })
                  .offset({ x: 14, y: -9 })
              }
            }
            .width('100%').height(56).margin({ top: 16 })
            // 密码（outlined + 浮动 label + 右侧眼睛）
            Stack({ alignContent: Alignment.TopStart }) {
              TextInput({
                placeholder: this.loginPasswordFloat() ? '' : this.textOf($r('app.string.lp_password_hint')),
                text: this.password
              })
                .type(this.loginPasswordVisible ? InputType.Normal : InputType.Password)
                .showPasswordIcon(false)
                .fontSize(14).fontColor(COLOR_INK)
                .placeholderColor(COLOR_MUTED).placeholderFont({ size: 14 })
                .height(56).width('100%')
                .padding({ left: 16, right: 48 })
                .backgroundColor('#FFFFFF')
                .border({
                  width: this.loginPasswordFocus ? 2 : 1,
                  color: this.loginPasswordFocus ? COLOR_PURPLE : '#949494',
                  radius: 18
                })
                .caretColor(COLOR_PURPLE)
                .enterKeyType(EnterKeyType.Done)
                .onChange((value: string) => { this.password = value; })
                .onFocus(() => { this.loginPasswordFocus = true; })
                .onBlur(() => { this.loginPasswordFocus = false; })
                .onSubmit(() => { this.login(); })
              if (this.loginPasswordFloat()) {
                Text($r('app.string.lp_password_hint')).fontSize(12)
                  .fontColor(this.loginPasswordFocus ? COLOR_PURPLE : COLOR_SUB)
                  .backgroundColor('#FFFFFF').padding({ left: 4, right: 4 })
                  .offset({ x: 14, y: -9 })
              }
              // Android 同款可见眼睛图标（Material visibility / visibility_off）
              Image(this.loginPasswordVisible ? $r('app.media.ic_eye_off') : $r('app.media.ic_eye_open'))
                .width(24).height(24)
                .position({ right: 14, top: 16 })
                .draggable(false)
                .onClick(() => { this.loginPasswordVisible = !this.loginPasswordVisible; })
            }
            .width('100%').height(56).margin({ top: 12 })
            // 连接设置：服务器地址行（默认隐藏，点击底部「连接设置」展开）
            if (this.loginShowServer) {
              TextInput({ placeholder: $r('app.string.lp_server_hint'), text: this.loginServer })
                .fontSize(12).height(50).width('100%')
                .padding({ left: 14, right: 14 })
                .backgroundColor('#FFFFFF')
                .border({ width: 1, color: '#949494', radius: 16 })
                .caretColor(COLOR_PURPLE)
                .onChange((value: string) => { this.loginServer = value; })
                .margin({ top: 12 })
            }
            // 主按钮：可见药丸 42 高（Android MaterialButton 54 布局含上下 6dp inset）
            Row() {
              Text(this.submitting ? this.textOf($r('app.string.lp_action_loading'))
                : this.textOf($r('app.string.lp_action')))
                .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
            }
              .width('100%').height(42).borderRadius(21).justifyContent(FlexAlign.Center)
              .backgroundColor(COLOR_PURPLE)
              .shadow({ radius: 8, color: 'rgba(32,33,47,0.18)', offsetY: 2 })
              .margin({ top: 24 })
              .onClick(() => { this.login(); })
            if (this.error.length > 0) {
              Text(localizeError(this.error)).fontSize(12).fontColor(COLOR_RED)
                .width('100%').textAlign(TextAlign.Center).margin({ top: 16 })
            }
            // 第一次来？注册新账号 / 注册康养师
            Row({ space: 4 }) {
              Text($r('app.string.lp_first_time')).fontSize(11).fontColor(COLOR_MUTED)
              Text(this.loginRoleIsCoach() ? this.textOf($r('app.string.lp_register_coach'))
                : this.textOf($r('app.string.lp_register')))
                .fontSize(11).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE)
                .onClick(() => { this.openRegister(); })
            }
            .width('100%').justifyContent(FlexAlign.Center).margin({ top: 22 })
          }
          .alignItems(HorizontalAlign.Start)
          .padding(20).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(28)
          .border({ width: 1, color: COLOR_BORDER })
          .margin({ top: 26 })
          // 底部：语言 / 连接设置 / 免责声明
          Text($r('app.string.lp_language')).fontSize(11).fontColor(COLOR_SUB)
            .padding(8).margin({ top: 8 })
            .onClick(() => { this.loginLangVisible = true; })
          Text($r('app.string.lp_connection')).fontSize(11).fontColor(COLOR_SUB)
            .padding(8).margin({ top: 14 })
            .onClick(() => { this.loginShowServer = !this.loginShowServer; })
          Text($r('app.string.lp_disclaimer')).fontSize(9).fontColor(COLOR_MUTED)
            .width('100%').textAlign(TextAlign.Center).lineHeight(17)
            .margin({ top: 18 })
        }
        .width('100%')
        .padding({ left: 28, right: 28, top: 48, bottom: 32 })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%').height('100%')
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.None)
      if (this.loginLangVisible) {
        this.loginLanguageSheet()
      }
    }
    .width('100%').height('100%')
    .linearGradient({
      angle: 135,
      colors: [['#F3F0FF', 0.0], ['#FBF8FF', 0.5], ['#F1FBF9', 1.0]]
    })
  }

  // ===================== 1.2.18 首页 / 我的页 1:1 对齐 Android =====================

  private showSafetyBoundary(): void {
    AlertDialog.show({
      title: '安全边界与能力说明',
      message: 'AI 康养师能做什么\n看得懂检查报告、判断身体不适的轻重、给居家养护与体质调理建议、陪你说说话。\n\n'
        + 'AI 康养师不做什么\n不开药、不改医嘱、不下诊断结论、不推销保健品；出现急症请立即拨打 120。\n\n'
        + '隐私与来源\n健康数据默认不共享，授权可随时撤回；关键建议标注参考来源与更新时间。',
      primaryButton: {
        value: '知道了',
        action: () => {}
      },
      secondaryButton: {
        value: '隐私设置',
        action: () => { this.page = 'consentPrivacy'; this.consentRefreshStatus(); }
      }
    });
  }

  private hpGreetingSub(): string {
    const status = this.morning.status_lines ?? [];
    if (status.length > 0) return status[0];
    const advice = this.morning.advice ?? [];
    if (advice.length > 0) return advice[0];
    return this.textOf($r('app.string.hp_greet_sub'));
  }

  private hpGreeting(): string {
    const hour = new Date().getHours();
    let resource = $r('app.string.hp_greeting_morning');
    if (hour < 6) resource = $r('app.string.hp_greeting_night');
    else if (hour < 11) resource = $r('app.string.hp_greeting_morning');
    else if (hour < 14) resource = $r('app.string.hp_greeting_noon');
    else if (hour < 18) resource = $r('app.string.hp_greeting_afternoon');
    else resource = $r('app.string.hp_greeting_evening');
    const name = this.accountName.length > 0 ? this.accountName
      : this.textOf($r('app.string.hp_care_user'));
    return `${this.textOf(resource)}, ${name}`;
  }

  private hpHeroDateLabel(): string {
    const raw = (this.guidance.date ?? '').trim();
    let date = raw.length > 0 ? raw.replace(/-/g, '/') : this.todayDateString().replace(/-/g, '/');
    return `${date}${this.textOf($r('app.string.hp_home_date_suffix'))}`;
  }

  private hpUpdatedLabel(): string {
    if (this.homeUpdatedLabel.length === 0) return this.textOf($r('app.string.hp_home_waiting_sync'));
    return this.homeUpdatedLabel;
  }

  /** 所有指标都无数据时显示同步提示（对齐 Android tvMetricsHint）。 */
  private hpMetricsAllEmpty(): boolean {
    const cells = this.homeMetricCells();
    if (cells.length === 0) return true;
    for (const cell of cells) {
      if (cell.value.length > 0 && cell.value !== '--') return false;
    }
    return true;
  }

  private hpBatteryLabel(): string {
    return this.ringBattery > 0
      ? this.tpl($r('app.string.hp_home_battery_label'), [`${this.ringBattery}`])
      : this.textOf($r('app.string.hp_home_battery_none'));
  }

  /** 智能穿戴设备状态行（对齐 Android ProfileFragment.updateRingStatus）。 */
  private hpWearableStatus(): string {
    const name = this.bleConnectedName.length > 0 ? this.bleConnectedName
      : this.textOf($r('app.string.hp_wearable_connected_generic'));
    if (this.ringConnected) {
      if (this.ringBattery > 0 && this.ringBattery <= 20) {
        return this.tpl($r('app.string.hp_wearable_low_battery'), [`${name}`, `${this.ringBattery}`]);
      }
      if (this.ringBattery > 0) {
        return this.tpl($r('app.string.hp_wearable_connected_battery'), [`${name}`, `${this.ringBattery}`]);
      }
      return this.tpl($r('app.string.hp_wearable_connected_battery_unknown'), [`${name}`]);
    }
    return this.textOf($r('app.string.hp_care_device_disconnected'));
  }

  private hpWearableStatusColor(): string {
    if (this.ringConnected) {
      return (this.ringBattery > 0 && this.ringBattery <= 20) ? COLOR_HERMES : COLOR_GREEN;
    }
    return COLOR_MUTED;
  }

  private hpMetricIcon(type: string): Resource {
    if (type === 'heart_rate') return $r('app.media.hp_heart_sos');
    if (type === 'blood_pressure') return $r('app.media.hp_shield_sos');
    if (type === 'spo2') return $r('app.media.hp_sparkle_purple');
    if (type === 'hrv') return $r('app.media.hp_gear_purple');
    if (type === 'temperature') return $r('app.media.hp_heart_orange');
    if (type === 'stress') return $r('app.media.hp_shield_orange');
    if (type === 'sleep') return $r('app.media.hp_folder_purple');
    if (type === 'active_energy') return $r('app.media.hp_sparkle_orange');
    return $r('app.media.hp_watch_green');
  }

  private hpMetricIconBg(type: string): string {
    if (type === 'spo2' || type === 'hrv' || type === 'sleep') return COLOR_LAVENDER;
    if (type === 'steps' || type === 'distance') return COLOR_MINT;
    return COLOR_PEACH;
  }

  private hpOpenVoiceInquiry(): void {
    this.page = 'voiceFull';
    setTimeout(() => { this.startVoiceInput(); }, 350);
  }

  @Builder
  private hpQuickAction(icon: Resource, label: ResourceStr, circleBg: string, target: string): void {
    Column() {
      Stack() {
        Image(icon).width(18).height(18)
      }
      .width(36).height(36).borderRadius(18).backgroundColor(circleBg)
      Text(label).fontSize(10).fontColor(COLOR_INK).margin({ top: 7 })
    }
    .width(92).height(94).justifyContent(FlexAlign.Center)
    .backgroundColor(COLOR_CARD).borderRadius(24)
    .border({ width: 1, color: COLOR_BORDER })
    .onClick(() => {
      if (target === 'voice') {
        this.hpOpenVoiceInquiry();
      } else if (target === 'records') {
        this.page = 'records';
        this.loadHealthStatus(false);
      } else if (target === 'reminder') {
        this.page = 'dailyCare';
      } else if (target === 'family') {
        this.page = 'family';
      } else {
        this.page = 'settings';
      }
    })
  }

  /** 首页导航：Android 悬浮胶囊底栏（4 tab + 中央语音按钮）。 */
  @Builder
  private hpNavItem(iconOn: Resource, iconOff: Resource, label: ResourceStr, target: string): void {
    Column() {
      Image(this.page === target ? iconOn : iconOff).width(24).height(24)
      Text(label).fontSize(10).margin({ top: 3 })
        .fontColor(this.page === target ? COLOR_PURPLE : COLOR_SUB)
        .fontWeight(this.page === target ? FontWeight.Medium : FontWeight.Normal)
    }
    .layoutWeight(1).height(62).justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (this.page === 'archive') {
        this.stopArchiveAutoRefresh();
      }
      this.page = target;
      if (target === 'home') {
        this.ringConnected = RingSdk.isConnected();
        this.loadHomeSummary();
      } else if (target === 'records') {
        this.loadHealthStatus(false);
      }
    })
  }

  /** 首页 hero 的时段准则卡（结构对齐 Android renderGuidanceBox）。 */
  @Builder
  private hpGuidanceBox(): void {
    Column() {
      Text(this.guidanceSlotTag())
        .fontSize(9).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE_DEEP)
      AiProgressRow({ running: this.guidanceLoading, template: this.textOf($r('app.string.an_guidance')) })
      if (!this.guidanceLoading) {
        Text((this.guidance.headline ?? '').length > 0 ? (this.guidance.headline ?? '')
          : this.textOf($r('app.string.hp_hero_body')))
          .fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          .lineHeight(21).margin({ top: 8 })
        ForEach(this.guidanceAdviceRows(), (advice: GuidanceAdvice) => {
          Column() {
            if ((advice.title ?? '').length > 0) {
              Text(advice.title ?? '').fontSize(10).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE_DEEP)
            }
            if ((advice.body ?? '').length > 0) {
              Text(advice.body ?? '').fontSize(11).fontColor(COLOR_INK).lineHeight(17)
                .margin({ top: 2 })
            }
          }
          .alignItems(HorizontalAlign.Start).width('100%').margin({ top: 8 })
        }, (advice: GuidanceAdvice, index: number) => `gd-adv-${index}`)
        if ((this.guidance.exercise ?? '').length > 0) {
          Column() {
            Text(this.textOf($r('app.string.g_exercise'))).fontSize(10).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE)
            Text(this.guidance.exercise ?? '').fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          }
          .alignItems(HorizontalAlign.Start).width('100%').margin({ top: 8 })
        }
        if ((this.guidance.watch ?? []).length > 0) {
          Column() {
            Text(this.textOf($r('app.string.g_watch'))).fontSize(10).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE)
            Text((this.guidance.watch ?? []).join(this.textOf($r('app.string.w_list_sep'))))
              .fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          }
          .alignItems(HorizontalAlign.Start).width('100%').margin({ top: 8 })
        }
        if (this.guidanceUpdatedLabel().length > 0) {
          Text(this.guidanceUpdatedLabel()).fontSize(8).fontColor(COLOR_MUTED).margin({ top: 8 })
        }
      }
    }
    .alignItems(HorizontalAlign.Start).width('100%')
    .padding({ left: 18, right: 18, top: 14, bottom: 14 })
    .backgroundColor('#F2FFFFFF').borderRadius(20)
    .margin({ top: 12 })
  }

  private guidanceSlotTag(): string {
    const tag = this.textOf($r('app.string.hp_gd_ai_tag'));
    const slot = this.guidance.slot;
    if (slot === undefined) {
      // 本地 4 时段兜底，避免旧缓存只显示“时段康养建议”没有具体时间。
      const h = new Date().getHours();
      let label = '晨间养护'; let start = '07:00'; let end = '12:00';
      if (h < 7) { label = '晚间养护'; start = '20:00'; end = '07:00'; }
      else if (h < 12) { label = '晨间养护'; start = '07:00'; end = '12:00'; }
      else if (h < 16) { label = '午间养护'; start = '12:00'; end = '16:00'; }
      else if (h < 20) { label = '午后养护'; start = '16:00'; end = '20:00'; }
      else { label = '晚间养护'; start = '20:00'; end = '07:00'; }
      return `${tag} · ${label} ${start}-${end}`;
    }
    const label = slot.label ?? slot.period ?? '';
    const start = slot.start ?? '';
    const end = slot.end ?? '';
    const range = (start.length > 0 && end.length > 0) ? `${start}-${end}` : '';
    const suffix = [label, range].filter((s: string) => s.length > 0).join(' ');
    return suffix.length > 0 ? `${tag} · ${suffix}` : tag;
  }

  private guidanceAdviceRows(): GuidanceAdvice[] {
    const list = this.guidance.slot_advice;
    if (list === undefined) return [];
    return list.slice(0, 3);
  }

  private guidanceUpdatedLabel(): string {
    const generated = this.formatMetricTime(this.guidance.generated_at ?? '');
    if (generated.length > 0) {
      return this.tpl($r('app.string.hp_updated_prefix'), [`${generated}`]);
    }
    const nextAt = this.formatMetricTime(this.guidance.next_update_at ?? '');
    if (nextAt.length > 0) {
      return this.tpl($r('app.string.hp_updated_prefix'), [`${nextAt}`]);
    }
    return this.guidance.date !== undefined && (this.guidance.date ?? '').length > 0
      ? this.tpl($r('app.string.hp_updated_prefix'), [`${(this.guidance.date ?? '').replace(/-/g, '/')}`]) : '';
  }

  @Builder
  private topBar(): void {
    Row() {
      Stack() {
        Text(this.accountName.length > 0 ? this.accountName.substring(0, 1) : '灵')
          .fontSize(18).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
      }
      .width(46).height(46).borderRadius(23)
      .linearGradient({ angle: 0, colors: [['#DCD5FF', 0.0], ['#C9C0FF', 1.0]] })
      Column({ space: 2 }) {
        Text(this.hpGreeting()).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.hpGreetingSub()).fontSize(10).fontColor(COLOR_SUB).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
      Stack() {
        Image($r('app.media.hp_more_ink')).width(19).height(19)
      }
      .width(42).height(42).borderRadius(21).backgroundColor(COLOR_CARD)
      .border({ width: 1, color: COLOR_BORDER })
      .margin({ right: 8 })
      .onClick(() => { this.page = 'settings'; })
      Stack({ alignContent: Alignment.TopEnd }) {
        Image($r('app.media.hp_bell_ink')).width(20).height(20)
        Column()
          .width(7).height(7).borderRadius(4).backgroundColor(COLOR_ONLINE_GREEN)
          .margin({ top: 10, right: 10 })
      }
      .width(42).height(42).borderRadius(21).backgroundColor(COLOR_CARD)
      .border({ width: 1, color: COLOR_BORDER })
      .onClick(() => { this.page = 'dailyCare'; })
    }
    .width('100%').alignItems(VerticalAlign.Center)
  }

  private weatherEyebrow(): string {
    const hour = new Date().getHours();
    if (hour < 9) return '清晨 · 天气与穿衣';
    if (hour < 12) return '上午 · 天气与穿衣';
    if (hour < 14) return '午间 · 天气与穿衣';
    if (hour < 18) return '午后 · 天气与穿衣';
    if (hour < 21) return '傍晚 · 天气与穿衣';
    return '夜间 · 天气与穿衣';
  }

  private weatherEmoji(): string {
    const hour = new Date().getHours();
    const night = hour < 6 || hour >= 19;
    const desc = this.weatherDesc;
    if (desc.includes('雷')) return '⛈️';
    if (desc.includes('雪')) return '❄️';
    if (desc.includes('雨')) return '🌧️';
    if (desc.includes('雾')) return '🌫️';
    if (desc.includes('阴') || desc.includes('云')) return night ? '☁️' : '⛅';
    return night ? '🌙' : '☀️';
  }

  private async loadWeather(): Promise<void> {
    const info: WeatherInfo | null = await fetchWeather();
    if (!info) return;
    this.weatherCity = info.city;
    this.weatherTemp = `${Math.round(info.temperature)}°`;
    this.weatherDesc = `${info.description} · 体感 ${Math.round(info.apparent)}°`;
    this.weatherMeta = `最高 ${Math.round(info.high)}° / 最低 ${Math.round(info.low)}°`
      + (info.rain >= 0 ? ` · 降雨 ${Math.round(info.rain)}%` : '')
      + (info.air.length > 0 ? ` · ${info.air}` : '');
    this.weatherAdvice = info.advice;
    const now = new Date();
    this.weatherUpdated = `更新于 ${this.pad2(now.getHours())}:${this.pad2(now.getMinutes())}`;
    this.weatherLoaded = true;
  }

  @Builder
  private weatherCard(): void {
    if (this.weatherLoaded) {
      Column() {
        Row() {
          Column() {
            Text(this.weatherEyebrow()).fontSize(9).fontColor(COLOR_PURPLE_DEEP)
            Text(this.weatherCity).fontSize(12).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
              .margin({ top: 4 })
            Text(this.weatherDesc).fontSize(10).fontColor(COLOR_SUB).margin({ top: 4 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text(this.weatherTemp).fontSize(30).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        }.width('100%').alignItems(VerticalAlign.Center)
        Text(this.weatherEmoji()).fontSize(28).margin({ top: 2 }).alignSelf(ItemAlign.End)
        Text(this.weatherMeta).fontSize(9).fontColor(COLOR_MUTED).margin({ top: 4 })
        Text(this.weatherAdvice).fontSize(11).fontColor(COLOR_INK).lineHeight(17).margin({ top: 10 })
        Text(this.weatherUpdated).fontSize(8).fontColor(COLOR_MUTED).margin({ top: 6 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%').padding(16).borderRadius(22)
      .linearGradient({ angle: 90, colors: [['#EAF8F4', 0.0], ['#EEF6FF', 1.0]] })
      .margin({ top: 14 })
    }
  }

  @Builder
  private homeSosBar(): void {
    Row({ space: 10 }) {
      Image($r('app.media.hp_heart_sos')).width(18).height(18)
      Column() {
        Text($r('app.string.care_sos')).fontSize(13).fontWeight(FontWeight.Medium).fontColor(COLOR_HERMES)
        Text($r('app.string.care_sos_hint')).fontSize(9).fontColor(COLOR_SUB).margin({ top: 2 })
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Text('›').fontSize(18).fontColor(COLOR_HERMES)
    }
    .width('100%').padding(14).backgroundColor('#FFF4EC').borderRadius(18)
    .border({ width: 1, color: '#F7C9A9' }).margin({ top: 12 })
    .onClick(() => { this.confirmSos(); })
  }

  @Builder
  private homeQuickRow(): void {
    Row({ space: 8 }) {
      this.homeQuickItem($r('app.media.hp_folder_purple'), '检查报告', 'checkups', '')
      this.homeQuickItem($r('app.media.hp_family_purple'), '家人', 'familyRecords', '')
      this.homeQuickItem($r('app.media.hp_watch_purple'), '设备', 'ring', this.hpWearableStatus())
      this.homeQuickItem($r('app.media.hp_bell_ink'), '今日提醒', 'dailyCare', '')
    }
    .width('100%').margin({ top: 12 })
  }

  @Builder
  private homeQuickItem(icon: Resource, label: string, target: string, status: string): void {
    Column({ space: 6 }) {
      Stack() {
        Image(icon).width(18).height(18)
      }
      .width(38).height(38).borderRadius(19).backgroundColor(COLOR_LAVENDER)
      Text(label).fontSize(10).fontColor(COLOR_INK)
      if (status.length > 0) {
        Text(status).fontSize(8).fontColor(COLOR_MUTED).maxLines(1)
      }
    }
    .layoutWeight(1).height(76).justifyContent(FlexAlign.Center)
    .backgroundColor(COLOR_CARD).borderRadius(18)
    .border({ width: 1, color: COLOR_BORDER })
    .onClick(() => {
      if (target === 'familyRecords') this.openFamilyRecords();
      else this.page = target;
    })
  }

  @Builder
  private homeView(): void {
    Scroll() {
      Column({ space: 0 }) {
        this.topBar()
        this.homeSosBar()
        this.weatherCard()
        this.homeQuickRow()
        this.myCareCard()
        this.homeHealthCard()
        this.dailyReportCard()
        Text($r('app.string.hp_footer_home')).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').textAlign(TextAlign.Center).lineHeight(13)
          .margin({ top: 18 })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 22, bottom: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').height('100%')
    .backgroundColor(COLOR_BG).scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  @Builder
  private myCareCard(): void {
    Row() {
      Stack() {
        Image($r('app.media.hp_leaf_purple')).width(22).height(22)
      }
      .width(44).height(44).borderRadius(22)
      .backgroundColor(COLOR_LAVENDER)
      Column() {
        Text($r('app.string.hp_my_care_title')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
        Text($r('app.string.hp_my_care_sub')).fontSize(10).fontColor(COLOR_SUB).margin({ top: 3 })
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
      Text('›').fontSize(18).fontColor(COLOR_MUTED)
    }
    .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .backgroundColor(COLOR_CARD).borderRadius(22)
    .border({ width: 1, color: COLOR_BORDER })
    .margin({ top: 14 })
    .onClick(() => { this.openDailyGuidance(); })
  }

  /** 今日陪伴四行：[label, status, done(1/0)]。数据来自现有提醒/上报状态，不新增后端调用。 */
  private hpCompanionRows(): string[][] {
    const done = this.textOf($r('app.string.hp_companion_done'));
    const todo = this.textOf($r('app.string.hp_companion_todo'));
    const greeted = (this.morning.greeting ?? '').length > 0;
    const morning: string[] = [this.textOf($r('app.string.hp_companion_morning')),
      greeted ? this.textOf($r('app.string.hp_companion_greeted'))
        : this.textOf($r('app.string.hp_companion_pending_greet')),
      greeted ? '1' : '0'];
    const nap: string[] = [this.textOf($r('app.string.hp_companion_nap')),
      this.napDetected ? done : todo, this.napDetected ? '1' : '0'];
    const dinnerDone = this.drDinner.trim().length > 0;
    const dinner: string[] = [this.textOf($r('app.string.hp_companion_dinner')),
      dinnerDone ? done : todo, dinnerDone ? '1' : '0'];
    const sleepDone = this.sleepModeToday || this.drSleepFeeling.trim().length > 0;
    const sleep: string[] = [this.textOf($r('app.string.hp_companion_sleep')),
      sleepDone ? done : todo, sleepDone ? '1' : '0'];
    return [morning, nap, dinner, sleep];
  }

  @Builder
  private chatView(): void {
    Column() {
      // ===== 顶部栏：44 渐变圆叶标 + 康养问询 + 在线点 + 副标题 + 历史/档案（对齐 Android fragment_chat.xml） =====
      Row() {
        Stack() {
          Image($r('app.media.hp_chat_leaf_24')).width(24).height(24)
        }
        .width(44).height(44).borderRadius(22)
        .linearGradient({ angle: 0, colors: [['#DCD5FF', 0.0], ['#C9C0FF', 1.0]] })
        Column() {
          Row() {
            Text($r('app.string.hp_chat_title')).fontSize(17).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK)
            Column().width(6).height(6).borderRadius(3).backgroundColor(COLOR_ONLINE_GREEN)
              .margin({ left: 6 })
          }.alignItems(VerticalAlign.Center)
          Text($r('app.string.hp_chat_sub')).fontSize(10).fontColor(COLOR_SUB)
            .margin({ top: 2 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
        Stack() {
          Image($r('app.media.hp_chat_hist_ink')).width(19).height(19)
        }
        .width(40).height(40).borderRadius(20).backgroundColor(COLOR_CARD)
        .border({ width: 1, color: COLOR_BORDER }).margin({ right: 8 })
        .onClick(() => {
          this.showChatSessions = !this.showChatSessions;
          this.chatMoreOpen = false;
          if (this.showChatSessions) this.loadChatSessions();
        })
        Stack() {
          Image($r('app.media.hp_chat_records_ink')).width(19).height(19)
        }
        .width(40).height(40).borderRadius(20).backgroundColor(COLOR_CARD)
        .border({ width: 1, color: COLOR_BORDER }).margin({ right: 8 })
        .onClick(() => { this.page = 'records'; })
        Stack() {
          Text('⋯').fontSize(18).fontColor(COLOR_INK)
        }
        .width(40).height(40).borderRadius(20).backgroundColor(COLOR_CARD)
        .border({ width: 1, color: COLOR_BORDER })
        .onClick(() => {
          this.chatMoreOpen = !this.chatMoreOpen;
          this.showChatSessions = false;
        })
      }
      .width('100%').padding({ left: 20, right: 20, top: 20, bottom: 12 })
      .alignItems(VerticalAlign.Center)
      // ===== 更多功能面板（保留成员/思考/健康卡/安全升级/新会话，Android 无此层，收起时与 Android 一致） =====
      if (this.chatMoreOpen) {
        Column({ space: 8 }) {
          Row() {
            Text('···').fontSize(12).fontColor(COLOR_SUB).layoutWeight(1)
            Text($r('app.string.hp_more')).fontSize(11).fontColor(COLOR_PURPLE)
              .onClick(() => { this.chatMoreOpen = false; })
          }.width('100%')
          Row({ space: 8 }) {
            Text(this.textOf($r('app.string.hui_8adb086c297e'))).fontSize(10)
              .fontColor('#FFFFFF').backgroundColor(COLOR_PURPLE)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(12)
              .onClick(() => { this.newChat(); this.chatMoreOpen = false; })
            Text(this.textOf($r('app.string.hui_28ff5ffe95bb'))).fontSize(10)
              .fontColor(this.showChatHealth ? '#FFFFFF' : COLOR_PURPLE)
              .backgroundColor(this.showChatHealth ? COLOR_PURPLE : '#F4F2FF')
              .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(12)
              .onClick(() => { this.showChatHealth = !this.showChatHealth; })
            Text(this.enableThinking ? '思考开' : '思考关').fontSize(10)
              .fontColor(this.enableThinking ? '#FFFFFF' : COLOR_PURPLE)
              .backgroundColor(this.enableThinking ? COLOR_PURPLE : '#F4F2FF')
              .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(12)
              .onClick(() => { this.enableThinking = !this.enableThinking; })
            Text(this.textOf($r('app.string.hui_c33ca2dc8099'))).fontSize(10)
              .fontColor('#B42318').backgroundColor('#FEF3F2')
              .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(12)
              .onClick(() => { this.openEscalation(); this.chatMoreOpen = false; })
            if (this.familyMembers.length > 1) {
              Text(this.textOf($r('app.string.hui_c1ee9f019045'))).fontSize(10)
                .fontColor(this.chatMemberPicker ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(this.chatMemberPicker ? COLOR_PURPLE : '#F4F2FF')
                .padding({ left: 10, right: 10, top: 6, bottom: 6 }).borderRadius(12)
                .onClick(() => { this.chatMemberPicker = !this.chatMemberPicker; })
            }
          }.width('100%')
          if (this.chatMemberPicker) {
            Row({ space: 6 }) {
              ForEach(this.familyMembers, (member: FamilyMemberInfo) => {
                Text(member.name ?? '成员').fontSize(10)
                  .fontColor(member.id === this.memberId ? '#FFFFFF' : COLOR_PURPLE)
                  .backgroundColor(member.id === this.memberId ? COLOR_PURPLE : '#F4F2FF')
                  .padding({ left: 10, right: 10, top: 5, bottom: 5 }).borderRadius(12)
                  .onClick(() => { this.switchChatMember(member); })
              }, (member: FamilyMemberInfo, index: number) => member.id ?? `${index}`)
              Blank()
              Text($r('app.string.hui_6c14bd7f6f9e')).fontSize(10).fontColor(COLOR_SUB)
                .onClick(() => { this.chatMemberPicker = false; })
            }.width('100%')
          }
          if (this.showChatHealth) {
            Column({ space: 4 }) {
              Row() {
                Text(this.tpl($r('app.string.tpl_completeness'), [`${this.completeness}`]))
                  .fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
                Text($r('app.string.view_records')).fontSize(9).fontColor(COLOR_PURPLE)
                  .onClick(() => { this.page = 'records'; })
              }.width('100%')
              if (this.missing.length > 0) {
                Text(this.tpl($r('app.string.tpl_missing_prefix'), [`${this.missing.join(this.textOf($r('app.string.w_list_sep')))}`]))
                  .fontSize(9).fontColor('#B65A1C')
              }
              if ((this.persona.summary ?? '').length > 0) {
                Text(this.persona.summary ?? '').fontSize(10).fontColor(COLOR_SUB).maxLines(2)
              }
              Text(this.tpl($r('app.string.tpl_recent_checkup'), [`${this.latestCheckup()?.checkup_date ?? this.textOf($r('app.string.w_none'))}`, `${(this.dossier.documents ?? []).length}`]))
                .fontSize(9).fontColor(COLOR_SUB)
            }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
            .backgroundColor('#F2EFFF').borderRadius(14)
          }
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(14).backgroundColor(COLOR_CARD)
        .borderRadius(20).border({ width: 1, color: COLOR_BORDER })
        .margin({ left: 18, right: 18, bottom: 8 })
      }
      // ===== 历史问询面板（对齐 Android showHistory 列表） =====
      if (this.showChatSessions) {
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            TextInput({ placeholder: $r('app.string.hmsg_cb5cf8f77464'), text: this.chatSearch })
              .onChange((v: string) => { this.chatSearch = v; }).height(34).layoutWeight(1)
              .backgroundColor('#F7F5FF').fontSize(11).borderRadius(10)
            Text(this.textOf($r('app.string.hui_8adb086c297e'))).fontSize(10).fontColor('#FFFFFF')
              .backgroundColor(COLOR_PURPLE).padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .borderRadius(10).onClick(() => { this.newChat(); })
            Text($r('app.string.hui_6c14bd7f6f9e')).fontSize(10).fontColor(COLOR_SUB)
              .onClick(() => { this.showChatSessions = false; })
          }.width('100%').alignItems(VerticalAlign.Center)
          AiProgressRow({ running: this.chatSessionsLoading, template: this.textOf($r('app.string.an_loading')) })
          if (!this.chatSessionsLoading && this.visibleChatSessions().length === 0) {
            Text($r('app.string.hui_659beec76707')).fontSize(10).fontColor(COLOR_SUB)
          } else if (this.visibleChatSessions().length > 0) {
            List({ space: 4 }) {
              ForEach(this.visibleChatSessions(), (session: ConversationItem, index: number) => {
                ListItem() {
                  Column({ space: 4 }) {
                    if (this.chatMonthChanged(index)) {
                      Text(this.chatMonthOf(session)).fontSize(9).fontColor(COLOR_SUB)
                        .fontWeight(FontWeight.Medium).width('100%').padding({ top: 4 })
                    }
                    Row({ space: 6 }) {
                    Column({ space: 2 }) {
                      Text(session.title ?? this.textOf($r('app.string.hp_chat_default_title')))
                        .fontSize(11).fontColor(COLOR_INK)
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(this.tpl($r('app.string.tpl_message_count'), [`${session.total_messages ?? 0}`]))
                        .fontSize(9).fontColor(COLOR_SUB)
                    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                    Text($r('app.string.hui_65fc81e16119')).fontSize(9).fontColor(COLOR_PURPLE)
                      .onClick(() => { this.openChatSession(session); this.showChatSessions = false; })
                    Text($r('app.string.hui_3755f56f2f83')).fontSize(9).fontColor('#D95F1A')
                      .onClick(() => { this.confirmRemoveChatSession(session); })
                    }.padding(8).width('100%').backgroundColor('#F7F5FF').borderRadius(10)
                  }.width('100%')
                }
              }, (session: ConversationItem, index: number) => `${this.sessionId(session)}-${index}`)
            }.height(160).width('100%').scrollBar(BarState.Off)
          }
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(14).backgroundColor(COLOR_CARD)
        .borderRadius(20).border({ width: 1, color: COLOR_BORDER })
        .margin({ left: 18, right: 18, bottom: 8 })
      }
      if (!this.consentAccepted) {
        Column({ space: 6 }) {
          Text($r('app.string.hui_df3f35d450f2')).fontSize(13).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          Text($r('app.string.hui_7243f790257e')).fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
          Text(this.consentLoading ? '…' : '同意并继续').fontSize(11).fontColor('#FFFFFF')
            .backgroundColor(COLOR_PURPLE).padding({ left: 14, right: 14, top: 6, bottom: 6 })
            .borderRadius(14).enabled(!this.consentLoading)
            .onClick(() => { this.acceptConsent(); })
        }
        .alignItems(HorizontalAlign.Start).width('100%').padding(12)
        .backgroundColor(COLOR_CARD).margin({ left: 18, right: 18, bottom: 8 })
        .borderRadius(14).border({ width: 1, color: COLOR_BORDER })
      }
      // ===== 消息列表（用户紫右 / AI 白左，长按显示操作） =====
      List({ space: 0 }) {
        if (this.chatMessages.length === 0) {
          ListItem() {
            this.hpAiBubble(this.tpl($r('app.string.hp_chat_welcome'), [
              `${this.accountName.length > 0 ? this.accountName : this.textOf($r('app.string.hp_care_user'))}`]), -1, '', '')
          }
        }
        ForEach(this.chatMessages, (message: ChatMessage, index: number) => {
          ListItem() {
            if (message.role === 'user') {
              this.hpUserBubble(message.text, index, message.id ?? '', message.time ?? '')
            } else {
              this.hpAiBubble(message.text, index, message.id ?? '', message.time ?? '')
            }
          }
        }, (message: ChatMessage, index: number) => `${index}-${message.role}-${message.text.length}-${message.text.substring(0, 6)}`)
      }
      .layoutWeight(1).width('100%')
      .padding({ left: 18, right: 18, top: 6, bottom: 12 })
      .scrollBar(BarState.Off)
      if (this.chatLoading) {
        Column() {
          ThinkingDots({ label: this.textOf($r('app.string.an_thinking_label')) })
        }.padding({ left: 18, right: 18 })
      }
      if (this.safetyNotice.length > 0) {
        Row() {
          Text(this.safetyNotice).fontSize(10).fontColor('#B42318').layoutWeight(1)
          Text($r('app.string.hui_01e687206f11')).fontSize(10).fontColor('#B42318')
            .onClick(() => { this.openEscalation(); })
          Text($r('app.string.hui_6c14bd7f6f9e')).fontSize(10).fontColor(COLOR_PURPLE)
            .onClick(() => { this.safetyNotice = ''; })
        }.padding(10).width('100%').backgroundColor('#FEF3F2')
      }
      if (this.attachmentUrl.length > 0) {
        Row({ space: 8 }) {
          Text(this.tpl($r('app.string.tpl_attachment'), [`${this.attachmentName}`]))
            .fontSize(10).fontColor(COLOR_PURPLE).layoutWeight(1)
          Text($r('app.string.hui_2f752c005ec5')).fontSize(10).fontColor('#D95F1A')
            .onClick(() => { this.attachmentUrl = ''; this.attachmentName = ''; })
        }.padding({ left: 18, right: 18 })
      }
      // ===== 默认问题 chips（第 1 个：今日我身体状态如何？） =====
      Scroll() {
        Row({ space: 8 }) {
          Text($r('app.string.hp_chat_quick_daily')).fontSize(10).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_PURPLE_DEEP).height(38)
            .padding({ left: 14, right: 14 }).borderRadius(19)
            .backgroundColor(COLOR_CARD).border({ width: 1, color: '#E6E3F4' })
            .textAlign(TextAlign.Center)
            .onClick(() => { this.hpSendQuick(this.textOf($r('app.string.hp_chat_quick_daily'))); })
          Text($r('app.string.hp_chat_quick_sleep')).fontSize(10).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_PURPLE_DEEP).height(38)
            .padding({ left: 14, right: 14 }).borderRadius(19)
            .backgroundColor(COLOR_CARD).border({ width: 1, color: '#E6E3F4' })
            .textAlign(TextAlign.Center)
            .onClick(() => { this.hpSendQuick(this.textOf($r('app.string.hp_chat_quick_sleep'))); })
          Text($r('app.string.hp_chat_quick_throat')).fontSize(10).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_PURPLE_DEEP).height(38)
            .padding({ left: 14, right: 14 }).borderRadius(19)
            .backgroundColor(COLOR_CARD).border({ width: 1, color: '#E6E3F4' })
            .textAlign(TextAlign.Center)
            .onClick(() => { this.hpSendQuick(this.textOf($r('app.string.hp_chat_quick_throat'))); })
          Text($r('app.string.hp_chat_quick_today')).fontSize(10).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_PURPLE_DEEP).height(38)
            .padding({ left: 14, right: 14 }).borderRadius(19)
            .backgroundColor(COLOR_CARD).border({ width: 1, color: '#E6E3F4' })
            .textAlign(TextAlign.Center)
            .onClick(() => { this.hpSendQuick(this.textOf($r('app.string.hp_chat_quick_today'))); })
        }
      }
      .scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
      .width('100%').padding({ left: 18, right: 18, bottom: 10 })
      if (this.chatAttachOpen) {
        Row({ space: 10 }) {
          Text(this.textOf($r('app.string.hui_be8da62ea113'))).fontSize(11).fontColor(COLOR_PURPLE)
            .backgroundColor('#F4F2FF').padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(14).onClick(() => { this.chatAttachOpen = false; this.pickChatImage(); })
          Text(this.textOf($r('app.string.hui_49deaf7da20d'))).fontSize(11).fontColor(COLOR_PURPLE)
            .backgroundColor('#F4F2FF').padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(14).onClick(() => { this.chatAttachOpen = false; this.pickChatFile(); })
          Blank()
        }.width('100%').padding({ left: 18, right: 18, bottom: 8 })
      }
      // ===== 输入栏：附件 / 输入 / 麦克风 / 发送（白色圆角 28 卡片） =====
      Row() {
        Stack() {
          Image($r('app.media.hp_chat_attach')).width(20).height(20)
        }
        .width(40).height(40)
        .onClick(() => { this.chatAttachOpen = !this.chatAttachOpen; })
        TextInput({ placeholder: $r('app.string.hp_chat_hint'), text: this.input })
          .onChange((value: string) => { this.input = value; })
          .layoutWeight(1).height(40).fontSize(12)
          .placeholderColor(COLOR_MUTED)
          .backgroundColor(Color.Transparent)
          .onSubmit(() => { this.sendChat(); })
        Stack() {
          Image($r('app.media.hp_chat_mic_purple')).width(20).height(20)
        }
        .width(40).height(40)
        .onClick(() => { this.hpStartVoice(); })
        Stack() {
          Image($r('app.media.hp_chat_send_white')).width(18).height(18)
        }
        .width(42).height(42).borderRadius(21).backgroundColor(COLOR_PURPLE)
        .enabled(!this.chatLoading && this.consentAccepted)
        .onClick(() => { this.sendChat(); })
      }
      .width('100%').padding(8).alignItems(VerticalAlign.Center)
      .backgroundColor(COLOR_CARD).borderRadius(28)
      .border({ width: 1, color: COLOR_BORDER })
      .shadow({ radius: 12, color: 'rgba(32,33,47,0.10)', offsetY: 4 })
      .margin({ left: 14, right: 14, bottom: 16 })
      if (this.showEscalation) {
        Column({ space: 8 }) {
          Row() {
            Text($r('app.string.hui_c33ca2dc8099')).fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Blank()
            Text($r('app.string.hui_6c14bd7f6f9e')).fontSize(10).fontColor(COLOR_SUB)
              .onClick(() => { this.showEscalation = false; })
          }.width('100%')
          Text($r('app.string.hui_e70e291bad60')).fontSize(9).fontColor(COLOR_SUB)
          Row({ space: 6 }) {
            ForEach(['emergency', 'crisis', 'urgent', 'routine'], (level: string) => {
              Text(level === 'emergency' ? '急症' : level === 'crisis' ? '心理危机' :
                level === 'urgent' ? '紧急' : '一般').fontSize(10)
                .fontColor(this.escalationLevel === level ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(this.escalationLevel === level ? COLOR_PURPLE : '#F4F2FF')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(10)
                .onClick(() => { this.escalationLevel = level; })
            }, (level: string) => level)
          }.width('100%')
          TextArea({ placeholder: $r('app.string.hui_e70e291bad60'), text: this.escalationReason })
            .onChange((v: string) => { this.escalationReason = v; }).height(60).fontSize(11)
          TextInput({ placeholder: $r('app.string.hmsg_0e9ddc7863da'), text: this.escalationContact })
            .onChange((v: string) => { this.escalationContact = v; }).height(36).fontSize(11)
          Row({ space: 8 }) {
            Button(this.escalationLoading ? '提交中…' : '提交升级')
              .height(34).fontSize(11).backgroundColor('#B42318').fontColor('#FFFFFF')
              .enabled(!this.escalationLoading)
              .onClick(() => { this.submitEscalation(); })
            Blank()
            Text(this.tpl($r('app.string.tpl_escalations'), [`${this.escalations.length}`])).fontSize(9).fontColor(COLOR_SUB)
          }.width('100%')
          ForEach(this.escalations, (ticket: EscalationTicket) => {
            Row({ space: 6 }) {
              Text(ticket.level === 'emergency' ? '急症' : ticket.level === 'crisis' ? '心理危机' :
                ticket.level === 'urgent' ? '紧急' : '一般')
                .fontSize(9).fontColor('#B42318')
              Text(ticket.reason ?? '').fontSize(9).fontColor(COLOR_INK).layoutWeight(1).maxLines(1)
              Text(ticket.status ?? '').fontSize(9).fontColor(COLOR_SUB)
            }.width('100%').padding({ top: 2, bottom: 2 })
          }, (ticket: EscalationTicket, index: number) => ticket.id ?? `${index}`)
        }.padding(12).width('100%').backgroundColor('#FFF7F5')
      }
    }
    .height('100%').backgroundColor(COLOR_BG)
  }

  private hpSendQuick(text: string): void {
    if (text.length === 0) return;
    this.input = text;
    this.sendChat();
  }

  /** 语音入口：不可用时弹 Android 同款兜底对话框（改用文字提问）。 */
  private hpStartVoice(): void {
    if (this.speechListening) {
      this.stopVoiceInput();
      return;
    }
    this.startVoiceInput();
    setTimeout(() => {
      if (!this.speechListening) {
        promptAction.showDialog({
          title: this.textOf($r('app.string.hp_chat_voice_unavailable_title')),
          message: this.textOf($r('app.string.hp_chat_voice_unavailable_msg')),
          buttons: [
            { text: this.textOf($r('app.string.hp_chat_use_text')), color: COLOR_PURPLE },
            { text: this.textOf($r('app.string.hui_4d0b4688c787')), color: COLOR_SUB }
          ]
        }).catch(() => {});
      }
    }, 1500);
  }

  private cleanChatText(text: string): string {
    return (text ?? '')
      .replace(/\[\[?p=\s*\d{1,4}\s*\]\]?/g, '')
      .replace(/\*\*/g, '')
      .replace(/^\s*#{1,6}\s*/gm, '')
      .trim();
  }

  @Builder
  private hpAiBubble(text: string, index: number, messageId: string, time: string): void {
    Row() {
      Stack() {
        Image($r('app.media.hp_chat_leaf_18')).width(18).height(18)
      }
      .width(32).height(32).borderRadius(16)
      .linearGradient({ angle: 0, colors: [['#DCD5FF', 0.0], ['#C9C0FF', 1.0]] })
      Column() {
        Text($r('app.string.hp_chat_title')).fontSize(9).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_PURPLE)
        Text(this.cleanChatText(text)).fontSize(13).lineHeight(21).fontColor(COLOR_INK).margin({ top: 5 })
        if (time.length > 0) {
          Text(time).fontSize(9).fontColor(COLOR_MUTED).margin({ top: 5 })
        }
        if (index >= 0 && this.chatActionIndex === index) {
          this.hpBubbleActions(text, index, messageId)
        }
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1)
      .margin({ left: 9, right: 42 }).padding(13)
      .backgroundColor('#FFFFFF')
      .borderRadius({ topLeft: 8, topRight: 22, bottomLeft: 22, bottomRight: 22 })
      .border({ width: 1, color: '#ECEAF6' })
      .constraintSize({ maxWidth: '82%' })
      .onClick(() => { this.chatActionIndex = -1; })
      .gesture(LongPressGesture().onAction(() => { this.chatActionIndex = index; }))
    }
    .width('100%').alignItems(VerticalAlign.Top).padding({ bottom: 14 })
  }

  @Builder
  private hpUserBubble(text: string, index: number, messageId: string, time: string): void {
    Row() {
      Blank()
      Column() {
        Text(this.cleanChatText(text)).fontSize(13).lineHeight(21).fontColor('#FFFFFF')
        if (time.length > 0) {
          Text(time).fontSize(9).fontColor('#EDE9FF').margin({ top: 5 })
        }
        if (index >= 0 && this.chatActionIndex === index) {
          this.hpBubbleActions(text, index, messageId)
        }
      }
      .padding({ left: 15, right: 15, top: 11, bottom: 11 })
      .backgroundColor(COLOR_PURPLE)
      .borderRadius({ topLeft: 22, topRight: 8, bottomLeft: 22, bottomRight: 22 })
      .constraintSize({ maxWidth: '78%' })
      .onClick(() => { this.chatActionIndex = -1; })
      .gesture(LongPressGesture().onAction(() => { this.chatActionIndex = index; }))
    }
    .width('100%').padding({ bottom: 14 })
  }

  @Builder
  private hpBubbleActions(text: string, index: number, messageId: string): void {
    Row({ space: 12 }) {
      Text($r('app.string.hui_4edd1d00875d')).fontSize(9).fontColor(COLOR_SUB)
        .onClick(() => { this.copyMessageText(text); this.chatActionIndex = -1; })
      Text('引用').fontSize(9).fontColor(COLOR_PURPLE)
        .onClick(() => { this.quoteMessageText(text); this.chatActionIndex = -1; })
      Text($r('app.string.hui_2e19057052a3')).fontSize(9).fontColor(COLOR_SUB)
        .onClick(() => { this.regenerateLastReply(); this.chatActionIndex = -1; })
      if (messageId.length > 0) {
        Text($r('app.string.hui_3755f56f2f83')).fontSize(9).fontColor(COLOR_SUB)
          .onClick(() => { this.deleteChatMessageAction(messageId); this.chatActionIndex = -1; })
      }
    }
    .width('100%').margin({ top: 6 })
  }

  @Builder
  private careModeCard(): void {
    if ((this.careMode.care_mode_label ?? '').length > 0) {
      Column() {
      Text($r('app.string.hp_care_title')).fontSize(14).fontWeight(FontWeight.Medium)
        .fontColor(COLOR_INK)
      Text(this.careMode.care_mode_label ?? '').fontSize(10).fontColor(COLOR_SUB)
        .margin({ top: 5 })
      ForEach(this.careMode.options ?? [], (option: CareModeOption) => {
        Text(((this.careMode.mode ?? 'auto') === 'auto' ? 'auto' : (this.careMode.care_mode ?? '')) === option.mode
          ? `✓ ${option.label}` : option.label)
          .fontSize(11)
          .fontColor(((this.careMode.mode ?? 'auto') === 'auto' ? 'auto'
            : (this.careMode.care_mode ?? '')) === option.mode ? '#B65A1C' : COLOR_SUB)
          .width('100%')
          .padding({ left: 12, right: 12, top: 9, bottom: 9 })
          .margin({ top: 6 })
          .borderRadius(14)
          .backgroundColor(((this.careMode.mode ?? 'auto') === 'auto' ? 'auto'
            : (this.careMode.care_mode ?? '')) === option.mode ? '#FFF1E8' : COLOR_CARD)
          .border({ width: 1, color: '#E6E3F4' })
          .opacity(this.careModeBusy ? 0.6 : 1)
          .onClick(() => { void this.saveCareMode(option.mode); })
      }, (option: CareModeOption) => option.mode)
      if ((this.careMode.focus ?? []).length > 0) {
        Text(this.careMode.focus?.[0] ?? '').fontSize(9).fontColor(COLOR_MUTED)
          .lineHeight(14).margin({ top: 7 })
      }
    }
    .alignItems(HorizontalAlign.Start).width('100%')
    .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
    .border({ width: 1, color: COLOR_BORDER })
    .margin({ top: 14 })
    }
  }

  @Builder
  private recordsView(): void {
    Scroll() {
      Column() {
        // ===== 顶部：MY CARE ARCHIVE + 健康档案 + 编辑（对齐 Android fragment_care.xml） =====
        Row() {
          Column() {
            Text($r('app.string.hp_care_eyebrow')).fontSize(9).fontWeight(FontWeight.Medium)
              .letterSpacing(1.44).fontColor(COLOR_PURPLE)
            Text($r('app.string.hp_care_title')).fontSize(24).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK).margin({ top: 4 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Stack() {
            Image($r('app.media.hp_edit_ink')).width(18).height(18)
          }
          .width(42).height(42).borderRadius(21).backgroundColor(COLOR_CARD)
          .border({ width: 1, color: COLOR_BORDER })
          .onClick(() => { this.openProfileEdit(); })
        }
        .width('100%').alignItems(VerticalAlign.Center)
        if (this.viewingOtherMember) {
          Text($r('app.string.h6_readonly_banner')).fontSize(10).fontColor('#B65A1C')
            .padding(10).width('100%').backgroundColor('#FFF1E8').borderRadius(10)
            .margin({ top: 10 })
        }
        // ===== 账号 hero 卡 + 完整度 =====
        Stack({ alignContent: Alignment.TopStart }) {
          Column()
            .width(120).height(120).borderRadius(60).backgroundColor('#DCD5FF').opacity(0.4)
            .position({ right: -28, top: -36 })
          Row() {
            Text(this.accountName.length > 0 ? this.accountName.substring(0, 1) : '灵')
              .fontSize(24).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
              .width(64).height(64).borderRadius(32).textAlign(TextAlign.Center)
              .linearGradient({ angle: 0, colors: [['#DCD5FF', 0.0], ['#C9C0FF', 1.0]] })
            Column() {
              Text(this.accountName.length > 0 ? this.accountName
                : this.textOf($r('app.string.hp_care_name')))
                .fontSize(18).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
              Text(this.memberLabel()).fontSize(10).fontColor(COLOR_SUB).margin({ top: 3 })
              Row() {
                Progress({ value: this.completeness, total: 100, type: ProgressType.Linear })
                  .color(COLOR_PURPLE).backgroundColor('#EEECFF').height(6).layoutWeight(1)
                Text(`${this.completeness}%`).fontSize(9).fontColor(COLOR_PURPLE_DEEP)
                  .margin({ left: 8 })
              }.width('100%').margin({ top: 10 }).alignItems(VerticalAlign.Center)
              if (this.missing.length > 0) {
                Text(this.missing.join(this.textOf($r('app.string.w_list_sep'))))
                  .fontSize(9).fontColor('#B65A1C').maxLines(2).margin({ top: 4 })
              }
            }
            .alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 14 })
          }
          .width('100%').padding(20).alignItems(VerticalAlign.Center)
        }
        .width('100%').borderRadius(30).clip(true).margin({ top: 18 })
        .linearGradient({ angle: 90, colors: [['#E9E3FF', 0.0], ['#F1EEFF', 0.5], ['#EAF8F4', 1.0]] })
        // ===== 概览卡（评分 + 风险 + AI 解读 + 信任分层） =====
        Column() {
          Row() {
            Column() {
              Text($r('app.string.hp_care_overview_title')).fontSize(15).fontWeight(FontWeight.Medium)
                .fontColor(COLOR_INK)
              AiProgressRow({ running: this.healthOverviewLoading, template: this.textOf($r('app.string.an_health_status')) })
              if (!this.healthOverviewLoading && this.healthOverviewError.length > 0 &&
                this.healthOverview.score === undefined) {
                Row() {
                  Text(this.healthOverviewError).fontSize(9).fontColor(COLOR_HERMES)
                    .layoutWeight(1).maxLines(2)
                  Text($r('app.string.g_refresh')).fontSize(10).fontColor(COLOR_PURPLE)
                    .onClick(() => { this.loadHealthStatus(true); })
                }.width('100%').margin({ top: 6 })
              } else {
                Text((this.healthOverview.summary ?? '').length > 0 ? (this.healthOverview.summary ?? '')
                  : this.textOf($r('app.string.hp_care_overview_loading')))
                  .fontSize(10).fontColor(COLOR_SUB).lineHeight(16).margin({ top: 5 })
              }
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text($r('app.string.hp_care_overview_voice')).fontSize(10).fontColor(COLOR_PURPLE)
              .backgroundColor(COLOR_CARD).borderRadius(19)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .border({ width: 1, color: '#E6E3F4' })
              .onClick(() => { this.loadHealthStatus(true); })
            Text($r('app.string.hp_care_overview_refresh')).fontSize(10).fontColor(COLOR_PURPLE)
              .padding(6).margin({ left: 6 })
              .onClick(() => { this.refreshHealthAi(); })
          }.width('100%').alignItems(VerticalAlign.Top)
          Row() {
            Text(this.healthOverview.score === undefined ? '--' : `${this.healthOverview.score}`)
              .fontSize(30).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
            Text(this.healthScoreLabel()).fontSize(10).fontColor(COLOR_SUB).margin({ left: 6 })
            Blank()
            if (this.healthScoreNote().length > 0) {
              Text(this.healthScoreNote()).fontSize(9).fontColor(COLOR_MUTED)
                .maxLines(2).constraintSize({ maxWidth: '58%' })
            }
          }.width('100%').alignItems(VerticalAlign.Center).margin({ top: 10 })
          if ((this.healthAi.overall ?? '').length > 0) {
            Text(this.healthAi.overall ?? '').fontSize(10).fontColor(COLOR_INK).lineHeight(16)
              .margin({ top: 10 })
          }
          if ((this.healthOverview.dimensions ?? []).length > 0) {
            ForEach((this.healthOverview.dimensions ?? []).slice(0, 4), (dim: HealthDimension) => {
              Text(`${dim.label ?? ''} ${dim.score ?? ''}${dim.detail !== undefined ? ' · ' + dim.detail : ''}`)
                .fontSize(10).fontColor(COLOR_INK).lineHeight(16).margin({ top: 4 })
            }, (dim: HealthDimension, index: number) => `dim-${index}`)
          }
          if ((this.healthAi.key_findings ?? []).length > 0) {
            ForEach((this.healthAi.key_findings ?? []).slice(0, 3), (line: string) => {
              Text(`· ${line}`).fontSize(10).fontColor(COLOR_GREEN).lineHeight(16).margin({ top: 4 })
            }, (line: string, index: number) => `kf-${index}`)
          }
          if ((this.healthAi.suggestions ?? []).length > 0) {
            ForEach((this.healthAi.suggestions ?? []).slice(0, 3), (line: string) => {
              Text(`· ${line}`).fontSize(10).fontColor(COLOR_PURPLE_DEEP).lineHeight(16).margin({ top: 4 })
            }, (line: string, index: number) => `sg-${index}`)
          }
          Text($r('app.string.hp_wearable_caveat')).fontSize(8).fontColor(COLOR_MUTED)
            .lineHeight(12).margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER })
        .margin({ top: 14 })
        this.careModeCard()
        // ===== Tab chips：档案 / 体检 / 家人 / 设备 =====
        Scroll() {
          Row({ space: 8 }) {
            this.hpCareTabChip($r('app.string.hp_care_tab_checkup'), 'checkup')
            this.hpCareTabChip($r('app.string.hp_care_tab_family'), 'family')
            this.hpCareTabChip($r('app.string.hp_care_tab_device'), 'device')
          }
        }
        .scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
        .width('100%').margin({ top: 14 })
        // ===== 三个指标小卡（血压/睡眠/步数） =====
        Row({ space: 8 }) {
          this.hpCareMiniMetric($r('app.media.hp_heart_sos'), this.hpCareMetricValue('blood_pressure'),
            $r('app.string.hp_care_bp'), COLOR_RED, 'blood_pressure')
          this.hpCareMiniMetric($r('app.media.hp_moon_purple'), this.hpCareMetricValue('sleep'),
            $r('app.string.hp_care_sleep'), COLOR_PURPLE, 'sleep')
          this.hpCareMiniMetric($r('app.media.hp_watch_green'), this.hpCareMetricValue('steps'),
            $r('app.string.hp_care_steps'), COLOR_GREEN, 'steps')
        }
        .width('100%').margin({ top: 16 })
        Text(this.hpUpdatedLabel()).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').textAlign(TextAlign.Center).margin({ top: 8 })
        if (this.hpCareTab === 'checkup') {
          // ===== 体检 Tab =====
          Column() {
            Row() {
              Text($r('app.string.hp_care_recent_checkup')).fontSize(15).fontWeight(FontWeight.Medium)
                .fontColor(COLOR_INK).layoutWeight(1)
              Text($r('app.string.hp_care_add')).fontSize(10).fontColor(COLOR_PURPLE)
                .onClick(() => { this.openCheckups(); })
            }.width('100%')
            Row() {
              Text($r('app.string.hp_care_upload_doc')).fontSize(11).fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
            .width('100%').height(42).justifyContent(FlexAlign.Center)
            .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 10 })
            .onClick(() => { this.pickAndUpload(); })
            if (this.latestCheckup()) {
              Row() {
                Stack() {
                  Image($r('app.media.hp_file_green')).width(19).height(19)
                }
                .width(40).height(40).borderRadius(20).backgroundColor(COLOR_MINT)
                Column() {
                  Text(`${this.latestCheckup()?.checkup_date ?? ''} · ${this.latestCheckup()?.institution ?? ''}`)
                    .fontSize(13).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.latestCheckup()?.summary ?? this.textOf($r('app.string.hp_care_checkup_hint')))
                    .fontSize(10).fontColor(COLOR_SUB).maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ top: 2 })
                }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
                if (this.latestCheckup()?.analysis !== undefined) {
                  this.riskBadge(this.latestCheckup()?.analysis ?? {})
                } else {
                  Text($r('app.string.hp_care_pending')).fontSize(9).fontColor(COLOR_GREEN)
                }
              }
              .width('100%').margin({ top: 12 }).alignItems(VerticalAlign.Center)
              .onClick(() => {
                const latest = this.latestCheckup();
                if (latest) this.openCheckupDetail(latest);
              })
            } else {
              Text($r('app.string.hp_care_no_checkup')).fontSize(10).fontColor(COLOR_SUB)
                .margin({ top: 12 })
            }
          }
          .alignItems(HorizontalAlign.Start).width('100%')
          .padding(18).backgroundColor(COLOR_CARD).borderRadius(24)
          .border({ width: 1, color: COLOR_BORDER })
          .margin({ top: 14 })
        }
        if (this.hpCareTab === 'family') {
          // ===== 家人 Tab =====
          Column() {
            Text($r('app.string.hp_care_family')).fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK)
            Text(this.familyName.length > 0 ? this.familyName
              : this.textOf($r('app.string.hp_care_family_placeholder')))
              .fontSize(10).fontColor(COLOR_SUB).margin({ top: 3 })
            if (this.familyMembers.length > 0) {
              ForEach(this.familyMembers.slice(0, 8), (member: FamilyMemberInfo) => {
                Row() {
                  Text((member.name ?? '成员').substring(0, 1)).fontSize(12).fontColor(COLOR_PURPLE_DEEP)
                    .width(28).height(28).borderRadius(14).textAlign(TextAlign.Center)
                    .backgroundColor(COLOR_LAVENDER)
                  Text(member.name ?? '成员').fontSize(12).fontColor(COLOR_INK)
                    .layoutWeight(1).margin({ left: 10 })
                  Text(this.memberRoleLabel(member)).fontSize(9).fontColor(COLOR_MUTED)
                }
                .width('100%').height(40).alignItems(VerticalAlign.Center)
              }, (member: FamilyMemberInfo, index: number) => member.id ?? `${index}`)
            }
            Row() {
              Text($r('app.string.hp_care_manage_family')).fontSize(11).fontColor(COLOR_PURPLE_DEEP)
            }
            .width('100%').height(44).justifyContent(FlexAlign.Center)
            .backgroundColor(COLOR_LAVENDER).borderRadius(22).margin({ top: 12 })
            .onClick(() => { this.openFamily(); })
          }
          .alignItems(HorizontalAlign.Start).width('100%')
          .padding(18).backgroundColor(COLOR_CARD).borderRadius(24)
          .border({ width: 1, color: COLOR_BORDER })
          .margin({ top: 14 })
        }
        if (this.hpCareTab === 'device') {
          // ===== 设备 Tab =====
          Row() {
            Stack() {
              Image($r('app.media.hp_watch_purple')).width(20).height(20)
            }
            .width(42).height(42).borderRadius(21).backgroundColor(COLOR_LAVENDER)
            Column() {
              Text($r('app.string.hp_care_device')).fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(COLOR_INK)
              Text(this.devices.length > 0 ? (this.devices[0].name ?? this.textOf($r('app.string.hp_care_device_none')))
                : this.textOf($r('app.string.hp_care_device_none')))
                .fontSize(10).fontColor(COLOR_SUB).margin({ top: 2 })
            }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
            Row({ space: 14 }) {
              Text($r('app.string.hp_caps_title')).fontSize(10).fontColor(COLOR_PURPLE)
                .onClick(() => { this.page = 'deviceCaps'; })
              Text($r('app.string.hp_care_manage')).fontSize(10).fontColor(COLOR_PURPLE)
                .onClick(() => { this.page = 'ring'; })
            }
          }
          .width('100%').padding(16).alignItems(VerticalAlign.Center)
          .backgroundColor(COLOR_CARD).borderRadius(24)
          .border({ width: 1, color: COLOR_BORDER })
          .margin({ top: 14 })
          .onClick(() => { this.page = 'ring'; })
        }
        // ===== 更多档案功能（保留原全部入口，功能不减） =====
        Text($r('app.string.hp_care_more')).fontSize(9).fontWeight(FontWeight.Medium)
          .letterSpacing(1.08).fontColor(COLOR_MUTED).margin({ top: 20 })
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            this.hpCareEntry($r('app.string.hui_b7388a34a241'), 'checkups')
            this.hpCareEntry($r('app.string.hui_ddb961b9ec41'), 'documents')
            this.hpCareEntry($r('app.string.hui_19e0e3f3df89'), 'history')
          }.width('100%')
          Row({ space: 8 }) {
            this.hpCareEntry($r('app.string.hui_fbbed0446f84'), 'goals')
            this.hpCareEntry($r('app.string.hui_4f8ef92599cf'), 'timeline')
            this.hpCareEntry($r('app.string.hui_376df657e6c7'), 'trends')
          }.width('100%')
          Row({ space: 8 }) {
            this.hpCareEntry($r('app.string.arc_entry'), 'archive')
            this.hpCareEntry($r('app.string.fa_entry'), 'alerts')
            this.hpCareEntry($r('app.string.tg_title'), 'tongue')
          }.width('100%')
          Row({ space: 8 }) {
            this.hpCareEntry($r('app.string.hui_bf9511e6d5f2'), 'persona')
            this.hpCareEntry($r('app.string.hui_01f2c16cda65'), 'devices')
            this.hpCareEntry($r('app.string.hp_care_family'), 'family')
            this.hpCareEntry($r('app.string.hp_alert_title'), 'anomaly')
            this.hpCareEntry($r('app.string.hp_elder_title'), 'elderly')
            this.hpCareEntry($r('app.string.hp_consent_title'), 'consent')
            this.hpCareEntry($r('app.string.hp_avatar_title'), 'avatar')
            this.hpCareEntry($r('app.string.hp_clinical_tools_title'), 'clinicalTools')
            this.hpCareEntry($r('app.string.hp_servicehub_title'), 'serviceHub')
            this.hpCareEntry($r('app.string.hp_escalation_title'), 'escalations')
            this.hpCareEntry($r('app.string.hp_coach_reg_title'), 'coachRegistration')
            this.hpCareEntry($r('app.string.hp_uc_title'), 'unifiedCoach')
            this.hpCareEntry($r('app.string.hp_uu_title'), 'unifiedUser')
          }.width('100%')
        }
        .width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 8 })
        Text($r('app.string.hp_footer_profile')).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').textAlign(TextAlign.Center).lineHeight(13).margin({ top: 18 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 22, bottom: 110 })
    }
    .width('100%').height('100%')
    .backgroundColor(COLOR_BG).scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
    .onAppear(() => { void this.loadCareMode(); })
  }

  private hpCareMetricValue(type: string): string {
    for (const cell of this.homeMetricCells()) {
      if (cell.type === type && cell.value.length > 0) return cell.value;
    }
    return '--';
  }

  private memberRoleLabel(member: FamilyMemberInfo): string {
    const role = (member.role ?? '').trim().toLowerCase();
    if (role === 'creator' || role === 'owner') return this.textOf($r('app.string.fr_creator'));
    return this.textOf($r('app.string.fr_member'));
  }

  @Builder
  private hpCareTabChip(label: ResourceStr, key: string): void {
    Row() {
      Text(label).fontSize(10).fontWeight(FontWeight.Medium)
        .fontColor(this.hpCareTab === key ? '#FFFFFF' : COLOR_SUB)
    }
    .height(38).padding({ left: 16, right: 16 }).borderRadius(19)
    .backgroundColor(this.hpCareTab === key ? COLOR_PURPLE : COLOR_CARD)
    .border({ width: 1, color: this.hpCareTab === key ? COLOR_PURPLE : '#E6E3F4' })
    .onClick(() => { this.hpCareTab = key; })
  }

  @Builder
  private hpCareMiniMetric(icon: Resource, value: string, label: Resource, tint: string,
    type: string): void {
    Column() {
      Image(icon).width(19).height(19)
      Text(value).fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
        .margin({ top: 7 })
      Text(label).fontSize(9).fontColor(COLOR_MUTED).margin({ top: 2 })
    }
    .layoutWeight(1).padding({ top: 15, bottom: 15 }).justifyContent(FlexAlign.Center)
    .backgroundColor(COLOR_CARD).borderRadius(22)
    .border({ width: 1, color: COLOR_BORDER })
    .onClick(() => {
      const unit = type === 'sleep' ? 'h' : type === 'steps' ? '步' : 'mmHg';
      this.openMetricDetail(type, this.textOf(label), unit);
    })
  }

  @Builder
  private hpCareEntry(label: ResourceStr, target: string): void {
    Text(label).fontSize(11).fontColor(COLOR_PURPLE)
      .layoutWeight(1).height(36).textAlign(TextAlign.Center)
      .backgroundColor('#F4F2FF').borderRadius(14)
      .onClick(() => {
        if (target === 'checkups') this.openCheckups();
        else if (target === 'documents') this.openDocuments();
        else if (target === 'history') this.openHistory();
        else if (target === 'goals') this.openGoals();
        else if (target === 'timeline') this.openTimeline();
        else if (target === 'trends') this.openTrends();
        else if (target === 'archive') this.openHealthArchive();
        else if (target === 'alerts') this.openFamilyAlerts();
        else if (target === 'tongue') this.page = 'tongue';
        else if (target === 'persona') this.openPersona();
        else if (target === 'devices') this.openDevices();
        else if (target === 'anomaly') this.page = 'anomalyAlert';
        else if (target === 'avatar') {
          this.page = 'avatarCrop';
        }
        else if (target === 'clinicalTools') this.page = 'clinicalTools';
        else if (target === 'serviceHub') this.page = 'serviceHub';
        else if (target === 'escalations') {
          this.page = 'escalations';
          this.loadEscalations();
        }
        else if (target === 'coachRegistration') {
          this.page = 'coachRegistration';
          this.loadProfessionalProfile();
        }
        else if (target === 'unifiedCoach') this.page = 'unifiedCoach';
        else if (target === 'unifiedUser') this.page = 'unifiedUser';
        else if (target === 'consent') {
          this.page = 'consentPrivacy';
          this.consentRefreshStatus();
        }
        else if (target === 'elderly') {
          this.setElderMode(!this.elderlyMode);
          promptAction.showToast({ message: this.textOf(this.elderlyMode
            ? $r('app.string.hp_elder_on') : $r('app.string.hp_elder_off')) });
        }
        else this.openFamily();
      })
  }
  @Builder
  private inviteLandingView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'login'; })
          Text($r('app.string.hui_196fa681393b')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        Text($r('app.string.hui_2cf315a79620')).fontSize(11).fontColor(COLOR_SUB)
        Row({ space: 8 }) {
          TextInput({ placeholder: $r('app.string.hmsg_271a3d8ecdf7'), text: this.inviteLandingCode })
            .onChange((v: string) => { this.inviteLandingCode = v.toUpperCase(); })
            .height(44).layoutWeight(1).fontSize(12)
          Button(this.inviteLandingChecking ? '校验中…' : '校验')
            .height(44).fontSize(11).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.inviteLandingChecking)
            .onClick(() => { this.validateLandingInvite(); })
        }.width('100%')
        if (this.inviteLandingResult.valid === true) {
          Column({ space: 4 }) {
            Text($r('app.string.hui_acd2ba9ba8c6')).fontSize(13).fontWeight(FontWeight.Bold).fontColor('#067647')
            Text(this.tpl($r('app.string.tpl_invite_type'), [`${this.inviteLandingResult.invite_type === 'family' ? this.textOf($r('app.string.w_family_invite')) : this.textOf($r('app.string.w_user_invite'))}`]))
              .fontSize(10).fontColor(COLOR_SUB)
            if ((this.inviteLandingResult.family_name ?? '').length > 0) {
              Text(this.tpl($r('app.string.tpl_invite_family'), [`${this.inviteLandingResult.family_name}`])).fontSize(10).fontColor(COLOR_SUB)
            }
            Button($r('app.string.hui_68b5096eb02d')).height(38).fontSize(11).backgroundColor(COLOR_PURPLE)
              .fontColor('#FFFFFF')
              .onClick(() => {
                this.regInviteCode = this.inviteLandingCode.trim().toUpperCase();
                this.page = 'register';
              })
            Text($r('app.string.h3_register_pending_hint')).fontSize(9).fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
          .backgroundColor('#E8F7EF').borderRadius(12)
        } else if (this.inviteLandingResult.message) {
          Text(this.inviteLandingResult.message ?? '').fontSize(10).fontColor('#B42318')
        }
      }.padding({ left: 16, right: 16, bottom: 60 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private registerView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'login'; })
          Blank()
        }.width('100%').padding({ top: 12 })
        Stack({ alignContent: Alignment.TopEnd }) {
          Column()
            .width(110).height(110).borderRadius(55).backgroundColor('#DCD5FF').opacity(0.35)
            .position({ right: -24, top: -30 })
          Column() {
            Text('CREATE ACCOUNT').fontSize(9).fontWeight(FontWeight.Medium).letterSpacing(1.44)
              .fontColor(COLOR_PURPLE)
            Text($r('app.string.hui_354c82629e59')).fontSize(24).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK).margin({ top: 6 })
            Text($r('app.string.hui_60430a48e8c8')).fontSize(11).fontColor(COLOR_SUB)
              .lineHeight(17).margin({ top: 6 })
          }.alignItems(HorizontalAlign.Start).padding({ left: 18, right: 18, top: 22 })
        }
        .width('100%').height(155).borderRadius(24).clip(true)
        .linearGradient({ angle: 90, colors: [['#E9E3FF', 0.0], ['#F1EEFF', 0.55], ['#EAF8F4', 1.0]] })
        .margin({ top: 6 })
        TextInput({ placeholder: $r('app.string.hmsg_cb9f5ebac6da'), text: this.regUsername })
          .height(50).fontSize(14).fontColor(COLOR_INK)
          .backgroundColor(COLOR_CARD).borderRadius(14)
          .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
          .onChange((v: string) => { this.regUsername = v; }).margin({ top: 14 })
        TextInput({ placeholder: $r('app.string.hmsg_5a9cc5e89148'), text: this.regPhone })
          .height(50).fontSize(14).type(InputType.Number).fontColor(COLOR_INK)
          .backgroundColor(COLOR_CARD).borderRadius(14)
          .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
          .onChange((v: string) => { this.regPhone = v; }).margin({ top: 12 })
        TextInput({ placeholder: $r('app.string.hmsg_699ec2aa3910'), text: this.regPassword })
          .height(50).fontSize(14).type(InputType.Password).showPasswordIcon(false).fontColor(COLOR_INK)
          .backgroundColor(COLOR_CARD).borderRadius(14)
          .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
          .onChange((v: string) => { this.regPassword = v; }).margin({ top: 12 })
        TextInput({ placeholder: $r('app.string.h6_register_referral'), text: this.regReferralCode })
          .height(50).fontSize(14).fontColor(COLOR_INK)
          .backgroundColor(COLOR_CARD).borderRadius(14)
          .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
          .onChange((v: string) => { this.regReferralCode = v.toUpperCase(); }).margin({ top: 12 })
        if (this.error.length > 0) {
          Text(localizeError(this.error)).fontSize(11).fontColor('#D95F1A').margin({ top: 10 })
        }
        Row({ space: 6 }) {
          Checkbox({ name: 'agreement' }).select(this.agreed)
            .onChange((value: boolean) => { this.agreed = value; })
          Text($r('app.string.hui_141d8c4dfcfe')).fontSize(10).fontColor(COLOR_SUB)
          Text($r('app.string.hui_2ffef09c5ce1')).fontSize(10).fontColor(COLOR_PURPLE)
            .onClick(() => { this.page = 'about'; })
        }.width('100%').margin({ top: 14 }).alignItems(VerticalAlign.Center)
        Row() {
          Text(this.submitting ? $r('app.string.hp_reg_submitting') : $r('app.string.hp_reg_submit'))
            .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
        }
        .width('100%').height(42).justifyContent(FlexAlign.Center)
        .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 18 })
        .opacity(this.submitting || !this.agreed ? 0.55 : 1)
        .enabled(!this.submitting && this.agreed)
        .onClick(() => { this.registerAndLogin(); })
        Text($r('app.string.hui_60430a48e8c8')).fontSize(9).fontColor(COLOR_MUTED)
          .lineHeight(13).margin({ top: 14 })
      }
      .width('100%').alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20, bottom: 60 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  private async loadVoiceHistory(): Promise<void> {
    this.voiceHistoryLoading = true;
    try {
      this.voiceHistoryItems = await this.api.voiceUtterances(50);
    } catch (e) {
      this.voiceHistoryItems = [];
    } finally {
      this.voiceHistoryLoading = false;
    }
  }

  @Builder
  private voiceHistoryView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text('语音记录').fontSize(22).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          Blank()
          Text('刷新').fontSize(12).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadVoiceHistory(); })
        }.width('100%').padding({ top: 14, bottom: 8 })
        if (this.voiceHistoryLoading) {
          Text('正在读取语音记录…').fontSize(12).fontColor(COLOR_SUB).margin({ top: 20 })
        } else if (this.voiceHistoryItems.length === 0) {
          Text('暂无语音记录，唤醒小安说一句话就会出现在这里。').fontSize(12)
            .fontColor(COLOR_SUB).margin({ top: 20 })
        } else {
          ForEach(this.voiceHistoryItems, (item: VoiceUtteranceItem) => {
            Column() {
              Row() {
                Text(item.created_at ?? '').fontSize(9).fontColor(COLOR_SUB).layoutWeight(1)
                Text(item.status === 'undone' ? '已撤销'
                  : (item.status === 'pending' ? '待确认' : '已存档'))
                  .fontSize(9).fontColor(COLOR_PURPLE_DEEP)
              }.width('100%')
              Text(item.intent ?? '语音记录').fontSize(11).fontColor(COLOR_PURPLE)
                .margin({ top: 6 })
              Text(item.transcript ?? '').fontSize(13).fontColor(COLOR_INK)
                .margin({ top: 4 }).maxLines(4)
            }
            .width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(18)
            .border({ width: 1, color: COLOR_BORDER }).margin({ top: 10 })
          }, (item: VoiceUtteranceItem) => item.id ?? '')
        }
      }.width('100%').padding({ left: 20, right: 20, bottom: 40 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG).scrollBar(BarState.Off)
  }

  @Builder
  private onboardingView(): void {
    Scroll() {
      Column() {
        Text('WELCOME').fontSize(9).fontWeight(FontWeight.Medium).letterSpacing(1.44)
          .fontColor(COLOR_PURPLE).margin({ top: 18 })
        Text($r('app.string.hui_e79d2b9aabc7')).fontSize(24).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).margin({ top: 6 })
        Text(`步骤 ${this.onbStep + 1} / 4 · ${['个人资料', '身体信息', '健康史', '确认保存'][this.onbStep]}`)
          .fontSize(11).fontColor(COLOR_PURPLE_DEEP).margin({ top: 8 })
        if (this.onbStep === 0) {
          TextInput({ placeholder: $r('app.string.hmsg_be4c2616b177'), text: this.onbName })
            .height(50).fontSize(14).fontColor(COLOR_INK)
            .backgroundColor(COLOR_CARD).borderRadius(14)
            .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
            .onChange((v: string) => { this.onbName = v; }).margin({ top: 16 })
          TextInput({ placeholder: $r('app.string.hmsg_ded1020a7cac'), text: this.onbGender })
            .height(50).fontSize(14).fontColor(COLOR_INK)
            .backgroundColor(COLOR_CARD).borderRadius(14)
            .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
            .onChange((v: string) => { this.onbGender = v; }).margin({ top: 12 })
          Row() {
            Text(this.onbBirth.length > 0 ? this.onbBirth : this.textOf($r('app.string.h6_date_select')))
              .fontSize(14).fontColor(this.onbBirth.length > 0 ? COLOR_INK : COLOR_MUTED)
              .layoutWeight(1)
            Image($r('app.media.hp_chevron_muted')).width(16).height(16)
          }
          .height(50).padding({ left: 14, right: 14 }).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(14)
          .border({ width: 1, color: '#E6E3F4' }).margin({ top: 12 })
          .onClick(() => { this.openDatePicker('onbBirth'); })
        } else if (this.onbStep === 1) {
          TextInput({ placeholder: $r('app.string.hmsg_338681292ca1'), text: this.onbHeight })
            .height(50).fontSize(14).type(InputType.Number).fontColor(COLOR_INK)
            .backgroundColor(COLOR_CARD).borderRadius(14)
            .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
            .onChange((v: string) => { this.onbHeight = v; }).margin({ top: 16 })
          TextInput({ placeholder: $r('app.string.hmsg_1b1ba27447b3'), text: this.onbWeight })
            .height(50).fontSize(14).type(InputType.Number).fontColor(COLOR_INK)
            .backgroundColor(COLOR_CARD).borderRadius(14)
            .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
            .onChange((v: string) => { this.onbWeight = v; }).margin({ top: 12 })
          TextInput({ placeholder: $r('app.string.hmsg_d665968de1c9'), text: this.onbCity })
            .height(50).fontSize(14).fontColor(COLOR_INK)
            .backgroundColor(COLOR_CARD).borderRadius(14)
            .border({ width: 1, color: '#E6E3F4' }).padding({ left: 14, right: 14 })
            .onChange((v: string) => { this.onbCity = v; }).margin({ top: 12 })
        } else if (this.onbStep === 2) {
          Text('既往病史（一行一项，可留空）').fontSize(12).fontColor(COLOR_INK).margin({ top: 16 })
          TextArea({ placeholder: '例如：高血压 10 年；青霉素过敏', text: this.onbHistory })
            .height(150).fontSize(14).fontColor(COLOR_INK)
            .backgroundColor(COLOR_CARD).borderRadius(14)
            .border({ width: 1, color: '#E6E3F4' }).padding(12)
            .onChange((v: string) => { this.onbHistory = v; }).margin({ top: 8 })
        } else {
          Text('请确认以下信息').fontSize(12).fontColor(COLOR_SUB).margin({ top: 16 })
          Text(`姓名：${this.onbName}`).fontSize(13).fontColor(COLOR_INK).margin({ top: 10 })
          Text(`性别：${this.onbGender}`).fontSize(13).fontColor(COLOR_INK).margin({ top: 6 })
          Text(`生日：${this.onbBirth}`).fontSize(13).fontColor(COLOR_INK).margin({ top: 6 })
          Text(`身高/体重：${this.onbHeight} cm / ${this.onbWeight} kg`).fontSize(13)
            .fontColor(COLOR_INK).margin({ top: 6 })
          Text(`城市：${this.onbCity}`).fontSize(13).fontColor(COLOR_INK).margin({ top: 6 })
          Text(`健康史：${this.onbHistory.length > 0 ? this.onbHistory : '未填写'}`).fontSize(13)
            .fontColor(COLOR_INK).margin({ top: 6 }).maxLines(4)
        }
        if (this.error.length > 0) {
          Text(localizeError(this.error)).fontSize(11).fontColor('#D95F1A').margin({ top: 10 })
        }
        Row() {
          if (this.onbStep > 0) {
            Text('上一步').fontSize(13).fontColor(COLOR_PURPLE).layoutWeight(1)
              .textAlign(TextAlign.Center).height(42).borderRadius(21)
              .backgroundColor('#F0EDFF').margin({ right: 8 })
              .onClick(() => { this.onbStep = this.onbStep - 1; })
          }
          Text(this.onbStep === 3
            ? (this.submitting ? $r('app.string.hp_onb_submitting') : $r('app.string.hp_onb_submit'))
            : '下一步')
            .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
            .layoutWeight(1).height(42).textAlign(TextAlign.Center).borderRadius(21)
            .backgroundColor(COLOR_PURPLE)
            .opacity(this.submitting ? 0.55 : 1)
            .enabled(!this.submitting)
            .onClick(() => {
              if (this.onbStep < 3) {
                if (this.onbStep === 0 && this.onbName.trim().length === 0) {
                  this.error = '请填写姓名';
                  return;
                }
                this.error = '';
                this.onbStep = this.onbStep + 1;
              } else {
                this.submitOnboarding();
              }
            })
        }.width('100%').margin({ top: 22 })
        Text($r('app.string.hp_footer_profile')).fontSize(9).fontColor(COLOR_MUTED)
          .lineHeight(13).margin({ top: 16 })
      }
      .width('100%').alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20, bottom: 60 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  private checkupRiskOf(checkup: Checkup): string {
    const view = checkup as CheckupView;
    const level = (checkup.analysis?.risk_level ?? '').toLowerCase();
    if (level === 'high') return 'high';
    if (level === 'medium') return 'medium';
    const details = checkup.analysis?.risk_detail_items ?? [];
    for (let i = 0; i < details.length; i++) {
      if ((details[i].risk ?? '').toLowerCase() === 'high') return 'high';
    }
    const items = checkup.analysis?.item_analyses ?? [];
    for (let i = 0; i < items.length; i++) {
      if ((items[i].risk ?? '').toLowerCase() === 'high') return 'high';
    }
    return level.length > 0 ? level : 'none';
  }

  private filteredCheckups(): Checkup[] {
    const result: Checkup[] = [];
    for (let i = 0; i < this.checkups.length; i++) {
      const checkup = this.checkups[i];
      const view = checkup as CheckupView;
      if (view.is_ui_artifact === true) continue;
      const risk = this.checkupRiskOf(checkup);
      if (this.checkupFilter === 'risk' && risk !== 'high') continue;
      if (this.checkupFilter === 'abnormal' && (risk === 'low' || risk === 'none')) continue;
      result.push(checkup);
    }
    return result;
  }

  private mergedNoteOf(view: DedupeInfo): string {
    const merged = view.merged_count ?? view.duplicate_count ?? view.dedupe_group_size ?? 0;
    if (merged > 1) {
      return this.tpl($r('app.string.pf_merged'), [`${merged}`]);
    }
    return '';
  }

  private documentRiskOf(doc: HealthDocument): string {
    const view = doc as HealthDocumentView;
    const level = (view.analysis?.risk_level ?? '').toLowerCase();
    if (level.length > 0) return level;
    const status = (doc.status ?? '').toLowerCase();
    if (status === 'failed' || status === 'error' || (doc.error ?? '').length > 0) return 'abnormal';
    return 'none';
  }

  private filteredDocuments(): HealthDocument[] {
    const result: HealthDocument[] = [];
    for (let i = 0; i < this.documents.length; i++) {
      const doc = this.documents[i];
      const status = (doc.status ?? '').toLowerCase();
      if (this.documentFilter === 'parsed') {
        if (['completed', 'success', 'parsed', 'ready'].indexOf(status) < 0) continue;
      } else if (this.documentFilter === 'pending') {
        if (status.length > 0 && ['pending', 'uploaded', 'parsing'].indexOf(status) < 0) continue;
      } else if (this.documentFilter === 'failed') {
        if (['failed', 'error'].indexOf(status) < 0 && (doc.error ?? '').length === 0) continue;
      }
      result.push(doc);
    }
    return result;
  }

  private timelineDisplay(): TimelineItem[] {
    const result: TimelineItem[] = [];
    const seen: string[] = [];
    for (let i = 0; i < this.timelineItems.length; i++) {
      const item = this.timelineItems[i];
      const key = `${item.event_type ?? ''}|${item.event_time ?? ''}|${item.title ?? ''}|${item.summary ?? ''}`;
      if (seen.indexOf(key) >= 0) continue;
      seen.push(key);
      result.push(item);
    }
    return result;
  }

  private historyDisplay(): HistoryItem[] {
    const result: HistoryItem[] = [];
    const seen: string[] = [];
    for (let i = 0; i < this.historyItems.length; i++) {
      const item = this.historyItems[i];
      const key = `${item.type ?? ''}|${item.occurred_at ?? ''}|${item.title ?? ''}|${item.summary ?? ''}`;
      if (seen.indexOf(key) >= 0) continue;
      seen.push(key);
      result.push(item);
    }
    return result;
  }

  private timelineEvidence(item: TimelineItem): string {
    const view = item as TimelineItemView;
    return (view.evidence ?? '').trim();
  }

  private timelineCohort(item: TimelineItem): string {
    const view = item as TimelineItemView;
    const summary = (view.cohort_summary ?? '').trim();
    const disclaimer = (view.cohort_disclaimer ?? '').trim();
    if (summary.length === 0) return '';
    return disclaimer.length > 0 ? `${summary}（${disclaimer}）` : summary;
  }

  @Builder
  private historyView(): void {
    Column({ space: 10 }) {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = 'records'; })
        Text($r('app.string.hui_19e0e3f3df89')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Blank()
        Text($r('app.string.hui_38108eaa1d32')).fontSize(12).fontColor(COLOR_PURPLE)
          .onClick(() => { this.openHistory(); })
      }.width('100%').padding({ top: 14, left: 12, right: 16 })
      if (this.historyUpdatedLabel.length > 0) {
        Text(this.tpl($r('app.string.tpl_msg_086'), [`${this.historyUpdatedLabel}`]))
          .fontSize(9).fontColor(COLOR_MUTED).width('100%').padding({ left: 16 })
      }
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (this.listError.length > 0 && !this.detailLoading) {
        Row({ space: 10 }) {
          Text(this.listError).fontSize(11).fontColor(COLOR_ORANGE).layoutWeight(1)
          Button(this.textOf($r('app.string.pf_retry'))).fontSize(11).height(30)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.openHistory(); })
        }.width('100%').padding({ left: 16, right: 16 })
      }
      if (!this.detailLoading && this.listError.length === 0 && this.historyDisplay().length === 0) {
        Text($r('app.string.hui_77cf867de771')).fontSize(12).fontColor(COLOR_SUB).padding(16)
      } else if (this.historyDisplay().length > 0) {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.historyDisplay(), (item: HistoryItem) => {
              Column({ space: 4 }) {
                Text(item.title ?? '未命名记录').fontSize(14).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_INK)
                Text(this.tpl($r('app.string.tpl_pair'), [`${item.type ?? this.textOf($r('app.string.w_record'))}`, `${item.occurred_at ?? ''}`]))
                  .fontSize(10).fontColor(COLOR_SUB)
                if (item.summary) {
                  Text(item.summary).fontSize(11).fontColor(COLOR_INK).maxLines(2)
                }
                if (this.mergedNoteOf(item as HistoryItemView).length > 0) {
                  Text(this.mergedNoteOf(item as HistoryItemView)).fontSize(9).fontColor(COLOR_SUB)
                }
              }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
              .backgroundColor(COLOR_CARD).borderRadius(16)
            }, (item: HistoryItem, index: number) => item.id ?? `${index}`)
          }.padding({ left: 16, right: 16, bottom: 80 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private checkupsView(): void {
    Column({ space: 10 }) {
      Row({ space: 6 }) {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = this.checkupsBackPage || 'records'; })
        Text($r('app.string.hui_28a5a04e3393')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
        Text($r('app.string.hui_2cd9e6ce817d')).fontSize(11).fontColor(COLOR_PURPLE)
          .onClick(() => { this.showCheckupForm = !this.showCheckupForm; })
        Text($r('app.string.hui_38108eaa1d32')).fontSize(11).fontColor(COLOR_PURPLE)
          .onClick(() => { this.openCheckups(); })
      }.width('100%').padding({ top: 14, left: 12, right: 12 })
      if (this.checkupsUpdatedLabel.length > 0) {
        Text(this.checkupsUpdatedLabel).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').padding({ left: 16 })
      }
      Row({ space: 8 }) {
        Text(this.textOf($r('app.string.pf_all'))).fontSize(11).height(30).padding({ left: 14, right: 14 })
          .borderRadius(15).fontColor(this.checkupFilter === 'all' ? '#FFFFFF' : COLOR_PURPLE)
          .backgroundColor(this.checkupFilter === 'all' ? COLOR_PURPLE : '#F4F2FF')
          .onClick(() => { this.checkupFilter = 'all'; })
        Text(this.textOf($r('app.string.c_risk_high'))).fontSize(11).height(30).padding({ left: 14, right: 14 })
          .borderRadius(15).fontColor(this.checkupFilter === 'risk' ? '#FFFFFF' : '#B3261E')
          .backgroundColor(this.checkupFilter === 'risk' ? '#B3261E' : '#FDEBE9')
          .onClick(() => { this.checkupFilter = 'risk'; })
        Text(this.textOf($r('app.string.h2_abnormal'))).fontSize(11).height(30).padding({ left: 14, right: 14 })
          .borderRadius(15).fontColor(this.checkupFilter === 'abnormal' ? '#FFFFFF' : COLOR_ORANGE)
          .backgroundColor(this.checkupFilter === 'abnormal' ? COLOR_ORANGE : '#FFF4EC')
          .onClick(() => { this.checkupFilter = 'abnormal'; })
      }.width('100%').padding({ left: 16 })
      if (this.showCheckupForm) {
        Column({ space: 6 }) {
          Row() {
            Text(this.checkupDateInput.length > 0 ? this.checkupDateInput :
              this.textOf($r('app.string.h6_date_select')))
              .fontSize(11).fontColor(this.checkupDateInput.length > 0 ? COLOR_INK : COLOR_SUB)
              .layoutWeight(1)
          }
          .height(34).padding({ left: 10, right: 10 }).width('100%')
          .backgroundColor('#FFFFFF').borderRadius(8)
          .onClick(() => { this.openDatePicker('checkup'); })
          TextInput({ placeholder: $r('app.string.hmsg_36948e4dea0b'), text: this.checkupInstitutionInput })
            .onChange((v: string) => { this.checkupInstitutionInput = v; }).height(34).fontSize(11)
          TextArea({ placeholder: $r('app.string.hmsg_6c7015a7397e'), text: this.checkupSummaryInput })
            .onChange((v: string) => { this.checkupSummaryInput = v; }).height(50).fontSize(11)
          Row({ space: 5 }) {
            TextInput({ placeholder: $r('app.string.hmsg_5dc84200e9b1'), text: this.checkupItemName })
              .onChange((v: string) => { this.checkupItemName = v; }).height(34).fontSize(10).layoutWeight(2)
            TextInput({ placeholder: $r('app.string.hmsg_321b9558401a'), text: this.checkupItemValue })
              .onChange((v: string) => { this.checkupItemValue = v; }).height(34).fontSize(10).layoutWeight(1)
            TextInput({ placeholder: $r('app.string.hmsg_8ec8c8c712be'), text: this.checkupItemUnit })
              .onChange((v: string) => { this.checkupItemUnit = v; }).height(34).fontSize(10).width(58)
          }.width('100%')
          Button(this.detailLoading ? '保存中…' : '保存体检记录')
            .height(34).width('100%').fontSize(11)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.detailLoading)
            .onClick(() => { this.addCheckup(); })
        }.padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(12)
      }
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (this.listError.length > 0 && !this.detailLoading) {
        Row({ space: 10 }) {
          Text(this.listError).fontSize(11).fontColor(COLOR_ORANGE).layoutWeight(1)
          Button(this.textOf($r('app.string.pf_retry'))).fontSize(11).height(30)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.openCheckups(); })
        }.width('100%').padding({ left: 16, right: 16 })
      }
      if (!this.detailLoading && this.listError.length === 0 && this.filteredCheckups().length === 0) {
        Text(this.textOf($r('app.string.pf_empty_filter'))).fontSize(12).fontColor(COLOR_SUB).padding(16)
      } else if (this.filteredCheckups().length > 0) {
        Scroll() {
          Column({ space: 10 }) {
            ForEach(this.filteredCheckups(), (checkup: Checkup) => {
              Column({ space: 6 }) {
                Row({ space: 8 }) {
                  Text(checkup.checkup_date ?? '日期未填').fontSize(15).fontWeight(FontWeight.Bold)
                    .fontColor(COLOR_INK).layoutWeight(1)
                  if (checkup.analysis !== undefined) {
                    this.riskBadge(checkup.analysis ?? {})
                  }
                }.width('100%')
                Text(checkup.institution ?? '机构未填').fontSize(11).fontColor(COLOR_SUB)
                Text(checkup.summary ?? '暂无摘要').fontSize(12).fontColor(COLOR_INK)
                  .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
                if (this.mergedNoteOf(checkup as CheckupView).length > 0) {
                  Text(this.mergedNoteOf(checkup as CheckupView)).fontSize(9).fontColor(COLOR_SUB)
                }
                if ((checkup.analysis ?? undefined) !== undefined &&
                  this.checkupRiskText(checkup.analysis ?? {}).length > 0) {
                  Text(this.checkupRiskText(checkup.analysis ?? {})).fontSize(11).fontColor(COLOR_INK)
                    .maxLines(4).textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                if ((checkup.items ?? []).length > 0) {
                  Text(this.tpl($r('app.string.tpl_checkup_metrics'), [`${(checkup.items ?? []).length}`])).fontSize(10).fontColor(COLOR_PURPLE)
                }
                Row({ space: 8 }) {
                  Text($r('app.string.hui_b35a5530d746')).fontSize(11).fontColor(COLOR_PURPLE).layoutWeight(1)
                    .onClick(() => { this.openCheckupDetail(checkup); })
                  if (checkup.analysis !== undefined) {
                    Text($r('app.string.c_analysis_btn')).fontSize(11).fontColor(COLOR_PURPLE)
                      .onClick(() => {
                        this.openCheckupAnalysis(
                          `${checkup.checkup_date ?? ''} ${checkup.institution ?? ''}`.trim(), checkup.analysis);
                      })
                  }
                }.width('100%')
              }
              .alignItems(HorizontalAlign.Start).padding(16).width('100%')
              .backgroundColor(COLOR_CARD).borderRadius(20)
              .onClick(() => { this.openCheckupDetail(checkup); })
            }, (checkup: Checkup, index: number) => checkup.id ?? `${index}`)
          }.padding({ left: 16, right: 16, bottom: 90 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private documentsView(): void {
    Column({ space: 12 }) {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = this.documentsBackPage || 'records'; })
        Text($r('app.string.hui_ddb961b9ec41')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Blank()
        Text($r('app.string.hui_a977650db1ae')).fontSize(12).fontColor(COLOR_PURPLE)
          .onClick(() => { this.pickAndUpload(); })
      }.width('100%').padding({ top: 14, left: 12, right: 16 })
      if (this.documentsUpdatedLabel.length > 0) {
        Text(this.documentsUpdatedLabel).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').padding({ left: 16 })
      }
      Row({ space: 8 }) {
        Text('全部').fontSize(11).height(30).padding({ left: 14, right: 14 })
          .borderRadius(15).fontColor(this.documentFilter === 'all' ? '#FFFFFF' : COLOR_PURPLE)
          .backgroundColor(this.documentFilter === 'all' ? COLOR_PURPLE : '#F4F2FF')
          .onClick(() => { this.documentFilter = 'all'; })
        Text('已解析').fontSize(11).height(30).padding({ left: 14, right: 14 })
          .borderRadius(15).fontColor(this.documentFilter === 'parsed' ? '#FFFFFF' : COLOR_GREEN)
          .backgroundColor(this.documentFilter === 'parsed' ? COLOR_GREEN : '#E9F8F2')
          .onClick(() => { this.documentFilter = 'parsed'; })
        Text('待解析').fontSize(11).height(30).padding({ left: 14, right: 14 })
          .borderRadius(15).fontColor(this.documentFilter === 'pending' ? '#FFFFFF' : COLOR_ORANGE)
          .backgroundColor(this.documentFilter === 'pending' ? COLOR_ORANGE : '#FFF4EC')
          .onClick(() => { this.documentFilter = 'pending'; })
        Text('失败').fontSize(11).height(30).padding({ left: 14, right: 14 })
          .borderRadius(15).fontColor(this.documentFilter === 'failed' ? '#FFFFFF' : '#B3261E')
          .backgroundColor(this.documentFilter === 'failed' ? '#B3261E' : '#FDEBE9')
          .onClick(() => { this.documentFilter = 'failed'; })
      }.width('100%').padding({ left: 16 })
      Column() {
        AiProgressRow({ running: this.docParsing, template: this.textOf($r('app.string.an_records_parsing')) })
      }.padding({ left: 16, right: 16 })
      if (this.uploading || this.uploadText.length > 0) {
        Text(this.uploadText).fontSize(11).fontColor(COLOR_SUB).padding({ left: 16 })
      }
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (this.listError.length > 0 && !this.detailLoading) {
        Row({ space: 10 }) {
          Text(this.listError).fontSize(11).fontColor(COLOR_ORANGE).layoutWeight(1)
          Button(this.textOf($r('app.string.pf_retry'))).fontSize(11).height(30)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.openDocuments(); })
        }.width('100%').padding({ left: 16, right: 16 })
      }
      if (!this.detailLoading && this.listError.length === 0 && this.filteredDocuments().length === 0) {
        Text(this.textOf($r('app.string.pf_empty_filter'))).fontSize(12).fontColor(COLOR_SUB).padding(16)
      } else if (this.filteredDocuments().length > 0) {
        Scroll() {
          Column({ space: 10 }) {
            ForEach(this.filteredDocuments(), (doc: HealthDocument) => {
              Column({ space: 4 }) {
                Text(doc.title ?? doc.file_name ?? '未命名文档').fontSize(14)
                  .fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
                if (this.mergedNoteOf(doc as HealthDocumentView).length > 0) {
                  Text(this.mergedNoteOf(doc as HealthDocumentView)).fontSize(9).fontColor(COLOR_SUB)
                }
                Text(this.tpl($r('app.string.tpl_status'), [`${doc.status ?? this.textOf($r('app.string.w_unknown'))}`])).fontSize(11).fontColor(COLOR_SUB)
              }
              .alignItems(HorizontalAlign.Start).padding(16).width('100%')
              .backgroundColor(COLOR_CARD).borderRadius(20)
              .onClick(() => {
                if (doc.id) {
                  this.openDocumentDetail(doc.id);
                }
              })
            }, (doc: HealthDocument, index: number) => doc.id ?? `${index}`)
          }.padding({ left: 16, right: 16, bottom: 90 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private profileEditView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'records'; })
          Text($r('app.string.hui_8c59a69b6752')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        TextInput({ placeholder: $r('app.string.hmsg_be4c2616b177'), text: this.editName })
          .onChange((v: string) => { this.editName = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_ded1020a7cac'), text: this.editGender })
          .onChange((v: string) => { this.editGender = v; }).height(44)
        Row() {
          Text(this.editBirth.length > 0 ? this.editBirth : this.textOf($r('app.string.h6_date_select')))
            .fontSize(14).fontColor(this.editBirth.length > 0 ? COLOR_INK : COLOR_SUB)
            .layoutWeight(1)
        }
        .height(44).padding({ left: 12, right: 12 }).width('100%')
        .backgroundColor('#FFFFFF').borderRadius(8)
        .onClick(() => { this.openDatePicker('editBirth'); })
        TextInput({ placeholder: $r('app.string.hmsg_338681292ca1'), text: this.editHeight })
          .type(InputType.Number).onChange((v: string) => { this.editHeight = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_1b1ba27447b3'), text: this.editWeight })
          .type(InputType.Number).onChange((v: string) => { this.editWeight = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_79bc23adfdc9'), text: this.editAddress })
          .onChange((v: string) => { this.editAddress = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_cfd2d7c195e3'), text: this.editOccupation })
          .onChange((v: string) => { this.editOccupation = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_001b59dcefb9'), text: this.editMarital })
          .onChange((v: string) => { this.editMarital = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_480ab1cb3b07'), text: this.editEmergencyContact })
          .onChange((v: string) => { this.editEmergencyContact = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_26c2bc3e354d'), text: this.editEmergencyPhone })
          .onChange((v: string) => { this.editEmergencyPhone = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_bc35c750a1ed'), text: this.editConstitution })
          .onChange((v: string) => { this.editConstitution = v; }).height(44)
        Text($r('app.string.hui_3ef22197ed7c')).fontSize(10).fontColor(COLOR_SUB)
        TextArea({ placeholder: $r('app.string.hmsg_3c7c00796233'), text: this.editAllergies })
          .onChange((v: string) => { this.editAllergies = v; }).height(70)
        TextArea({ placeholder: $r('app.string.hmsg_68b7a08d5742'), text: this.editMedications })
          .onChange((v: string) => { this.editMedications = v; }).height(70)
        TextArea({ placeholder: $r('app.string.hmsg_47f6b0142d62'), text: this.editPast })
          .onChange((v: string) => { this.editPast = v; }).height(70)
        TextArea({ placeholder: $r('app.string.hmsg_e13f9142a68f'), text: this.editFamily })
          .onChange((v: string) => { this.editFamily = v; }).height(70)
        TextArea({ placeholder: $r('app.string.hmsg_10504f06c5ee'), text: this.editSurgeries })
          .onChange((v: string) => { this.editSurgeries = v; }).height(70)
        TextArea({ placeholder: $r('app.string.hmsg_060e62993f10'), text: this.editVaccinations })
          .onChange((v: string) => { this.editVaccinations = v; }).height(70)
        TextArea({ placeholder: $r('app.string.hmsg_8a912812a24d'), text: this.editSupplements })
          .onChange((v: string) => { this.editSupplements = v; }).height(70)
        Text($r('app.string.hui_b1b430342c2b')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        TextInput({ placeholder: $r('app.string.hmsg_9aee95f4c594'), text: this.editSleep })
          .onChange((v: string) => { this.editSleep = v; }).height(38).fontSize(11)
        TextInput({ placeholder: $r('app.string.hmsg_4b2a7fdf0617'), text: this.editDiet })
          .onChange((v: string) => { this.editDiet = v; }).height(38).fontSize(11)
        TextInput({ placeholder: $r('app.string.hmsg_205ea4deae78'), text: this.editExercise })
          .onChange((v: string) => { this.editExercise = v; }).height(38).fontSize(11)
        TextInput({ placeholder: $r('app.string.hmsg_9e14acbd7b68'), text: this.editSmoking })
          .onChange((v: string) => { this.editSmoking = v; }).height(38).fontSize(11)
        TextInput({ placeholder: $r('app.string.hmsg_068f644c531e'), text: this.editAlcohol })
          .onChange((v: string) => { this.editAlcohol = v; }).height(38).fontSize(11)
        TextInput({ placeholder: $r('app.string.hmsg_16d7447b755a'), text: this.editMood })
          .onChange((v: string) => { this.editMood = v; }).height(38).fontSize(11)
        TextArea({ placeholder: $r('app.string.hmsg_db6ddb242302'), text: this.editNotes })
          .onChange((v: string) => { this.editNotes = v; }).height(100)
        TextInput({ placeholder: $r('app.string.hmsg_188505f544b3'), text: this.editTags })
          .onChange((v: string) => { this.editTags = v; }).height(40).fontSize(11)
        if (this.error.length > 0) {
          Text(localizeError(this.error)).fontSize(11).fontColor('#D95F1A')
        }
        Button(this.saving ? '保存中…' : '保存档案')
          .width('100%').height(46).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .enabled(!this.saving)
          .onClick(() => { this.saveProfileEdit(); })
      }.padding({ left: 16, right: 16, bottom: 90 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private checkupDetailView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = this.checkupDetailBackPage || 'checkups'; })
          Text($r('app.string.hui_83b4580159f0')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        Row({ space: 8 }) {
          Text(this.selectedCheckup.checkup_date ?? '日期未填').fontSize(18)
            .fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
          if (this.selectedCheckup.analysis !== undefined) {
            this.riskBadge(this.selectedCheckup.analysis ?? {})
          }
        }.width('100%')
        Text(this.selectedCheckup.institution ?? '机构未填').fontSize(12).fontColor(COLOR_SUB)
          .width('100%')
        if (this.selectedCheckup.summary) {
          Text(this.selectedCheckup.summary).fontSize(12).fontColor(COLOR_INK).width('100%')
        }
        if (this.selectedCheckup.analysis !== undefined) {
          if (this.checkupRiskText(this.selectedCheckup.analysis ?? {}).length > 0) {
            Text(this.checkupRiskText(this.selectedCheckup.analysis ?? {}))
              .fontSize(11).fontColor(COLOR_INK).width('100%')
          }
          if ((this.selectedCheckup.analysis?.risk_detail_items ?? []).length > 0) {
            Text($r('app.string.rp_key_items')).fontSize(12).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE).width('100%').padding({ top: 4 })
            ForEach(this.selectedCheckup.analysis?.risk_detail_items ?? [],
              (item: CheckupRiskDetailItem) => {
                this.riskDetailCard(item)
              }, (item: CheckupRiskDetailItem, index: number) => `cd-rd-${index}`)
          }
          Button($r('app.string.c_analysis_btn')).fontSize(11).height(36).width('100%')
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => {
              const checkup = this.selectedCheckup;
              this.openCheckupAnalysis(
                `${checkup.checkup_date ?? ''} ${checkup.institution ?? ''}`.trim(), checkup.analysis);
            })
        }
        Text(this.tpl($r('app.string.tpl_selected_metrics'), [`${(this.selectedCheckup.items ?? []).length}`])).fontSize(12)
          .fontColor(COLOR_PURPLE).width('100%')
        ForEach(this.selectedCheckup.items ?? [], (item: CheckupItem) => {
          Row() {
            Column({ space: 2 }) {
              Text(item.item_name ?? '').fontSize(12).fontColor(COLOR_INK)
              Text(item.ref_text ?? item.category ?? '').fontSize(9).fontColor(COLOR_SUB)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text(`${item.value_text ?? item.value_num ?? ''} ${item.unit ?? ''}`)
              .fontSize(12).fontColor(item.abnormal ? '#D95F1A' : COLOR_INK)
          }.padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(12)
        }, (item: CheckupItem, index: number) => item.id ?? `${index}`)
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private documentDetailView(): void {
    Column({ space: 12 }) {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = this.documentDetailBackPage || 'documents'; })
        Text($r('app.string.hui_6b2add2649dd')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Blank()
        Text($r('app.string.hui_af57b02c34e8')).fontSize(12).fontColor(COLOR_PURPLE)
          .onClick(() => { this.parseSelectedDocument(); })
      }.width('100%').padding({ top: 14, left: 12, right: 16 })
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (!this.detailLoading) {
        Text(this.selectedDocument.title ?? this.selectedDocument.file_name ?? '报告')
          .fontSize(18).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).width('100%')
        Text(this.tpl($r('app.string.tpl_status'), [`${this.selectedDocument.status ?? this.textOf($r('app.string.w_unknown'))}`])).fontSize(11)
          .fontColor(COLOR_SUB).width('100%')
        if (this.selectedDocument.error) {
          Text(this.selectedDocument.error).fontSize(11).fontColor('#D95F1A').width('100%')
        }
        Scroll() {
          Text(this.selectedDocument.raw_text ?? '解析原文尚未生成，点右上角「解析」触发。')
            .fontSize(12).lineHeight(20).fontColor(COLOR_INK).width('100%')
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').padding({ left: 16, right: 16, bottom: 80 })
    .backgroundColor(COLOR_BG)
  }

  @Builder
  private goalsView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'records'; })
          Text($r('app.string.hui_fbbed0446f84')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hui_ea1e9e81fcb8')).fontSize(10).fontColor(COLOR_PURPLE).margin({ right: 10 })
            .onClick(() => { this.rebuildGoalsFromPersona(); })
          Text($r('app.string.hui_dd6083e39e2c')).fontSize(10).fontColor(COLOR_PURPLE).margin({ right: 10 })
            .onClick(() => { this.loadWeeklyReport(); })
          Text($r('app.string.hui_38108eaa1d32')).fontSize(10).fontColor(COLOR_PURPLE)
            .onClick(() => { this.openGoals(); })
        }.width('100%').padding({ top: 14 })
        if (this.timelineUpdatedLabel.length > 0) {
          Text(this.tpl($r('app.string.tpl_msg_086'), [`${this.timelineUpdatedLabel}`]))
            .fontSize(9).fontColor(COLOR_MUTED)
        }
        AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
        if (this.listError.length > 0 && !this.detailLoading) {
          Row({ space: 10 }) {
            Text(this.listError).fontSize(11).fontColor(COLOR_ORANGE).layoutWeight(1)
            Button(this.textOf($r('app.string.pf_retry'))).fontSize(11).height(30)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .onClick(() => { this.openTimeline(); })
          }.width('100%')
        }
        if (!this.detailLoading) {
          if (this.weeklyReport.task_total !== undefined) {
            Column({ space: 4 }) {
              Text($r('app.string.hui_5adb4f79d1c8')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              Text(this.tpl($r('app.string.tpl_weekly_progress'), [`${this.weeklyReport.task_completed ?? 0}`, `${this.weeklyReport.task_total ?? 0}`, `${Math.round((this.weeklyReport.completion_rate ?? 0) * (this.weeklyReport.completion_rate !== undefined && this.weeklyReport.completion_rate <= 1 ? 100 : 1))}`]))
                .fontSize(10).fontColor(COLOR_SUB)
              Text(this.tpl($r('app.string.tpl_weekly_goal'), [`${this.weeklyReport.overdue_count ?? 0}`, `${this.weeklyReport.achieved_goal_count ?? 0}`]))
                .fontSize(10).fontColor(COLOR_SUB)
              Text(`${this.weeklyReport.week_start ?? ''} ~ ${this.weeklyReport.week_end ?? ''}`).fontSize(9).fontColor(COLOR_SUB)
            }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
            .backgroundColor('#F2EFFF').borderRadius(10)
          }
          TextInput({ placeholder: $r('app.string.hmsg_86ed31cae6db'), text: this.newGoalTitle })
            .onChange((v: string) => { this.newGoalTitle = v; }).height(38)
          Row({ space: 8 }) {
            TextInput({ placeholder: $r('app.string.hmsg_ba60a36336b6'), text: this.newGoalTarget })
              .type(InputType.Number).onChange((v: string) => { this.newGoalTarget = v; })
              .layoutWeight(1).height(36)
            TextInput({ placeholder: $r('app.string.hmsg_8ec8c8c712be'), text: this.newGoalUnit })
              .onChange((v: string) => { this.newGoalUnit = v; }).layoutWeight(1).height(36)
            Button($r('app.string.hui_5444202bfd22')).fontSize(10).height(36).backgroundColor(COLOR_PURPLE)
              .fontColor('#FFFFFF').onClick(() => { this.addGoal(); })
          }
          if (this.selectedGoalId.length > 0) {
            Row({ space: 8 }) {
              TextInput({ placeholder: $r('app.string.hmsg_8b0db6787147'), text: this.goalProgress })
                .type(InputType.Number).onChange((v: string) => { this.goalProgress = v; })
                .layoutWeight(1).height(36)
              Button($r('app.string.hui_88aadc3fdd27')).fontSize(10).height(36).backgroundColor(COLOR_PURPLE)
                .fontColor('#FFFFFF').onClick(() => { this.saveGoalProgress(); })
            }.width('100%')
          }
          Text($r('app.string.hui_3b6ea0c5b129')).fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if (this.goals.length === 0) {
            Text($r('app.string.hui_8476f0e11ec2')).fontSize(12).fontColor(COLOR_SUB)
          }
          ForEach(this.goals, (goal: HealthGoal) => {
            Column({ space: 4 }) {
              Text(goal.title ?? '未命名目标').fontSize(14).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_INK)
              if (goal.current_value !== undefined || goal.target_value !== undefined) {
                Text(this.tpl($r('app.string.tpl_goal_progress'), [`${goal.current_value ?? '--'}`, `${goal.target_value ?? '--'}`, `${goal.unit ?? ''}`]))
                  .fontSize(11).fontColor(COLOR_SUB)
              }
              Row() {
                Text(goal.status ?? '').fontSize(10).fontColor(COLOR_PURPLE).layoutWeight(1)
                if (goal.id) {
                  Row({ space: 10 }) {
                    Text($r('app.string.hui_57043c0a0eb5')).fontSize(10).fontColor(COLOR_PURPLE)
                      .onClick(() => {
                        this.selectedGoalId = goal.id ?? '';
                        this.goalProgress = '';
                      })
                    Text($r('app.string.hui_3755f56f2f83')).fontSize(10).fontColor('#D95F1A')
                      .onClick(() => { this.deleteGoal(goal.id ?? ''); })
                  }
                }
              }.width('100%')
            }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(16)
          }, (goal: HealthGoal, index: number) => goal.id ?? `${index}`)
          Row({ space: 8 }) {
            TextInput({ placeholder: $r('app.string.hmsg_0b6b8694b87d'), text: this.newTaskTitle })
              .onChange((v: string) => { this.newTaskTitle = v; }).layoutWeight(1).height(36)
            Button($r('app.string.hui_2de2818c5b9f')).fontSize(10).height(36).backgroundColor(COLOR_PURPLE)
              .fontColor('#FFFFFF').onClick(() => { this.addTask(); })
          }.margin({ top: 8 })
          Text($r('app.string.hui_3172b317f9fc')).fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            .margin({ top: 8 })
          if (this.tasks.length === 0) {
            Text($r('app.string.hui_15652e6de74c')).fontSize(12).fontColor(COLOR_SUB)
          }
          ForEach(this.tasks, (task: HealthTask) => {
            Column({ space: 6 }) {
              Text(task.title ?? '未命名任务').fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(COLOR_INK)
              Text(`${task.task_type ?? ''} · ${task.status ?? ''} · ${task.next_due_at ?? task.due_at ?? ''}`)
                .fontSize(10).fontColor(COLOR_SUB)
              if ((task.status ?? 'pending') === 'pending' && task.id) {
                Row({ space: 8 }) {
                  Button($r('app.string.hui_33246f6a5e5b')).fontSize(10).height(28).layoutWeight(1)
                    .backgroundColor('#E8F7EF').fontColor('#2E6B57')
                    .onClick(() => { this.updateTask(task.id ?? '', true); })
                  Button($r('app.string.hui_31a98593f16d')).fontSize(10).height(28).layoutWeight(1)
                    .backgroundColor('#FFF1E8').fontColor('#B65A1C')
                    .onClick(() => { this.updateTask(task.id ?? '', false); })
                  Button($r('app.string.hui_4d0b4688c787')).fontSize(10).height(28).layoutWeight(1)
                    .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
                    .onClick(() => { this.cancelTask(task.id ?? ''); })
                }.width('100%')
              }
            }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(14)
          }, (task: HealthTask, index: number) => task.id ?? `${index}`)
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private timelineView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'records'; })
          Text($r('app.string.hui_97dad377a986')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hui_38108eaa1d32')).fontSize(12).fontColor(COLOR_PURPLE)
            .onClick(() => { this.openTimeline(); })
        }.width('100%').padding({ top: 14 })
        AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
        if (!this.detailLoading) {
          if (this.profileUpdates.length > 0) {
            Text(this.tpl($r('app.string.tpl_profile_updates'), [`${this.profileUpdates.length}`])).fontSize(12)
              .fontColor('#B65A1C')
            ForEach(this.profileUpdates, (update: ProfileUpdate) => {
              Row() {
                Text(update.title ?? update.field ?? '档案更新建议').fontSize(12)
                  .fontColor(COLOR_INK).layoutWeight(1)
                Button($r('app.string.hui_4562024ddec7')).fontSize(10).height(28).backgroundColor('#E8F7EF')
                  .fontColor('#2E6B57')
                  .onClick(() => {
                    if (update.id) {
                      this.applyProfileUpdate(update.id);
                    }
                  })
              }.padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(12)
            }, (update: ProfileUpdate, index: number) => update.id ?? `${index}`)
          }
          if (this.listError.length === 0 && this.timelineDisplay().length === 0) {
            Text($r('app.string.hui_1fac91cd5440')).fontSize(12).fontColor(COLOR_SUB)
          }
          ForEach(this.timelineDisplay(), (item: TimelineItem) => {
            Column({ space: 3 }) {
              Text(item.title ?? '未命名事件').fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(COLOR_INK)
              Text(`${item.event_type ?? ''} · ${item.event_time ?? ''}`).fontSize(10)
                .fontColor(COLOR_SUB)
              if (item.summary) {
                Text(item.summary).fontSize(11).fontColor(COLOR_INK).maxLines(2)
              }
              if (this.timelineEvidence(item).length > 0) {
                Text(`· ${this.timelineEvidence(item)}`).fontSize(9).fontColor(COLOR_SUB).maxLines(2)
              }
              if (this.timelineCohort(item).length > 0) {
                Text(this.timelineCohort(item)).fontSize(9).fontColor(COLOR_PURPLE).maxLines(3)
              }
              if (this.mergedNoteOf(item as TimelineItemView).length > 0) {
                Text(this.mergedNoteOf(item as TimelineItemView)).fontSize(9).fontColor(COLOR_SUB)
              }
            }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(14)
          }, (item: TimelineItem, index: number) => item.id ?? `${index}`)
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private trendsView(): void {
    Column({ space: 10 }) {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = 'records'; })
        Text($r('app.string.hui_56686fff04d6')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Blank()
        Text($r('app.string.hui_38108eaa1d32')).fontSize(12).fontColor(COLOR_PURPLE)
          .onClick(() => { this.openTrends(); })
      }.width('100%').padding({ top: 14, left: 12, right: 16 })
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (!this.detailLoading) {
        Text(this.tpl($r('app.string.tpl_abnormal_metrics'), [`${this.trendsData.abnormal_count ?? 0}`])).fontSize(13)
          .fontColor(COLOR_PURPLE).width('100%').padding({ left: 16 })
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.trendsData.indicators ?? [], (item: TrendIndicator) => {
              if ((item.point_count ?? 0) > 0) {
                Column({ space: 3 }) {
                  Text(`${item.item_name ?? ''} ${item.unit ?? ''}`).fontSize(13)
                    .fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
                  Text(this.tpl($r('app.string.tpl_trend_point'), [`${item.point_count ?? 0}`, `${item.analysis ?? ''}`]))
                    .fontSize(10).fontColor(COLOR_SUB).maxLines(2)
                }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
                .backgroundColor(COLOR_CARD).borderRadius(14)
              }
            }, (item: TrendIndicator, index: number) => `${item.item_name ?? index}`)
            ForEach(this.trendsData.suggestions ?? [], (suggestion: string, index: number) => {
              Text(`· ${suggestion}`).fontSize(11).fontColor(COLOR_INK)
            }, (suggestion: string, index: number) => `${index}`)
          }.padding({ left: 16, right: 16, bottom: 80 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  private async createDevicePairCode(): Promise<void> {
    if (this.devicePairBusy || this.memberId.length === 0) return;
    this.devicePairBusy = true;
    try {
      const result = await this.api.createDevicePairing(this.memberId, this.devicePairName.trim() || '小智语音设备');
      this.devicePairCode = result.pairing_code ?? '';
      this.devicePairExpires = result.pairing_expires_at ?? '';
      if (this.devicePairCode.length === 0) {
        promptAction.showToast({ message: '设备已创建，但未返回配对码' });
      }
      await this.loadDevices();
    } catch (e) {
      promptAction.showToast({ message: `生成配对码失败：${e}` });
    } finally {
      this.devicePairBusy = false;
    }
  }

  private async pairDeviceByInput(): Promise<void> {
    const code = this.devicePairInput.trim().toUpperCase();
    if (code.length === 0) {
      promptAction.showToast({ message: '请输入配对码' });
      return;
    }
    this.devicePairBusy = true;
    try {
      await this.api.pairDeviceByCode(code);
      this.devicePairInput = '';
      this.devicePairCode = '';
      promptAction.showToast({ message: '配对成功，设备已激活' });
      await this.loadDevices();
    } catch (e) {
      promptAction.showToast({ message: `配对失败：${e}` });
    } finally {
      this.devicePairBusy = false;
    }
  }

  private confirmUnbindDevice(device: DeviceInfo): void {
    if ((device.id ?? '').length === 0) return;
    AlertDialog.show({
      title: '解绑设备',
      message: `解绑后将不再接收「${device.name ?? '该设备'}」同步的数据，可稍后重新配对。`,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '解绑',
        action: () => { this.performUnbindDevice(device.id ?? ''); }
      }
    });
  }

  private async performUnbindDevice(deviceId: string): Promise<void> {
    if (deviceId.length === 0) return;
    try {
      await this.api.revokeDevice(deviceId);
      promptAction.showToast({ message: '设备已解绑' });
      await this.loadDevices();
    } catch (e) {
      promptAction.showToast({ message: `解绑失败：${e}` });
    }
  }

  @Builder
  private devicesView(): void {
    Column({ space: 10 }) {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = 'me'; })
        Column({ space: 2 }) {
          Text('DEVICES & DATA').fontSize(9).fontColor(COLOR_SUB)
          Text($r('app.string.devices_data')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        }.alignItems(HorizontalAlign.Start)
        Blank()
        Text($r('app.string.hui_38108eaa1d32')).fontSize(12).fontColor(COLOR_PURPLE)
          .onClick(() => { this.loadDevices(); })
      }.width('100%').padding({ top: 14, left: 12, right: 16 })
      if (this.devicesUpdatedLabel.length > 0) {
        Text(this.devicesUpdatedLabel).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').padding({ left: 16 })
      }
      Column({ space: 8 }) {
        Text('小智语音设备').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Text('为小智语音设备生成 6 位配对码，输入到设备后即可绑定到当前家庭。')
          .fontSize(9).fontColor(COLOR_SUB).lineHeight(14)
        TextInput({ placeholder: '设备名称，如：客厅小智', text: this.devicePairName })
          .height(38).fontSize(11)
          .onChange((v: string) => { this.devicePairName = v; })
        Button(this.devicePairBusy ? '处理中…' : '生成配对码').height(38).width('100%').fontSize(11)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .enabled(!this.devicePairBusy)
          .onClick(() => { this.createDevicePairCode(); })
        if (this.devicePairCode.length > 0) {
          Text(this.devicePairCode).fontSize(30).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE_DEEP)
          if (this.devicePairExpires.length > 0) {
            Text(`有效期至 ${this.devicePairExpires}`).fontSize(9).fontColor(COLOR_SUB)
          }
        }
        TextInput({ placeholder: '输入设备端生成的 6 位配对码', text: this.devicePairInput })
          .height(38).fontSize(11).type(InputType.Number)
          .onChange((v: string) => { this.devicePairInput = v; })
        Button(this.devicePairBusy ? '配对中…' : '完成配对').height(38).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .enabled(!this.devicePairBusy)
          .onClick(() => { this.pairDeviceByInput(); })
      }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
      .backgroundColor(COLOR_CARD).borderRadius(16).margin({ top: 10 })
      Column({ space: 8 }) {
        Row() {
          Text($r('app.string.hui_c26b7c3462c0')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            .layoutWeight(1)
          Button(this.bleScanning ? '停止扫描' : '扫描').fontSize(10).height(32)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.startBleScan(); })
        }.width('100%')
        if (this.bleStatus.length > 0) {
          Text(this.bleStatus).fontSize(10).fontColor(COLOR_SUB)
        }
        if (this.bleHeartRate.length > 0) {
          Text(this.tpl($r('app.string.tpl_heart_rate'), [`${this.bleHeartRate}`, `${this.bleConnectedName}`]))
            .fontSize(12).fontColor(COLOR_PURPLE)
        }
        if (this.bleBloodPressure.length > 0) {
          Text(this.tpl($r('app.string.tpl_bp'), [`${this.bleBloodPressure}`])).fontSize(12).fontColor(COLOR_PURPLE)
        }
        if (this.bleSpo2.length > 0) {
          Text(this.tpl($r('app.string.tpl_spo2'), [`${this.bleSpo2}`])).fontSize(12).fontColor(COLOR_PURPLE)
        }
        if (this.bleWeight.length > 0) {
          Text(this.tpl($r('app.string.tpl_weight'), [`${this.bleWeight}`])).fontSize(12).fontColor(COLOR_PURPLE)
        }
        if (this.bleTemperature.length > 0) {
          Text(this.tpl($r('app.string.tpl_temperature'), [`${this.bleTemperature}`])).fontSize(12).fontColor(COLOR_PURPLE)
        }
        if (this.bleGlucose.length > 0) {
          Text(this.tpl($r('app.string.tpl_glucose'), [`${this.bleGlucose}`])).fontSize(12).fontColor(COLOR_PURPLE)
        }
        ForEach(this.bleDevices, (device: BleDeviceInfo) => {
          Column({ space: 2 }) {
            Text(device.name).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text(`${device.services} · ${device.rssi} dBm · ${device.deviceId}`).fontSize(9)
              .fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
          .onClick(() => { this.connectBle(device); })
        }, (device: BleDeviceInfo, index: number) => device.deviceId)
        Text($r('app.string.hui_f000094b4fcd')).fontSize(9).fontColor(COLOR_SUB)
      }.padding(14).width('100%').backgroundColor('#F4F2FF').borderRadius(16)
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (this.devices.length === 0 && !this.detailLoading) {
        Text($r('app.string.hui_ec3c7af0ccf1')).fontSize(12).fontColor(COLOR_SUB).padding(16)
      }
      if (this.devices.length > 0) {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.devices, (device: DeviceInfo) => {
              Column({ space: 4 }) {
                Text(device.name ?? '未命名设备').fontSize(14).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_INK)
                Text(`${device.platform ?? ''} · ${device.device_model ?? ''}`).fontSize(10)
                  .fontColor(COLOR_SUB)
                Row() {
                  Text(this.tpl($r('app.string.tpl_device_status'), [`${device.status ?? this.textOf($r('app.string.w_unknown'))}`, `${device.last_sync_at ?? '--'}`]))
                    .fontSize(10).fontColor(COLOR_PURPLE).layoutWeight(1)
                  if ((device.status ?? '') !== 'revoked') {
                    Text('解绑').fontSize(10).fontColor('#B42318')
                      .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                      .backgroundColor('#FFF1F0').borderRadius(10)
                      .onClick(() => { this.confirmUnbindDevice(device); })
                  }
                }.width('100%').alignItems(VerticalAlign.Center)
                if ((device.status ?? '') === 'pending' && (device.pairing_code ?? '').length > 0) {
                  Text(`配对码 · ${device.pairing_code}`)
                    .fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE_DEEP)
                  if ((device.pairing_expires_at ?? '').length > 0) {
                    Text(`有效期至 ${device.pairing_expires_at}`).fontSize(9).fontColor(COLOR_SUB)
                  }
                }
              }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
              .backgroundColor(COLOR_CARD).borderRadius(16)
            }, (device: DeviceInfo, index: number) => device.id ?? `${index}`)
            Text($r('app.string.hui_e44d78b62909'))
              .fontSize(10).fontColor(COLOR_SUB).padding({ top: 8 })
          }.padding({ left: 16, right: 16, bottom: 80 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private mentalView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'clinical'; })
          Text($r('app.string.hui_a821c2342f2f')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        Row({ space: 8 }) {
          Button('PHQ-9').layoutWeight(1).height(36)
            .backgroundColor(this.mentalInstrument === 'PHQ-9' ? COLOR_PURPLE : '#F4F2FF')
            .fontColor(this.mentalInstrument === 'PHQ-9' ? '#FFFFFF' : COLOR_PURPLE)
            .onClick(() => { this.switchInstrument('PHQ-9'); })
          Button('GAD-7').layoutWeight(1).height(36)
            .backgroundColor(this.mentalInstrument === 'GAD-7' ? COLOR_PURPLE : '#F4F2FF')
            .fontColor(this.mentalInstrument === 'GAD-7' ? '#FFFFFF' : COLOR_PURPLE)
            .onClick(() => { this.switchInstrument('GAD-7'); })
        }
        Text($r('app.string.hui_b4b7603f32a3')).fontSize(10).fontColor(COLOR_SUB)
        ForEach(this.mentalQuestions(), (question: string, index: number) => {
          Column({ space: 4 }) {
            Text(`${index + 1}. ${question}`).fontSize(12).fontColor(COLOR_INK)
            Row({ space: 4 }) {
              ForEach([0, 1, 2, 3], (score: number) => {
                Text(['完全不会', '几天', '一半以上', '几乎每天'][score])
                  .fontSize(9)
                  .padding({ left: 5, right: 5, top: 4, bottom: 4 })
                  .backgroundColor((this.mentalAnswers[index] ?? 0) === score ? '#DCD5FF' : '#F4F2FF')
                  .fontColor(COLOR_PURPLE).borderRadius(8)
                  .onClick(() => { this.setMentalAnswer(index, score); })
              }, (score: number) => `${index}-${score}`)
            }
          }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
        }, (question: string, index: number) => `${index}`)
        Button(this.clinicalLoading ? '计算中…' : '提交并计算')
          .height(40).width('100%').backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .enabled(!this.clinicalLoading)
          .onClick(() => { this.submitMental(); })
        AiProgressRow({ running: this.clinicalLoading, template: this.textOf($r('app.string.an_percent')) })
        if (this.mentalResult.score !== undefined) {
          Column({ space: 4 }) {
            Text(this.tpl($r('app.string.tpl_score'), [`${this.mentalResult.score}`])).fontSize(16).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE)
            Text(this.tpl($r('app.string.tpl_mental_severity'), [`${this.mentalResult.severity ?? this.mentalResult.level ?? '--'}`, `${this.mentalResult.max_score !== undefined ? this.tpl($r('app.string.tpl_mental_score'), [`${this.mentalResult.score ?? 0}`, `${this.mentalResult.max_score}`]) : ''}`]))
              .fontSize(12).fontColor(COLOR_INK)
            Text(this.mentalResult.interpretation ?? this.mentalResult.advice ?? '').fontSize(11).fontColor(COLOR_SUB)
            ForEach(this.mentalResult.suggestions ?? [], (suggestion: string) => {
              Text(`· ${suggestion}`).fontSize(11).fontColor(COLOR_INK)
            }, (suggestion: string, index: number) => `${index}`)
          }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private clinicalView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'home'; })
          Text($r('app.string.health_tools')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        Text($r('app.string.hui_e8365dd4f051')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        TextArea({ placeholder: $r('app.string.hmsg_7a1377b1bb31'), text: this.triageText })
          .onChange((v: string) => { this.triageText = v; }).height(80)
        Button($r('app.string.hui_6cc83276d3f6')).height(38).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.runTriage(); })
        if (this.triageResult.level) {
          Text(this.tpl($r('app.string.tpl_triage'), [`${this.triageResult.level}`])).fontSize(12).fontColor(COLOR_PURPLE)
          Text(this.triageResult.emergency_advice ?? this.triageResult.advice ?? '').fontSize(11).fontColor(COLOR_INK)
          ForEach(this.triageResult.actions ?? [], (action: string) => {
            Text(`· ${action}`).fontSize(11).fontColor(COLOR_SUB)
          }, (action: string, index: number) => `${index}`)
        }
        Button($r('app.string.hui_90f9f722b9ca')).height(38).backgroundColor('#F4F2FF')
          .fontColor(COLOR_PURPLE).margin({ top: 6 })
          .onClick(() => { this.openTongue(); })
        Button($r('app.string.hui_83a7d9ceab95')).height(38).backgroundColor('#F4F2FF')
          .fontColor(COLOR_PURPLE).margin({ top: 6 })
          .onClick(() => { this.openSoap(); })
        Button($r('app.string.hui_e70f7a88d16c')).height(38).backgroundColor('#F4F2FF')
          .fontColor(COLOR_PURPLE).margin({ top: 6 })
          .onClick(() => { this.page = 'mental'; })
        Text($r('app.string.hui_595532224e21')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          .margin({ top: 6 })
        TextInput({ placeholder: $r('app.string.hmsg_5cd55b45d25f'), text: this.medText })
          .onChange((v: string) => { this.medText = v; }).height(44)
        Button($r('app.string.hui_ed58a95ba831')).height(38).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.runMedication(); })
        if (this.medResult.risk_level) {
          Text(this.tpl($r('app.string.tpl_risk'), [`${this.medResult.risk_level}`])).fontSize(12).fontColor(COLOR_PURPLE)
          ForEach(this.medResult.advice ?? [], (advice: string) => {
            Text(`· ${advice}`).fontSize(11).fontColor(COLOR_INK)
          }, (advice: string, index: number) => `${index}`)
        }
        Text($r('app.string.hui_81ffc26ce4c1')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          .margin({ top: 6 })
        Row({ space: 8 }) {
          TextInput({ placeholder: $r('app.string.hmsg_28c02ea68433'), text: this.clinicalAge })
            .type(InputType.Number).onChange((v: string) => { this.clinicalAge = v; })
            .layoutWeight(1).height(40)
          TextInput({ placeholder: $r('app.string.hmsg_fe8aa4ef93bd'), text: this.clinicalSex })
            .onChange((v: string) => { this.clinicalSex = v; }).layoutWeight(1).height(40)
        }
        Button($r('app.string.hui_953229c1f70b')).height(38).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.loadPreventive(); })
        ForEach(this.preventiveItems, (item: PreventiveItem) => {
          Column({ space: 2 }) {
            Text(item.title ?? item.name ?? '').fontSize(12).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
            Text(item.description ?? item.advice ?? '').fontSize(11).fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
        }, (item: PreventiveItem, index: number) => `${index}`)
        AiProgressRow({ running: this.clinicalLoading, template: this.textOf($r('app.string.an_percent')) })
        if (this.error.length > 0) {
          Text(localizeError(this.error)).fontSize(10).fontColor('#D95F1A')
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private modelSettingsView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.hui_183414408d44')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hui_38108eaa1d32')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.refreshModelData(); })
        }.width('100%').padding({ top: 14 })
        Text($r('app.string.hui_d5474e1393f7'))
          .fontSize(10).fontColor(COLOR_SUB)
        Column({ space: 4 }) {
          Text($r('app.string.hui_7f06ec27ae46')).fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(this.modelName.length > 0 ? `${this.modelName}  (${this.modelId})` : '系统默认模型')
            .fontSize(11).fontColor(COLOR_PURPLE)
          if (this.modelProvider.length > 0) {
            Text(this.tpl($r('app.string.tpl_supplier'), [`${this.modelProvider}`])).fontSize(9).fontColor(COLOR_SUB)
          }
        }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(14)
        Row({ space: 6 }) {
          TextInput({ placeholder: 'temperature', text: this.modelTemperature })
            .onChange((v: string) => { this.modelTemperature = v; }).height(34).fontSize(10).layoutWeight(1)
          TextInput({ placeholder: 'top_p', text: this.modelTopP })
            .onChange((v: string) => { this.modelTopP = v; }).height(34).fontSize(10).layoutWeight(1)
          TextInput({ placeholder: 'max_tokens', text: this.modelMaxTokens })
            .onChange((v: string) => { this.modelMaxTokens = v; }).height(34).fontSize(10).layoutWeight(1)
        }.width('100%')
        Row({ space: 8 }) {
          Button($r('app.string.models')).height(32).fontSize(11).layoutWeight(1)
            .backgroundColor(this.modelManageMode === 'provider' ? '#F4F2FF' : COLOR_PURPLE)
            .fontColor(this.modelManageMode === 'provider' ? COLOR_PURPLE : '#FFFFFF')
            .onClick(() => { this.modelManageMode = 'choose'; })
          Button($r('app.string.hui_96861813fa96')).height(32).fontSize(11).layoutWeight(1)
            .backgroundColor(this.modelManageMode === 'provider' ? COLOR_PURPLE : '#F4F2FF')
            .fontColor(this.modelManageMode === 'provider' ? '#FFFFFF' : COLOR_PURPLE)
            .onClick(() => { this.modelManageMode = 'provider'; })
        }.width('100%')
        if (this.modelManageMode === 'provider') {
          Column({ space: 8 }) {
            Text($r('app.string.hui_a6cc75c182f1')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            TextInput({ placeholder: $r('app.string.hmsg_bfe3206090f1'), text: this.providerNewName })
              .onChange((v: string) => { this.providerNewName = v; }).height(38).fontSize(11)
            TextInput({ placeholder: $r('app.string.hmsg_75ae6a8a7dd1'), text: this.providerNewLabel })
              .onChange((v: string) => { this.providerNewLabel = v; }).height(38).fontSize(11)
            TextInput({ placeholder: $r('app.string.hmsg_6c14e3750d21'), text: this.providerNewBase })
              .onChange((v: string) => { this.providerNewBase = v; }).height(38).fontSize(11)
            Button(this.modelManageBusy ? '处理中…' : '创建供应商')
              .width('100%').height(38).fontSize(11).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .enabled(!this.modelManageBusy)
              .onClick(() => { this.createCustomProvider(); })
          }.padding(12).width('100%').backgroundColor(COLOR_CARD).borderRadius(14)
        }
        if (this.modelManageMode === 'config') {
          Column({ space: 8 }) {
            Row() {
              Text(this.tpl($r('app.string.tpl_config'), [`${this.modelManageProvider}`])).fontSize(13).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_INK).layoutWeight(1)
              Text($r('app.string.hui_5d5815647c76')).fontSize(10).fontColor(COLOR_SUB)
                .onClick(() => { this.modelManageMode = 'choose'; })
            }.width('100%')
            TextInput({ placeholder: 'API Key', text: this.modelApiKey })
              .onChange((v: string) => { this.modelApiKey = v; }).height(38).fontSize(11)
              .type(InputType.Password)
            TextInput({ placeholder: $r('app.string.hmsg_3bf58a94057f'), text: this.modelBaseUrl })
              .onChange((v: string) => { this.modelBaseUrl = v; }).height(38).fontSize(11)
            Row({ space: 8 }) {
              Button(this.modelManageBusy ? '保存中…' : '保存').height(34).fontSize(10).layoutWeight(1)
                .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
                .enabled(!this.modelManageBusy)
                .onClick(() => { this.saveProviderConfig(); })
              Button(this.modelManageBusy ? '验证中…' : '验证 Key').height(34).fontSize(10).layoutWeight(1)
                .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
                .enabled(!this.modelManageBusy)
                .onClick(() => { this.verifyProviderKey(); })
            }.width('100%')
            if (this.modelVerifyMessage.length > 0) {
              Text(this.modelVerifyMessage).fontSize(10)
                .fontColor(this.modelVerifyMessage.includes('通过') || this.modelVerifyMessage.includes('已保存') ? '#067647' : '#B42318')
            }
            Divider().color('#EDEBFA')
            Text($r('app.string.hui_a5ddc0524d43')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            TextInput({ placeholder: $r('app.string.hmsg_0bcc310d05f0'), text: this.modelManageName })
              .onChange((v: string) => { this.modelManageName = v; }).height(38).fontSize(11)
            TextInput({ placeholder: $r('app.string.hmsg_8e759b9280c5'), text: this.modelManageLabel })
              .onChange((v: string) => { this.modelManageLabel = v; }).height(38).fontSize(11)
            Row({ space: 6 }) {
              ForEach(['llm', 'multimodal', 'embedding', 'rerank', 'image', 'audio'], (type: string) => {
                Text(type).fontSize(9)
                  .fontColor(this.modelManageType === type ? '#FFFFFF' : COLOR_PURPLE)
                  .backgroundColor(this.modelManageType === type ? COLOR_PURPLE : '#F4F2FF')
                  .padding({ left: 7, right: 7, top: 3, bottom: 3 }).borderRadius(9)
                  .onClick(() => { this.modelManageType = type; })
              }, (type: string) => type)
            }.width('100%')
            Button(this.modelManageBusy ? '保存中…' : (this.editingModelId.length > 0 ? '保存模型' : '添加模型'))
              .width('100%').height(36).fontSize(11).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .enabled(!this.modelManageBusy)
              .onClick(() => { this.createCustomModel(); })
          }.padding(12).width('100%').backgroundColor(COLOR_CARD).borderRadius(14)
        }
        ForEach(this.modelProviders, (provider: ModelProviderItem) => {
          Column({ space: 5 }) {
            Row() {
              Text(provider.label ?? provider.name ?? provider.id ?? '供应商').fontSize(12)
                .fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
              if (provider.is_builtin === false) {
                Text($r('app.string.hui_3755f56f2f83')).fontSize(9).fontColor('#D95F1A').margin({ right: 10 })
                  .onClick(() => { this.deleteCustomProvider(provider); })
              }
              Text($r('app.string.hui_d7d7ce790b9a')).fontSize(10).fontColor(COLOR_PURPLE)
                .onClick(() => { this.chooseProviderForConfig(provider); })
            }.width('100%')
            ForEach(provider.models ?? [], (model: ModelItem) => {
              Row() {
                Text(`${model.name ?? model.model_name ?? model.id ?? ''}`).fontSize(10).fontColor(COLOR_SUB)
                  .layoutWeight(1)
                if ((model.model_config_id ?? '').length > 0) {
                  Text($r('app.string.hui_a7f814c0a40d')).fontSize(9).fontColor(COLOR_PURPLE).margin({ right: 8 })
                    .onClick(() => { this.editCustomModel(model); })
                  Text($r('app.string.hui_3755f56f2f83')).fontSize(9).fontColor('#D95F1A').margin({ right: 8 })
                    .onClick(() => { this.deleteCustomModel(model); })
                }
                if (this.modelId === (model.model_id ?? model.id ?? '')) {
                  Text($r('app.string.hui_f24ddc2bef8f')).fontSize(9).fontColor('#067647')
                } else {
                  Text($r('app.string.hui_70b208202ce5')).fontSize(9).fontColor(COLOR_PURPLE)
                    .onClick(() => { this.selectModel(provider, model); })
                }
              }.width('100%')
            }, (model: ModelItem, index: number) => model.model_id ?? model.id ?? `${index}`)
          }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
        }, (provider: ModelProviderItem, index: number) => provider.id ?? provider.name ?? `${index}`)
        if (this.customProviders().length > 0) {
          Text($r('app.string.hui_eecf139e11d5')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            .width('100%').margin({ top: 6 })
          ForEach(this.customProviders(), (provider: ProviderConfigItem) => {
            Column({ space: 4 }) {
              Row() {
                Text(provider.label ?? provider.name ?? '自定义供应商').fontSize(12)
                  .fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
                Text($r('app.string.hui_d7d7ce790b9a')).fontSize(9).fontColor(COLOR_PURPLE).margin({ right: 10 })
                  .onClick(() => {
                    const target: ModelProviderItem = {
                      id: provider.id,
                      name: provider.name,
                      label: provider.label,
                      is_builtin: false
                    };
                    this.chooseProviderForConfig(target);
                  })
                Text($r('app.string.hui_3755f56f2f83')).fontSize(9).fontColor('#D95F1A')
                  .onClick(() => {
                    const target: ModelProviderItem = {
                      id: provider.id,
                      name: provider.name,
                      label: provider.label,
                      is_builtin: false
                    };
                    this.deleteCustomProvider(target);
                  })
              }.width('100%')
              ForEach(provider.models ?? [], (model: ModelItem) => {
                Text(model.model_name ?? model.name ?? model.id ?? '').fontSize(10)
                  .fontColor(COLOR_SUB)
              }, (model: ModelItem, index: number) => `${model.id ?? ''}-${index}`)
            }.padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(12)
          }, (provider: ProviderConfigItem, index: number) => `${provider.id ?? ''}-${index}`)
        }
        Text($r('app.string.hui_f9301cbf146e'))
          .fontSize(9).fontColor(COLOR_SUB)
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private aboutView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.hui_1ded56371d1a')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        Column({ space: 6 }) {
          Text($r('app.string.hui_396c4b7ade31')).fontSize(22).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(`HarmonyOS · v${this.appVersionName}`).fontSize(11).fontColor(COLOR_SUB)
          Text($r('app.string.hui_4e970631b4a1'))
            .fontSize(11).fontColor(COLOR_INK)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 8 }) {
          Text($r('app.string.hui_4ca624a6d275')).fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text($r('app.string.hui_a682ed7a7195'))
            .fontSize(11).fontColor(COLOR_INK)
          Text($r('app.string.hui_f47e01715d79'))
            .fontSize(11).fontColor(COLOR_INK)
          Text($r('app.string.hui_d0b0950e9f9c'))
            .fontSize(11).fontColor(COLOR_INK)
          Text($r('app.string.hui_89e2190d802d'))
            .fontSize(11).fontColor(COLOR_INK)
          Text($r('app.string.hui_e82379264531'))
            .fontSize(11).fontColor(COLOR_INK)
          Text($r('app.string.hui_e961612a3539'))
            .fontSize(11).fontColor(COLOR_INK)
          Text($r('app.string.hui_1025a260cb9b'))
            .fontSize(11).fontColor(COLOR_INK)
          Text($r('app.string.hui_826abe03b659'))
            .fontSize(11).fontColor(COLOR_INK)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text($r('app.string.hui_86e118291ed4')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text('https://tend.ldityun.com').fontSize(10).fontColor(COLOR_SUB)
          Text(this.tpl($r('app.string.tpl_version'), [`${this.appVersionName}`])).fontSize(10).fontColor(COLOR_SUB)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Button('后台监测设置').height(42).width('100%').fontSize(12)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.page = 'monitor'; })
        Button('检查更新').height(42).width('100%').fontSize(12)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.page = 'updates'; })
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private consultationDetailView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'soap'; })
          Text($r('app.string.hui_6954c60cb8f5')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hui_188896795f1d')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.exportSelectedConsultation(); })
        }.width('100%').padding({ top: 14 })
        AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
        if (!this.detailLoading) {
          Column({ space: 5 }) {
            Text(this.selectedConsultationRecord.chief_complaint ?? '咨询记录').fontSize(16)
              .fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text(`${this.selectedConsultationRecord.created_at ?? ''} · ${this.selectedConsultationRecord.status ?? ''}`)
              .fontSize(10).fontColor(COLOR_SUB)
            Text(this.tpl($r('app.string.tpl_triage'), [`${this.selectedConsultationRecord.triage_level ?? this.textOf($r('app.string.w_not_graded'))}`]))
              .fontSize(10).fontColor(COLOR_PURPLE)
          }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(14)
          ForEach(['subjective', 'objective', 'assessment', 'plan'], (section: string) => {
            Column({ space: 3 }) {
              Text(section === 'subjective' ? 'S · 主观' : section === 'objective' ? 'O · 客观' :
                section === 'assessment' ? 'A · 评估' : 'P · 计划')
                .fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
              Text(section === 'subjective' ? (this.selectedConsultationRecord.subjective ?? '') :
                section === 'objective' ? (this.selectedConsultationRecord.objective ?? '') :
                section === 'assessment' ? (this.selectedConsultationRecord.assessment ?? '') :
                (this.selectedConsultationRecord.plan ?? ''))
                .fontSize(11).fontColor(COLOR_INK).lineHeight(18)
            }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(12)
          }, (section: string) => section)
          if (this.consultationMarkdown.length > 0) {
            Text($r('app.string.hui_7c107cebfcc3')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text(this.consultationMarkdown).fontSize(9).fontColor(COLOR_SUB)
              .padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(10)
          }
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private tongueDatasetsView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'clinical'; })
          Text($r('app.string.hui_74b9e25cb5ac')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hui_38108eaa1d32')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.openTongueDatasets(); })
        }.width('100%').padding({ top: 14 })
        AiProgressRow({ running: this.tongueDatasetLoading, template: this.textOf($r('app.string.an_loading')) })
        if (!this.tongueDatasetLoading) {
          Column({ space: 4 }) {
            Text(this.tpl($r('app.string.tpl_tongue_datasets'), [`${this.tongueStats.dataset_count ?? 0}`])).fontSize(18)
              .fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.tpl($r('app.string.tpl_tongue_samples_total'), [`${this.tongueStats.total_samples ?? 0}`])).fontSize(11).fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(14)
          ForEach(this.tongueDatasetNames(), (name: string) => {
            Row() {
              Text(name).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
              Text(this.tpl($r('app.string.tpl_tongue_count'), [`${this.tongueStats.datasets?.[name]?.count ?? 0}`])).fontSize(10).fontColor(COLOR_SUB)
            }.padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(10)
          }, (name: string) => name)
          if ((this.tongueBenchmark.available ?? false) === true) {
            Text($r('app.string.hui_aef6cb305a57')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              .width('100%').margin({ top: 4 })
            ForEach(this.tongueBenchmarkNames(), (name: string) => {
              Text(this.tpl($r('app.string.tpl_tongue_benchmark'), [`${name}`, `${this.tongueBenchmark.datasets?.[name]?.samples ?? 0}`])).fontSize(10)
                .fontColor(COLOR_SUB).width('100%')
            }, (name: string) => name)
          }
          Text($r('app.string.hui_019cb5b8b5b4')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            .width('100%').margin({ top: 4 })
          ForEach(this.tongueSamples, (sample: TongueSampleItem) => {
            Row({ space: 8 }) {
              if ((sample.image_url ?? '').length > 0) {
                Image(this.tongueImageUrl(sample.image_url ?? ''))
                  .width(72).height(72).borderRadius(8).objectFit(ImageFit.Cover)
                  .backgroundColor('#F4F2FF')
              }
              Column({ space: 2 }) {
                Text(this.tpl($r('app.string.tpl_tongue_sample'), [`${sample.dataset ?? this.textOf($r('app.string.w_dataset'))}`, `${sample.split ?? this.textOf($r('app.string.w_unlabeled'))}`, `${sample.gender ?? ''}`]))
                  .fontSize(11).fontColor(COLOR_INK)
                Text((sample.labels ?? []).join('、')).fontSize(10).fontColor(COLOR_PURPLE)
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            }.padding(8).width('100%').backgroundColor(COLOR_CARD).borderRadius(10)
          }, (sample: TongueSampleItem, index: number) => `${sample.id ?? ''}-${index}`)
          Row({ space: 8 }) {
            Button($r('app.string.hui_b41561d80765')).height(34).fontSize(10).layoutWeight(1)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.loadTongueSamplePage(false); })
            Button($r('app.string.hui_67a246a344ae')).height(34).fontSize(10).layoutWeight(1)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.loadTongueSamplePage(true); })
          }.width('100%')
          Text(this.tpl($r('app.string.tpl_tongue_total_offset'), [`${this.tongueSampleTotal}`, `${this.tongueDatasetOffset}`]))
            .fontSize(9).fontColor(COLOR_SUB)
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private soapView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'clinical'; })
          Text($r('app.string.hui_4d7707edde19')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        TextInput({ placeholder: $r('app.string.hmsg_bbeec9b14698'), text: this.soapChief })
          .onChange((v: string) => { this.soapChief = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_4263dbc90c5e'), text: this.soapPresent })
          .onChange((v: string) => { this.soapPresent = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_2b2923ac6680'), text: this.soapPast })
          .onChange((v: string) => { this.soapPast = v; }).height(44)
        TextInput({ placeholder: $r('app.string.hmsg_35fef159378f'), text: this.soapFamily })
          .onChange((v: string) => { this.soapFamily = v; }).height(44)
        Row({ space: 8 }) {
          TextInput({ placeholder: $r('app.string.hmsg_28c02ea68433'), text: this.soapAge })
            .type(InputType.Number).onChange((v: string) => { this.soapAge = v; })
            .layoutWeight(1).height(40)
          TextInput({ placeholder: $r('app.string.hmsg_fe8aa4ef93bd'), text: this.soapSex })
            .onChange((v: string) => { this.soapSex = v; }).layoutWeight(1).height(40)
        }
        Button(this.clinicalLoading ? '生成中…' : '生成 SOAP 记录')
          .height(40).width('100%').backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .enabled(!this.clinicalLoading)
          .onClick(() => { this.submitSoap(); })
        AiProgressRow({ running: this.clinicalLoading, template: this.textOf($r('app.string.an_percent')) })
        if (this.soapResult.id) {
          Column({ space: 6 }) {
            Text(this.tpl($r('app.string.tpl_status'), [`${this.soapResult.status ?? '--'}`])).fontSize(11).fontColor(COLOR_SUB)
            Text('Subjective').fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.soapResult.subjective ?? '').fontSize(11).fontColor(COLOR_INK)
            Text('Objective').fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.soapResult.objective ?? '').fontSize(11).fontColor(COLOR_INK)
            Text('Assessment').fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.soapResult.assessment ?? '').fontSize(11).fontColor(COLOR_INK)
            Text('Plan').fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.soapResult.plan ?? '').fontSize(11).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
        }
        Text($r('app.string.hui_6e029eb2f7ab')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          .margin({ top: 6 })
        ForEach(this.consultations, (record: ConsultationRecord) => {
          Column({ space: 3 }) {
            Text(record.chief_complaint ?? '咨询记录').fontSize(12).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
              .onClick(() => { this.openConsultationRecord(record); })
            Text(`${record.created_at ?? ''} · ${record.status ?? ''}`).fontSize(10)
              .fontColor(COLOR_SUB)
            Text($r('app.string.hui_b12ffe6600fe')).fontSize(9).fontColor(COLOR_PURPLE)
              .onClick(() => { this.openConsultationRecord(record); })
            if (record.plan) {
              Text(record.plan).fontSize(10).fontColor(COLOR_INK).maxLines(2)
            }
          }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
        }, (record: ConsultationRecord, index: number) => record.id ?? `${index}`)
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private coachDetailView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'coaches'; })
          Text($r('app.string.hui_ad2a7710a6ff')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
        if (!this.detailLoading) {
          Text(this.selectedCoach.realName ?? '康养师').fontSize(20)
            .fontWeight(FontWeight.Bold).fontColor(COLOR_INK).width('100%')
          Text(this.tpl($r('app.string.tpl_coach_meta'), [`${this.selectedCoach.city ?? ''}`, `${this.selectedCoach.yearsExperience ?? 0}`, `${this.selectedCoach.isOnline ? this.textOf($r('app.string.w_online')) : this.textOf($r('app.string.w_offline'))}`]))
            .fontSize(11).fontColor(COLOR_SUB).width('100%')
          Text(this.tpl($r('app.string.tpl_coach_rating'), [`${this.selectedCoach.rating ?? '--'}`, `${this.selectedCoach.consultationCount ?? 0}`]))
            .fontSize(11).fontColor(COLOR_PURPLE).width('100%')
          if ((this.selectedCoach.specialties ?? []).length > 0) {
            Text(this.tpl($r('app.string.tpl_coach_specialties'), [`${(this.selectedCoach.specialties ?? []).join(this.textOf($r('app.string.w_list_sep')))}`]))
              .fontSize(11).fontColor(COLOR_INK).width('100%')
          }
          Text(this.selectedCoach.introduction ?? '').fontSize(11).lineHeight(18)
            .fontColor(COLOR_INK).width('100%')
          Text($r('app.string.hui_da76744b0d4a')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            .margin({ top: 8 })
          TextArea({ placeholder: $r('app.string.hmsg_e5b9866ff71d'), text: this.coachQuestion })
            .onChange((v: string) => { this.coachQuestion = v; }).height(100)
          Button(this.coachSubmitting ? '提交中…' : '提交咨询')
            .width('100%').height(40).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.coachSubmitting)
            .onClick(() => { this.submitCoachQuestion(); })
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private coachConsultationsView(): void {
    Column({ space: 10 }) {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = 'coaches'; })
        Text($r('app.string.hui_3507dd0bd43a')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Blank()
      }.width('100%').padding({ top: 14, left: 12, right: 16 })
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (!this.detailLoading && this.myConsultations.length === 0) {
        Text($r('app.string.hui_53a7f806c951')).fontSize(12).fontColor(COLOR_SUB).padding(16)
      } else if (this.myConsultations.length > 0) {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.myConsultations, (consultation: CoachConsultation) => {
              Column({ space: 3 }) {
                Text(consultation.title ?? '康养咨询').fontSize(14).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_INK)
                Text(`${consultation.coach_name ?? ''} · ${consultation.status ?? ''}`).fontSize(10)
                  .fontColor(COLOR_SUB)
                Text(consultation.question ?? '').fontSize(11).fontColor(COLOR_INK).maxLines(2)
              }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
              .backgroundColor(COLOR_CARD).borderRadius(16)
              .onClick(() => {
                if (consultation.id) {
                  this.openConsultation(consultation.id);
                }
              })
            }, (consultation: CoachConsultation, index: number) => consultation.id ?? `${index}`)
          }.padding({ left: 16, right: 16, bottom: 80 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private coachConsultationDetailView(): void {
    Column() {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = 'coachConsultations'; })
        Text(this.selectedConsultation.title ?? '咨询详情').fontSize(18)
          .fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Blank()
      }.padding({ left: 12, right: 16, top: 14, bottom: 10 })
      Scroll() {
        Column({ space: 8 }) {
          Text(this.tpl($r('app.string.tpl_status'), [`${this.selectedConsultation.status ?? '--'}`])).fontSize(11)
            .fontColor(COLOR_SUB).width('100%')
          Text(this.selectedConsultation.question ?? '').fontSize(12).fontColor(COLOR_INK)
            .width('100%')
          ForEach(this.selectedConsultation.messages ?? [], (message: CoachMessage) => {
            Row() {
              if (message.sender_role === 'user') {
                Blank()
              }
              Text(message.content ?? '').fontSize(12).padding(10)
                .backgroundColor(message.sender_role === 'user' ? COLOR_PURPLE : COLOR_CARD)
                .fontColor(message.sender_role === 'user' ? '#FFFFFF' : COLOR_INK)
                .borderRadius(12).constraintSize({ maxWidth: '80%' })
              if (message.sender_role !== 'user') {
                Blank()
              }
            }.width('100%')
          }, (message: CoachMessage, index: number) => message.id ?? `${index}`)
          if (this.selectedConsultation.final_advice) {
            Text(this.tpl($r('app.string.tpl_coach_advice'), [`${this.selectedConsultation.final_advice}`]))
              .fontSize(12).fontColor(COLOR_INK).padding(10).width('100%')
              .backgroundColor('#E8F7EF').borderRadius(12)
          }
        }.padding({ left: 16, right: 16, bottom: 20 })
      }.layoutWeight(1)
      Row({ space: 8 }) {
        TextInput({ placeholder: $r('app.string.hmsg_bfa073ae7d4c'), text: this.coachMessageText })
          .onChange((v: string) => { this.coachMessageText = v; })
          .layoutWeight(1).height(42)
        Button($r('app.string.hui_1214d633a448')).height(42).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.sendCoachMessage(); })
      }.padding({ left: 12, right: 12, top: 8, bottom: 16 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  private archivePeriods(): string[] {
    const periods: string[] = ['day', 'week', 'month', 'year'];
    return periods;
  }

  @Builder
  private archiveView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => {
              this.stopArchiveAutoRefresh();
              this.page = this.archiveBackPage || 'me';
            })
          Column({ space: 2 }) {
            Text('HEALTH ARCHIVE').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.arc_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadMemberArchive(true); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        Text($r('app.string.arc_subtitle')).fontSize(11).fontColor(COLOR_SUB)
          .width('100%').padding({ left: 16 })
        Text(this.tpl($r('app.string.arc_version'),
          [`${this.archivePeriodLabel(this.archivePeriod)} · ${this.archive.updated_at ?? '--'}`]))
          .fontSize(9).fontColor(COLOR_MUTED).width('100%').padding({ left: 16 })
        Row({ space: 8 }) {
          ForEach(this.archivePeriods(), (period: string) => {
            Button(this.archivePeriodLabel(period)).fontSize(12).height(36).layoutWeight(1)
              .backgroundColor(this.archivePeriod === period ? COLOR_PURPLE : '#F4F2FF')
              .fontColor(this.archivePeriod === period ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.reloadArchivePeriod(period); })
          }, (period: string) => `arc-period-${period}`)
        }.width('100%').padding({ left: 16, right: 16 })
        AiProgressRow({ running: this.archiveLoading, template: this.textOf($r('app.string.an_archive')) })
        if (this.archiveError.length > 0) {
          Row({ space: 10 }) {
            Text(this.archiveError).fontSize(11).fontColor(COLOR_ORANGE).layoutWeight(1)
            Button(this.textOf($r('app.string.pf_retry'))).fontSize(11).height(30)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .onClick(() => { this.loadMemberArchive(true); })
          }.width('100%').padding({ left: 16, right: 16 })
        }
        if ((this.archive.score ?? 0) > 0 || (this.archive.summary ?? '').length > 0) {
          Column({ space: 4 }) {
            Text(`${this.archivePeriodLabel(this.archivePeriod)}综合评分`).fontSize(11).fontColor(COLOR_SUB)
            Row({ space: 8 }) {
              Text(`${this.archive.score ?? 0}`).fontSize(40).fontWeight(FontWeight.Bold)
                .fontColor(this.archiveScoreColor())
              Column({ space: 2 }) {
                if (this.archiveScoreLabel().length > 0) {
                  Text(this.archiveScoreLabel()).fontSize(13)
                    .fontWeight(FontWeight.Medium).fontColor(this.archiveScoreColor())
                }
                if ((this.archive.start ?? '').length > 0) {
                  Text(`${this.archive.start ?? ''} ~ ${this.archive.end ?? ''}`)
                    .fontSize(9).fontColor(COLOR_MUTED)
                }
              }.alignItems(HorizontalAlign.Start)
            }.width('100%')
            if ((this.archive.summary ?? '').length > 0) {
              Text(this.archive.summary ?? '').fontSize(11).lineHeight(17).fontColor(COLOR_INK)
            }
            Text((this.archive.score_delta_note ?? '').length > 0 ?
              (this.archive.score_delta_note ?? '') : this.textOf($r('app.string.arc_score_note')))
              .fontSize(9).fontColor(COLOR_SUB)
            if (this.archiveRiskCapReason().length > 0) {
              Row({ space: 8 }) {
                Text($r('app.string.sc_risk_cap')).fontSize(10).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_INK).layoutWeight(1)
                Text(this.archiveRiskCapLabel()).fontSize(9).fontColor('#FFFFFF')
                  .backgroundColor(this.riskLevelColor(this.archiveRiskCapLevel()))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
              }.width('100%')
              Text(this.archiveRiskCapReason()).fontSize(10).fontColor(COLOR_INK)
              if (this.archiveEvidenceLines().length > 0) {
                Text($r('app.string.sc_basis')).fontSize(9).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_PURPLE)
                ForEach(this.archiveEvidenceLines(), (line: string) => {
                  Text(`· ${line}`).fontSize(9).fontColor(COLOR_SUB)
                }, (line: string, index: number) => `ae-${index}`)
              }
            }
            if (this.archiveAdequacyHint().length > 0) {
              Text(`${this.textOf($r('app.string.sc_hint'))} · ${this.archiveAdequacyHint()}`)
                .fontSize(9).fontColor(COLOR_HERMES)
            }
          }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(20)
        }
        if ((this.archive.focus ?? []).length > 0 || this.archive.counts !== undefined) {
          Column({ space: 5 }) {
            Text('本期综合分析与建议').fontSize(13).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
            ForEach(this.archive.focus ?? [], (line: string) => {
              Text(`· ${line}`).fontSize(11).lineHeight(17).fontColor(COLOR_INK)
            }, (line: string, index: number) => `arc-focus-${index}`)
            if (this.archive.counts !== undefined) {
              Row() {
                Text(this.tpl($r('app.string.arc_count_events'),
                  [`${this.archive.counts?.events ?? 0}`])).fontSize(11).fontColor(COLOR_INK).layoutWeight(1)
                Text(this.tpl($r('app.string.arc_count_checkups'),
                  [`${this.archive.counts?.checkups ?? 0}`])).fontSize(11).fontColor(COLOR_INK).layoutWeight(1)
              }.width('100%')
              Row() {
                Text(this.tpl($r('app.string.arc_count_abnormal'),
                  [`${this.archive.counts?.abnormal_reports ?? 0}`])).fontSize(11)
                  .fontColor((this.archive.counts?.abnormal_reports ?? 0) > 0 ? COLOR_ORANGE : COLOR_INK)
                  .layoutWeight(1)
                Text(this.tpl($r('app.string.arc_count_documents'),
                  [`${this.archive.counts?.documents ?? 0}`])).fontSize(11).fontColor(COLOR_INK).layoutWeight(1)
              }.width('100%')
            }
          }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(20)
        }
        if (this.archiveEmpty()) {
          Text($r('app.string.arc_empty')).fontSize(11).fontColor(COLOR_SUB)
            .width('100%').padding({ left: 16, right: 16 })
        }
        Column({ space: 5 }) {
          Text('每日健康记录').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if (this.archiveDailyItems.length === 0) {
            Text('暂无每日汇总；当天记录会在 23:50 汇总后出现。')
              .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
          } else {
            ForEach(this.archiveDailyItems, (item: TimelineItem) => {
              Column({ space: 2 }) {
                Text(item.title ?? '每日健康记录').fontSize(11).fontColor(COLOR_INK)
                Text(item.event_time ?? '').fontSize(9).fontColor(COLOR_MUTED)
                if ((item.summary ?? '').length > 0) {
                  Text(item.summary ?? '').fontSize(9).fontColor(COLOR_SUB).lineHeight(14).maxLines(3)
                }
              }.alignItems(HorizontalAlign.Start).width('100%').padding({ top: 4, bottom: 4 })
            }, (item: TimelineItem, index: number) => `daily-${index}`)
          }
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        if (this.archiveUpdatedLabel.length > 0) {
          Text(this.tpl($r('app.string.arc_updated'), [`${this.archiveUpdatedLabel}`]))
            .fontSize(9).fontColor(COLOR_SUB).width('100%').padding({ left: 16 })
        }
        Text('评分随记录动态计算，每 10 分钟刷新；历史档案仅作健康管理参考。')
          .fontSize(9).fontColor(COLOR_MUTED).width('100%').padding({ left: 16, right: 16 })
        Text($r('app.string.arc_cached')).fontSize(9).fontColor(COLOR_SUB)
          .width('100%').padding({ left: 16, right: 16 })
      }.padding({ bottom: 90 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private familyAlertsView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.fa_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.pollFamilyAlerts(true); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        Text($r('app.string.fa_subtitle')).fontSize(11).fontColor(COLOR_SUB)
          .width('100%').padding({ left: 16 })
        Row({ space: 8 }) {
          Text(this.notifyEnabled ? $r('app.string.fa_notify_on') : $r('app.string.fa_notify_off'))
            .fontSize(10).fontColor(this.notifyEnabled ? COLOR_GREEN : COLOR_ORANGE).layoutWeight(1)
          if (!this.notifyEnabled) {
            Text($r('app.string.fa_notify_enable')).fontSize(10).fontColor(COLOR_PURPLE)
              .onClick(() => { this.enableFamilyAlertNotify(); })
          }
        }.width('100%').padding({ left: 16, right: 16 })
        Row() {
          Text(this.tpl($r('app.string.fa_polling'), [`${FAMILY_ALERT_POLL_MS / 1000}`]))
            .fontSize(9).fontColor(COLOR_MUTED).layoutWeight(1)
          Text(this.tpl($r('app.string.fa_count'), [`${this.familyAlertCount}`]))
            .fontSize(9).fontColor(COLOR_SUB)
        }.width('100%').padding({ left: 16, right: 16 })
        Text($r('app.string.fa_all_members')).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').padding({ left: 16 })
        AiProgressRow({ running: this.familyAlertLoading, template: this.textOf($r('app.string.an_loading')) })
        if (this.familyAlertError.length > 0) {
          Text(this.familyAlertError).fontSize(11).fontColor(COLOR_ORANGE)
            .width('100%').padding({ left: 16, right: 16 })
        }
        if (this.familyAlerts.length === 0) {
          Text($r('app.string.fa_empty')).fontSize(12).fontColor(COLOR_SUB)
            .width('100%').padding({ left: 16, top: 8 })
        } else {
          ForEach(this.familyAlerts, (alert: FamilyAlertItem) => {
            Column({ space: 4 }) {
              Row({ space: 8 }) {
                Text(this.familyAlertSeverityLabel(alert.severity ?? '')).fontSize(9).fontColor('#FFFFFF')
                  .backgroundColor(this.familyAlertSeverityColor(alert.severity ?? ''))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
                Text((alert.member_name ?? '').length > 0 ? (alert.member_name ?? '') :
                  this.textOf($r('app.string.fa_member')))
                  .fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
                Text(this.familyAlertTime(alert)).fontSize(9).fontColor(COLOR_MUTED)
              }.width('100%')
              if ((alert.title ?? '').length > 0) {
                Text(alert.title ?? '').fontSize(12).fontColor(COLOR_INK)
              }
              if ((alert.body ?? '').length > 0) {
                Text(alert.body ?? '').fontSize(11).lineHeight(16).fontColor(COLOR_SUB)
              }
            }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(16)
          }, (alert: FamilyAlertItem, index: number) => alert.id ?? `fa-${index}`)
        }
      }.padding({ left: 16, right: 16, bottom: 90 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private tongueHistoryDetail(item: TongueHistoryItem): void {
    Column({ space: 3 }) {
      if ((item.tongue_color ?? '').length > 0) {
        Text(`${this.textOf($r('app.string.tg_tongue_color'))} · ${item.tongue_color ?? ''}`)
          .fontSize(10).fontColor(COLOR_INK)
      }
      if ((item.tongue_shape ?? '').length > 0) {
        Text(`${this.textOf($r('app.string.tg_tongue_shape'))} · ${item.tongue_shape ?? ''}`)
          .fontSize(10).fontColor(COLOR_INK)
      }
      if ((item.coating_color ?? '').length > 0) {
        Text(`${this.textOf($r('app.string.tg_coating_color'))} · ${item.coating_color ?? ''}`)
          .fontSize(10).fontColor(COLOR_INK)
      }
      if ((item.coating_texture ?? '').length > 0) {
        Text(`${this.textOf($r('app.string.tg_coating_texture'))} · ${item.coating_texture ?? ''}`)
          .fontSize(10).fontColor(COLOR_INK)
      }
      if ((item.analysis ?? '').length > 0) {
        Text($r('app.string.tg_analysis_title')).fontSize(10).fontWeight(FontWeight.Bold)
          .fontColor(COLOR_PURPLE).padding({ top: 3 })
        Text(item.analysis ?? '').fontSize(11).lineHeight(17).fontColor(COLOR_INK)
      }
      if ((item.syndrome_hints ?? []).length > 0) {
        Text($r('app.string.tg_hints_title')).fontSize(10).fontWeight(FontWeight.Bold)
          .fontColor(COLOR_PURPLE).padding({ top: 3 })
        Text((item.syndrome_hints ?? []).join(' · ')).fontSize(10).fontColor(COLOR_INK)
      }
      if ((item.suggestions ?? []).length > 0) {
        Text($r('app.string.tg_suggestions_title')).fontSize(10).fontWeight(FontWeight.Bold)
          .fontColor(COLOR_PURPLE).padding({ top: 3 })
        ForEach(item.suggestions ?? [], (line: string) => {
          Text(`· ${line}`).fontSize(10).fontColor(COLOR_INK)
        }, (line: string, index: number) => `tgd-sug-${index}`)
      }
      Text(`${this.textOf($r('app.string.tg_record_time'))} ${this.tongueAnalyzedAt(item)}`)
        .fontSize(9).fontColor(COLOR_MUTED).padding({ top: 3 })
      if ((item.tongue_shape ?? '').length === 0 && (item.coating_texture ?? '').length === 0) {
        Text($r('app.string.tg_fields_missing')).fontSize(9).fontColor(COLOR_SUB)
      }
      Text($r('app.string.tg_disclaimer')).fontSize(9).fontColor(COLOR_SUB)
    }.alignItems(HorizontalAlign.Start).width('100%').padding({ top: 4 })
  }

  private async loadCareHub(): Promise<void> {
    if (this.careLoading) {
      return;
    }
    this.careLoading = true;
    try {
      const weeklyText = await this.api.weeklyStory();
      const weeklyEnvelope = JSON.parse(weeklyText) as CareEnvelopeWeekly;
      const weekly = weeklyEnvelope.Data ?? weeklyEnvelope.data ?? {};
      this.careHeadline = weekly.headline ?? '';
      this.careOneLine = weekly.one_line ?? '';
      this.careItems = weekly.items ?? [];
      this.careSuggestion = weekly.suggestion ?? '';
      const messagesText = await this.api.familyMessages(10);
      const messagesEnvelope = JSON.parse(messagesText) as CareEnvelopeMessages;
      const messagesData = messagesEnvelope.Data ?? messagesEnvelope.data ?? {};
      const messages = messagesData.items ?? [];
      this.careMessages = messages.map((item: CareMessageItem) =>
        `${item.sender_name ?? '家人'}：${item.content ?? ''}`);
      const celebrationsText = await this.api.celebrations();
      const celebrationsEnvelope = JSON.parse(celebrationsText) as CareEnvelopeCelebrations;
      const celebrationsData = celebrationsEnvelope.Data ?? celebrationsEnvelope.data ?? {};
      const celebrations = celebrationsData.items ?? [];
      this.careCelebrations = celebrations.map((item: CareCelebrationItem) =>
        `${item.title ?? ''} · ${item.date ?? ''}${item.days_until !== undefined ? ' · ' + item.days_until + '天后' : ''}`);

      const dialectText = await this.api.careDialect();
      const dialectEnvelope = JSON.parse(dialectText) as CareEnvelopeDialect;
      const dialectData = dialectEnvelope.Data ?? dialectEnvelope.data ?? {};
      this.careDialect = dialectData.dialect ?? 'mandarin';

      const privacyText = await this.api.privacyStatus();
      const privacyEnvelope = JSON.parse(privacyText) as CareEnvelopePrivacy;
      const privacyData = privacyEnvelope.Data ?? privacyEnvelope.data ?? {};
      this.careLocationEnabled = privacyData.location?.enabled ?? true;

      const burnoutText = await this.api.careBurnout();
      const burnoutEnvelope = JSON.parse(burnoutText) as CareEnvelopeBurnout;
      const burnoutData = burnoutEnvelope.Data ?? burnoutEnvelope.data ?? {};
      const questions = burnoutData.questions ?? [];
      this.careBurnoutIds = questions.map((item: CareBurnoutQuestion) => item.id ?? '');
      this.careBurnoutQuestions = questions.map((item: CareBurnoutQuestion) => item.text ?? '');
      this.careBurnoutAnswers = questions.map((item: CareBurnoutQuestion) => 0);
      const last = burnoutData.last;
      this.careBurnoutLast = last !== undefined && last !== null
        ? `最近一次：${last.score ?? 0}/${burnoutData.max_score ?? 24}${last.level !== undefined ? ' · ' + last.level : ''}`
        : '';

      const referralText = await this.api.careReferral();
      const referralEnvelope = JSON.parse(referralText) as CareEnvelopeReferral;
      const referralData = referralEnvelope.Data ?? referralEnvelope.data ?? {};
      this.careReferralTitle = referralData.title ?? '';
      const sectionLines: string[] = [];
      const sections = referralData.sections ?? [];
      sections.forEach((section: CareReferralSection) => {
        sectionLines.push('【' + (section.title ?? '') + '】');
        (section.lines ?? []).forEach((line: string) => sectionLines.push('· ' + line));
      });
      this.careReferralLines = sectionLines;
      this.careLoaded = true;
    } catch (e) {
      promptAction.showToast({ message: '康养关怀加载失败，请稍后再试' });
    } finally {
      this.careLoading = false;
    }
  }

  private async careCheckIn(type: string): Promise<void> {
    try {
      await this.api.careCheckIn(type);
      promptAction.showToast({ message: '已告诉家人' });
    } catch (e) {
      promptAction.showToast({ message: '发送失败，请稍后再试' });
    }
  }

  private careCheckInLabel(type: string): Resource {
    if (type === 'wake') {
      return $r('app.string.care_wake');
    }
    if (type === 'leave') {
      return $r('app.string.care_leave');
    }
    if (type === 'return') {
      return $r('app.string.care_return');
    }
    return $r('app.string.care_safe');
  }

  private careDialectLabel(value: string): Resource {
    if (value === 'yue') {
      return $r('app.string.care_dialect_yue');
    }
    if (value === 'sichuan') {
      return $r('app.string.care_dialect_sichuan');
    }
    return $r('app.string.care_dialect_mandarin');
  }

  private async saveCareDialect(value: string): Promise<void> {
    try {
      await this.api.saveCareDialect(value);
      this.careDialect = value;
      promptAction.showToast({ message: $r('app.string.care_saved') });
    } catch (e) {
      promptAction.showToast({ message: $r('app.string.care_save_failed') });
    }
  }

  private async toggleCarePrivacy(): Promise<void> {
    try {
      if (this.careLocationEnabled) {
        await this.api.privacyWithdraw('location');
      } else {
        await this.api.privacyGrant('location');
      }
      this.careLocationEnabled = !this.careLocationEnabled;
      promptAction.showToast({ message: $r('app.string.care_saved') });
    } catch (e) {
      promptAction.showToast({ message: $r('app.string.care_save_failed') });
    }
  }

  private async submitCareBurnout(): Promise<void> {
    const parts: string[] = [];
    for (let index = 0; index < this.careBurnoutIds.length; index++) {
      const id = this.careBurnoutIds[index];
      if (id.length === 0) {
        continue;
      }
      parts.push('"' + id + '":' + this.careBurnoutAnswers[index]);
    }
    try {
      await this.api.submitCareBurnout('{' + parts.join(',') + '}');
      promptAction.showToast({ message: '已提交' });
      await this.loadCareHub();
    } catch (e) {
      promptAction.showToast({ message: '提交失败，请稍后再试' });
    }
  }

  private confirmSos(): void {
    AlertDialog.show({
      title: '紧急求助',
      message: '确认通知家人？家人会收到紧急提醒。不会自动拨打 120。',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '通知家人',
        action: () => { this.sendCareSos(); }
      }
    });
  }

  private async sendCareSos(): Promise<void> {
    try {
      await this.api.sendSos('我在鸿蒙端按了紧急求助');
      promptAction.showToast({ message: '已通知家人' });
    } catch (e) {
      promptAction.showToast({ message: '通知失败，请直接拨打家人电话或 120' });
    }
  }

  private async pickFirstCheckImage(tongue: boolean): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const profile: cameraPicker.PickerProfile = {
        cameraPosition: 1,
        videoDuration: 0
      };
      const result = await cameraPicker.pick(context, [cameraPicker.PickerMediaType.PHOTO], profile);
      if (result.resultCode !== 0 || !result.resultUri || result.resultUri.length === 0) {
        return;
      }
      const base64 = await this.readImageAsBase64(result.resultUri);
      if (base64.length === 0) {
        promptAction.showToast({ message: '读取照片失败' });
        return;
      }
      if (tongue) {
        this.firstCheckTongue = base64;
        promptAction.showToast({ message: '舌照已拍好' });
      } else {
        this.firstCheckFace = base64;
        promptAction.showToast({ message: '正面照已拍好' });
      }
    } catch (e) {
      promptAction.showToast({ message: '拍照失败，请重试' });
    }
  }

  private async readImageAsBase64(uri: string): Promise<string> {
    try {
      const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(file.fd);
      const buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
      fileIo.closeSync(file);
      const helper = new util.Base64Helper();
      return helper.encodeToStringSync(new Uint8Array(buffer));
    } catch (e) {
      return '';
    }
  }

  private async submitFirstCheck(): Promise<void> {
    if (this.firstCheckFace.length === 0 || this.firstCheckTongue.length === 0) {
      promptAction.showToast({ message: '请先拍正面照和舌照' });
      return;
    }
    this.firstCheckBusy = true;
    try {
      const text = await this.api.firstCheckAnalyze(this.firstCheckFace, this.firstCheckTongue);
      const envelope = JSON.parse(text) as FirstCheckEnvelope;
      const data = envelope.Data ?? envelope.data ?? {};
      this.firstCheckSummary = data.summary ?? '';
      promptAction.showToast({ message: '首检完成' });
      await this.loadFirstCheckHistory();
    } catch (e) {
      promptAction.showToast({ message: '分析失败，请稍后再试' });
    } finally {
      this.firstCheckBusy = false;
    }
  }

  private async loadFirstCheckHistory(): Promise<void> {
    try {
      const text = await this.api.firstCheckHistory();
      const envelope = JSON.parse(text) as FirstCheckHistoryEnvelope;
      const data = envelope.Data ?? envelope.data ?? {};
      const items = data.items ?? [];
      this.firstCheckHistory = items.map((item: FirstCheckHistoryItem) =>
        `${item.check_date ?? ''} · ${(item.summary ?? '').split('\n')[0]}`);
    } catch (e) {
      this.firstCheckHistory = [];
    }
  }

  @Builder
  private careHubView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.care_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').height(48).alignItems(VerticalAlign.Center)

        if (this.careLoading) {
          Text('正在读取…').fontSize(12).fontColor(COLOR_SUB).width('100%')
        }
        Column({ space: 6 }) {
          Text($r('app.string.care_week')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          if (this.careHeadline.length > 0) {
            Text(this.careHeadline).fontSize(16).fontColor(COLOR_INK).width('100%')
          }
          if (this.careOneLine.length > 0) {
            Text(this.careOneLine).fontSize(11).fontColor(COLOR_SUB).width('100%')
          }
          ForEach(this.careItems, (item: string) => {
            Text('· ' + item).fontSize(11).fontColor(COLOR_INK).width('100%')
          })
          if (this.careSuggestion.length > 0) {
            Text('下周一条建议：' + this.careSuggestion).fontSize(11).fontColor(COLOR_SUB).width('100%')
          }
          if (!this.careLoaded && !this.careLoading) {
            Text('暂无内容').fontSize(11).fontColor(COLOR_SUB).width('100%')
          }
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 8 }) {
          Text('报个平安').fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          Text($r('app.string.care_checkin_hint')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          Row({ space: 8 }) {
            ForEach(['wake', 'leave', 'return', 'safe'], (type: string) => {
              Text(this.careCheckInLabel(type))
                .fontSize(11).fontColor(COLOR_INK)
                .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .backgroundColor('#FFFFFF').borderRadius(18)
                .onClick(() => { this.careCheckIn(type); })
            })
          }.width('100%')
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 6 }) {
          Text($r('app.string.care_messages')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          if (this.careMessages.length > 0) {
            ForEach(this.careMessages, (item: string) => {
              Text(item).fontSize(11).fontColor(COLOR_INK).width('100%')
            })
          } else {
            Text($r('app.string.care_no_messages')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          }
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 6 }) {
          Text($r('app.string.care_festivals')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          if (this.careCelebrations.length > 0) {
            ForEach(this.careCelebrations, (item: string) => {
              Text('· ' + item).fontSize(11).fontColor(COLOR_INK).width('100%')
            })
          } else {
            Text($r('app.string.care_none_upcoming')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          }
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 8 }) {
          Text($r('app.string.care_sos')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          Text($r('app.string.care_sos_hint')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          Text($r('app.string.care_notify')).fontSize(11).fontColor('#FFFFFF')
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .backgroundColor(COLOR_HERMES).borderRadius(18)
            .onClick(() => { this.confirmSos(); })
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 8 }) {
          Text($r('app.string.care_dialect')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          Text($r('app.string.care_dialect_hint')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          Row({ space: 8 }) {
            ForEach(['mandarin', 'yue', 'sichuan'], (value: string) => {
              Text(this.careDialectLabel(value))
                .fontSize(11)
                .fontColor(this.careDialect === value ? '#FFFFFF' : COLOR_INK)
                .backgroundColor(this.careDialect === value ? COLOR_PURPLE : '#FFFFFF')
                .padding({ left: 12, right: 12, top: 8, bottom: 8 }).borderRadius(18)
                .onClick(() => { this.saveCareDialect(value); })
            })
          }.width('100%')
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 8 }) {
          Text($r('app.string.care_privacy')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          Text($r('app.string.care_privacy_hint')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          Row() {
            Text('外出定位：' + (this.careLocationEnabled ? '已开启' : '已关闭'))
              .fontSize(11).fontColor(COLOR_INK).layoutWeight(1)
            Text(this.careLocationEnabled ? '撤回' : '重新开启')
              .fontSize(11).fontColor(COLOR_PURPLE)
              .onClick(() => { this.toggleCarePrivacy(); })
          }.width('100%')
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 8 }) {
          Text($r('app.string.care_burnout')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          Text($r('app.string.care_burnout_hint')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          if (this.careBurnoutLast.length > 0) {
            Text(this.careBurnoutLast).fontSize(11).fontColor(COLOR_SUB).width('100%')
          }
          ForEach(this.careBurnoutQuestions, (question: string, index: number) => {
            Column({ space: 4 }) {
              Text(question).fontSize(11).fontColor(COLOR_INK).width('100%')
              Row({ space: 4 }) {
                ForEach([0, 1, 2, 3, 4], (value: number) => {
                  Text(value === 0 ? '从不' : value === 1 ? '偶尔' : value === 2 ? '有时' : value === 3 ? '经常' : '总是')
                    .fontSize(9)
                    .fontColor(this.careBurnoutAnswers[index] === value ? '#FFFFFF' : COLOR_INK)
                    .backgroundColor(this.careBurnoutAnswers[index] === value ? COLOR_PURPLE : '#FFFFFF')
                    .padding({ left: 6, right: 6, top: 4, bottom: 4 }).borderRadius(10)
                    .onClick(() => {
                      const copy = this.careBurnoutAnswers.slice();
                      copy[index] = value;
                      this.careBurnoutAnswers = copy;
                    })
                })
              }.width('100%')
            }.width('100%')
          })
          Text($r('app.string.care_submit')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.submitCareBurnout(); })
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 6 }) {
          Text($r('app.string.care_referral')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          if (this.careReferralTitle.length > 0) {
            Text(this.careReferralTitle).fontSize(12).fontColor(COLOR_INK).width('100%')
          }
          ForEach(this.careReferralLines, (line: string) => {
            Text(line).fontSize(10).fontColor(COLOR_SUB).width('100%')
          })
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

        Column({ space: 8 }) {
          Text($r('app.string.care_first_check')).fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
          Text($r('app.string.care_first_check_hint')).fontSize(11).fontColor(COLOR_SUB).width('100%')
          Row({ space: 8 }) {
            Text(this.firstCheckFace.length > 0 ? '正面照已拍' : '拍正面照')
              .fontSize(11).fontColor(COLOR_INK).padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor('#FFFFFF').borderRadius(18)
              .onClick(() => { this.pickFirstCheckImage(false); })
            Text(this.firstCheckTongue.length > 0 ? '舌照已拍' : '拍舌照')
              .fontSize(11).fontColor(COLOR_INK).padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor('#FFFFFF').borderRadius(18)
              .onClick(() => { this.pickFirstCheckImage(true); })
          }.width('100%')
          Text(this.firstCheckBusy ? $r('app.string.care_analyzing') : $r('app.string.care_submit_analysis'))
            .fontSize(11).fontColor('#FFFFFF').padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .backgroundColor(COLOR_PURPLE).borderRadius(18)
            .onClick(() => { this.submitFirstCheck(); })
          if (this.firstCheckSummary.length > 0) {
            Text(this.firstCheckSummary).fontSize(10).fontColor(COLOR_INK).width('100%')
          }
          if (this.firstCheckHistory.length > 0) {
            Text($r('app.string.care_history')).fontSize(11).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).width('100%')
            ForEach(this.firstCheckHistory, (item: string) => {
              Text(item).fontSize(10).fontColor(COLOR_SUB).width('100%')
            })
          }
        }.width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)

      }.width('100%').padding(16)
    }.width('100%').height('100%')
  }

  @Builder
  private tongueView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = this.tongueBackPage || 'clinical'; })
          Text($r('app.string.tg_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        Text($r('app.string.tg_pick_hint')).fontSize(10).fontColor(COLOR_SUB)
        if (this.tongueUri.length > 0) {
          Image(this.tongueUri).width('100%').height(220).borderRadius(16)
            .objectFit(ImageFit.Cover)
        }
        Row({ space: 8 }) {
          Button($r('app.string.tg_camera')).height(42).layoutWeight(1)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.tongueLoading && !this.tongueProcessing)
            .onClick(() => { this.pickTonguePhoto(true); })
          Button($r('app.string.tg_album')).height(42).layoutWeight(1)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .enabled(!this.tongueLoading && !this.tongueProcessing)
            .onClick(() => { this.pickTonguePhoto(false); })
        }.width('100%')
        if (this.tongueLoading) {
          Column({ space: 6 }) {
            Text(this.tongueProcessing ? this.textOf($r('app.string.tg_processing')) :
              this.tpl($r('app.string.tg_analyzing'), [`${this.tongueProgress}`]))
              .fontSize(11).fontColor(COLOR_ORANGE)
            Progress({ value: this.tongueProgress, total: 100, type: ProgressType.Linear })
              .width('100%').height(6).color(COLOR_ORANGE)
          }.alignItems(HorizontalAlign.Start).width('100%')
          .padding(12).backgroundColor(COLOR_CARD).borderRadius(12)
        }
        if ((this.tongueResult.analysis ?? '').length > 0) {
          Column({ space: 4 }) {
            Text($r('app.string.tg_result_title')).fontSize(13).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
            Text(`${this.textOf($r('app.string.tg_tongue_color'))} · ${this.tongueResult.tongue_color ?? ''}`)
              .fontSize(11).fontColor(COLOR_INK)
            Text(`${this.textOf($r('app.string.tg_tongue_shape'))} · ${this.tongueResult.tongue_shape ?? ''}`)
              .fontSize(11).fontColor(COLOR_INK)
            Text(`${this.textOf($r('app.string.tg_coating_color'))} · ${this.tongueResult.coating_color ?? ''}`)
              .fontSize(11).fontColor(COLOR_INK)
            Text(`${this.textOf($r('app.string.tg_coating_texture'))} · ${this.tongueResult.coating_texture ?? ''}`)
              .fontSize(11).fontColor(COLOR_INK)
            Text(this.tongueResult.analysis ?? '').fontSize(11).lineHeight(18).fontColor(COLOR_INK)
            if ((this.tongueResult.syndrome_hints ?? []).length > 0) {
              Text($r('app.string.tg_syndrome')).fontSize(11).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              ForEach(this.tongueResult.syndrome_hints ?? [], (hint: string) => {
                Text(`· ${hint}`).fontSize(11).fontColor(COLOR_PURPLE)
              }, (hint: string, index: number) => `tg-hint-${index}`)
            }
            if ((this.tongueResult.suggestions ?? []).length > 0) {
              Text($r('app.string.tg_suggestions_title')).fontSize(11).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              ForEach(this.tongueResult.suggestions ?? [], (line: string) => {
                Text(`· ${line}`).fontSize(11).fontColor(COLOR_INK)
              }, (line: string, index: number) => `tg-sug-${index}`)
            }
            Text($r('app.string.tg_disclaimer')).fontSize(9).fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(12)
        }
        if (this.tongueNotSaved) {
          Column({ space: 5 }) {
            Text($r('app.string.tg_not_saved')).fontSize(11).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_HERMES)
            Text($r('app.string.tg_not_saved_hint')).fontSize(10).fontColor(COLOR_INK)
            Button($r('app.string.tg_retry_analysis')).height(36).width('100%')
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => {
                if (this.tongueUri.length > 0) {
                  this.analyzeTonguePhoto(this.tongueUri);
                }
              })
          }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
          .backgroundColor('#FFF1E8').borderRadius(12)
        }
        Row() {
          Text($r('app.string.tg_history_title')).fontSize(13).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK).layoutWeight(1)
          if (this.tongueHistory.length > 0) {
            Text(this.tpl($r('app.string.tg_history_total'), [`${this.tongueTotal}`]))
              .fontSize(9).fontColor(COLOR_SUB)
          }
        }.width('100%').padding({ top: 6 })
        if (this.tongueHistory.length > 0) {
          Text($r('app.string.tg_expand_hint')).fontSize(9).fontColor(COLOR_MUTED)
        }
        if (this.tongueUpdatedLabel.length > 0) {
          Text(this.tongueUpdatedLabel).fontSize(9).fontColor(COLOR_MUTED)
        }
        AiProgressRow({ running: this.tongueHistoryLoading, template: this.textOf($r('app.string.an_loading')) })
        if (!this.tongueHistoryLoading && this.tongueHistory.length === 0) {
          Text($r('app.string.tg_history_empty')).fontSize(11).fontColor(COLOR_SUB)
        } else if (this.tongueHistory.length > 0) {
          ForEach(this.tongueHistoryDates(), (day: string) => {
            Column({ space: 6 }) {
              Text(this.tongueGroupLabel(day)).fontSize(11).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              ForEach(this.tongueHistoryOfDate(day), (item: TongueHistoryItem) => {
                Column({ space: 3 }) {
                  Row({ space: 6 }) {
                    Text(this.tongueHistoryTime(item.created_at ?? '')).fontSize(10)
                      .fontWeight(FontWeight.Medium).fontColor(COLOR_SUB).layoutWeight(1)
                    Text(`${item.tongue_color ?? ''} · ${item.coating_color ?? ''}`).fontSize(9)
                      .fontColor(COLOR_SUB)
                    Text(this.isTongueExpanded(item) ? '▴' : '▾').fontSize(10)
                      .fontColor(COLOR_PURPLE)
                  }.width('100%')
                  if ((item.analysis_summary ?? item.analysis ?? '').length > 0) {
                    Text((item.analysis_summary ?? item.analysis ?? '')).fontSize(10)
                      .fontColor(COLOR_INK)
                      .maxLines(this.isTongueExpanded(item) ? 12 : 2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  } else if ((item.syndrome_hints ?? []).length > 0) {
                    Text((item.syndrome_hints ?? []).join(' · ')).fontSize(10)
                      .fontColor(COLOR_PURPLE).maxLines(1)
                  }
                  if (this.isTongueExpanded(item)) {
                    this.tongueHistoryDetail(item)
                  }
                }.alignItems(HorizontalAlign.Start).padding(10).width('100%')
                .backgroundColor(COLOR_CARD).borderRadius(12)
                .onClick(() => { this.toggleTongueItem(item.id ?? ''); })
              }, (item: TongueHistoryItem, index: number) => `tg-${day}-${item.id ?? index}`)
            }.alignItems(HorizontalAlign.Start).width('100%')
          }, (day: string) => `tg-day-${day}`)
          if (this.tongueHasMore) {
            Button($r('app.string.tg_history_more')).height(36).width('100%')
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.loadMoreTongueHistory(); })
          }
        }
        if (this.error.length > 0) {
          Text(localizeError(this.error)).fontSize(10).fontColor('#D95F1A')
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private updatesView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'records'; })
          Text($r('app.string.hui_432b3447b1fb')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hui_38108eaa1d32')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.openUpdates(); })
        }.width('100%').padding({ top: 14 })
        AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
        if (!this.detailLoading && this.profileUpdates.length === 0) {
          Text($r('app.string.hui_7db287d173d4')).fontSize(12).fontColor(COLOR_SUB)
        } else if (this.profileUpdates.length > 0) {
          ForEach(this.profileUpdates, (update: ProfileUpdate) => {
            Column({ space: 4 }) {
              Text(update.title ?? update.field ?? '档案更新建议').fontSize(12)
                .fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              if (update.summary) {
                Text(update.summary).fontSize(10).fontColor(COLOR_SUB).maxLines(3)
              }
              Row({ space: 8 }) {
                Text(update.field ?? '').fontSize(9).fontColor(COLOR_SUB).layoutWeight(1)
                Button($r('app.string.hui_4562024ddec7')).fontSize(10).height(28)
                  .backgroundColor('#E8F7EF').fontColor('#2E6B57')
                  .onClick(() => {
                    if (update.id) this.applyProfileUpdate(update.id);
                  })
                Button($r('app.string.hui_d84129b8beb2')).fontSize(10).height(28)
                  .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
                  .onClick(() => { this.profileUpdates = this.profileUpdates.filter((item: ProfileUpdate) => item.id !== update.id); })
              }.width('100%')
            }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(12)
          }, (update: ProfileUpdate, index: number) => update.id ?? `${index}`)
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private personaView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'records'; })
          Text($r('app.string.hui_bf9511e6d5f2')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hui_f05cd1f881c7')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.rebuildPersona(); })
        }.width('100%').padding({ top: 14 })
        AiProgressRow({ running: this.personaLoading, template: this.textOf($r('app.string.an_persona')) })
        if (this.personaEditing) {
          Column({ space: 8 }) {
            Text($r('app.string.hui_ec38b8e8b562')).fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            TextArea({ text: this.personaSummary })
              .onChange((v: string) => { this.personaSummary = v; }).height(80).fontSize(11)
            Row({ space: 8 }) {
              Text($r('app.string.hui_6327f51285d1')).fontSize(11).fontColor(COLOR_INK)
              ForEach(['low', 'medium', 'high'], (level: string) => {
                Text(level).fontSize(10)
                  .fontColor(this.personaLiteracy === level ? '#FFFFFF' : COLOR_PURPLE)
                  .backgroundColor(this.personaLiteracy === level ? COLOR_PURPLE : '#F4F2FF')
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(10)
                  .onClick(() => { this.personaLiteracy = level; })
              }, (level: string) => level)
            }.width('100%')
            TextInput({ placeholder: $r('app.string.hmsg_2db39cf01d82'), text: this.personaAdherence })
              .onChange((v: string) => { this.personaAdherence = v; }).height(36).fontSize(11)
            TextArea({ placeholder: $r('app.string.hmsg_4bce75232e6c'), text: this.personaGoalsText })
              .onChange((v: string) => { this.personaGoalsText = v; }).height(70).fontSize(11)
            TextInput({ placeholder: $r('app.string.hmsg_1017bc3c8069'), text: this.personaRiskTags })
              .onChange((v: string) => { this.personaRiskTags = v; }).height(36).fontSize(11)
            Row({ space: 8 }) {
              Button($r('app.string.hui_4d0b4688c787')).height(36).fontSize(11).layoutWeight(1)
                .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
                .onClick(() => { this.personaEditing = false; })
              Button($r('app.string.hui_fadf24dbc5a9')).height(36).fontSize(11).layoutWeight(1)
                .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
                .onClick(() => { this.savePersona(); })
            }.width('100%')
          }.padding(12).width('100%').backgroundColor(COLOR_CARD).borderRadius(14)
        } else if ((this.persona.summary ?? '').length === 0) {
          Text($r('app.string.hui_b728dae549d7')).fontSize(12).fontColor(COLOR_SUB)
          Button($r('app.string.hui_9146d466ac8c')).height(38).fontSize(11)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.rebuildPersona(); })
        } else {
          Column({ space: 6 }) {
            Text(this.persona.summary ?? '').fontSize(12).fontColor(COLOR_INK)
            Text(this.tpl($r('app.string.tpl_persona'), [`${this.persona.health_literacy ?? this.textOf($r('app.string.w_unassessed'))}`, `${Math.round((this.persona.adherence ?? 0) * 100)}`]))
              .fontSize(10).fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(14)
          if ((this.persona.risk_tags ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.hui_ea277bcf2114')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.persona.risk_tags ?? [], (tag: string, index: number) => {
                  Text(tag).fontSize(9).fontColor('#B65A1C').backgroundColor('#FFF1E8')
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(9).margin(2)
                }, (tag: string, index: number) => `${tag}-${index}`)
              }
            }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(14)
          }
          if ((this.persona.concerns ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.hui_c2b13591678b')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              ForEach(this.persona.concerns ?? [], (concern: PersonaConcern, index: number) => {
                Text(`· ${concern.topic ?? ''}${concern.count !== undefined ? this.tpl($r('app.string.tpl_concern_mention'), [`${concern.count}`]) : ''}`)
                  .fontSize(11).fontColor(COLOR_INK)
              }, (concern: PersonaConcern, index: number) => `${concern.topic ?? ''}-${index}`)
            }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(14)
          }
          if ((this.persona.goals ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.hui_90b874836baf')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              ForEach(this.persona.goals ?? [], (goal: PersonaGoalItem, index: number) => {
                Text(`· ${goal.name ?? ''}`).fontSize(11).fontColor(COLOR_INK)
              }, (goal: PersonaGoalItem, index: number) => `${goal.name ?? ''}-${index}`)
            }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
            .backgroundColor(COLOR_CARD).borderRadius(14)
          }
          Button($r('app.string.hui_dde5b0f72f75')).height(38).fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.personaEditing = true; })
        }
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private familyView(): void {
    Column({ space: 10 }) {
      Row({ space: 6 }) {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(32)
          .onClick(() => { this.page = 'records'; })
        Text($r('app.string.hui_9a92fb3f8583')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
        Text($r('app.string.hui_3d96750f4657')).fontSize(11).fontColor(COLOR_PURPLE).padding(4)
          .onClick(() => { this.inviteFamilyAction(); })
        Text($r('app.string.hui_0cda8d1c7182')).fontSize(11).fontColor(COLOR_PURPLE).padding(4)
          .onClick(() => { this.showFamilyCreate = !this.showFamilyCreate; })
        Text($r('app.string.hui_a7f814c0a40d')).fontSize(11).fontColor(COLOR_PURPLE).padding(4)
          .onClick(() => {
            this.familyEditName = this.familyNameValue;
            this.showFamilyEdit = !this.showFamilyEdit;
          })
        Text($r('app.string.hui_38108eaa1d32')).fontSize(11).fontColor(COLOR_PURPLE).padding(4)
          .onClick(() => { this.openFamily(); })
      }.width('100%').padding({ top: 14, left: 12, right: 12 })
      Row({ space: 8 }) {
        Button($r('app.string.h3_join_entry')).height(36).layoutWeight(1).fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openInviteJoin(''); })
        Button(this.inviteRequests.length > 0 ?
          `${this.textOf($r('app.string.h3_review_entry'))} (${this.inviteRequests.length})` :
          this.textOf($r('app.string.h3_review_entry')))
          .height(36).layoutWeight(1).fontSize(11)
          .backgroundColor(this.inviteRequests.length > 0 ? COLOR_PURPLE : '#F4F2FF')
          .fontColor(this.inviteRequests.length > 0 ? '#FFFFFF' : COLOR_PURPLE)
          .onClick(() => { this.openInviteReview(); })
      }.width('100%').padding({ left: 16, right: 16 })
      if (this.showFamilyCreate) {
        Column({ space: 6 }) {
          TextInput({ placeholder: $r('app.string.hmsg_adca3e6fd27b'), text: this.familyCreateName })
            .onChange((v: string) => { this.familyCreateName = v; }).height(36).fontSize(11)
          TextInput({ placeholder: $r('app.string.hmsg_dde95eb32fff'), text: this.familyCreateRemark })
            .onChange((v: string) => { this.familyCreateRemark = v; }).height(36).fontSize(11)
          Button(this.detailLoading ? '创建中…' : '创建家庭')
            .height(36).fontSize(11).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.detailLoading)
            .onClick(() => { this.createFamilyAction(); })
        }.padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(12)
      }
      if (this.showFamilyEdit) {
        Column({ space: 6 }) {
          TextInput({ placeholder: $r('app.string.hmsg_3ce41dfa2231'), text: this.familyEditName })
            .onChange((v: string) => { this.familyEditName = v; }).height(34).fontSize(11)
          TextInput({ placeholder: $r('app.string.hmsg_e0361480e3a5'), text: this.familyEditRemark })
            .onChange((v: string) => { this.familyEditRemark = v; }).height(34).fontSize(11)
          Row({ space: 8 }) {
            Button($r('app.string.hui_4d0b4688c787')).height(32).fontSize(10).layoutWeight(1)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.showFamilyEdit = false; })
            Button($r('app.string.hui_fadf24dbc5a9')).height(32).fontSize(10).layoutWeight(1)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .onClick(() => { this.editFamilyAction(); })
          }.width('100%')
        }.padding(10).width('100%').backgroundColor(COLOR_CARD).borderRadius(10)
      }
      if (this.families.length > 1) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.families, (family: FamilyInfo) => {
              Text(family.name ?? '家庭').fontSize(10)
                .fontColor(family.id === this.selectedFamilyId ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(family.id === this.selectedFamilyId ? COLOR_PURPLE : '#F4F2FF')
                .padding({ left: 10, right: 10, top: 5, bottom: 5 }).borderRadius(12)
                .onClick(() => { this.selectFamily(family); })
            }, (family: FamilyInfo, index: number) => family.id ?? `${index}`)
          }.padding({ left: 16, right: 16 })
        }
      }
      Text(this.familyNameValue || '我的家庭').fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(COLOR_INK).width('100%').padding({ left: 16 })
      if (this.inviteCode.length > 0) {
        Column({ space: 4 }) {
          Text($r('app.string.hui_e605800c96c1')).fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(this.inviteCode).fontSize(24).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
          if (this.inviteShareUrl.length > 0) {
            Text(this.inviteShareUrl).fontSize(9).fontColor(COLOR_SUB).maxLines(1)
          }
          Text($r('app.string.hui_cbdbc9e57bb5')).fontSize(9).fontColor(COLOR_SUB)
        }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
        .backgroundColor('#F2EFFF').borderRadius(12)
      }
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (!this.detailLoading) {
        Scroll() {
          Column({ space: 8 }) {
            Row({ space: 6 }) {
              Text($r('app.string.hui_c1ee9f019045')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
              Text($r('app.string.hui_bd09d526e374')).fontSize(10).fontColor(COLOR_PURPLE)
                .onClick(() => { this.showMemberCreate = !this.showMemberCreate; })
              Text($r('app.string.hui_3968f1b3aa89')).fontSize(9).fontColor('#D95F1A')
                .onClick(() => { this.deleteFamilyAction(); })
            }.width('100%')
            if (this.showMemberCreate) {
              Column({ space: 6 }) {
                TextInput({ placeholder: $r('app.string.hmsg_7dcc5ec1ee0c'), text: this.memberCreateName })
                  .onChange((v: string) => { this.memberCreateName = v; }).height(34).fontSize(11)
                Row({ space: 6 }) {
                  ForEach(['self', 'spouse', 'child', 'parent', 'other'], (relation: string) => {
                    Text(relation === 'self' ? '本人' : relation === 'spouse' ? '配偶' :
                      relation === 'child' ? '子女' : relation === 'parent' ? '父母' : '亲属')
                      .fontSize(9)
                      .fontColor(this.memberCreateRelation === relation ? '#FFFFFF' : COLOR_PURPLE)
                      .backgroundColor(this.memberCreateRelation === relation ? COLOR_PURPLE : '#F4F2FF')
                      .padding({ left: 7, right: 7, top: 3, bottom: 3 }).borderRadius(9)
                      .onClick(() => { this.memberCreateRelation = relation; })
                  }, (relation: string) => relation)
                }.width('100%')
                Row({ space: 6 }) {
                  TextInput({ placeholder: $r('app.string.hmsg_fe8aa4ef93bd'), text: this.memberCreateGender })
                    .onChange((v: string) => { this.memberCreateGender = v; }).height(34).fontSize(11).layoutWeight(1)
                  Row() {
                    Text(this.memberCreateBirth.length > 0 ? this.memberCreateBirth :
                      this.textOf($r('app.string.h6_date_select')))
                      .fontSize(11).fontColor(this.memberCreateBirth.length > 0 ? COLOR_INK : COLOR_SUB)
                  }
                  .height(34).padding({ left: 10, right: 10 }).layoutWeight(2)
                  .backgroundColor('#FFFFFF').borderRadius(8)
                  .onClick(() => { this.openDatePicker('memberBirth'); })
                }.width('100%')
                Button($r('app.string.hui_ea5fba905162')).height(34).fontSize(11)
                  .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
                  .onClick(() => { this.addFamilyMemberAction(); })
              }.padding(8).width('100%').backgroundColor(COLOR_CARD).borderRadius(10)
            }
            ForEach(this.familyMembers, (member: FamilyMemberInfo) => {
              Column({ space: 3 }) {
                Row({ space: 6 }) {
                  Text(member.name ?? '未命名成员').fontSize(14).fontWeight(FontWeight.Bold)
                    .fontColor(COLOR_INK).layoutWeight(1)
                  Text(this.familyRoleLabel(member)).fontSize(9)
                    .fontColor(this.isFamilyCreator(member) ? '#FFFFFF' : COLOR_PURPLE)
                    .backgroundColor(this.isFamilyCreator(member) ? COLOR_PURPLE : '#F4F2FF')
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 }).borderRadius(8)
                  if (member.id === this.memberId) {
                    Text($r('app.string.hui_25e74dceac64')).fontSize(10).fontColor(COLOR_PURPLE)
                  }
                }.width('100%')
                Text(this.tpl($r('app.string.tpl_member_meta'), [`${member.relation ?? ''}`, `${member.age ?? this.textOf($r('app.string.w_age_unfilled'))}`, `${member.gender ?? ''}`]))
                  .fontSize(10).fontColor(COLOR_SUB)
                if (member.id && member.id !== this.memberId) {
                  Button($r('app.string.hui_e14cce449318')).fontSize(10).height(30)
                    .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
                    .onClick(() => { this.switchFamilyMember(member.id ?? ''); })
                }
              }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
              .backgroundColor(COLOR_CARD).borderRadius(14)
            }, (member: FamilyMemberInfo, index: number) => member.id ?? `${index}`)
          }.padding({ left: 16, right: 16, bottom: 80 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  private ringStartScan(): void {
    if (this.ringScanning) return;
    this.ringDevices = [];
    this.ringStatus = getContext(this).resourceManager.getStringSync($r('app.string.ring_scanning_status').id);
    this.ringScanning = true;
    RingSdk.startScan((device: BleDevice) => {
      const exists = this.ringDevices.some((item: BleDevice) => item.deviceId === device.deviceId);
      if (!exists) this.ringDevices = [...this.ringDevices, device];
    });
    setTimeout(() => {
      if (this.ringScanning) {
        RingSdk.stopScan();
        this.ringScanning = false;
        this.ringStatus = this.ringDevices.length > 0
          ? getContext(this).resourceManager.getStringSync($r('app.string.ring_select').id)
          : getContext(this).resourceManager.getStringSync($r('app.string.ring_no_found').id);
      }
    }, 15000);
  }

  private ringMetricsLine(): string {
    const m = this.ringMetrics;
    if (m === null) return '';
    const parts: string[] = [`${m.steps} steps`, `${m.heartRate} bpm`, `SpO2 ${m.spO2}%`];
    if (RingSdk.supportsBloodPressure()) parts.push(`BP ${m.systolicBP}/${m.diastolicBP}`);
    if (RingSdk.supportsEcg()) parts.push(`ECG ${m.ecg}`);
    return parts.join(' · ');
  }

  private async ringConnect(device: BleDevice): Promise<void> {
    RingSdk.stopScan();
    this.ringScanning = false;
    this.ringStatus = getContext(this).resourceManager.getStringSync($r('app.string.ring_connecting').id) + ' ' + device.deviceName;
    const ok = await RingSdk.connect(device);
    if (!ok) {
      this.ringStatus = getContext(this).resourceManager.getStringSync($r('app.string.ring_failed').id);
      return;
    }
    this.ringBattery = await RingSdk.batteryLevel();
    this.ringMetrics = await RingSdk.readFreeMetrics();
    this.ringConnected = RingSdk.isConnected();
    this.ringCurrentMac = RingSdk.currentMac();
    this.ringCurrentName = RingSdk.currentName();
    AppStorage.setOrCreate('ring_last_mac', this.ringCurrentMac);
    this.ringStatus = this.ringBattery >= 0
      ? getContext(this).resourceManager.getStringSync($r('app.string.ring_connected').id) + ' · ' + this.ringBattery + '%'
      : getContext(this).resourceManager.getStringSync($r('app.string.ring_connected').id);
  }

  private deviceStatusLabel(status: string): string {
    if (status === 'active') return '已绑定';
    if (status === 'pending') return '待配对';
    if (status === 'revoked') return '已解绑';
    return status.length > 0 ? status : '未知';
  }

  private ringSelectSavedDevice(dev: DeviceInfo): void {
    const target = (dev.external_id ?? '').trim().toLowerCase();
    if (target.length === 0) {
      promptAction.showToast({ message: '该设备缺少 MAC，无法连接' });
      return;
    }
    if (target === RingSdk.currentMac().toLowerCase()) {
      promptAction.showToast({ message: '当前已是该设备' });
      return;
    }
    const found = this.ringDevices.find((d: BleDevice) => (d.deviceId ?? '').toLowerCase() === target);
    if (found !== undefined) {
      this.ringConnect(found);
      return;
    }
    promptAction.showToast({ message: '该设备当前未在扫描列表，请先扫描到它再连接' });
  }

  private ringConnectByMac(): void {
    const target = this.ringManualMac.trim().toLowerCase();
    if (target.length === 0) {
      promptAction.showToast({ message: '请先输入设备的 MAC' });
      return;
    }
    const device = this.ringDevices.find((d: BleDevice) => (d.deviceId ?? '').toLowerCase() === target);
    if (device === undefined) {
      promptAction.showToast({ message: '当前扫描列表没有该 MAC，请先扫描到设备' });
      return;
    }
    this.ringConnect(device);
  }

  private async ringUnbind(): Promise<void> {
    const mac = RingSdk.currentMac();
    if (mac.length === 0) {
      promptAction.showToast({ message: '当前没有可解绑的设备' });
      return;
    }
    try {
      await this.api.unbindDevice(mac, this.memberId);
      await RingSync.clearBinding(this.context());
      this.ringDisconnect();
      this.ringSyncStatus = '已解绑，其他账户现在可以绑定使用';
      promptAction.showToast({ message: '智能穿戴设备已解绑' });
    } catch (e) {
      promptAction.showToast({ message: `解绑失败：${e}` });
    }
  }

  private ringDisconnect(): void {
    RingSdk.stopEcgPush();
    RingSdk.disconnect();
    this.ringBattery = -1;
    this.ringMetrics = null;
    this.ringConnected = false;
    this.ringCurrentMac = '';
    this.ringCurrentName = '';
    this.ecgMeasuring = false;
    this.ringStatus = getContext(this).resourceManager.getStringSync($r('app.string.ring_disconnected').id);
  }

  @Builder
  private ringView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'settings'; })
          Column({ space: 2 }) {
            Text('SMART WEARABLE').fontSize(9).fontColor(COLOR_SUB)
            Text('智能穿戴设备').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
        }.width('100%').padding({ top: 14 })
        Column({ space: 6 }) {
          Text('我的设备').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if (this.ringCurrentMac.length > 0) {
            Text(`${this.ringCurrentName || '智能穿戴设备'} · 当前设备 · ${this.ringCurrentMac}`)
              .fontSize(11).fontColor(COLOR_PURPLE_DEEP)
          } else if (this.devices.length > 0) {
            Text(`账号下 ${this.devices.length} 台设备 · 当前未连接`).fontSize(11).fontColor(COLOR_SUB)
          } else {
            Text('暂无已登记设备 · 扫描后连接').fontSize(11).fontColor(COLOR_SUB)
          }
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        if (this.devices.length > 0) {
          Column({ space: 6 }) {
            ForEach(this.devices, (dev: DeviceInfo) => {
              Row() {
                Column({ space: 2 }) {
                  Text(dev.name || dev.device_model || '智能穿戴设备').fontSize(11).fontColor(COLOR_INK)
                  Text(`${dev.platform ?? ''} · ${dev.device_model ?? ''} · ${dev.external_id ?? ''}`)
                    .fontSize(9).fontColor(COLOR_SUB).maxLines(1)
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                Text((dev.external_id ?? '').toLowerCase() === this.ringCurrentMac.toLowerCase()
                  ? '当前' : this.deviceStatusLabel(dev.status ?? ''))
                  .fontSize(9).fontColor(COLOR_PURPLE_DEEP)
              }.width('100%').padding({ top: 4, bottom: 4 })
              .onClick(() => { this.ringSelectSavedDevice(dev); })
            }, (dev: DeviceInfo, index: number) => `${dev.id}-${index}`)
          }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
          .backgroundColor(COLOR_CARD).borderRadius(16)
        }
        Text('SMART WEARABLE · 统一设备页').fontSize(11).fontColor(COLOR_SUB)
        Text(this.ringStatus || 'Tap to scan').fontSize(12).fontColor(COLOR_INK)
        Row({ space: 10 }) {
          Button(this.ringScanning ? $r('app.string.ring_scanning') : $r('app.string.ring_scan')).height(42)
            .backgroundColor(COLOR_PURPLE).fontColor(COLOR_CARD)
            .enabled(!this.ringScanning)
            .onClick(() => { this.ringStartScan(); })
          Button($r('app.string.ring_disconnect')).height(42).backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.ringDisconnect(); })
        }
        TextInput({ placeholder: '输入设备 MAC，例如 E1:21:8C:AF:A4:5E', text: this.ringManualMac })
          .height(42).fontSize(11).margin({ top: 8 })
          .onChange((v: string) => { this.ringManualMac = v; })
        Row({ space: 8 }) {
          Button('按 MAC 连接设备').height(36).layoutWeight(1).fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.ringConnectByMac(); })
          Button('解绑智能穿戴设备').height(36).layoutWeight(1).fontSize(11)
            .backgroundColor('#FFF1E8').fontColor('#B65A1C')
            .onClick(() => { this.ringUnbind(); })
        }.width('100%')
        if (this.ringDevices.length === 0) {
          Text($r('app.string.ring_no_device')).fontSize(11).fontColor(COLOR_SUB)
        } else {
          ForEach(this.ringDevices, (device: BleDevice) => {
            Button(`${device.deviceName || 'Ring'} · ${device.deviceId} · ${device.rssi} dBm`).width('100%').height(42)
              .backgroundColor(COLOR_CARD).fontColor(COLOR_INK)
              .onClick(() => { this.ringConnect(device); })
          }, (device: BleDevice) => device.deviceId)
        }
        if (this.ringMetrics) {
          Column({ space: 6 }) {
            Text(this.ringMetrics.steps + ' steps · ' + this.ringMetrics.heartRate + ' bpm').fontSize(11).fontColor(COLOR_INK)
            Text(this.ringMetricsLine()).fontSize(11).fontColor(COLOR_INK)
          }.width('100%').padding(10).backgroundColor(COLOR_CARD).borderRadius(12)
        }
        // 数据上报到健康档案（pairing_code → ingest_token → /devices/ingest，兜底 /devices/{id}/sync）
        Column({ space: 8 }) {
          Row() {
            Text($r('app.string.h2_sync_card_title')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              .layoutWeight(1)
            Text(this.ringSyncAt.length > 0 ? this.ringSyncAt :
              (this.ringConnected ? '已连接' : '未连接')).fontSize(9).fontColor(COLOR_SUB)
          }.width('100%')
          AiProgressRow({ running: this.ringSyncing, template: this.textOf($r('app.string.an_loading')) })
          if (!this.ringSyncing) {
            Text(this.ringSyncStatus.length > 0 ? this.ringSyncStatus :
              '连接后自动读取并上报心率/血压/血氧/HRV/体温/压力/MET/睡眠/步数（累计型只报当日增量）')
              .fontSize(10).fontColor(COLOR_SUB)
          }
          Button(this.ringSyncing ? $r('app.string.h2_syncing') : '立即同步数据').height(40).width('100%').fontSize(12)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.ringSyncing)
            .onClick(() => { this.syncRingData(true); })
          Button($r('app.string.h2_monitor_settings_btn')).height(36).width('100%').fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.page = 'monitor'; })
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        // 静息血压实测
        Column({ space: 8 }) {
          Row() {
            Text($r('app.string.h2_bp_title')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              .layoutWeight(1)
            Text(this.bpResult.length > 0 ? this.bpResult : this.bpReading)
              .fontSize(11).fontColor(this.bpResult.length > 0 ? COLOR_PURPLE : COLOR_SUB)
          }.width('100%')
          Progress({ value: this.bpProgress, total: 100, type: ProgressType.Linear })
            .color(COLOR_PURPLE).backgroundColor('#EDEBFA')
          Row({ space: 8 }) {
            Button(this.bpMeasuring ? '测量中…' : '开始测量').height(38).layoutWeight(1).fontSize(11)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .enabled(!this.bpMeasuring)
              .onClick(() => { this.startBpMeasure(); })
            Button($r('app.string.h2_stop')).height(38).layoutWeight(1).fontSize(11)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .enabled(this.bpMeasuring)
              .onClick(() => { this.stopBpMeasure(); })
          }.width('100%')
          Text($r('app.string.h2_bp_note'))
            .fontSize(9).fontColor(COLOR_SUB)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        .visibility(RingSdk.supportsBloodPressure() ? Visibility.Visible : Visibility.None)
        // 体温实测
        Column({ space: 8 }) {
          Row() {
            Text($r('app.string.h2_temp_title')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              .layoutWeight(1)
            Text(this.tempResult.length > 0 ? this.tempResult : this.tempReading)
              .fontSize(11).fontColor(this.tempResult.length > 0 ? COLOR_PURPLE : COLOR_SUB)
          }.width('100%')
          Progress({ value: this.tempProgress, total: 100, type: ProgressType.Linear })
            .color(COLOR_PURPLE).backgroundColor('#EDEBFA')
          Row({ space: 8 }) {
            Button(this.tempMeasuring ? '测量中…' : '开始测量').height(38).layoutWeight(1).fontSize(11)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .enabled(!this.tempMeasuring)
              .onClick(() => { this.startTempMeasure(); })
            Button($r('app.string.h2_stop')).height(38).layoutWeight(1).fontSize(11)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .enabled(this.tempMeasuring)
              .onClick(() => { this.stopTempMeasure(); })
          }.width('100%')
          Text($r('app.string.h2_temp_note'))
            .fontSize(9).fontColor(COLOR_SUB)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        .visibility(RingSdk.supportsTemperature() ? Visibility.Visible : Visibility.None)
        Button('设备能力 / 更多查看').height(36).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.page = 'deviceCaps'; })
        Row({ space: 8 }) {
          Button('生理期 / 排卵期').height(36).layoutWeight(1).fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .visibility(RingSdk.supportsWomen() ? Visibility.Visible : Visibility.None)
            .onClick(() => { this.page = 'women'; })
          Button('测一次心电图').height(36).layoutWeight(1).fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .visibility(RingSdk.supportsEcg() ? Visibility.Visible : Visibility.None)
            .onClick(() => { this.page = 'ecg'; })
        }.width('100%')
        Text($r('app.string.ring_hint')).fontSize(9).fontColor(COLOR_SUB)
      }.padding({ left: 16, right: 16, bottom: 80 }).width('100%')
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private settingsView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.settings_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14 })
        Column({ space: 6 }) {
          Text($r('app.string.settings_account')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(this.tpl($r('app.string.tpl_current_member'), [`${this.accountName || this.textOf($r('app.string.w_unnamed'))}`, `${this.memberId || '--'}`]))
            .fontSize(10).fontColor(COLOR_SUB)
          Text($r('app.string.tpl_server_url')).fontSize(10).fontColor(COLOR_SUB)
          Text(this.tpl($r('app.string.tpl_version'), [`${this.appVersionName}`])).fontSize(10).fontColor(COLOR_SUB)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(14)
        Column({ space: 8 }) {
          Text($r('app.string.language_label')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.languageCodes, (code: string, index: number) => {
              Button(this.languageLabels[index]).height(30).fontSize(10)
                .backgroundColor(this.language === code ? COLOR_PURPLE : '#F4F2FF')
                .fontColor(this.language === code ? COLOR_CARD : COLOR_PURPLE)
                .margin({ right: 6, bottom: 6 })
                .onClick(() => { this.selectLanguage(code); })
            }, (code: string) => code)
          }
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(14)
        Button($r('app.string.ring_title')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.page = 'ring'; })
        Button($r('app.string.h2_monitor_entry')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.page = 'monitor'; })
        // 1.2.18：首页/我的重构后，原「我的」入口在此保留全部功能入口
        Button($r('app.string.coach')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openCoaches(); })
        Button($r('app.string.fa_entry')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openFamilyAlerts(); })
        Button($r('app.string.models')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openModelSettings(); })
        Button($r('app.string.upd_check')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.checkAppUpdate(true); })
        Button($r('app.string.upd_entry')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openInstallHelp(); })
        Button($r('app.string.h6_morning_settings')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.page = 'morningSettings'; })
        Button($r('app.string.h6_referral_title')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openReferral(); })
        Column({ space: 8 }) {
          Text($r('app.string.settings_privacy')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text($r('app.string.hui_d5ec81af291b'))
            .fontSize(10).fontColor(COLOR_INK)
          Text($r('app.string.hui_2edefd2d6b77'))
            .fontSize(10).fontColor(COLOR_INK)
          Text($r('app.string.hui_60f5c19aea2b')).fontSize(10).fontColor('#B42318')
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(14)
        Button($r('app.string.settings_about')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.page = 'about'; })
        Button($r('app.string.hui_fd99384600ee')).height(40).width('100%').fontSize(11)
          .backgroundColor('#FFF1E8').fontColor('#B65A1C')
          .enabled(!this.consentLoading)
          .onClick(() => { this.consentRevokeAction(); })
        Button($r('app.string.logout')).height(44).width('100%').fontSize(12)
          .backgroundColor('#FFF1E8').fontColor('#D95F1A')
          .onClick(() => { this.logout(); })
      }.padding({ left: 16, right: 16, bottom: 80 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== task-86：会员中心 / TOKEN 加油包 =====================

  /** 5 档 TOKEN 包（与后端 docs/membership-token-design.md 一致；接口就绪后替换为 ApiClient.tokenProducts）。 */
  private tokenPackRows(): string[][] {
    return [
      ['t10', '10', '20', '20', '2', '4', '0.500', '365', '300'],
      ['t20', '20', '45', '45', '4', '9', '0.444', '365', '300'],
      ['t30', '30', '72', '72', '7', '14', '0.417', '365', '300'],
      ['t50', '50', '130', '130', '13', '26', '0.385', '365', '300'],
      ['t100', '100', '280', '280', '28', '56', '0.357', '365', '300']
    ];
  }

  private tokenPackByCode(code: string): string[] {
    for (const row of this.tokenPackRows()) {
      if (row[0] === code) return row;
    }
    return [];
  }

  private tokenFeatureLabel(feature: string): string {
    if (feature === 'health_analysis') return this.textOf($r('app.string.hp_tk_feature_analysis'));
    if (feature === 'report_parse' || feature === 'report') return this.textOf($r('app.string.hp_tk_feature_report'));
    return this.textOf($r('app.string.hp_tk_feature_chat'));
  }

  /**
   * 额度耗尽检测：兼容 Api 的 "HTTP 402: {...TokenRequired...}" 与数据层 helper 约定。
   * 命中时设置弹层状态并返回 true；调用方据返回值中断原错误展示。
   */
  private maybeShowTokenRequired(errText: string, feature: string): boolean {
    const lower = errText.toLowerCase();
    const hit = lower.indexOf('tokenrequired') >= 0 || lower.indexOf('token_required') >= 0 ||
      lower.indexOf('http 402') >= 0 || lower.indexOf('402') >= 0;
    if (!hit) return false;
    let required = feature === 'health_analysis' ? 5 : (feature === 'report_parse' ? 10 : 1);
    const requiredMatch = errText.match(/"required_tokens"\s*:\s*(\d+)/);
    if (requiredMatch) required = Number(requiredMatch[1]);
    this.tokenReqFeature = feature;
    this.tokenReqRequired = required;
    this.tokenReqVisible = true;
    return true;
  }

  private mockBuyToken(code: string): void {
    const row = this.tokenPackByCode(code);
    if (row.length === 0 || this.tokBuyingCode.length > 0) return;
    this.tokBuyingCode = code;
    const points = Number(row[2]);
    const now = new Date();
    const stamp = `${now.getMonth() + 1}-${this.pad2(now.getDate())} ${this.pad2(now.getHours())}:${this.pad2(now.getMinutes())}`;
    this.tokBalance += points;
    this.tokPurchased += points;
    this.tokLedger = [[this.textOf($r('app.string.hp_tk_ledger_purchase')), `+${points}`, stamp]].concat(this.tokLedger);
    this.tokOrders = [[`TOKEN ¥${row[1]}`, `${points} ${this.textOf($r('app.string.hp_tk_tokens')).replace('{0}', '')}`, stamp,
      this.textOf($r('app.string.hp_tk_buy'))]].concat(this.tokOrders);
    this.tokBuyingCode = '';
    const retrying = this.tokenReqVisible && this.tokPendingChatText.length > 0;
    promptAction.showToast({ message: retrying
      ? this.textOf($r('app.string.hp_tk_retry_hint'))
      : this.textOf($r('app.string.hp_tk_bought')) });
    if (this.tokenReqVisible) {
      const feature = this.tokenReqFeature;
      const pendingText = this.tokPendingChatText;
      this.tokenReqVisible = false;
      if (feature === 'chat' && pendingText.length > 0) {
        this.tokPendingChatText = '';
        this.input = pendingText;
        setTimeout(() => { this.sendChat(); }, 200);
      }
    }
  }

  private tokenBalanceSummary(): string {
    return this.tpl($r('app.string.hp_tk_balance_line'), [`${this.tokBalance}`]);
  }

  private async loadTokenData(): Promise<void> {
    this.tokError = '';
    try {
      this.tokLoading = true;
      const token = this.api.getToken();
      this.tokProducts = await TokenApi.products(token);
      this.tokStatusData = await TokenApi.status(token);
      this.tokOrdersData = await TokenApi.orders(token);
      this.tokBalance = this.tokStatusData.balance ?? this.tokBalance;
      this.tokPurchased = this.tokStatusData.total_purchased ?? this.tokPurchased;
      this.tokUsed = this.tokStatusData.total_used ?? this.tokUsed;
    } catch (e) {
      this.tokError = `${e}`;
      if (this.tokProducts.length === 0) {
        this.tokProducts = tokenPacksFallback();
      }
    } finally {
      this.tokLoading = false;
    }
  }

  private async buyTokenReal(product: TokenProduct): Promise<void> {
    if (this.tokBuyingCode.length > 0) return;
    this.tokBuyingCode = product.code ?? '';
    try {
      const token = this.api.getToken();
      const order: TokenOrder = await TokenApi.createOrder(token, product.code ?? '');
      if ((order.id ?? '').length === 0) {
        throw new Error('order id empty');
      }
      await TokenApi.payOrder(token, order.id ?? '');
      await this.loadTokenData();
      promptAction.showToast({ message: this.textOf($r('app.string.hp_tk_bought')) });
      this.tokenReqVisible = false;
      if (this.tokPendingChatText.length > 0) {
        const pending = this.tokPendingChatText;
        this.tokPendingChatText = '';
        this.input = pending;
        setTimeout(() => { this.sendChat(); }, 300);
      }
    } catch (e) {
      this.tokError = `${e}`;
      promptAction.showToast({ message: this.textOf($r('app.string.hp_avatar_failed')) + ': ' + `${e}` });
    } finally {
      this.tokBuyingCode = '';
    }
  }

  @Builder
  private tokenPacksCard(): void {
    Column() {
      Text($r('app.string.hp_tk_products')).fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor(COLOR_INK).width('100%')
      ForEach(this.tokenPackRows(), (row: string[]) => {
        Row() {
          Column() {
            Row() {
              Text(this.tpl($r('app.string.hp_tk_tokens'), [`${row[2]}`]))
                .fontSize(18).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
              Text(this.tpl($r('app.string.hp_tk_valid_single'), [`${row[7]}`, `${row[6]}`]))
                .fontSize(9).fontColor(COLOR_SUB).margin({ left: 8 })
            }.alignItems(VerticalAlign.Center)
            Text(this.tpl($r('app.string.hp_tk_fold'), [`${row[3]}`, `${row[4]}`, `${row[5]}`]))
              .fontSize(9).fontColor(COLOR_SUB).margin({ top: 3 })
            Text(this.tpl($r('app.string.hp_tk_daily_limit'), [`${row[8]}`]))
              .fontSize(8).fontColor(COLOR_MUTED).margin({ top: 2 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Column() {
            Text(`¥${row[1]}`).fontSize(24).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
            Row() {
              Text(this.tokBuyingCode === row[0] ? $r('app.string.hp_tk_buying')
                : $r('app.string.hp_tk_buy')).fontSize(11).fontColor('#FFFFFF')
            }
            .height(32).padding({ left: 14, right: 14 }).borderRadius(16)
            .backgroundColor(COLOR_PURPLE).margin({ top: 4 })
            .onClick(() => {
              if (this.tokProducts.length > 0) {
                const matched: TokenProduct[] = this.tokProducts.filter(
                  (p: TokenProduct) => p.code === row[0]);
                if (matched.length > 0) {
                  this.buyTokenReal(matched[0]);
                  return;
                }
              }
              this.mockBuyToken(row[0]);
            })
          }.alignItems(HorizontalAlign.End)
        }
        .width('100%').padding(14).alignItems(VerticalAlign.Center)
        .backgroundColor('#FBFAFF').borderRadius(18)
        .border({ width: 1, color: '#EDEAF8' })
        .margin({ top: 8 })
      }, (row: string[], index: number) => `tok-${row[0]}-${index}`)
      Text($r('app.string.hp_tk_mock_note')).fontSize(8).fontColor(COLOR_MUTED)
        .lineHeight(12).margin({ top: 8 })
    }
    .alignItems(HorizontalAlign.Start).width('100%')
    .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
    .border({ width: 1, color: COLOR_BORDER })
    .margin({ top: 12 })
  }

  @Builder
  private tokenRecordsCard(): void {
    Column() {
      Text($r('app.string.hp_tk_usage')).fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor(COLOR_INK).width('100%')
      if (this.tokLedger.length === 0) {
        Text($r('app.string.hp_tk_empty')).fontSize(10).fontColor(COLOR_MUTED).margin({ top: 6 })
      }
      ForEach(this.tokLedger.slice(0, 10), (item: string[], index: number) => {
        Row() {
          Text(item[0].length > 0 ? item[0] : this.textOf($r('app.string.hp_tk_ledger_consume')))
            .fontSize(11).fontColor(COLOR_INK).layoutWeight(1)
          Text(item[1].length > 0 ? item[1] : '').fontSize(11).fontWeight(FontWeight.Medium)
            .fontColor(item[1].length > 0 && item[1].charAt(0) === '+' ? COLOR_GREEN : COLOR_HERMES)
          Text(item[2].length > 0 ? item[2] : '').fontSize(9).fontColor(COLOR_MUTED)
            .margin({ left: 8 })
        }.width('100%').height(32).alignItems(VerticalAlign.Center)
      }, (item: string[], index: number) => `lg-${index}`)
      Divider().color(COLOR_BORDER).margin({ top: 6, bottom: 6 })
      Text($r('app.string.hp_tk_orders')).fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor(COLOR_INK).width('100%')
      if (this.tokOrders.length === 0) {
        Text($r('app.string.hp_tk_empty')).fontSize(10).fontColor(COLOR_MUTED).margin({ top: 6 })
      }
      ForEach(this.tokOrders.slice(0, 10), (order: string[], index: number) => {
        Row() {
          Text(order[0] !== undefined ? order[0] : '').fontSize(11).fontColor(COLOR_INK).layoutWeight(1)
          Text(order[3] !== undefined ? order[3] : '').fontSize(9).fontColor(COLOR_GREEN)
          Text(order[2] !== undefined ? order[2] : '').fontSize(9).fontColor(COLOR_MUTED)
            .margin({ left: 8 })
        }.width('100%').height(32).alignItems(VerticalAlign.Center)
      }, (order: string[], index: number) => `ord-${index}`)
      Text($r('app.string.hp_tk_refund')).fontSize(8).fontColor(COLOR_MUTED)
        .lineHeight(12).margin({ top: 8 })
    }
    .alignItems(HorizontalAlign.Start).width('100%')
    .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
    .border({ width: 1, color: COLOR_BORDER })
    .margin({ top: 12 })
  }

  /** 额度耗尽弹层：所需点数/余额/5 档包 → mock 购买后自动重试原请求。 */
  @Builder
  private tokenRequiredSheet(): void {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%').height('100%').backgroundColor('rgba(23,24,38,0.45)')
        .onClick(() => { this.tokenReqVisible = false; })
      Column() {
        Row() {
          Text($r('app.string.hp_tk_req_title')).fontSize(18).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK).layoutWeight(1)
          Text($r('app.string.hp_tk_cancel')).fontSize(12).fontColor(COLOR_SUB)
            .onClick(() => { this.tokenReqVisible = false; })
        }.width('100%')
        Text(this.tpl($r('app.string.hp_tk_req_body'), [`${this.tokenReqRequired}`, `${this.tokBalance}`]))
          .fontSize(11).fontColor(COLOR_SUB).lineHeight(17).margin({ top: 6 })
        Text(`${this.tokenFeatureLabel(this.tokenReqFeature)} · ${this.tpl($r('app.string.hp_tk_plan_line'), [`${this.tokUsed}`, `${this.tokBalance}`])}`)
          .fontSize(9).fontColor(COLOR_MUTED).margin({ top: 4 })
        ForEach(this.tokenPackRows(), (row: string[]) => {
          Row() {
            Text(`¥${row[1]}`).fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
              .width(56)
            Text(this.tpl($r('app.string.hp_tk_tokens'), [`${row[2]}`]))
              .fontSize(12).fontColor(COLOR_PURPLE_DEEP).layoutWeight(1)
            Text(this.tpl($r('app.string.hp_tk_fold'), [`${row[3]}`, `${row[4]}`, `${row[5]}`]))
              .fontSize(8).fontColor(COLOR_SUB).layoutWeight(2).maxLines(1)
            Row() {
              Text($r('app.string.hp_tk_buy_retry')).fontSize(10).fontColor('#FFFFFF')
            }
            .height(30).padding({ left: 10, right: 10 }).borderRadius(15)
            .backgroundColor(COLOR_PURPLE)
            .onClick(() => { this.mockBuyToken(row[0]); })
          }
          .width('100%').height(44).alignItems(VerticalAlign.Center)
          .border({ width: { bottom: 1 }, color: COLOR_BORDER })
        }, (row: string[], index: number) => `req-${row[0]}-${index}`)
        Text($r('app.string.hp_tk_mock_note')).fontSize(8).fontColor(COLOR_MUTED).margin({ top: 8 })
      }
      .alignItems(HorizontalAlign.Start).width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 28 })
      .backgroundColor(COLOR_CARD)
      .borderRadius({ topLeft: 24, topRight: 24 })
      .constraintSize({ maxHeight: '82%' })
    }
    .width('100%').height('100%')
  }

  private benefitsQuotaRows(): QuotaRow[] {
    const features = this.membership.quota?.features;
    if (features === undefined) return [];
    return membershipQuotaRows(JSON.stringify(features));
  }

  private membershipExpiryLabel(): string {
    const raw = (this.membership.expires_at ?? '').trim();
    if (raw.length === 0) return '--';
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  private benefitSeats(): string {
    const quota = this.membership.quota;
    const seats = quota?.seats ?? 0;
    if (seats > 0) return `${seats}`;
    return this.membership.plan_type === 'family' ? this.benefitSeatsFromPlans() : '1';
  }

  private benefitSeatsFromPlans(): string {
    for (const plan of this.membershipPlans) {
      if (plan.plan_type === 'family' && (plan.quota?.seats ?? 0) > 0) {
        return `${plan.quota?.seats ?? 0}`;
      }
    }
    return '1';
  }

  private selectedPlanQuota(): MembershipQuota | undefined {
    for (const plan of this.membershipPlans) {
      if (plan.plan_type === this.membershipPlanType && plan.tier_yuan === this.selectedPlanTier()) {
        return plan.quota;
      }
    }
    return undefined;
  }

  private selectedPlanQuotaLine(): string {
    const quota = this.selectedPlanQuota();
    const features = quota?.features;
    if (features === undefined) return '';
    return this.tpl($r('app.string.hp_plan_quota_line'), [
      `${features.ai_chat?.limit ?? 0}`, `${features.report_parse?.limit ?? 0}`,
      `${features.health_analysis?.limit ?? 0}`
    ]);
  }

  private selectedPlanFamilyBonusLine(): string {
    const quota = this.selectedPlanQuota();
    const bonus = quota?.family_ai_chat_bonus_per_seat ?? 0;
    return bonus > 0 ? this.tpl($r('app.string.hp_plan_family_bonus'), [`${bonus}`]) : '';
  }

  @Builder
  private benefitQuotaRow(feature: string): void {
    Row() {
      Text(this.quotaFeatureLabel(feature)).fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
      Text(this.tpl($r('app.string.hp_tk_feature_line'), [
        `${this.quotaFeatureLabel(feature)}`,
        `${this.quotaFeature(feature).used ?? 0}`,
        `${this.quotaFeature(feature).remaining ?? 0}`
      ])).fontSize(10).fontColor(COLOR_INK)
    }.width('100%').margin({ top: 5 })
  }

  // ===================== P0 子页：全屏语音 / 设备能力 / 健康预警 =====================

  @Builder
  private elderHomeView(): void {
    Scroll() {
      Column() {
        Row() {
          Column() {
            Text($r('app.string.hp_elder_today')).fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_SUB)
            Text(this.hpGreeting())
              .fontSize(32).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).margin({ top: 6 })
            Text($r('app.string.hp_elder_body')).fontSize(18).fontColor(COLOR_SUB).margin({ top: 6 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Column() {
            Text($r('app.string.hp_elder_title')).fontSize(14).fontColor('#FFFFFF')
          }
          .height(44).padding({ left: 14, right: 14 }).justifyContent(FlexAlign.Center)
          .backgroundColor(COLOR_PURPLE).borderRadius(22)
          .onClick(() => { this.setElderMode(false); })
        }.width('100%').padding({ top: 10 }).alignItems(VerticalAlign.Center)
        // 大按钮：语音问询（主 CTA）
        Row() {
          Image($r('app.media.hp_mic_white')).width(34).height(34)
          Text($r('app.string.hp_voice_page_title')).fontSize(26).fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF').margin({ left: 14 })
        }
        .width('100%').height(96).justifyContent(FlexAlign.Center)
        .backgroundColor(COLOR_PURPLE).borderRadius(24).margin({ top: 18 })
        .onClick(() => { this.hpOpenVoiceInquiry(); })
        // 2x2 大按钮
        Row({ space: 12 }) {
          this.elderBigButton($r('app.media.hp_nav_records_on'), $r('app.string.health_records'), 'records')
          this.elderBigButton($r('app.media.hp_bell_ink'), $r('app.string.h6_reminders'), 'reminder')
        }.width('100%').margin({ top: 12 })
        Row({ space: 12 }) {
          this.elderBigButton($r('app.media.hp_heart_sos'), $r('app.string.care_sos'), 'sos')
          this.elderBigButton($r('app.media.hp_nav_me_on'), $r('app.string.nav_me'), 'me')
        }.width('100%').margin({ top: 12 })
        // 大字健康摘要
        Column() {
          Text($r('app.string.hp_health_data')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Row() {
            this.elderMetric($r('app.string.hp_cap_hr'), this.hpCareMetricValue('heart_rate'))
            this.elderMetric($r('app.string.hp_care_bp'), this.hpCareMetricValue('blood_pressure'))
            this.elderMetric($r('app.string.hp_care_sleep'), this.hpCareMetricValue('sleep'))
            this.elderMetric($r('app.string.hp_care_steps'), this.hpCareMetricValue('steps'))
          }.width('100%').margin({ top: 10 })
          Text(this.hpUpdatedLabel()).fontSize(13).fontColor(COLOR_SUB).margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.Start).width('100%').padding(18)
        .backgroundColor(COLOR_CARD).borderRadius(24).border({ width: 2, color: COLOR_BORDER })
        .margin({ top: 16 })
        Text($r('app.string.hp_footer_home')).fontSize(12).fontColor(COLOR_MUTED)
          .lineHeight(18).margin({ top: 16 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 10, bottom: 110 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG).scrollBar(BarState.Off)
  }

  @Builder
  private elderBigButton(icon: Resource, label: ResourceStr, target: string): void {
    Column() {
      Image(icon).width(30).height(30)
      Text(label).fontSize(20).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).margin({ top: 8 })
    }
    .layoutWeight(1).height(104).justifyContent(FlexAlign.Center)
    .backgroundColor(COLOR_CARD).borderRadius(24)
    .border({ width: 2, color: COLOR_BORDER })
    .onClick(() => {
      if (target === 'records') this.page = 'records';
      else if (target === 'reminder') this.page = 'dailyCare';
      else if (target === 'healthStatus') this.page = 'healthStatus';
      else if (target === 'sos') this.confirmSos();
      else this.page = 'me';
    })
  }

  @Builder
  private elderMetric(label: ResourceStr, value: string): void {
    Column() {
      Text(value).fontSize(26).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
      Text(label).fontSize(14).fontColor(COLOR_SUB).margin({ top: 4 })
    }.layoutWeight(1).alignItems(HorizontalAlign.Center)
  }

  @Builder
  private voiceResultCard(): void {
    Column() {
      Text(this.voiceMock ? $r('app.string.hp_voice_mock_title')
        : (this.voiceConfirmText.length > 0 ? this.voiceConfirmText
          : $r('app.string.hp_voice_archive_ok'))).fontSize(18).fontWeight(FontWeight.Medium)
        .fontColor(this.voiceMock ? COLOR_HERMES : COLOR_GREEN).lineHeight(26)
      if (this.voiceMock) {
        Text($r('app.string.hp_voice_mock_note')).fontSize(13).fontColor(COLOR_SUB)
          .lineHeight(18).margin({ top: 6 })
      }
      ForEach(this.voiceResultRows, (row: string[]) => {
        Row() {
          Text(row[0]).fontSize(15).fontColor(COLOR_SUB).width(110)
          Text(row[1]).fontSize(17).fontColor(COLOR_INK).layoutWeight(1)
        }.width('100%').margin({ top: 8 })
      }, (row: string[], index: number) => `vrow-${index}`)
      Row({ space: 12 }) {
        Text($r('app.string.hp_voice_undo')).fontSize(18).fontColor(COLOR_PURPLE)
          .layoutWeight(1).height(56).textAlign(TextAlign.Center)
          .backgroundColor('#F4F2FF').borderRadius(18)
          .onClick(() => { this.undoVoiceCommand(); })
        Text($r('app.string.hp_voice_modify')).fontSize(18).fontColor('#FFFFFF')
          .layoutWeight(1).height(56).textAlign(TextAlign.Center)
          .backgroundColor(COLOR_PURPLE).borderRadius(18)
          .onClick(() => { this.voiceResultReady = false; this.voiceResultRows = []; this.voiceConfirmText = ''; })
      }.width('100%').margin({ top: 16 })
    }
    .alignItems(HorizontalAlign.Start).width('100%').padding(18)
    .backgroundColor(COLOR_CARD).borderRadius(24).border({ width: 2, color: COLOR_BORDER })
    .margin({ top: 16 })
  }

  private async startRealtimeVoice(): Promise<void> {
    if (this.memberId.length === 0) {
      promptAction.showToast({ message: '请先登录并完成建档' });
      return;
    }
    // 实时语音占用麦克风，先让唤醒服务暂停，结束后再恢复。
    WakeWordService.pause();
    this.realtimeAsr = '';
    this.realtimeReply = '';
    this.realtimeStatus = '正在连接…';
    this.page = 'realtimeVoice';
    this.realtimeVoice.setHandler((event: RealtimeEvent) => {
      if (event.type === 'status') {
        this.realtimeStatus = event.text ?? '我在听';
      } else if (event.type === 'partial') {
        this.realtimeAsr = event.text ?? '';
      } else if (event.type === 'asr') {
        this.realtimeAsr = event.text ?? '';
        this.realtimeReply = '';
        this.realtimeStatus = '正在理解…';
      } else if (event.type === 'reply') {
        const text = event.text ?? '';
        this.realtimeReply = (event.append === true ? this.realtimeReply : '') + text;
        this.realtimeStatus = '我在说，可随时打断';
      } else if (event.type === 'closed') {
        this.realtimeStatus = '已结束';
      } else if (event.type === 'error') {
        this.realtimeStatus = event.text ?? '实时语音暂时不可用';
      }
    });
    await this.realtimeVoice.start({
      context: this.context(),
      token: this.api.getToken(),
      memberId: this.memberId,
      language: this.language
    });
  }

  private async stopRealtimeVoice(): Promise<void> {
    await this.realtimeVoice.stop();
    this.realtimeStatus = '已结束';
    WakeWordService.resume();
  }

  @Builder
  private realtimeVoiceView(): void {
    Column() {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.stopRealtimeVoice(); this.page = 'voiceFull'; })
        Text('实时对话').fontSize(22).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
        Blank()
        Text('结束').fontSize(14).fontColor(COLOR_PURPLE)
          .onClick(() => { this.stopRealtimeVoice(); this.page = 'voiceFull'; })
      }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
      Blank()
      Stack() {
        Image($r('app.media.hp_mic_white')).width(44).height(44)
      }
      .width(112).height(112).borderRadius(56).backgroundColor(COLOR_PURPLE)
      .shadow({ radius: 20, color: 'rgba(108,92,231,0.35)', offsetY: 6 })
      Text(this.realtimeStatus).fontSize(18).fontColor(COLOR_SUB)
        .margin({ top: 18 }).textAlign(TextAlign.Center)
      if (this.realtimeAsr.length > 0) {
        Text(`你说：${this.realtimeAsr}`).fontSize(16).fontColor(COLOR_INK)
          .width('100%').textAlign(TextAlign.Center).margin({ top: 12 }).maxLines(3)
      }
      if (this.realtimeReply.length > 0) {
        Scroll() {
          Text(this.realtimeReply).fontSize(17).fontColor(COLOR_INK).lineHeight(26)
            .width('100%').textAlign(TextAlign.Start)
        }
        .width('100%').constraintSize({ maxHeight: 260 }).margin({ top: 16 })
        .padding(14).backgroundColor('#FFFFFF').borderRadius(16)
      }
      Blank()
      Row() {
        Button('插话').fontSize(16).layoutWeight(1).height(48).backgroundColor('#FFFFFF')
          .fontColor(COLOR_PURPLE)
          .onClick(() => { this.realtimeVoice.interrupt(); })
        Button('结束').fontSize(16).layoutWeight(1).height(48).backgroundColor(COLOR_PURPLE)
          .fontColor('#FFFFFF').margin({ left: 12 })
          .onClick(() => { this.stopRealtimeVoice(); this.page = 'voiceFull'; })
      }.width('100%').margin({ bottom: 40 })
    }
    .width('100%').height('100%').padding({ left: 20, right: 20 }).backgroundColor(COLOR_BG)
  }

  @Builder
  private voiceFullView(): void {
    Column() {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = 'chat'; })
        Text($r('app.string.hp_voice_page_title')).fontSize(22).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK)
        Blank()
        Text('实时对话').fontSize(12).fontColor(COLOR_PURPLE).margin({ right: 12 })
          .onClick(() => { this.startRealtimeVoice(); })
        Text('语音记录').fontSize(12).fontColor(COLOR_PURPLE).margin({ right: 12 })
          .onClick(() => { this.page = 'voiceHistory'; this.loadVoiceHistory(); })
        Text($r('app.string.hp_voice_text')).fontSize(14).fontColor(COLOR_PURPLE)
          .onClick(() => { this.page = 'chat'; })
      }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
      Blank()
      if (!this.voiceResultReady) {
        Column() {
          Text(this.voiceParsing ? $r('app.string.hp_voice_parsing')
            : (this.voiceHold ? $r('app.string.hp_voice_listening')
              : (this.speechListening ? $r('app.string.hp_voice_release') : $r('app.string.hp_voice_hold'))))
            .fontSize(18).fontColor(COLOR_SUB).fontWeight(FontWeight.Medium)
          Stack() {
            Image($r('app.media.hp_mic_white')).width(44).height(44)
          }
          .width(112).height(112).borderRadius(56)
          .backgroundColor(this.voiceHold || this.speechListening ? COLOR_PURPLE_DEEP : COLOR_PURPLE)
          .shadow({ radius: 20, color: 'rgba(108,92,231,0.35)', offsetY: 6 })
          .margin({ top: 20 })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.voiceHold = true;
              this.voiceSpokenAt = new Date().toISOString();
              this.voiceUtteranceId = `h-${Date.now()}-${Math.floor(Math.random() * 100000)}`;
              this.startVoiceInput();
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.voiceHold = false;
              this.voiceEndedAt = new Date().toISOString();
              this.stopVoiceInput();
              this.submitVoiceCommand(this.input);
            }
          })
          if (this.input.length > 0) {
            Text(this.input).fontSize(17).fontColor(COLOR_INK).maxLines(6)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%').textAlign(TextAlign.Center).margin({ top: 18 })
          }
        }.width('100%').alignItems(HorizontalAlign.Center)
      } else {
        this.voiceResultCard()
      }
      Blank()
      Text($r('app.string.hp_caps_hint')).fontSize(11).fontColor(COLOR_MUTED)
        .width('100%').textAlign(TextAlign.Center).lineHeight(16).margin({ bottom: 40 })
    }
    .width('100%').height('100%').padding({ left: 20, right: 20 })
    .backgroundColor(COLOR_BG)
  }

  private async submitVoiceCommand(text: string): Promise<void> {
    const transcript = text.trim();
    if (transcript.length === 0) {
      this.voiceParsing = false;
      return;
    }
    this.voiceParsing = true;
    try {
      const input: VoiceCommandInput = {
        text: transcript,
        member_id: this.memberId,
        language: this.language,
        spoken_at: this.voiceSpokenAt,
        ended_at: this.voiceEndedAt,
        voice_utterance_id: this.voiceUtteranceId
      };
      VoiceCommand.configure(this.api.getToken(), getBaseUrl());
      const r: VoiceCommandResult = await VoiceCommand.submit(input);
      if (r.ok) {
        const parsed = r.parsed ?? {};
        const foods = (parsed.foods !== undefined ? parsed.foods : parsed.items) ?? [];
        const itemsText = foods.join('、');
        const symptomsText = (parsed.symptoms ?? []).join('、');
        const mealText = `${parsed.meal ?? ''}${itemsText}`;
        this.onVoiceCommandResult(r.confirmation_text ?? '', parsed.occurred_at ?? '',
          mealText, itemsText, symptomsText, r.mock === true);
        await VoiceCommand.speakResult(r, this.language);
        this.voiceLastUtteranceId = r.utterance_id ?? '';
      } else {
        promptAction.showToast({ message: r.error ?? this.textOf($r('app.string.hp_voice_failed')) });
      }
    } catch (e) {
      promptAction.showToast({ message: this.textOf($r('app.string.hp_voice_failed')) });
      console.info(`[VoiceCommandUI] error=${`${e}`}`);
    } finally {
      this.voiceParsing = false;
    }
  }

  /** 撤销刚才那条语音记录：mock 阶段服务层返回 false，UI 保留卡片并提示。 */
  private async undoVoiceCommand(): Promise<void> {
    if (this.voiceLastUtteranceId.length === 0) {
      this.voiceResultReady = false;
      this.voiceResultRows = [];
      this.voiceConfirmText = '';
      return;
    }
    try {
      const ok = await VoiceCommand.undo(this.voiceLastUtteranceId);
      if (ok) {
        this.voiceLastUtteranceId = '';
        this.voiceResultReady = false;
        this.voiceResultRows = [];
        this.voiceConfirmText = '';
        promptAction.showToast({ message: this.textOf($r('app.string.hp_voice_undo')) });
      } else {
        promptAction.showToast({ message: this.textOf($r('app.string.hp_voice_undo_mock')) });
      }
    } catch (e) {
      promptAction.showToast({ message: this.textOf($r('app.string.hp_voice_failed')) });
    }
  }

  /** 数据层回调：解析成功后渲染「时间/餐次/食物/症状」卡片并显示存档确认文案。 */
  onVoiceCommandResult(confirmationText: string, occurredAt: string, mealPeriod: string,
    itemsText: string, symptomsText: string, mock: boolean = false): void {
    this.voiceConfirmText = confirmationText;
    this.voiceMock = mock;
    const rows: string[][] = [];
    if (occurredAt.length > 0) rows.push([this.textOf($r('app.string.hp_voice_time')), occurredAt]);
    if (mealPeriod.length > 0) rows.push([this.textOf($r('app.string.hp_voice_meal')), mealPeriod]);
    if (itemsText.length > 0) rows.push([this.textOf($r('app.string.hp_voice_items')), itemsText]);
    if (symptomsText.length > 0) rows.push([this.textOf($r('app.string.hp_voice_symptoms')), symptomsText]);
    this.voiceResultRows = rows;
    this.voiceResultReady = true;
    this.input = '';
  }

  @Builder
  private deviceCapabilitiesView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'ring'; })
          Text($r('app.string.hp_caps_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        Column() {
          this.capabilityRow($r('app.string.hp_caps_conn'),
            RingSdk.isConnected() ? this.textOf($r('app.string.hp_caps_supp')) :
              this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.isConnected())
          this.capabilityRow($r('app.string.hp_cap_hr'), RingSdk.isConnected() ? this.textOf($r('app.string.hp_caps_supp')) :
            this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.isConnected())
          this.capabilityRow($r('app.string.hp_cap_spo2'), RingSdk.isConnected() ? this.textOf($r('app.string.hp_caps_supp')) :
            this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.isConnected())
          this.capabilityRow($r('app.string.hp_cap_sleep_steps'), RingSdk.isConnected() ? this.textOf($r('app.string.hp_caps_supp')) :
            this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.isConnected())
          this.capabilityRow('血压', RingSdk.supportsBloodPressure() ? this.textOf($r('app.string.hp_caps_supp')) :
            this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.supportsBloodPressure())
          this.capabilityRow($r('app.string.hp_cap_temp'), RingSdk.supportsTemperature() ? this.textOf($r('app.string.hp_caps_supp')) :
            this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.supportsTemperature())
          this.capabilityRow($r('app.string.hp_cap_ecg'), RingSdk.supportsEcg() ? this.textOf($r('app.string.hp_caps_supp')) :
            this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.supportsEcg())
          this.capabilityRow($r('app.string.hp_cap_women'), RingSdk.supportsWomen() ? this.textOf($r('app.string.hp_caps_supp')) :
            this.textOf($r('app.string.hp_caps_unsupp')), RingSdk.supportsWomen())
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 14 })
        Text($r('app.string.hp_caps_hint')).fontSize(9).fontColor(COLOR_MUTED)
          .lineHeight(14).margin({ top: 12 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private capabilityRow(label: ResourceStr, value: string, supported: boolean): void {
    Row() {
      Text(label).fontSize(12).fontColor(COLOR_INK).layoutWeight(1)
      Text(value).fontSize(11).fontColor(supported ? COLOR_GREEN : COLOR_MUTED)
    }.width('100%').height(38).alignItems(VerticalAlign.Center)
  }

  @Builder
  private anomalyAlertView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'home'; })
          Text($r('app.string.hp_alert_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        if (this.wearableAnomalies().length === 0) {
          Text($r('app.string.hp_alert_empty')).fontSize(13).fontColor(COLOR_SUB)
            .width('100%').padding(20).textAlign(TextAlign.Center)
            .backgroundColor(COLOR_CARD).borderRadius(20).margin({ top: 14 })
        } else {
          ForEach(this.wearableAnomalies(), (row: HealthRiskRow) => {
            Row() {
              Column() {
                Text(row.label).fontSize(13).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
                Text(row.value).fontSize(11).fontColor(COLOR_SUB).margin({ top: 3 })
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Text(row.level).fontSize(10).fontColor('#FFFFFF')
                .backgroundColor(row.level.indexOf('高') >= 0 || row.level.toLowerCase()
                  .indexOf('high') >= 0 ? COLOR_RED : COLOR_HERMES)
                .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(10)
            }
            .width('100%').padding(14).alignItems(VerticalAlign.Center)
            .backgroundColor(COLOR_CARD).borderRadius(18)
            .border({ width: 1, color: COLOR_BORDER }).margin({ top: 10 })
          }, (row: HealthRiskRow, index: number) => `anom-${index}`)
        }
        Row() {
          Text($r('app.string.hp_alert_ack')).fontSize(13).fontColor('#FFFFFF')
        }
        .width('100%').height(42).justifyContent(FlexAlign.Center)
        .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 18 })
        .onClick(() => { this.page = 'home'; })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  // ===================== task-102：知情同意与隐私（独立页） =====================

  private async consentRefreshStatus(): Promise<void> {
    try {
      this.consentBusy = true;
      this.consentStatusData = await this.api.consentStatus();
      this.consentLoaded = true;
    } catch (e) {
      this.error = `${e}`;
    } finally {
      this.consentBusy = false;
    }
    await this.loadConsentHistory();
  }

  private async loadConsentHistory(): Promise<void> {
    this.consentHistoryError = '';
    try {
      const token = this.api.getToken();
      this.consentVersionsList = await ConsentApi.versions(token);
      this.consentHistoryList = await ConsentApi.history(token, 'health_consultation', 10);
    } catch (e) {
      this.consentHistoryError = this.tpl($r('app.string.hp_pending_online'), []);
      console.info(`[ConsentUI] history_error=${`${e}`}`);
    }
  }

  private async consentAcceptAction(): Promise<void> {
    if (this.consentBusy) return;
    try {
      this.consentBusy = true;
      await this.api.acceptConsent();
      await this.consentRefreshStatus();
      promptAction.showToast({ message: this.textOf($r('app.string.hp_consent_active')) });
    } catch (e) {
      promptAction.showToast({ message: this.textOf($r('app.string.hp_consent_history_pending')) });
    } finally {
      this.consentBusy = false;
    }
  }

  private revokeConsentAction(): void {
    if (this.consentBusy) return;
    AlertDialog.show({
      title: '撤回同意',
      message: '撤回后，AI 康养咨询将停止使用你的健康数据；此前已完成的咨询记录不受影响。确定撤回吗？',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '撤回同意',
        action: () => { this.performRevokeConsent(); }
      }
    });
  }

  private async performRevokeConsent(): Promise<void> {
    if (this.consentBusy) return;
    try {
      this.consentBusy = true;
      await this.api.revokeConsent();
      await this.consentRefreshStatus();
      promptAction.showToast({ message: this.textOf($r('app.string.hp_consent_revoked')) });
    } catch (e) {
      promptAction.showToast({ message: this.textOf($r('app.string.hp_consent_history_pending')) });
    } finally {
      this.consentBusy = false;
    }
  }

  private async exportPrivacyData(): Promise<void> {
    if (this.privacyBusy) return;
    this.privacyBusy = true;
    this.privacyMessage = '正在导出…';
    try {
      const text = await this.api.privacyExport();
      this.privacyMessage = this.privacySummary(text, '导出完成');
    } catch (e) {
      this.privacyMessage = `导出失败：${e}`;
    } finally {
      this.privacyBusy = false;
    }
  }

  private confirmDeletePrivacy(): void {
    if (this.privacyBusy) return;
    AlertDialog.show({
      title: '删除我的数据',
      message: '将删除健康档案、自评记录与同意记录；合规审计记录会保留。确认继续？',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '确认删除',
        action: () => { this.deletePrivacyData(); }
      }
    });
  }

  private async deletePrivacyData(): Promise<void> {
    if (this.privacyBusy) return;
    this.privacyBusy = true;
    this.privacyMessage = '正在删除…';
    try {
      const text = await this.api.privacyDelete();
      this.privacyMessage = this.privacySummary(text, '删除完成');
    } catch (e) {
      this.privacyMessage = `删除失败：${e}`;
    } finally {
      this.privacyBusy = false;
    }
  }

  private privacySummary(text: string, prefix: string): string {
    try {
      const parsed = JSON.parse(text) as PrivacyData;
      const payload = parsed.Data ?? parsed.data ?? parsed;
      const counts = payload.deleted ?? payload.counts ?? {};
      const keys = Object.keys(counts);
      const total = keys.reduce((sum: number, key: string) => sum + Number(counts[key] ?? 0), 0);
      const audit = payload.audit_retained;
      const auditText = audit === undefined ? '' : `；保留合规审计记录 ${audit} 条`;
      return total > 0 ? `${prefix}：共处理 ${keys.length} 类、${total} 项记录${auditText}` : `${prefix}${auditText}`;
    } catch (e) {
      return prefix;
    }
  }

  @Builder
  private consentPrivacyView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text('CONSENT & PRIVACY').fontSize(9).fontColor(COLOR_SUB)
            Text('同意与隐私').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.consentRefreshStatus(); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        // 状态卡
        Column() {
          Text($r('app.string.hp_consent_status')).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Row() {
            Text(this.consentStatusData.accepted === true ? $r('app.string.hp_consent_active')
              : $r('app.string.hp_consent_revoked')).fontSize(11).fontColor('#FFFFFF')
              .backgroundColor(this.consentStatusData.accepted === true ? COLOR_GREEN : COLOR_HERMES)
              .padding({ left: 10, right: 10, top: 3, bottom: 3 }).borderRadius(11)
            Blank()
            if ((this.consentStatusData.accepted_at ?? '').length > 0) {
              Text(`${this.consentStatusData.accepted_at ?? ''}`).fontSize(9).fontColor(COLOR_MUTED)
            }
          }.width('100%').margin({ top: 10 }).alignItems(VerticalAlign.Center)
          Row() {
            Text($r('app.string.hp_consent_version')).fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
            Text(this.consentStatusData.version ?? '--').fontSize(10).fontColor(COLOR_INK)
          }.width('100%').margin({ top: 8 })
          Row({ space: 10 }) {
            Text($r('app.string.hp_consent_accept')).fontSize(12).fontColor('#FFFFFF')
              .layoutWeight(1).height(44).textAlign(TextAlign.Center)
              .backgroundColor(COLOR_PURPLE).borderRadius(22)
              .onClick(() => { this.consentAcceptAction(); })
            Text($r('app.string.hp_consent_revoke')).fontSize(12).fontColor(COLOR_PURPLE)
              .layoutWeight(1).height(44).textAlign(TextAlign.Center)
              .backgroundColor('#F4F2FF').borderRadius(22)
              .border({ width: 1, color: '#E6E3F4' })
              .onClick(() => { this.consentRevokeAction(); })
          }.width('100%').margin({ top: 14 })
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        // 版本卡（真实 versions）
        Column() {
          Text($r('app.string.hp_consent_versions')).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          if (this.consentVersionsList.length === 0) {
            Text($r('app.string.hp_consent_empty_history')).fontSize(10).fontColor(COLOR_SUB)
              .margin({ top: 6 })
          } else {
            ForEach(this.consentVersionsList.slice(0, 3), (v: ConsentVersion) => {
              Column() {
                Text(`${v.title ?? ''} ${v.version ?? ''}`).fontSize(12).fontWeight(FontWeight.Medium)
                  .fontColor(COLOR_INK)
                if ((v.content ?? '').length > 0) {
                  Text(v.content ?? '').fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
                    .margin({ top: 3 }).maxLines(4)
                }
                Text(`${this.textOf($r('app.string.hp_consent_effective'))} ${v.effective_at ?? '--'}`)
                  .fontSize(9).fontColor(COLOR_MUTED).margin({ top: 3 })
              }.alignItems(HorizontalAlign.Start).width('100%').margin({ top: 8 })
            }, (v: ConsentVersion, index: number) => `cv-${index}`)
          }
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        // 历史卡（真实 history 倒序）
        Column() {
          Text($r('app.string.hp_consent_history')).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          if (this.consentHistoryError.length > 0) {
            Text(this.consentHistoryError).fontSize(10).fontColor(COLOR_HERMES).margin({ top: 6 })
          } else if (this.consentHistoryList.length === 0) {
            Text($r('app.string.hp_consent_empty_history')).fontSize(10).fontColor(COLOR_SUB)
              .margin({ top: 6 })
          } else {
            ForEach(this.consentHistoryList, (item: ConsentHistoryItem) => {
              Row() {
                Column() {
                  Text(`${item.version ?? ''}`).fontSize(12).fontColor(COLOR_INK)
                  Text(`${this.textOf($r('app.string.hp_consent_recorded_at'))} ${item.created_at ?? '--'}`)
                    .fontSize(9).fontColor(COLOR_MUTED).margin({ top: 2 })
                  if ((item.revoked_at ?? '').length > 0) {
                    Text(`${this.textOf($r('app.string.hp_consent_revoked_at'))} ${item.revoked_at ?? ''}`)
                      .fontSize(9).fontColor(COLOR_MUTED).margin({ top: 2 })
                  }
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                Text(item.status === 'active' ? $r('app.string.hp_consent_active')
                  : $r('app.string.hp_consent_revoked')).fontSize(9).fontColor('#FFFFFF')
                  .backgroundColor(item.status === 'active' ? COLOR_GREEN : COLOR_HERMES)
                  .padding({ left: 8, right: 8, top: 2, bottom: 2 }).borderRadius(10)
              }.width('100%').padding({ top: 8, bottom: 8 }).alignItems(VerticalAlign.Center)
              .border({ width: { bottom: 1 }, color: COLOR_BORDER })
            }, (item: ConsentHistoryItem, index: number) => `ch-${index}`)
          }
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        Column({ space: 8 }) {
          Text('隐私与数据').fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          Text('可以导出已脱敏的个人健康数据，或申请删除健康档案、自评记录与同意记录。')
            .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
          Row({ space: 10 }) {
            Text('导出已脱敏数据').fontSize(11).fontColor('#FFFFFF')
              .layoutWeight(1).height(42).textAlign(TextAlign.Center)
              .backgroundColor(COLOR_PURPLE).borderRadius(21)
              .onClick(() => { this.exportPrivacyData(); })
            Text('删除我的数据').fontSize(11).fontColor('#B42318')
              .layoutWeight(1).height(42).textAlign(TextAlign.Center)
              .backgroundColor('#FFF1F0').borderRadius(21)
              .onClick(() => { this.confirmDeletePrivacy(); })
          }.width('100%')
          if (this.privacyMessage.length > 0) {
            Text(this.privacyMessage).fontSize(10).fontColor(COLOR_INK).lineHeight(16)
          }
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        Text($r('app.string.hp_footer_profile')).fontSize(9).fontColor(COLOR_MUTED)
          .lineHeight(13).margin({ top: 16 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  // ===================== task-102：头像与裁剪（独立页） =====================

  private async pickAvatarPhoto(): Promise<void> {
    try {
      const photoPicker = new picker.PhotoViewPicker();
      const result = await photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      });
      if (result.photoUris.length > 0) {
        this.avatarUri = result.photoUris[0];
        this.avatarRotate = 0;
        this.avatarScale = 1;
      }
    } catch (e) {
      promptAction.showToast({ message: `${e}` });
    }
  }

  /** 保存头像：应用旋转/缩放 → 导出 jpg 临时文件 → AvatarApi.upload → 刷新个人资料。 */
  private async saveAvatar(): Promise<void> {
    if (this.avatarUri.length === 0) {
      promptAction.showToast({ message: this.textOf($r('app.string.hp_avatar_empty')) });
      return;
    }
    let src: image.ImageSource | undefined = undefined;
    let pm: image.PixelMap | undefined = undefined;
    let packer: image.ImagePacker | undefined = undefined;
    try {
      src = image.createImageSource(this.avatarUri);
      pm = await src.createPixelMap();
      if (this.avatarRotate !== 0) {
        await pm.rotate(this.avatarRotate);
      }
      if (this.avatarScale !== 1) {
        await pm.scale(this.avatarScale, this.avatarScale);
      }
      packer = image.createImagePacker();
      const buf: ArrayBuffer = await packer.packing(pm, { format: 'image/jpeg', quality: 92 });
      const path = this.context().cacheDir + `/avatar_crop_${Date.now()}.jpg`;
      const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
      fileIo.writeSync(file.fd, buf);
      fileIo.closeSync(file);
      const r: AvatarUploadResult = await AvatarApi.upload(this.api.getToken(), this.memberId, path);
      console.info(`[AvatarUI] uploaded avatar_url=${r.avatar_url ?? ''}`);
      await this.loadProfile();
      promptAction.showToast({ message: this.textOf($r('app.string.hp_avatar_saved')) });
      this.page = 'me';
    } catch (e) {
      console.info(`[AvatarUI] upload_failed=${`${e}`}`);
      promptAction.showToast({
        message: this.textOf($r('app.string.hp_avatar_failed')) + ': ' + `${e}`
      });
    } finally {
      if (packer !== undefined) packer.release();
      if (pm !== undefined) pm.release();
      if (src !== undefined) src.release();
    }
  }

  @Builder
  private avatarCropView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.hp_avatar_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.hp_avatar_cancel')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.page = 'me'; })
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        // 预览区（圆形裁剪视窗）
        Stack({ alignContent: Alignment.Center }) {
          if (this.avatarUri.length > 0) {
            Image(this.avatarUri).width(240).height(240)
              .rotate({ angle: this.avatarRotate })
              .scale({ x: this.avatarScale, y: this.avatarScale })
              .objectFit(ImageFit.Cover)
          } else {
            Column() {
              Image($r('app.media.hp_nav_me_on')).width(64).height(64)
              Text($r('app.string.hp_avatar_empty')).fontSize(12).fontColor(COLOR_SUB)
                .margin({ top: 10 })
            }.alignItems(HorizontalAlign.Center)
          }
        }
        .width(260).height(260).borderRadius(130)
        .border({ width: 2, color: COLOR_BORDER })
        .backgroundColor(COLOR_LAVENDER)
        .clip(true).margin({ top: 18 })
        .onClick(() => { this.pickAvatarPhoto(); })
        // 操作按钮
        Row({ space: 10 }) {
          Text($r('app.string.hp_avatar_pick')).fontSize(12).fontColor(COLOR_PURPLE)
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .backgroundColor('#F4F2FF').borderRadius(22)
            .border({ width: 1, color: '#E6E3F4' })
            .onClick(() => { this.pickAvatarPhoto(); })
          Text($r('app.string.hp_avatar_rotate')).fontSize(12).fontColor(COLOR_PURPLE)
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .backgroundColor('#F4F2FF').borderRadius(22)
            .border({ width: 1, color: '#E6E3F4' })
            .onClick(() => { this.avatarRotate = (this.avatarRotate + 90) % 360; })
        }.width('100%').margin({ top: 20 })
        Row({ space: 10 }) {
          Text($r('app.string.hp_avatar_zoom_in')).fontSize(12).fontColor(COLOR_PURPLE)
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .backgroundColor('#F4F2FF').borderRadius(22)
            .border({ width: 1, color: '#E6E3F4' })
            .onClick(() => { this.avatarScale = Math.min(3, this.avatarScale + 0.2); })
          Text($r('app.string.hp_avatar_zoom_out')).fontSize(12).fontColor(COLOR_PURPLE)
            .layoutWeight(1).height(44).textAlign(TextAlign.Center)
            .backgroundColor('#F4F2FF').borderRadius(22)
            .border({ width: 1, color: '#E6E3F4' })
            .onClick(() => { this.avatarScale = Math.max(0.6, this.avatarScale - 0.2); })
        }.width('100%').margin({ top: 10 })
        // 保存
        Row() {
          Text($r('app.string.hp_avatar_save')).fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
        }
        .width('100%').height(42).justifyContent(FlexAlign.Center)
        .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 22 })
        .opacity(this.avatarUri.length > 0 ? 1 : 0.55)
        .onClick(() => { this.saveAvatar(); })
        Text($r('app.string.hp_avatar_note')).fontSize(9).fontColor(COLOR_MUTED)
          .lineHeight(13).margin({ top: 12 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  // ===================== task-102：临床工具 / 全部服务（静态清单 1:1） =====================

  @Builder
  private clinicalToolsView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.hp_clinical_tools_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Blank()
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        Text('HEALTH TOOLS').fontSize(9).fontWeight(FontWeight.Medium).letterSpacing(1.44)
          .fontColor(COLOR_PURPLE).margin({ top: 6 })
        ForEach(clinicalTools(), (tool: CatalogEntry) => {
          Row() {
            Column() {
              Text(tool.label).fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
              Text(tool.desc).fontSize(10).fontColor(COLOR_SUB).margin({ top: 3 })
                .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Image($r('app.media.hp_chevron_muted')).width(16).height(16)
          }
          .width('100%').padding(16).alignItems(VerticalAlign.Center)
          .backgroundColor(COLOR_CARD).borderRadius(20)
          .border({ width: 1, color: COLOR_BORDER })
          .margin({ top: 10 })
          .onClick(() => { this.page = tool.route; })
        }, (tool: CatalogEntry) => `tool-${tool.route}`)
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 6, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  private async switchLoginRole(target: string): Promise<void> {
    await this.performLogout();
    this.loginRole = target;
    this.page = 'login';
  }

  @Builder
  private serviceHubView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text(this.loginRole === 'coach' ? 'COACH SERVICES' : 'ALL SERVICES')
              .fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.hp_servicehub_title')).fontSize(20).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        ForEach(serviceHubSections(this.loginRole === 'coach'), (section: CatalogSection) => {
          Column() {
            Text(section.title).fontSize(12).fontWeight(FontWeight.Medium).fontColor(COLOR_SUB)
              .margin({ top: 12 })
            ForEach(section.items, (item: CatalogEntry) => {
              Row() {
                Text(item.label).fontSize(14).fontColor(COLOR_INK).layoutWeight(1)
                Text(item.desc).fontSize(9).fontColor(COLOR_MUTED)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ right: 8 })
                Image($r('app.media.hp_chevron_muted')).width(14).height(14)
              }
              .width('100%').height(50).alignItems(VerticalAlign.Center)
              .border({ width: { bottom: 1 }, color: COLOR_BORDER })
              .onClick(() => { this.page = item.route; if (item.route === 'care') { this.loadCareHub(); this.loadFirstCheckHistory(); } })
            }, (item: CatalogEntry) => `svc-${item.route}`)
          }.alignItems(HorizontalAlign.Start).width('100%')
        }, (section: CatalogSection) => `sec-${section.title}`)
        Text('身份').fontSize(12).fontWeight(FontWeight.Medium).fontColor(COLOR_SUB)
          .margin({ top: 18 })
        Row() {
          Column({ space: 2 }) {
            Text(this.loginRole === 'coach' ? '用户端登录入口' : '康养师登录入口')
              .fontSize(14).fontColor(COLOR_INK)
            Text(this.loginRole === 'coach' ? '切换到用户康养空间' : '切换到康养师工作台')
              .fontSize(9).fontColor(COLOR_MUTED)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Image($r('app.media.hp_chevron_muted')).width(14).height(14)
        }
        .width('100%').height(50).alignItems(VerticalAlign.Center)
        .border({ width: { bottom: 1 }, color: COLOR_BORDER })
        .onClick(() => {
          this.switchLoginRole(this.loginRole === 'coach' ? 'user' : 'coach');
        })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 6, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  private async loadCoachMainData(): Promise<void> {
    this.coachMainBusy = true;
    this.coachMainError = '';
    try {
      const token = this.api.getToken();
      this.profProfile = await ProfessionalApi.profile(token);
      this.profConsults = await ProfessionalApi.consultations(token, 50);
      this.profEscStats = await ProfessionalApi.escalationStats(token);
    } catch (e) {
      const msg = `${e}`;
      this.coachMainError = msg.includes('403') || msg.includes('Forbidden')
        ? this.textOf($r('app.string.lp_coach_unavailable'))
        : msg;
    } finally {
      this.coachMainBusy = false;
    }
  }

  private coachPendingCount(): number {
    let count = 0;
    for (const item of this.profConsults) {
      if (item.status === 'open' || item.status === 'pending' || item.status === 'waiting') count++;
    }
    return count;
  }

  private coachActiveCount(): number {
    let count = 0;
    for (const item of this.profConsults) {
      if (item.status === 'replied' || item.status === 'in_progress') count++;
    }
    return count;
  }

  private async openProConsultation(item: ProfessionalConsultation): Promise<void> {
    this.selectedProConsultation = item;
    this.proConsultDetail = {};
    this.proReplyText = '';
    this.proFinalAdvice = '';
    this.proConsultError = '';
    this.page = 'coachConsultationPro';
    await this.loadProConsultation();
  }

  private async loadProConsultation(): Promise<void> {
    const id = (this.selectedProConsultation.id ?? '').trim();
    if (id.length === 0) return;
    this.proConsultBusy = true;
    this.proConsultError = '';
    try {
      this.proConsultDetail = await ProfessionalApi.consultationDetail(this.api.getToken(), id);
      this.selectedProConsultation = this.proConsultDetail.consultation ?? this.selectedProConsultation;
    } catch (e) {
      const msg = `${e}`;
      this.proConsultError = msg.includes('403') || msg.includes('Forbidden')
        ? this.textOf($r('app.string.lp_coach_unavailable')) : msg;
    } finally {
      this.proConsultBusy = false;
    }
  }

  private async sendProReply(): Promise<void> {
    const id = (this.selectedProConsultation.id ?? '').trim();
    const text = this.proReplyText.trim();
    if (id.length === 0 || text.length === 0) return;
    this.proConsultBusy = true;
    try {
      await ProfessionalApi.consultationReply(this.api.getToken(), id, text);
      this.proReplyText = '';
      await this.loadProConsultation();
    } catch (e) {
      this.proConsultError = `${e}`;
    } finally {
      this.proConsultBusy = false;
    }
  }

  private async finalizeProConsultation(): Promise<void> {
    const id = (this.selectedProConsultation.id ?? '').trim();
    const advice = this.proFinalAdvice.trim();
    if (id.length === 0 || advice.length === 0) {
      promptAction.showToast({ message: '请填写最终建议' });
      return;
    }
    this.proConsultBusy = true;
    try {
      await ProfessionalApi.consultationFinalize(this.api.getToken(), id, advice);
      promptAction.showToast({ message: '咨询已结束并给出建议' });
      this.proFinalAdvice = '';
      await this.loadProConsultation();
      await this.loadCoachMainData();
    } catch (e) {
      this.proConsultError = `${e}`;
    } finally {
      this.proConsultBusy = false;
    }
  }

  private async loadProfessionalProfile(): Promise<void> {
    this.profError = '';
    try {
      this.profBusy = true;
      this.profProfile = await ProfessionalApi.profile(this.api.getToken());
      this.profName = this.profProfile.display_name ?? '';
      this.profTitle = this.profProfile.title ?? '';
      this.profSpecialties = (this.profProfile.specialties ?? []).join('，');
      this.profIntro = this.profProfile.introduction ?? '';
      this.profPrice = `${Math.round((this.profProfile.price_cents ?? 0) / 100)}`;
      this.profLoaded = true;
    } catch (e) {
      const profMsg = `${e}`;
      this.profError = profMsg.includes('403') || profMsg.includes('Forbidden')
        ? this.textOf($r('app.string.lp_coach_unavailable'))
        : profMsg;
    } finally {
      this.profBusy = false;
    }
  }

  private professionalForm(): ProfessionalForm {
    const priceYuan = Number(this.profPrice.length > 0 ? this.profPrice : '0');
    const specs = this.profSpecialties.length > 0 ? this.profSpecialties.split(/[，,]/) : [];
    return {
      display_name: this.profName,
      title: this.profTitle,
      specialties: specs,
      introduction: this.profIntro,
      price_cents: Math.round((isNaN(priceYuan) ? 0 : priceYuan) * 100)
    };
  }

  private async saveProfessionalProfile(): Promise<void> {
    try {
      this.profBusy = true;
      this.profError = '';
      this.profProfile = await ProfessionalApi.save(this.api.getToken(),
        JSON.stringify(this.professionalForm()));
      promptAction.showToast({ message: this.textOf($r('app.string.hp_prof_saved')) });
    } catch (e) {
      this.profError = `${e}`;
    } finally {
      this.profBusy = false;
    }
  }

  private async submitProfessionalProfile(): Promise<void> {
    try {
      this.profBusy = true;
      this.profError = '';
      this.profProfile = await ProfessionalApi.submit(this.api.getToken());
      promptAction.showToast({ message: this.textOf($r('app.string.hp_prof_submitted')) });
    } catch (e) {
      this.profError = `${e}`;
    } finally {
      this.profBusy = false;
    }
  }

  private async loadEscalations(): Promise<void> {
    this.escError = '';
    try {
      this.escBusy = true;
      this.escList = await ProfessionalApi.escalationList(this.api.getToken(), '');
    } catch (e) {
      this.escError = `${e}`;
    } finally {
      this.escBusy = false;
    }
  }

  private async openEscalationTicket(ticketId: string): Promise<void> {
    if (ticketId.length === 0) return;
    try {
      this.escBusy = true;
      this.escSelectedId = ticketId;
      this.escDetail = await ProfessionalApi.escalationDetail(this.api.getToken(), ticketId);
    } catch (e) {
      this.escError = `${e}`;
    } finally {
      this.escBusy = false;
    }
  }

  private async closeEscalation(): Promise<void> {
    if (this.escSelectedId.length === 0) return;
    try {
      this.escBusy = true;
      const body: EscalationStatusBody = { status: 'closed' };
      await ProfessionalApi.escalationUpdateStatus(this.api.getToken(), this.escSelectedId,
        JSON.stringify(body));
      await this.openEscalationTicket(this.escSelectedId);
      await this.loadEscalations();
    } catch (e) {
      this.escError = `${e}`;
    } finally {
      this.escBusy = false;
    }
  }

  private async addEscalationNote(): Promise<void> {
    const text = this.escNoteText.trim();
    if (this.escSelectedId.length === 0 || text.length === 0) return;
    try {
      this.escBusy = true;
      const body: EscalationNoteBody = { content: text };
      await ProfessionalApi.escalationNote(this.api.getToken(), this.escSelectedId,
        JSON.stringify(body));
      this.escNoteText = '';
      await this.openEscalationTicket(this.escSelectedId);
    } catch (e) {
      this.escError = `${e}`;
    } finally {
      this.escBusy = false;
    }
  }

  @Builder
  private escalationListView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'serviceHub'; })
          Text($r('app.string.hp_escalation_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadEscalations(); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        if (this.escError.length > 0) {
          Text(this.escError).fontSize(10).fontColor(COLOR_HERMES).margin({ top: 10 })
        }
        if (this.escList.length === 0 && !this.escBusy) {
          Text($r('app.string.hp_esc_empty')).fontSize(11).fontColor(COLOR_SUB).margin({ top: 16 })
        }
        ForEach(this.escList, (ticket: EscalationTicket) => {
          Column() {
            Row() {
              Text(ticket.reason ?? ticket.id ?? '--').fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(COLOR_INK).layoutWeight(1).maxLines(2)
              Text(ticket.status ?? '').fontSize(9).fontColor('#FFFFFF')
                .backgroundColor(COLOR_HERMES).padding({ left: 8, right: 8, top: 2, bottom: 2 })
                .borderRadius(10)
            }.width('100%')
            Row() {
              Text(`${this.textOf($r('app.string.hp_esc_level'))}: ${ticket.level_label ?? ticket.level ?? '--'}`)
                .fontSize(9).fontColor(COLOR_SUB).layoutWeight(1)
              Text(ticket.created_at ?? '').fontSize(9).fontColor(COLOR_MUTED)
            }.width('100%').margin({ top: 6 })
          }
          .alignItems(HorizontalAlign.Start).width('100%').padding(14)
          .backgroundColor(COLOR_CARD).borderRadius(18)
          .border({ width: 1, color: this.escSelectedId === (ticket.id ?? '') ? COLOR_PURPLE : COLOR_BORDER })
          .margin({ top: 10 })
          .onClick(() => { this.openEscalationTicket(ticket.id ?? ''); })
        }, (ticket: EscalationTicket, index: number) => `esc-${ticket.id ?? index}`)
        if (this.escSelectedId.length > 0) {
          Column() {
            Text($r('app.string.hp_esc_status')) .fontSize(12).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK)
            Text(`${this.escDetail.ticket?.status ?? ''} · ${this.escDetail.assignee ?? '--'}`)
              .fontSize(10).fontColor(COLOR_SUB).margin({ top: 4 })
            ForEach(this.escDetail.notes ?? [], (note: EscalationNote) => {
              Column() {
                Text(note.content ?? '').fontSize(10).fontColor(COLOR_INK)
                Text(`${note.author ?? ''} ${note.created_at ?? ''}`).fontSize(8)
                  .fontColor(COLOR_MUTED).margin({ top: 2 })
              }.alignItems(HorizontalAlign.Start).width('100%').margin({ top: 8 })
            }, (note: EscalationNote, index: number) => `note-${index}`)
            TextInput({ placeholder: $r('app.string.hp_esc_note'), text: this.escNoteText })
              .height(44).fontSize(12).backgroundColor('#FBFAFF').borderRadius(12)
              .border({ width: 1, color: COLOR_BORDER }).padding({ left: 12, right: 12 })
              .onChange((v: string) => { this.escNoteText = v; }).margin({ top: 12 })
            Text($r('app.string.hp_esc_add_note')).fontSize(11).fontColor(COLOR_PURPLE)
              .width('100%').height(38).textAlign(TextAlign.Center)
              .backgroundColor('#F4F2FF').borderRadius(19).margin({ top: 8 })
              .onClick(() => { this.addEscalationNote(); })
            Text($r('app.string.hp_esc_close')).fontSize(12).fontColor('#FFFFFF')
              .width('100%').height(42).textAlign(TextAlign.Center)
              .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 10 })
              .onClick(() => { this.closeEscalation(); })
          }
          .alignItems(HorizontalAlign.Start).width('100%').padding(16)
          .backgroundColor(COLOR_CARD).borderRadius(20)
          .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        }
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  @Builder
  private coachMainView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'serviceHub'; })
          Text('康养师工作台').fontSize(20).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          Blank()
          Text('刷新').fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadCoachMainData(); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        Text('把每一次咨询跟好，也把每一次升级接住。').fontSize(12).fontColor(COLOR_SUB)
          .margin({ top: 8, bottom: 10 })
        if (this.coachMainBusy) {
          AiProgressRow({ running: true, template: '正在同步康养师工作台' })
        }
        if (this.coachMainError.length > 0) {
          Text(this.coachMainError).fontSize(11).fontColor(COLOR_ORANGE).lineHeight(17)
        }
        Column() {
          Row() {
            Text(this.profProfile.display_name ?? '康养师').fontSize(17).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK).layoutWeight(1)
            Text(this.profProfile.status === 'approved' ? '已认证' :
              (this.profProfile.status ?? '未认证')).fontSize(10)
              .fontColor(COLOR_PURPLE_DEEP).backgroundColor('#F0EDFF')
              .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(12)
          }.width('100%')
          Text(this.profProfile.title ?? '康养师').fontSize(11).fontColor(COLOR_SUB).margin({ top: 4 })
          Text(this.profProfile.introduction ?? '擅长方向、简介、认证状态').fontSize(10)
            .fontColor(COLOR_SUB).maxLines(2).margin({ top: 4 })
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .backgroundColor(COLOR_CARD).borderRadius(22).border({ width: 1, color: COLOR_BORDER }).margin({ top: 10 })
        Row({ space: 10 }) {
          this.coachStatCard('待接咨询', `${this.coachPendingCount()}`)
          this.coachStatCard('进行中', `${this.coachActiveCount()}`)
        }.width('100%').margin({ top: 10 })
        Row({ space: 10 }) {
          this.coachStatCard('工单待处理', `${this.profEscStats.open ?? 0}`)
          this.coachStatCard('工单逾期', `${this.profEscStats.overdue ?? 0}`)
        }.width('100%').margin({ top: 10 })
        Text(`工单 ${this.profEscStats.total ?? 0} 个 · 处理中 ${this.profEscStats.in_progress ?? 0} · 已关闭 ${this.profEscStats.closed ?? 0}`)
          .fontSize(10).fontColor(COLOR_SUB).margin({ top: 8 })
        Column({ space: 8 }) {
          Text('最近咨询').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if (this.profConsults.length === 0) {
            Text('暂无咨询记录').fontSize(11).fontColor(COLOR_SUB)
          } else {
            ForEach(this.profConsults.slice(0, 5), (item: ProfessionalConsultation) => {
              Row() {
                Column({ space: 2 }) {
                  Text(item.title ?? (item.question ?? '咨询')).fontSize(12).fontColor(COLOR_INK)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`${item.user_name ?? item.member_name ?? '用户'} · ${item.status ?? 'open'}`)
                    .fontSize(9).fontColor(COLOR_SUB)
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                Text(item.status ?? 'open').fontSize(9).fontColor(COLOR_PURPLE_DEEP)
                  .backgroundColor('#F0EDFF').padding({ left: 7, right: 7, top: 3, bottom: 3 }).borderRadius(10)
              }.width('100%').padding({ top: 6, bottom: 6 })
              .onClick(() => { this.openProConsultation(item); })
            }, (item: ProfessionalConsultation, index: number) => item.id ?? `${index}`)
          }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .backgroundColor(COLOR_CARD).borderRadius(22).border({ width: 1, color: COLOR_BORDER }).margin({ top: 10 })
        Column() {
          this.coachMainRow('工作台与咨询', 'coachConsultations')
          this.coachMainRow('升级工单', 'escalations')
          this.coachMainRow('康养师资料 / 认证', 'coachRegistration')
          this.coachMainRow('返回全部服务', 'serviceHub')
        }.width('100%').padding({ left: 16, right: 16 }).backgroundColor(COLOR_CARD)
        .borderRadius(22).border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        Text('数据来自 /professional/profile、/professional/consultations、/clinical/escalations/stats；仅专业端账号可见。')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14).margin({ top: 12 })
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20, bottom: 40 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG).scrollBar(BarState.Off)
  }

  @Builder
  private coachStatCard(label: string, value: string): void {
    Column({ space: 4 }) {
      Text(label).fontSize(10).fontColor(COLOR_SUB)
      Text(value).fontSize(22).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE_DEEP)
    }.alignItems(HorizontalAlign.Start).layoutWeight(1).padding(14)
    .backgroundColor(COLOR_CARD).borderRadius(18).border({ width: 1, color: COLOR_BORDER })
  }

  @Builder
  private coachMainRow(label: string, target: string): void {
    Row() {
      Text(label).fontSize(13).fontColor(COLOR_INK).layoutWeight(1)
      Image($r('app.media.hp_chevron_muted')).width(14).height(14)
    }.width('100%').height(52).alignItems(VerticalAlign.Center)
    .border({ width: { bottom: 1 }, color: COLOR_BORDER })
    .onClick(() => {
      this.page = target;
      if (target === 'coachConsultations') this.openMyConsultations();
      if (target === 'escalations') this.loadEscalations();
      if (target === 'coachRegistration') this.loadProfessionalProfile();
    })
  }

  @Builder
  private coachConsultationProView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'coachMain'; })
          Text('咨询详情').fontSize(20).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          Blank()
          Text('刷新').fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadProConsultation(); })
        }.width('100%').padding({ top: 14 })
        if (this.proConsultBusy) {
          AiProgressRow({ running: true, template: '正在同步咨询' })
        }
        if (this.proConsultError.length > 0) {
          Text(this.proConsultError).fontSize(11).fontColor(COLOR_ORANGE).lineHeight(17)
        }
        Column({ space: 4 }) {
          Text(this.selectedProConsultation.title ?? (this.selectedProConsultation.question ?? '咨询'))
            .fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(`${this.proConsultDetail.consultation?.user_name ?? this.proConsultDetail.consultation?.member_name ?? '用户'} · ${this.proConsultDetail.consultation?.status ?? this.selectedProConsultation.status ?? 'open'}`)
            .fontSize(10).fontColor(COLOR_SUB)
          Text(this.proConsultDetail.consultation?.question ?? this.selectedProConsultation.question ?? '')
            .fontSize(11).fontColor(COLOR_INK).lineHeight(17).margin({ top: 4 })
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .backgroundColor(COLOR_CARD).borderRadius(20).border({ width: 1, color: COLOR_BORDER })
        Column({ space: 8 }) {
          Text('消息记录').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if ((this.proConsultDetail.messages ?? []).length === 0) {
            Text('暂无消息').fontSize(11).fontColor(COLOR_SUB)
          } else {
            ForEach(this.proConsultDetail.messages ?? [], (message: ProfessionalMessage) => {
              Column({ space: 3 }) {
                Text(message.role ?? message.sender ?? '用户').fontSize(9).fontColor(COLOR_MUTED)
                Text(message.content ?? '').fontSize(11).fontColor(COLOR_INK).lineHeight(17)
              }.alignItems(HorizontalAlign.Start).width('100%').padding(10)
              .backgroundColor('#F7F5FF').borderRadius(12)
            }, (message: ProfessionalMessage, index: number) => message.id ?? `${index}`)
          }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .backgroundColor(COLOR_CARD).borderRadius(20).border({ width: 1, color: COLOR_BORDER })
        Column({ space: 8 }) {
          Text('回复用户').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          TextInput({ text: this.proReplyText, placeholder: '输入回复内容' })
            .fontSize(12).height(44).backgroundColor('#F7F5FF').borderRadius(12)
            .onChange((value: string) => { this.proReplyText = value; })
          Row() {
            Text('发送回复').fontSize(12).fontColor('#FFFFFF')
          }.width('100%').height(42).justifyContent(FlexAlign.Center)
          .backgroundColor(COLOR_PURPLE).borderRadius(21)
          .onClick(() => { this.sendProReply(); })
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .backgroundColor(COLOR_CARD).borderRadius(20).border({ width: 1, color: COLOR_BORDER })
        Column({ space: 8 }) {
          Text('结束咨询并给出建议').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          TextInput({ text: this.proFinalAdvice, placeholder: '填写最终康养建议' })
            .fontSize(12).height(44).backgroundColor('#F7F5FF').borderRadius(12)
            .onChange((value: string) => { this.proFinalAdvice = value; })
          Row() {
            Text('结束并提交建议').fontSize(12).fontColor('#FFFFFF')
          }.width('100%').height(42).justifyContent(FlexAlign.Center)
          .backgroundColor(COLOR_GREEN).borderRadius(21)
          .onClick(() => { this.finalizeProConsultation(); })
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .backgroundColor(COLOR_CARD).borderRadius(20).border({ width: 1, color: COLOR_BORDER })
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20, bottom: 40 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG).scrollBar(BarState.Off)
  }

  @Builder
  private coachRegistrationView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'serviceHub'; })
          Text($r('app.string.hp_coach_reg_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadProfessionalProfile(); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        Column() {
          Row() {
            Text($r('app.string.hp_prof_status')).fontSize(11).fontColor(COLOR_SUB).layoutWeight(1)
            Text(this.profProfile.status ?? 'none').fontSize(10).fontColor('#FFFFFF')
              .backgroundColor(this.profProfile.status === 'approved' ? COLOR_GREEN : COLOR_HERMES)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 }).borderRadius(10)
          }.width('100%')
          if ((this.profProfile.status_reason ?? '').length > 0) {
            Text(this.profProfile.status_reason ?? '').fontSize(9).fontColor(COLOR_SUB)
              .margin({ top: 4 })
          }
          TextInput({ placeholder: $r('app.string.hp_prof_name'), text: this.profName })
            .height(46).fontSize(13).backgroundColor('#FBFAFF').borderRadius(12)
            .border({ width: 1, color: COLOR_BORDER }).padding({ left: 12, right: 12 })
            .onChange((v: string) => { this.profName = v; }).margin({ top: 10 })
          TextInput({ placeholder: $r('app.string.hp_prof_title'), text: this.profTitle })
            .height(46).fontSize(13).backgroundColor('#FBFAFF').borderRadius(12)
            .border({ width: 1, color: COLOR_BORDER }).padding({ left: 12, right: 12 })
            .onChange((v: string) => { this.profTitle = v; }).margin({ top: 10 })
          TextInput({ placeholder: $r('app.string.hp_prof_specialties'), text: this.profSpecialties })
            .height(46).fontSize(13).backgroundColor('#FBFAFF').borderRadius(12)
            .border({ width: 1, color: COLOR_BORDER }).padding({ left: 12, right: 12 })
            .onChange((v: string) => { this.profSpecialties = v; }).margin({ top: 10 })
          TextInput({ placeholder: $r('app.string.hp_prof_intro'), text: this.profIntro })
            .height(46).fontSize(13).backgroundColor('#FBFAFF').borderRadius(12)
            .border({ width: 1, color: COLOR_BORDER }).padding({ left: 12, right: 12 })
            .onChange((v: string) => { this.profIntro = v; }).margin({ top: 10 })
          TextInput({ placeholder: $r('app.string.hp_prof_price'), text: this.profPrice })
            .height(46).fontSize(13).type(InputType.Number).backgroundColor('#FBFAFF').borderRadius(12)
            .border({ width: 1, color: COLOR_BORDER }).padding({ left: 12, right: 12 })
            .onChange((v: string) => { this.profPrice = v; }).margin({ top: 10 })
          if (this.profError.length > 0) {
            Text(this.profError).fontSize(10).fontColor('#B42318').margin({ top: 8 })
          }
          Row() {
            Text($r('app.string.hp_uc_save')).fontSize(13).fontColor('#FFFFFF')
          }
          .width('100%').height(42).justifyContent(FlexAlign.Center)
          .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 14 })
          .opacity(this.profBusy ? 0.6 : 1)
          .onClick(() => { this.saveProfessionalProfile(); })
          Text($r('app.string.hp_uc_submit')).fontSize(12).fontColor(COLOR_PURPLE)
            .width('100%').height(42).textAlign(TextAlign.Center)
            .backgroundColor('#F4F2FF').borderRadius(21).margin({ top: 10 })
            .onClick(() => { this.submitProfessionalProfile(); })
        }
        .alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .backgroundColor(COLOR_CARD).borderRadius(20)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  private ucTitle(): string {
    if (this.ucTab === 'consultations') return this.textOf($r('app.string.hp_uc_consult'));
    if (this.ucTab === 'escalations') return this.textOf($r('app.string.hp_uc_escalation'));
    if (this.ucTab === 'profile') return this.textOf($r('app.string.hp_uc_profile'));
    return this.textOf($r('app.string.hp_uc_title'));
  }

  @Builder
  private ucFeatureCard(label: ResourceStr, desc: string, target: string): void {
    Column() {
      Text(label).fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
      Text(desc).fontSize(10).fontColor(COLOR_SUB).lineHeight(16).margin({ top: 4 })
    }
    .alignItems(HorizontalAlign.Start).width('100%').padding(16)
    .backgroundColor(COLOR_CARD).borderRadius(20)
    .border({ width: 1, color: COLOR_BORDER }).margin({ top: 10 })
    .onClick(() => { this.ucTab = target; })
  }

  @Builder
  private unifiedCoachView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text('COACH CARE').fontSize(9).fontWeight(FontWeight.Medium).letterSpacing(1.44)
            .fontColor(COLOR_PURPLE).layoutWeight(1)
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        Text(this.ucTitle()).fontSize(24).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          .margin({ top: 4 })
        if (this.ucTab === 'dashboard') {
          Stack({ alignContent: Alignment.TopEnd }) {
            Column()
              .width(120).height(120).borderRadius(60).backgroundColor('#DCD5FF').opacity(0.35)
              .position({ right: -30, top: -40 })
            Column() {
              Text('WELCOME BACK').fontSize(9).fontWeight(FontWeight.Medium).letterSpacing(1.26)
                .fontColor(COLOR_PURPLE)
              Text(this.accountName.length > 0 ? this.accountName : '--')
                .fontSize(20).fontWeight(FontWeight.Medium).fontColor(COLOR_INK).margin({ top: 6 })
              Text($r('app.string.hp_uc_sub')).fontSize(10).fontColor(COLOR_SUB).margin({ top: 4 })
            }.alignItems(HorizontalAlign.Start).padding(20)
          }
          .width('100%').borderRadius(28).clip(true).margin({ top: 14 })
          .linearGradient({ angle: 90, colors: [['#E9E3FF', 0.0], ['#F1EEFF', 0.55], ['#EAF8F4', 1.0]] })
          Row() {
            Text($r('app.string.hp_uc_work')).fontSize(12).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_SUB).layoutWeight(1)
          }.width('100%').margin({ top: 16 })
          this.ucFeatureCard($r('app.string.hp_uc_consult'),
            this.textOf($r('app.string.hp_uc_consult')) + ' · ' + this.textOf($r('app.string.hp_uc_empty')),
            'consultations')
          this.ucFeatureCard($r('app.string.hp_uc_escalation'),
            this.textOf($r('app.string.hp_uc_empty')), 'escalations')
          this.ucFeatureCard($r('app.string.hp_uc_profile'), '--', 'profile')
          Text($r('app.string.hp_uc_logout')).fontSize(12).fontColor(COLOR_HERMES)
            .width('100%').height(44).textAlign(TextAlign.Center)
            .backgroundColor('#FFF1EE').borderRadius(22).margin({ top: 18 })
            .onClick(() => {
              AlertDialog.show({
                title: this.textOf($r('app.string.hp_uc_logout')),
                message: this.textOf($r('app.string.hp_uc_logout')) + '?',
                primaryButton: {
                  value: this.textOf($r('app.string.hp_avatar_cancel')),
                  action: () => {}
                },
                secondaryButton: {
                  value: this.textOf($r('app.string.hp_uc_logout')),
                  action: () => { this.page = 'me'; }
                }
              });
            })
        } else if (this.ucTab === 'consultations') {
          Text($r('app.string.hp_uc_empty')).fontSize(11).fontColor(COLOR_SUB)
            .lineHeight(17).margin({ top: 16 })
        } else if (this.ucTab === 'escalations') {
          Text($r('app.string.hp_uc_empty')).fontSize(11).fontColor(COLOR_SUB)
            .lineHeight(17).margin({ top: 16 })
        } else {
          Text($r('app.string.hp_uc_profile')).fontSize(12).fontColor(COLOR_SUB).margin({ top: 16 })
          Text($r('app.string.hp_pending_online')).fontSize(10).fontColor(COLOR_MUTED)
            .lineHeight(16).margin({ top: 8 })
          Row() {
            Text($r('app.string.hp_uc_save')).fontSize(13).fontColor('#FFFFFF')
          }
          .width('100%').height(42).justifyContent(FlexAlign.Center)
          .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 16 })
          .onClick(() => { promptAction.showToast({ message: this.textOf($r('app.string.hp_pending_online')) }); })
          Text($r('app.string.hp_uc_submit')).fontSize(12).fontColor(COLOR_PURPLE)
            .width('100%').height(42).textAlign(TextAlign.Center)
            .backgroundColor('#F4F2FF').borderRadius(21).margin({ top: 10 })
            .onClick(() => { promptAction.showToast({ message: this.textOf($r('app.string.hp_pending_online')) }); })
        }
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 6, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  @Builder
  private uuRow(label: ResourceStr, target: string): void {
    Row() {
      Text(label).fontSize(14).fontColor(COLOR_INK).layoutWeight(1)
      Image($r('app.media.hp_chevron_muted')).width(14).height(14)
    }
    .width('100%').height(52).alignItems(VerticalAlign.Center)
    .border({ width: { bottom: 1 }, color: COLOR_BORDER })
    .onClick(() => {
      if (target === 'unifiedCoach') this.page = 'unifiedCoach';
      else this.page = target;
    })
  }

  @Builder
  private unifiedUserView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.hp_uu_dashboard')).fontSize(9).fontWeight(FontWeight.Medium)
            .letterSpacing(1.44).fontColor(COLOR_PURPLE).layoutWeight(1)
        }.width('100%').padding({ top: 14, left: 12, right: 16 }).alignItems(VerticalAlign.Center)
        Text($r('app.string.hp_uu_title')).fontSize(24).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).margin({ top: 4, bottom: 6 })
        this.uuRow($r('app.string.hp_care_edit'), 'profileEdit')
        this.uuRow($r('app.string.health_records'), 'records')
        this.uuRow($r('app.string.hui_2efda4632a73'), 'membership')
        this.uuRow($r('app.string.hp_uc_title'), 'unifiedCoach')
        this.uuRow($r('app.string.hp_coach_reg_title'), 'coachRegistration')
        this.uuRow($r('app.string.hp_clinical_tools_title'), 'clinicalTools')
        this.uuRow($r('app.string.hp_uc_consult'), 'coachConsultations')
        this.uuRow($r('app.string.hp_consent_title'), 'consentPrivacy')
        this.uuRow($r('app.string.hp_care_more'), 'records')
        this.uuRow($r('app.string.hp_servicehub_title'), 'serviceHub')
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 6, bottom: 100 })
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  @Builder
  private membershipView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text('MEMBERSHIP').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.hui_2efda4632a73')).fontSize(20).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadProfile(); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        // ===== 当前套餐 =====
        Column() {
          Text($r('app.string.hp_tk_plan_title')).fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          Text(this.tpl($r('app.string.tpl_membership_status'),
            [`${this.membership.status ?? this.textOf($r('app.string.w_unknown'))}`]))
            .fontSize(11).fontColor(COLOR_SUB).margin({ top: 3 })
          if (this.hasAnyQuotaFeature()) {
            Text(this.membershipSummaryLine()).fontSize(10).fontColor(COLOR_PURPLE_DEEP)
              .margin({ top: 3 })
            Row() {
              Text(this.tpl($r('app.string.hp_tk_plan_line'),
                [`${this.membership.days_left ?? 0}`, `${this.membership.days_left ?? 0}`]))
                .fontSize(9).fontColor(COLOR_MUTED).layoutWeight(1)
            }.width('100%').margin({ top: 4 })
          } else {
            Text($r('app.string.m_no_quota')).fontSize(10).fontColor(COLOR_SUB).margin({ top: 3 })
          }
          Text($r('app.string.hp_tk_entry_link')).fontSize(11).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_PURPLE).margin({ top: 8 })
            .onClick(() => {
              this.tokenReqFeature = 'chat';
              this.tokenReqRequired = 1;
              this.tokenReqVisible = true;
            })
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        // ===== 当前权益（剩余天数/有效期/额度三行/家庭席位）=====
        Column() {
          Row() {
            Text($r('app.string.hp_benefits_title')).fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK).layoutWeight(1)
            if (this.membership.trial === true) {
              Text($r('app.string.hp_benefit_trial')).fontSize(9).fontColor('#FFFFFF')
                .backgroundColor(COLOR_PURPLE).padding({ left: 8, right: 8, top: 2, bottom: 2 })
                .borderRadius(10)
            }
          }.width('100%').alignItems(VerticalAlign.Center)
          Text(membershipValidityText(this.membership.days_left ?? 0,
            this.membership.expires_at ?? '')).fontSize(11).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_PURPLE_DEEP).margin({ top: 8 })
          Row() {
            Text($r('app.string.hp_benefit_seats')).fontSize(11).fontColor(COLOR_SUB).layoutWeight(1)
            Text(membershipSeatsText(this.membership.plan_type ?? '',
              this.membership.quota?.seats ?? 0)).fontSize(11).fontColor(COLOR_INK)
          }.width('100%').margin({ top: 6 })
          Divider().color(COLOR_BORDER).margin({ top: 8, bottom: 6 })
          Text($r('app.string.hp_benefit_quota')).fontSize(10).fontWeight(FontWeight.Medium)
            .fontColor(COLOR_INK)
          if (this.benefitsQuotaRows().length > 0) {
            ForEach(this.benefitsQuotaRows(), (row: QuotaRow) => {
              Text(row.text).fontSize(10).fontColor(COLOR_INK).margin({ top: 5 })
            }, (row: QuotaRow) => `q-${row.key}`)
          } else {
            Text(membershipNoQuotaHint()).fontSize(10).fontColor(COLOR_SUB).margin({ top: 4 })
          }
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        // ===== TOKEN 余额 =====
        Column() {
          Row() {
            Text($r('app.string.hp_tk_balance')).fontSize(15).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK).layoutWeight(1)
            Text(this.tpl($r('app.string.hp_tk_tokens'), [`${this.tokBalance}`]))
              .fontSize(24).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
          }
          .width('100%').alignItems(VerticalAlign.Center)
          .gesture(LongPressGesture().onAction(() => {
            // QA 预览：长按 TOKEN 余额区展示额度耗尽引导弹层（正式触发点为 402/TokenRequired）
            this.tokenReqFeature = 'chat';
            this.tokenReqRequired = 1;
            this.tokenReqVisible = true;
          }))
          Text(this.tokenBalanceSummary()).fontSize(9).fontColor(COLOR_SUB).margin({ top: 2 })
          Text('TOKEN 中心 ›').fontSize(10).fontColor(COLOR_PURPLE).margin({ top: 8 })
            .onClick(() => { this.loadTokenData(); this.page = 'tokenCenter'; })
          Row() {
            Text(this.tpl($r('app.string.hp_tk_total_bought'), [`${this.tokPurchased}`]))
              .fontSize(9).fontColor(COLOR_GREEN).layoutWeight(1)
            Text(this.tpl($r('app.string.hp_tk_total_used'), [`${this.tokUsed}`]))
              .fontSize(9).fontColor(COLOR_MUTED)
          }.width('100%').margin({ top: 6 })
        }
        .alignItems(HorizontalAlign.Start).width('100%')
        .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER }).margin({ top: 12 })
        // ===== 购买 TOKEN（5 档） =====
        this.tokenPacksCard()
        // ===== 流水 / 订单 =====
        this.tokenRecordsCard()
        // ===== 会员套餐 =====
        Text('会员套餐').fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          .margin({ top: 18 })
        // ===== 套餐购买/续费（保留原有） =====
        Row({ space: 8 }) {
          Button($r('app.string.m_personal')).fontSize(12).height(38).layoutWeight(1)
            .backgroundColor(this.membershipPlanType === 'personal' ? COLOR_PURPLE : '#F4F2FF')
            .fontColor(this.membershipPlanType === 'personal' ? '#FFFFFF' : COLOR_PURPLE)
            .onClick(() => { this.membershipPlanType = 'personal'; this.syncMembershipSelection(); })
          Button($r('app.string.m_family')).fontSize(12).height(38).layoutWeight(1)
            .backgroundColor(this.membershipPlanType === 'family' ? COLOR_PURPLE : '#F4F2FF')
            .fontColor(this.membershipPlanType === 'family' ? '#FFFFFF' : COLOR_PURPLE)
            .onClick(() => { this.membershipPlanType = 'family'; this.syncMembershipSelection(); })
        }.width('100%').padding({ left: 16, right: 16 }).margin({ top: 16 })
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.membershipTiers(), (tier: number) => {
              Text(this.tpl($r('app.string.m_price_year'), [`${tier}`])).fontSize(11)
                .fontColor(this.selectedPlanTier() === tier ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(this.selectedPlanTier() === tier ? COLOR_PURPLE : '#F4F2FF')
                .padding({ left: 12, right: 12, top: 8, bottom: 8 }).borderRadius(17)
                .onClick(() => { this.membershipTier = tier; })
            }, (tier: number) => `tier-${tier}`)
          }.padding({ left: 16, right: 16 })
        }
        .scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
        if (this.selectedPlanTier() > 0) {
          Column() {
            Text(this.membershipPlanType === 'family' ?
              this.textOf($r('app.string.m_family')) : this.textOf($r('app.string.m_personal')))
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
            Text(this.membershipPlanType === 'family' ?
              this.tpl($r('app.string.m_price_person'),
                [`${(this.selectedPlanUnitCents() / 100).toFixed(0)}`]) :
              this.tpl($r('app.string.m_price_year'),
                [`${(this.selectedPlanUnitCents() / 100).toFixed(0)}`]))
              .fontSize(24).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE).margin({ top: 4 })
            Text(this.selectedPlanQuotaLine()).fontSize(9).fontColor(COLOR_SUB).margin({ top: 3 })
            if (this.membershipPlanType === 'family') {
              Text(this.selectedPlanFamilyBonusLine()).fontSize(9).fontColor(COLOR_PURPLE)
                .margin({ top: 2 })
            }
            if (this.membershipPlanType === 'family') {
              Text($r('app.string.m_family_hint')).fontSize(9).fontColor(COLOR_SUB)
                .lineHeight(13).margin({ top: 4 })
              Text($r('app.string.m_family_bonus_title')).fontSize(9).fontColor(COLOR_GREEN)
                .lineHeight(13).margin({ top: 2 })
            }
            if (this.selectedPlanFeatureLimit('ai_chat') > 0) {
              Text($r('app.string.m_plan_quota_title')).fontSize(12).fontWeight(FontWeight.Medium)
                .fontColor(COLOR_INK).margin({ top: 10 })
              Row() {
                Text($r('app.string.m_feature_ai')).fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
                Text(this.tpl($r('app.string.m_plan_quota_line'),
                  [`${this.selectedPlanFeatureLimit('ai_chat')}`])).fontSize(10).fontColor(COLOR_INK)
              }.width('100%').margin({ top: 3 })
              Row() {
                Text($r('app.string.m_feature_report')).fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
                Text(this.tpl($r('app.string.m_plan_quota_line'),
                  [`${this.selectedPlanFeatureLimit('report_parse')}`])).fontSize(10).fontColor(COLOR_INK)
              }.width('100%').margin({ top: 2 })
              Row() {
                Text($r('app.string.m_feature_analysis')).fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
                Text(this.tpl($r('app.string.m_plan_quota_line'),
                  [`${this.selectedPlanFeatureLimit('health_analysis')}`])).fontSize(10).fontColor(COLOR_INK)
              }.width('100%').margin({ top: 2 })
              Text($r('app.string.m_quota_note')).fontSize(8).fontColor(COLOR_MUTED)
                .lineHeight(11).margin({ top: 4 })
            }
            Row() {
              Text(this.membershipBusy ? $r('app.string.m_busy') :
                ((this.membership.tier_yuan ?? 0) === this.selectedPlanTier() ?
                  $r('app.string.m_renew') : $r('app.string.m_buy')))
                .fontSize(13).fontColor('#FFFFFF')
            }
            .width('100%').height(42).justifyContent(FlexAlign.Center)
            .backgroundColor(COLOR_PURPLE).borderRadius(21).margin({ top: 8 })
            .enabled(!this.membershipBusy)
            .onClick(() => { this.purchasePlan(this.membershipPlanType); })
          }
          .alignItems(HorizontalAlign.Start).width('100%')
          .padding(16).backgroundColor(COLOR_CARD).borderRadius(24)
          .border({ width: 1, color: COLOR_BORDER })
          .margin({ top: 12 })
        }
        Column({ space: 4 }) {
          Text('说明').fontSize(15).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          Text('会员按年生效，开通后可在此页查看状态、到期时间与家庭席位。开发期开通走模拟流程，不会产生真实扣款。')
            .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20).margin({ top: 12 })
        Text($r('app.string.m_price_only_hint')).fontSize(9).fontColor(COLOR_MUTED)
          .margin({ top: 12 })
        Text($r('app.string.hp_tk_refund')).fontSize(8).fontColor(COLOR_MUTED)
          .lineHeight(12).margin({ top: 8 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 16, right: 16, bottom: 100 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
    .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }

  @Builder
  private tokenCenterView(): void {
    Scroll() {
      Column() {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'membership'; })
          Text('TOKEN 中心').fontSize(20).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadTokenData(); })
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        Row() {
          Text($r('app.string.hp_tk_balance')).fontSize(13).fontColor(COLOR_SUB).layoutWeight(1)
          Text(this.tpl($r('app.string.hp_tk_tokens'), [`${this.tokBalance}`]))
            .fontSize(26).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
        }.width('100%').padding({ left: 20, right: 20, top: 18, bottom: 6 })
        Text(this.tokenBalanceSummary()).fontSize(10).fontColor(COLOR_SUB)
          .width('100%').padding({ left: 20, right: 20, bottom: 10 })
        this.tokenPacksCard()
        this.tokenRecordsCard()
      }.width('100%').padding({ bottom: 40 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG).scrollBar(BarState.Off)
  }

  @Builder
  private coachesView(): void {
    Column({ space: 10 }) {
      Row() {
        Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
          .onClick(() => { this.page = 'me'; })
        Text($r('app.string.coach')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Blank()
        Text($r('app.string.my_consultations')).fontSize(12).fontColor(COLOR_PURPLE)
          .onClick(() => { this.openMyConsultations(); })
      }.width('100%').padding({ top: 14, left: 12, right: 16 })
      AiProgressRow({ running: this.detailLoading, template: this.textOf($r('app.string.an_loading')) })
      if (!this.detailLoading && this.coaches.length === 0) {
        Text($r('app.string.no_coach')).fontSize(12).fontColor(COLOR_SUB).padding(16)
      } else if (this.coaches.length > 0) {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.coaches, (coach: CoachListItem) => {
              Column({ space: 3 }) {
                Text(coach.realName ?? '康养师').fontSize(14).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_INK)
                Text(this.tpl($r('app.string.tpl_coach_meta_short'), [`${coach.city ?? ''}`, `${coach.yearsExperience ?? 0}`])).fontSize(10)
                  .fontColor(COLOR_SUB)
                Text(coach.introduction ?? '').fontSize(11).fontColor(COLOR_INK).maxLines(2)
                Text(this.tpl($r('app.string.tpl_coach_online_rating'), [`${coach.isOnline ? this.textOf($r('app.string.w_online')) : this.textOf($r('app.string.w_offline'))}`, `${coach.rating ?? '--'}`]))
                  .fontSize(10).fontColor(COLOR_PURPLE)
              }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
              .backgroundColor(COLOR_CARD).borderRadius(16)
              .onClick(() => {
                if (coach.accountId) {
                  this.openCoachDetail(coach.accountId);
                }
              })
            }, (coach: CoachListItem, index: number) => coach.accountId ?? `${index}`)
          }.padding({ left: 16, right: 16, bottom: 80 })
        }.layoutWeight(1)
      }
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  private shareCardDateLabel(): string {
    return this.todayDateString();
  }

  private shareCardSummaryLines(): string[] {
    const lines: string[] = [];
    const report = this.dailyReport;
    if ((report.meals?.breakfast ?? '').length > 0 || (report.meals?.lunch ?? '').length > 0 ||
      (report.meals?.dinner ?? '').length > 0) {
      const meals: string[] = [];
      if ((report.meals?.breakfast ?? '').length > 0) meals.push(`早餐 ${report.meals?.breakfast}`);
      if ((report.meals?.lunch ?? '').length > 0) meals.push(`午餐 ${report.meals?.lunch}`);
      if ((report.meals?.dinner ?? '').length > 0) meals.push(`晚餐 ${report.meals?.dinner}`);
      lines.push(meals.join(' · '));
    }
    const activityNames: string[] = [];
    for (const activity of report.activities ?? []) {
      const activityName = (activity.name ?? '').trim();
      if (activityName.length > 0) activityNames.push(activityName);
    }
    if (activityNames.length > 0) {
      lines.push(activityNames.join(' / '));
    }
    if (!this.shareMaskMetrics) {
      const metrics = this.archive.metrics;
      if ((metrics?.sleep_hours ?? 0) > 0) lines.push(`睡眠 ${metrics?.sleep_hours} 小时`);
      if ((metrics?.steps ?? 0) > 0) lines.push(`步数 ${Math.round(metrics?.steps ?? 0)}`);
      if ((this.archive.score ?? 0) > 0) {
        lines.push(`健康评分 ${this.archive.score}（${this.archive.score_label ?? ''}）`);
      }
    }
    return lines;
  }

  private shareCardText(): string {
    const lines: string[] = [];
    lines.push(`${this.textOf($r('app.string.sc_brand_note'))} · ${this.shareCardDateLabel()}`);
    const name = this.shareMaskName ? this.textOf($r('app.string.hp_default_name')) : this.accountName;
    lines.push(name);
    for (const line of this.shareCardSummaryLines()) lines.push(line);
    if ((this.archive.summary ?? '').length > 0) lines.push(this.archive.summary ?? '');
    const code = this.referral.code ?? '';
    if (code.length > 0) lines.push(`${this.textOf($r('app.string.f_share_text'))} ${code}`);
    const url = this.referral.share_url ?? '';
    if (url.length > 0) lines.push(url);
    lines.push(this.textOf($r('app.string.sc_disclaimer')));
    return lines.join('\n');
  }

  private async shareCardShare(): Promise<void> {
    if (this.shareBusy) return;
    this.shareBusy = true;
    try {
      const record: systemShare.SharedRecord = {
        utd: 'general.plain-text',
        title: this.textOf($r('app.string.sc_title')),
        content: this.shareCardText(),
        description: this.referral.share_url ?? ''
      };
      const data = new systemShare.SharedData(record);
      const controller = new systemShare.ShareController(data);
      await controller.show(this.context(), {});
    } catch (e) {
      promptAction.showToast({ message: $r('app.string.sc_share_fail') });
    } finally {
      this.shareBusy = false;
    }
  }

  private async shareCardSave(): Promise<void> {
    if (this.shareSaving) return;
    this.shareSaving = true;
    try {
      const pixelMap = await componentSnapshot.get('shareCardRoot');
      const packer = image.createImagePacker();
      const buffer = await packer.packing(pixelMap, { format: 'image/png', quality: 100 });
      const path = `${this.context().filesDir}/share_card_${Date.now()}.png`;
      const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
      fileIo.writeSync(file.fd, buffer);
      fileIo.closeSync(file);
      promptAction.showToast({ message: $r('app.string.sc_saved') });
    } catch (e) {
      promptAction.showToast({ message: $r('app.string.sc_save_fail') });
    } finally {
      this.shareSaving = false;
    }
  }

  @Builder
  private shareCardView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text(this.textOf($r('app.string.sc_title'))).fontSize(20).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK)
        }.width('100%').padding({ top: 14, left: 12, right: 16 })
        Row({ space: 8 }) {
          Text(this.textOf($r('app.string.sc_daily'))).fontSize(12).height(34).layoutWeight(1)
            .textAlign(TextAlign.Center)
            .fontColor(this.shareTab === 'daily' ? '#FFFFFF' : COLOR_PURPLE)
            .backgroundColor(this.shareTab === 'daily' ? COLOR_PURPLE : '#F4F2FF').borderRadius(17)
            .onClick(() => { this.shareTab = 'daily'; })
          Text(this.textOf($r('app.string.sc_weekly'))).fontSize(12).height(34).layoutWeight(1)
            .textAlign(TextAlign.Center)
            .fontColor(this.shareTab === 'weekly' ? '#FFFFFF' : COLOR_PURPLE)
            .backgroundColor(this.shareTab === 'weekly' ? COLOR_PURPLE : '#F4F2FF').borderRadius(17)
            .onClick(() => { this.shareTab = 'weekly'; })
        }.width('100%').padding({ left: 16, right: 16 })
        Column({ space: 6 }) {
          Text(this.textOf($r('app.string.sc_brand_note'))).fontSize(10).fontColor(COLOR_PURPLE)
          Text(this.shareTab === 'daily' ? this.textOf($r('app.string.sc_today_title'))
            : this.textOf($r('app.string.sc_week_title'))).fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK)
          Text(this.shareCardDateLabel()).fontSize(9).fontColor(COLOR_MUTED)
          if ((this.shareMaskName ? '' : this.accountName).length > 0) {
            Text(this.accountName).fontSize(12).fontColor(COLOR_SUB)
          }
          ForEach(this.shareCardSummaryLines(), (line: string) => {
            Text(line).fontSize(12).fontColor(COLOR_INK).width('100%')
          }, (line: string, index: number) => `sc-line-${index}`)
          if ((this.archive.summary ?? '').length > 0) {
            Text(this.archive.summary ?? '').fontSize(11).fontColor(COLOR_INK).maxLines(4)
          }
          if ((this.referral.code ?? '').length > 0 && !this.shareMaskName) {
            Text(this.tpl($r('app.string.sc_invite'), [`${this.referral.code}`]))
              .fontSize(11).fontColor(COLOR_PURPLE)
          }
          Text(this.textOf($r('app.string.sc_disclaimer'))).fontSize(8).fontColor(COLOR_MUTED)
        }
        .id('shareCardRoot')
        .alignItems(HorizontalAlign.Start).padding(18).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        .padding({ left: 16, right: 16 })
        Row({ space: 8 }) {
          Text(this.textOf($r('app.string.sc_privacy_name'))).fontSize(11)
            .fontColor(this.shareMaskName ? COLOR_PURPLE : COLOR_SUB)
            .backgroundColor(this.shareMaskName ? '#F0EDFF' : '#FFFFFF').borderRadius(14)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .onClick(() => { this.shareMaskName = !this.shareMaskName; })
          Text(this.textOf($r('app.string.sc_privacy_metrics'))).fontSize(11)
            .fontColor(this.shareMaskMetrics ? COLOR_PURPLE : COLOR_SUB)
            .backgroundColor(this.shareMaskMetrics ? '#F0EDFF' : '#FFFFFF').borderRadius(14)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .onClick(() => { this.shareMaskMetrics = !this.shareMaskMetrics; })
        }.width('100%').padding({ left: 16, right: 16 })
        Row({ space: 10 }) {
          Button(this.textOf($r('app.string.sc_save_action'))).height(42).layoutWeight(1)
            .fontSize(13).backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .enabled(!this.shareSaving)
            .onClick(() => { this.shareCardSave(); })
          Button(this.textOf($r('app.string.sc_share_action'))).height(42).layoutWeight(1)
            .fontSize(13).backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.shareCardShare(); })
        }.width('100%').padding({ left: 16, right: 16 })
      }.padding({ bottom: 90 })
    }.height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private elderLocationView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text('老人外出定位').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            .layoutWeight(1)
          if (this.elderLocLoading) {
            Text('加载中…').fontSize(10).fontColor(COLOR_SUB)
          }
        }.width('100%').padding({ top: 14 })
        Text('仅达到设置年龄门槛的成员可用。开启后按设置间隔检查一次；离开家庭位置并移动时记录位置，并通知家庭其他成员。')
          .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        if (this.elderLocMembers.length === 0 && !this.elderLocLoading) {
          Text(this.elderLocStatus.length > 0 ? this.elderLocStatus : '还没有可设置的家庭成员')
            .fontSize(11).fontColor(COLOR_SUB)
        } else {
          Text('选择老人').fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.elderLocMembers, (member: FamilyMemberInfo, index: number) => {
              Text(`${member.name ?? '成员'}${this.elderLocationAge(member) > 0
                ? ` · ${this.elderLocationAge(member)}岁` : ' · 年龄未填'}`)
                .fontSize(10).height(30).padding({ left: 10, right: 10 })
                .borderRadius(15)
                .fontColor(index === this.elderLocMemberIndex ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(index === this.elderLocMemberIndex ? COLOR_PURPLE : '#F4F2FF')
                .margin({ right: 6, bottom: 6 })
                .onClick(() => { this.loadElderLocationSetting(index); })
            }, (member: FamilyMemberInfo, index: number) => member.id ?? `${index}`)
          }.width('100%')
        }
        Column({ space: 10 }) {
          Row() {
            Text('记录并提醒家人').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.elderLocEnabled })
              .selectedColor(COLOR_PURPLE)
              .onChange((checked: boolean) => { this.elderLocEnabled = checked; })
          }.width('100%')
          Text('家庭位置（开启前必须设置）').fontSize(10).fontColor(COLOR_SUB)
          TextInput({ placeholder: '家庭地址/小区名称', text: this.elderLocAddress })
            .height(42).fontSize(11)
            .onChange((value: string) => { this.elderLocAddress = value; })
          Button('使用当前位置作为家庭位置').height(38).width('100%').fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.useElderCurrentLocation(); })
          if (this.elderLocHomeLat !== 0 || this.elderLocHomeLng !== 0) {
            Text(`家庭坐标：${this.elderLocHomeLat.toFixed(5)}, ${this.elderLocHomeLng.toFixed(5)}`)
              .fontSize(9).fontColor(COLOR_MUTED)
          }
          Text('提醒半径（米）').fontSize(10).fontColor(COLOR_SUB)
          TextInput({ placeholder: '300', text: this.elderLocRadius })
            .height(42).fontSize(11)
            .onChange((value: string) => { this.elderLocRadius = value; })
          Text('年龄门槛（岁）').fontSize(10).fontColor(COLOR_SUB)
          TextInput({ placeholder: '65', text: this.elderLocMinAge })
            .height(42).fontSize(11)
            .onChange((value: string) => { this.elderLocMinAge = value; })
          Text('记录间隔（分钟，10–120）').fontSize(10).fontColor(COLOR_SUB)
          TextInput({ placeholder: '30', text: this.elderLocInterval })
            .height(42).fontSize(11)
            .onChange((value: string) => { this.elderLocInterval = value; })
          Text('默认 300 米；按设置间隔最多记录一条。')
            .fontSize(9).fontColor(COLOR_MUTED)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Button(this.elderLocBusy ? '保存中…' : '保存设置').height(44).width('100%').fontSize(13)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .enabled(!this.elderLocBusy && this.elderLocMembers.length > 0)
          .onClick(() => { this.saveElderLocation(); })
        if (this.elderLocStatus.length > 0) {
          Text(this.elderLocStatus).fontSize(10).fontColor(COLOR_SUB).lineHeight(15)
        }
        Text('关闭后停止本机记录，不再提醒家人；历史记录仍保留。位置仅用于家庭看护，不用于其他用途。')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
      }.width('100%').padding({ left: 16, right: 16, bottom: 100 })
    }.width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private voiceRobotView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { CloudVoice.stop(); this.page = 'me'; })
          Text('语音机器人').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            .layoutWeight(1)
          if (this.voiceRobotLoading) {
            Text('加载中…').fontSize(10).fontColor(COLOR_SUB)
          } else {
            Text('刷新').fontSize(11).fontColor(COLOR_PURPLE)
              .onClick(() => { this.loadVoiceRobot(); })
          }
        }.width('100%').padding({ top: 14 })
        Text('整个账号只使用一个云端音色；选择后立即同步到账号，所有语音播报共用。')
          .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        if ((this.voiceRobot.voice_name ?? '').length > 0) {
          Column({ space: 4 }) {
            Text(`当前音色：${this.voiceRobot.voice_name ?? ''}`)
              .fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE_DEEP)
            Text(`${this.voiceRobot.voice_gender ?? ''} · ${this.voiceRobot.voice_age ?? ''} · 腾讯云`)
              .fontSize(9).fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
          .backgroundColor('#F4F2FF').borderRadius(16)
        }
        ForEach((this.voiceRobot.presets ?? []) as VoicePreset[], (item: VoicePreset) => {
          Row() {
            Column({ space: 3 }) {
              Text(item.name).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              Text(`${item.gender ?? ''} · ${item.age ?? ''} · ${item.tone ?? ''}`)
                .fontSize(9).fontColor(COLOR_SUB)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            if (item.id === this.voiceRobot.voice_id) {
              Text('当前').fontSize(9).fontColor('#FFFFFF')
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .backgroundColor(COLOR_PURPLE).borderRadius(10)
            }
          }.width('100%').padding(14)
          .backgroundColor(item.id === this.voiceRobot.voice_id ? '#F1EEFF' : COLOR_CARD)
          .borderRadius(16)
          .onClick(() => { this.chooseVoicePreset(item.id); })
        }, (item: VoicePreset) => item.id)
        Row({ space: 10 }) {
          Button(this.voicePreviewing ? '试听中…' : '试听当前音色').height(42).layoutWeight(1)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.voicePreviewing)
            .onClick(() => { this.previewCurrentVoice(); })
          Button('停止').height(42).layoutWeight(1)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { CloudVoice.stop(); })
        }.width('100%')
        Button(this.voiceSampleBusy ? '上传中…' : '上传声音样本（≥5 秒）').height(38).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .enabled(!this.voiceSampleBusy)
          .onClick(() => { this.pickVoiceSample(); })
        if (this.voiceSampleNote.length > 0) {
          Text(this.voiceSampleNote).fontSize(9).fontColor(COLOR_SUB).lineHeight(14)
        }
        Column({ space: 8 }) {
          Text('离线语音包（常用语）').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text('下载常用问候、测压/测血氧提醒、久坐提醒、急症提示；断网时优先播放缓存，未命中再回退系统离线音色。')
            .fontSize(9).fontColor(COLOR_SUB).lineHeight(14)
          if (this.voicePackTotal > 0) {
            Progress({ value: this.voicePackDone, total: this.voicePackTotal, type: ProgressType.Linear })
              .color(COLOR_PURPLE).backgroundColor('#EEECFF').height(6).width('100%')
            Text(`${this.voicePackDone}/${this.voicePackTotal}`).fontSize(9).fontColor(COLOR_SUB)
          }
          Row({ space: 10 }) {
            Button(this.voicePackBusy ? '下载中…' : '下载离线包').height(38).layoutWeight(1).fontSize(11)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .enabled(!this.voicePackBusy)
              .onClick(() => { this.downloadVoicePack(); })
            Button(this.voiceOffline ? '离线优先：开' : '离线优先：关').height(38).layoutWeight(1).fontSize(11)
              .backgroundColor(this.voiceOffline ? COLOR_GREEN : '#F4F2FF')
              .fontColor(this.voiceOffline ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.toggleVoiceOffline(); })
          }.width('100%')
          if (this.voicePackDone > 0) {
            Button('试听离线常用语').height(34).width('100%').fontSize(10)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.previewOfflinePack(); })
          }
          if (this.voicePackMessage.length > 0) {
            Text(this.voicePackMessage).fontSize(9).fontColor(COLOR_SUB)
          }
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Text(this.voiceRobot.voice_clone_note ?? '')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
        Text('云端音色不可用时会自动回退系统 TTS；离线包是常用语缓存，不是整段任意文本的离线合成模型。')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
      }.width('100%').padding({ left: 16, right: 16, bottom: 100 })
    }.width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private wakePhraseView(): void {
    Scroll() {
      Column() {
        Text('VOICE · WAKE WORD').fontSize(9).fontWeight(FontWeight.Medium)
          .letterSpacing(1.44).fontColor(COLOR_PURPLE)
        Text('定义唤醒词').fontSize(24).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).margin({ top: 6 })
        Text('每个账号可单独设置；默认“你好小安” / “本轮结束”。').fontSize(11)
          .fontColor(COLOR_SUB).lineHeight(17).margin({ top: 8 })
        Text('自定义唤醒词').fontSize(13).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).margin({ top: 22 })
        TextInput({ placeholder: '你好小安', text: this.wakePhraseValue })
          .height(50).fontSize(15).fontColor(COLOR_INK)
          .backgroundColor(COLOR_CARD).borderRadius(14)
          .border({ width: 1, color: COLOR_BORDER }).padding({ left: 14, right: 14 })
          .onChange((v: string) => { this.wakePhraseValue = v; }).margin({ top: 8 })
        Text('自定义结束语').fontSize(13).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).margin({ top: 18 })
        TextInput({ placeholder: '本轮结束', text: this.wakeEndValue })
          .height(50).fontSize(15).fontColor(COLOR_INK)
          .backgroundColor(COLOR_CARD).borderRadius(14)
          .border({ width: 1, color: COLOR_BORDER }).padding({ left: 14, right: 14 })
          .onChange((v: string) => { this.wakeEndValue = v; }).margin({ top: 8 })
        Row() {
          Column() {
            Text('后台语音唤醒').fontSize(13).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
            Text('锁屏/后台也能唤醒；实时语音期间自动让出麦克风').fontSize(9)
              .fontColor(COLOR_SUB).margin({ top: 3 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.wakeEnabled })
            .selectedColor(COLOR_PURPLE)
            .onChange((isOn: boolean) => { this.setWakeEnabled(isOn); })
        }.width('100%').margin({ top: 18 }).alignItems(VerticalAlign.Center)
        Row() {
          Button('恢复默认')
            .fontSize(13).fontColor(COLOR_PURPLE)
            .backgroundColor('#F0EDFF').borderRadius(20)
            .layoutWeight(1).height(44)
            .onClick(() => { this.wakePhraseValue = '你好小安'; this.wakeEndValue = '本轮结束'; })
          Button('保存唤醒词')
            .fontSize(13).fontColor('#FFFFFF')
            .backgroundColor(COLOR_PURPLE).borderRadius(20)
            .layoutWeight(1).height(44).margin({ left: 12 })
            .onClick(() => { this.saveWakePhrases(); })
        }.width('100%').margin({ top: 24 })
        Text('保存后立即用于本机唤醒；客服端/其他设备按账号同步。').fontSize(9)
          .fontColor(COLOR_MUTED).margin({ top: 14 })
      }
      .width('100%').alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20, top: 22, bottom: 40 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG).scrollBar(BarState.Off)
  }

  @Builder
  private meSectionTitle(title: string): void {
    Text(title).fontSize(9).fontWeight(FontWeight.Medium)
      .letterSpacing(1.08).fontColor(COLOR_MUTED).margin({ top: 18, bottom: 6 })
  }

  @Builder
  private meRow(icon: Resource, title: string, subtitle: string, target: string, trailing: string = ''): void {
    Row() {
      Image(icon).width(18).height(18)
      Column() {
        Text(title).fontSize(12).fontColor(COLOR_INK)
        if (subtitle.length > 0) {
          Text(subtitle).fontSize(9).fontColor(COLOR_SUB).margin({ top: 2 })
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
      if (trailing.length > 0) {
        Text(trailing).fontSize(9).fontColor(COLOR_MUTED).margin({ right: 6 }).maxLines(1)
      }
      Image($r('app.media.hp_chevron_muted')).width(14).height(14)
    }
    .width('100%').height(52).alignItems(VerticalAlign.Center)
    .onClick(() => { this.handleMeTarget(target); })
  }

  private handleMeTarget(target: string): void {
    const title = this.meTitleForTarget(target);
    if (title.length > 0) {
      const next: string[] = [title];
      for (let i = 0; i < this.meRecent.length && next.length < 5; i++) {
        if (this.meRecent[i] !== title) next.push(this.meRecent[i]);
      }
      this.meRecent = next;
    }
    switch (target) {
      case 'meSearch': this.page = 'meSearch'; break;
      case 'membership': this.page = 'membership'; break;
      case 'archive': this.openHealthArchive(); break;
      case 'disease': this.openDiseaseStrategy(); break;
      case 'followup': this.openFollowUpPlan(); break;
      case 'records': this.page = 'records'; break;
      case 'morning': this.page = 'morningSettings'; break;
      case 'wake': this.loadWakePhrases(); this.page = 'wakePhrase'; break;
      case 'voiceRobot': this.openVoiceRobot(); break;
      case 'devices': this.loadDevices(); this.page = 'devices'; break;
      case 'ring': this.openDevices(); break;
      case 'referral': this.openReferral(); break;
      case 'safety': this.showSafetyBoundary(); break;
      case 'consent': this.page = 'consentPrivacy'; this.consentRefreshStatus(); break;
      case 'elderLocation': this.openElderLocation(); break;
      case 'language': this.page = 'settings'; break;
      case 'elderMode':
        this.setElderMode(!this.elderlyMode);
        promptAction.showToast({ message: this.elderlyMode ? '已开启长辈模式' : '已关闭长辈模式' });
        break;
      case 'about': this.page = 'about'; break;
      case 'logout': this.logout(); break;
      case 'serviceHub': this.page = 'serviceHub'; break;
      default: break;
    }
  }

  private filteredMeSearchEntries(): Array<Array<string>> {
    const key = this.meQuery.trim().toLowerCase();
    if (key.length === 0) return this.meSearchEntries;
    return this.meSearchEntries.filter((item: string[]) =>
      this.meEntryTitle(item[1]).toLowerCase().indexOf(key) >= 0
        || item[0].toLowerCase().indexOf(key) >= 0);
  }

  private meTitleForTarget(target: string): string {
    for (let i = 0; i < this.meSearchEntries.length; i++) {
      if (this.meSearchEntries[i][1] === target) return this.meEntryTitle(target);
    }
    return '';
  }

  private meTargetForTitle(title: string): string {
    for (let i = 0; i < this.meSearchEntries.length; i++) {
      if (this.meSearchEntries[i][0] === title || this.meEntryTitle(this.meSearchEntries[i][1]) === title) {
        return this.meSearchEntries[i][1];
      }
    }
    return '';
  }

  private meEntryTitle(target: string): string {
    switch (target) {
      case 'membership': return this.textOf($r('app.string.hp_membership'));
      case 'referral': return this.textOf($r('app.string.hp_referral_title'));
      case 'archive': return this.textOf($r('app.string.hp_archive_entry'));
      case 'records': return this.textOf($r('app.string.ia_records_center'));
      case 'disease': return this.textOf($r('app.string.ia_entry_disease'));
      case 'followup': return this.textOf($r('app.string.ia_entry_followup'));
      case 'morning': return this.textOf($r('app.string.hp_morning_entry'));
      case 'wake': return this.textOf($r('app.string.ia_wake_word'));
      case 'voiceRobot': return this.textOf($r('app.string.ia_voice_robot'));
      case 'devices': return this.textOf($r('app.string.ia_devices'));
      case 'ring': return this.textOf($r('app.string.hp_wearable_title'));
      case 'elderLocation': return this.textOf($r('app.string.ia_elder_location'));
      case 'safety': return this.textOf($r('app.string.ia_safety_boundary'));
      case 'consent': return this.textOf($r('app.string.hp_consent'));
      case 'language': return this.textOf($r('app.string.hp_language'));
      case 'elderMode': return this.textOf($r('app.string.ia_elder_mode'));
      case 'about': return this.textOf($r('app.string.hp_about'));
      case 'services': return this.textOf($r('app.string.hp_services'));
      case 'logout': return this.textOf($r('app.string.hp_logout'));
      default: return target;
    }
  }

  @Builder
  private meSearchView(): void {
    Scroll() {
      Column({ space: 10 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.ia_search')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Blank()
        }.width('100%').height(48).alignItems(VerticalAlign.Center)
        TextInput({ placeholder: $r('app.string.ia_search_hint'), text: this.meQuery })
          .width('100%').height(44).fontSize(14)
          .backgroundColor(COLOR_CARD).borderRadius(22)
          .border({ width: 1, color: COLOR_BORDER })
          .onChange((value: string) => { this.meQuery = value; })
        if (this.meQuery.trim().length === 0 && this.meRecent.length > 0) {
          Column() {
            Text($r('app.string.ia_recent')).fontSize(11).fontColor(COLOR_MUTED)
              .width('100%').padding({ left: 16, top: 10, bottom: 4 })
            ForEach(this.meRecent, (title: string, index: number) => {
              Row() {
                Text(title).fontSize(13).fontColor(COLOR_INK).layoutWeight(1)
                Image($r('app.media.hp_chevron_muted')).width(14).height(14)
              }
              .width('100%').height(46).padding({ left: 16, right: 16 })
              .onClick(() => {
                const target = this.meTargetForTitle(title);
                if (target.length > 0) { this.page = 'me'; this.handleMeTarget(target); }
              })
              if (index < this.meRecent.length - 1) {
                Divider().color(COLOR_BORDER).margin({ left: 16, right: 16 })
              }
            }, (title: string) => title)
          }
          .width('100%').backgroundColor(COLOR_CARD).borderRadius(24)
          .border({ width: 1, color: COLOR_BORDER })
        }
        if (this.filteredMeSearchEntries().length === 0) {
          Text($r('app.string.ia_no_result')).fontSize(12).fontColor(COLOR_MUTED)
            .width('100%').textAlign(TextAlign.Center).margin({ top: 20 })
        } else {
          Column() {
            ForEach(this.filteredMeSearchEntries(), (item: string[], index: number) => {
              Row() {
                Text(this.meEntryTitle(item[1])).fontSize(13).fontColor(COLOR_INK)
                  .layoutWeight(1)
                Image($r('app.media.hp_chevron_muted')).width(14).height(14)
              }
              .width('100%').height(48).alignItems(VerticalAlign.Center)
              .onClick(() => { this.page = 'me'; this.handleMeTarget(item[1]); })
              if (index < this.filteredMeSearchEntries().length - 1) {
                Divider().color(COLOR_BORDER)
              }
            }, (item: string[]) => item[1])
          }
          .width('100%').padding({ left: 16, right: 16 })
          .backgroundColor(COLOR_CARD).borderRadius(24)
          .border({ width: 1, color: COLOR_BORDER })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 22, bottom: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private meView(): void {
    Scroll() {
      Column() {
        Text('MY CARE SPACE').fontSize(9).fontWeight(FontWeight.Medium)
          .letterSpacing(1.44).fontColor(COLOR_PURPLE)
        Text($r('app.string.hp_me_title')).fontSize(24).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).margin({ top: 4 })
        Row({ space: 8 }) {
          Image($r('app.media.hp_sparkle_purple')).width(16).height(16)
          Text($r('app.string.ia_search')).fontSize(12).fontColor(COLOR_SUB)
            .layoutWeight(1)
          Text($r('app.string.ia_search_sub')).fontSize(9).fontColor(COLOR_MUTED)
        }
        .width('100%').height(40).padding({ left: 14, right: 14 }).margin({ top: 12 })
        .backgroundColor(COLOR_CARD).borderRadius(20)
        .border({ width: 1, color: COLOR_BORDER })
        .onClick(() => { this.page = 'meSearch'; })
        // ===== 账号 hero 卡 =====
        Stack({ alignContent: Alignment.TopStart }) {
          Column()
            .width(150).height(150).borderRadius(75).backgroundColor(COLOR_MINT).opacity(0.4)
            .position({ right: -34, top: -50 })
          Row() {
            Text(this.accountName.length > 0 ? this.accountName.substring(0, 1) : '灵')
              .fontSize(24).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE_DEEP)
              .width(62).height(62).borderRadius(31).textAlign(TextAlign.Center)
              .linearGradient({ angle: 0, colors: [['#DCD5FF', 0.0], ['#C9C0FF', 1.0]] })
            Column() {
              Text(this.accountName.length > 0 ? this.accountName
                : this.textOf($r('app.string.hp_default_name')))
                .fontSize(18).fontWeight(FontWeight.Medium).fontColor(COLOR_INK)
              Text(this.phone.length > 0
                ? (this.phone.indexOf('@') >= 0 ? this.phone : `手机号 ${this.phone}`)
                : this.textOf($r('app.string.hp_phone_unbound')))
                .fontSize(10).fontColor(COLOR_SUB).margin({ top: 3 })
              Text($r('app.string.hp_tag_trial')).fontSize(9).fontColor(COLOR_PURPLE_DEEP)
                .backgroundColor('#F0EDFF').borderRadius(10)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 }).margin({ top: 8 })
            }
            .alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 14 })
            Stack() {
              Image($r('app.media.hp_edit_ink')).width(18).height(18)
            }
            .width(34).height(34).borderRadius(17).backgroundColor(COLOR_CARD)
            .onClick(() => { this.page = 'profileEdit'; })
          }
          .width('100%').padding(20).alignItems(VerticalAlign.Center)
        }
        .width('100%').borderRadius(30).clip(true).margin({ top: 18 })
        .linearGradient({ angle: 90, colors: [['#E9E3FF', 0.0], ['#F1EEFF', 0.5], ['#EAF8F4', 1.0]] })
        // ===== 我的家庭入口 =====
        Row() {
          Stack() {
            Image($r('app.media.hp_family_purple')).width(19).height(19)
          }
          .width(40).height(40).borderRadius(20).backgroundColor(COLOR_LAVENDER)
          Column() {
            Text($r('app.string.hp_family_title')).fontSize(13).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_INK)
            Text($r('app.string.hp_family_sub'))
              .fontSize(10).fontColor(COLOR_SUB).margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
          Image($r('app.media.hp_chevron_muted')).width(14).height(14)
        }
        .width('100%').padding(16).alignItems(VerticalAlign.Center)
        .backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER })
        .margin({ top: 14 })
        .onClick(() => { this.openFamilyRecords(); })
        this.meSectionTitle(this.textOf($r('app.string.ia_group_account')))
        Column() {
          this.meRow($r('app.media.hp_heart_purple'), this.textOf($r('app.string.hp_membership')),
            this.hasAnyQuotaFeature() ? this.membershipSummaryLine() : this.textOf($r('app.string.hp_membership_sub')),
            'membership')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_sparkle_orange'), this.textOf($r('app.string.hp_referral_title')),
            this.textOf($r('app.string.hp_referral_sub')), 'referral')
        }
        .width('100%').padding({ left: 16, right: 16 })
        .backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER })

        this.meSectionTitle(this.textOf($r('app.string.ia_group_health')))
        Column() {
          this.meRow($r('app.media.hp_folder_purple'), this.textOf($r('app.string.arc_entry')),
            '概览 / 趋势 / 记录', 'archive')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_folder_green'), this.textOf($r('app.string.ia_records_center')),
            '报告 / 文档 / 时间线', 'records')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_heart_purple'), '我的慢病策略',
            '指标 / 复查 / 红旗', 'disease')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_bell_ink'), '复检计划',
            '复查建议与时间', 'followup')
        }
        .width('100%').padding({ left: 16, right: 16 })
        .backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER })

        this.meSectionTitle(this.textOf($r('app.string.ia_group_voice')))
        Column() {
          this.meRow($r('app.media.hp_sparkle_purple'), this.textOf($r('app.string.hp_morning_entry')),
            '', 'morning', this.morningVoiceEnabled ? this.textOf($r('app.string.hp_morning_voice_on'))
              : this.textOf($r('app.string.hp_morning_voice_off')))
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_sparkle_purple'), this.textOf($r('app.string.ia_wake_word')),
            '自定义唤醒词和结束语', 'wake')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_sparkle_purple'), this.textOf($r('app.string.ia_voice_robot')),
            '音色 / 试听 / 离线包', 'voiceRobot', this.voiceRobot.voice_name ?? '')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_watch_purple'), this.textOf($r('app.string.ia_devices')),
            '配对 / 能力 / 同步', 'devices', this.devices.length > 0 ? `${this.devices.length} 台` : '查看')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_watch_purple'), this.textOf($r('app.string.hp_wearable_title')),
            '连接 / 电量 / 同步', 'ring', this.hpWearableStatus())
        }
        .width('100%').padding({ left: 16, right: 16 })
        .backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER })

        this.meSectionTitle(this.textOf($r('app.string.ia_group_family')))
        Column() {
          this.meRow($r('app.media.hp_shield_purple'), this.textOf($r('app.string.ia_elder_location')),
            '设置 / 记录 / 提醒', 'elderLocation')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_shield_purple'), this.textOf($r('app.string.ia_safety_boundary')),
            '能力边界', 'safety')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_shield_purple'), this.textOf($r('app.string.hp_consent')),
            '健康咨询授权', 'consent')
        }
        .width('100%').padding({ left: 16, right: 16 })
        .backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER })

        this.meSectionTitle(this.textOf($r('app.string.ia_group_settings')))
        Column() {
          this.meRow($r('app.media.hp_settings_purple'), this.textOf($r('app.string.hp_language')),
            '', 'language', this.languageLabels[Math.max(0, this.languageCodes.indexOf(this.language))])
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_sparkle_purple'), this.textOf($r('app.string.ia_elder_mode')),
            '', 'elderMode', this.elderlyMode ? '已开启' : '关闭')
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_sparkle_orange'), this.textOf($r('app.string.hp_about')),
            '', 'about', `v${this.appVersionName}`)
          Divider().color(COLOR_BORDER)
          this.meRow($r('app.media.hp_sparkle_purple'), this.textOf($r('app.string.hp_services')),
            '工具与入口', 'serviceHub')
          Divider().color(COLOR_BORDER)
          Row() {
            Image($r('app.media.hp_logout_red')).width(18).height(18)
            Text(this.textOf($r('app.string.hp_logout'))).fontSize(12).fontColor(COLOR_RED)
              .layoutWeight(1).margin({ left: 12 })
          }
          .width('100%').height(52).alignItems(VerticalAlign.Center)
          .onClick(() => { this.logout(); })
        }
        .width('100%').padding({ left: 16, right: 16 })
        .backgroundColor(COLOR_CARD).borderRadius(24)
        .border({ width: 1, color: COLOR_BORDER })

        Text($r('app.string.hp_footer_profile')).fontSize(9).fontColor(COLOR_MUTED)
          .width('100%').textAlign(TextAlign.Center).lineHeight(13)
          .margin({ top: 24 })
      }
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 22, bottom: 110 })
    }
    .width('100%').height('100%')
    .backgroundColor(COLOR_BG).scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
  }


  @Builder
  private updatePromptSheet(): void {
    Column() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          Text('NEW').fontSize(10).fontColor('#FFFFFF').backgroundColor(COLOR_HERMES)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
          Text(this.tpl($r('app.string.upd_found_title'), [`${this.updateLatestVersion}`]))
            .fontSize(17).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
        }.width('100%').alignItems(VerticalAlign.Center)
        Text(this.tpl($r('app.string.upd_current'), [`${this.appVersionName}`]))
          .fontSize(11).fontColor(COLOR_SUB).width('100%')
        Text($r('app.string.upd_found_body')).fontSize(11).fontColor(COLOR_INK).width('100%').lineHeight(18)
        Button($r('app.string.upd_view_help')).width('100%').height(44).fontSize(13)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.openInstallHelp(); })
        Button($r('app.string.upd_later')).width('100%').height(40).fontSize(12)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.updatePromptVisible = false; })
      }
      .alignItems(HorizontalAlign.Start)
      .padding(20).width('88%').backgroundColor(COLOR_CARD).borderRadius(20)
    }
    .width('100%').height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#66000000')
  }

  @Builder
  private installHelpView(): void {
    Scroll() {
      Column({ space: 14 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Text($r('app.string.ih_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        }.width('100%').padding({ top: 14 })
        Text($r('app.string.ih_intro')).fontSize(11).fontColor(COLOR_SUB).lineHeight(18)
        Column({ space: 8 }) {
          Text(this.tpl($r('app.string.upd_current'), [`${this.appVersionName}`]))
            .fontSize(12).fontColor(COLOR_INK)
          AiProgressRow({ running: this.updateCheckLoading, template: this.textOf($r('app.string.an_loading')) })
          Button($r('app.string.upd_check')).width('100%').height(40).fontSize(12)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.checkAppUpdate(true); })
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Column({ space: 8 }) {
          Text($r('app.string.ih_next_title')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text($r('app.string.ih_step1')).fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          Text($r('app.string.ih_step2')).fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          Text($r('app.string.ih_step3')).fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          Text(this.installCommand()).fontSize(10).fontColor('#334155')
            .padding(10).width('100%').backgroundColor('#F1F5F9').borderRadius(10)
          Button($r('app.string.ih_copy_cmd')).width('100%').height(38).fontSize(12)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.copyInstallCommand(); })
          Text($r('app.string.ih_market')).fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          Text($r('app.string.upd_dev_tip')).fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Column({ space: 8 }) {
          Text($r('app.string.ih_old_title')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text($r('app.string.ih_old_body')).fontSize(11).fontColor(COLOR_INK).lineHeight(17)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Column({ space: 8 }) {
          Text(this.tpl($r('app.string.ih_help_url'), [this.installHelpUrl()]))
            .fontSize(10).fontColor(COLOR_SUB).width('100%')
          Row({ space: 8 }) {
            Button($r('app.string.ih_copy_url')).layoutWeight(1).height(38).fontSize(11)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.copyInstallHelpUrl(); })
            Button($r('app.string.upd_view_help')).layoutWeight(1).height(38).fontSize(11)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .onClick(() => { this.openExternalUrl(this.installHelpUrl()); })
          }.width('100%')
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Text($r('app.string.ih_note')).fontSize(9).fontColor(COLOR_MUTED).lineHeight(15)
          .padding({ bottom: 60 })
      }.padding({ left: 16, right: 16, top: 10 }).width('100%')
    }.width('100%').height('100%').backgroundColor(COLOR_BG)
  }


  @Builder
  private dailyReportCard(): void {
    Column() {
      Row() {
        Text($r('app.string.hp_dr_home_title')).fontSize(13).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).layoutWeight(1)
        if (this.drReportDone()) {
          Text($r('app.string.hp_dr_home_reported')).fontSize(9).fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF').backgroundColor(COLOR_GREEN)
            .padding({ left: 8, right: 8, top: 2, bottom: 2 }).borderRadius(10)
        }
      }.width('100%').alignItems(VerticalAlign.Center)
      Text(this.drReportDone() && this.drReportSummary.length > 0 ? this.drReportSummary
        : this.textOf($r('app.string.hp_dr_home_subtitle')))
        .fontSize(10).fontColor(COLOR_SUB).margin({ top: 4 })
      Row() {
        Text(this.drReportDone() ? $r('app.string.hp_dr_home_continue')
          : $r('app.string.hp_dr_home_go')).fontSize(13).fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
      }
      .width('100%').height(46).justifyContent(FlexAlign.Center)
      .backgroundColor(COLOR_PURPLE).borderRadius(23).margin({ top: 8 })
      .onClick(() => { this.openDailyReport(false); })
      Row() {
        Text($r('app.string.dr_voice')).fontSize(10).fontColor(COLOR_PURPLE)
          .onClick(() => { this.openDailyReport(true); })
      }
      .width('100%').justifyContent(FlexAlign.End).margin({ top: 6 })
    }
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .width('100%').backgroundColor(COLOR_CARD).borderRadius(22)
    .border(this.drReportDone() ? { width: 1, color: COLOR_BORDER }
      : { width: 1, color: COLOR_HERMES })
    .margin({ top: 12 })
  }

  @Builder
  private todayRemindersCard(): void {
    Column() {
      Row() {
        Text($r('app.string.hp_companion_title')).fontSize(14).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).layoutWeight(1)
        Text($r('app.string.hp_companion_hint')).fontSize(8).fontColor(COLOR_MUTED)
      }.width('100%').alignItems(VerticalAlign.Center)
      if (this.sedentaryShouldRemind) {
        Column({ space: 6 }) {
          Text(this.sedentaryMessage.length > 0 ? this.sedentaryMessage :
            this.tpl($r('app.string.rem_sedentary'), [`${this.sedentaryMinutes}`]))
            .fontSize(11).fontWeight(FontWeight.Medium).fontColor('#D95F1A')
          Row({ space: 8 }) {
            Text($r('app.string.rem_moved')).fontSize(10).fontColor('#FFFFFF')
              .backgroundColor(COLOR_HERMES).padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12).onClick(() => { this.markSedentaryMoved(); })
            Text($r('app.string.rem_report')).fontSize(10).fontColor(COLOR_HERMES)
              .backgroundColor('#FFFFFF').padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12).onClick(() => { this.openDailyReport(false); })
          }.width('100%').margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .padding(10).width('100%').backgroundColor('#FFF1E0').borderRadius(12)
        .margin({ top: 8 })
      }
      ForEach(this.hpCompanionRows(), (row: string[], index: number) => {
        Row() {
          Text(row[0]).fontSize(12).fontColor(COLOR_SUB).layoutWeight(1)
          Text(row[1]).fontSize(11).fontWeight(FontWeight.Bold)
            .fontColor(row[2] === '1' ? COLOR_GREEN : COLOR_MUTED)
        }
        .width('100%').padding({ top: 7, bottom: 7 })
      }, (row: string[], index: number) => `comp-${index}`)
      if (this.reminderTips.length > 0) {
        Divider().color(COLOR_BORDER).margin({ top: 2, bottom: 4 })
        ForEach(this.reminderTips.slice(0, 3), (item: ReminderItem, index: number) => {
          Row() {
            Text(item.time ?? '').fontSize(10).fontColor(COLOR_HERMES).width(44)
            Text(item.title ?? '').fontSize(10).fontColor(COLOR_INK)
              .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.reminderTips.length > 3 && index === 2) {
              Text(this.reminderExpanded ? $r('app.string.rem_less') : $r('app.string.rem_more'))
                .fontSize(10).fontColor(COLOR_PURPLE)
                .onClick(() => { this.reminderExpanded = !this.reminderExpanded; })
            }
          }.width('100%').padding({ top: 2, bottom: 2 })
        }, (item: ReminderItem, index: number) => `tip-${index}`)
      }
    }
    .alignItems(HorizontalAlign.Start).width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .backgroundColor(COLOR_CARD).borderRadius(22)
    .border({ width: 1, color: COLOR_BORDER })
    .margin({ top: 12 })
  }

  private toggleWellness(value: string): void {
    const index = this.drWellness.indexOf(value);
    if (index >= 0) {
      this.drWellness = this.drWellness.filter((item: string) => item !== value);
    } else {
      this.drWellness = [...this.drWellness, value];
    }
  }

  @Builder
  private dailyReportView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = this.dailyReportBackPage || 'home'; })
          Column({ space: 2 }) {
            Text('DAILY REPORT').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.dr_entry_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text(this.todayDateString()).fontSize(10).fontColor(COLOR_SUB)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        }.width('100%').padding({ top: 14 })
        AiProgressRow({ running: this.dailyReportLoading, template: this.textOf($r('app.string.an_loading')) })
        // 语音上报
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Button(this.drVoiceListening ? '■' : '🎤').width(40).height(40).fontSize(16)
              .backgroundColor(this.drVoiceListening ? COLOR_HERMES : '#F4F2FF')
              .fontColor(this.drVoiceListening ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.startDailyReportVoice(); })
            Text($r('app.string.dr_voice_tip')).fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
          }.width('100%')
          if (this.drVoiceListening) {
            Text($r('app.string.dr_voice_input')).fontSize(10).fontColor(COLOR_HERMES)
          }
        }
        .alignItems(HorizontalAlign.Start).padding(12).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        // 饮食
        Column({ space: 8 }) {
          Text($r('app.string.dr_meals')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          TextInput({ placeholder: $r('app.string.dr_breakfast'), text: this.drBreakfast })
            .onChange((v: string) => { this.drBreakfast = v; }).height(38).fontSize(11)
            .backgroundColor('#F7F5FF')
          TextInput({ placeholder: $r('app.string.dr_lunch'), text: this.drLunch })
            .onChange((v: string) => { this.drLunch = v; }).height(38).fontSize(11)
            .backgroundColor('#F7F5FF')
          TextInput({ placeholder: $r('app.string.dr_dinner'), text: this.drDinner })
            .onChange((v: string) => { this.drDinner = v; }).height(38).fontSize(11)
            .backgroundColor('#F7F5FF')
          TextInput({ placeholder: $r('app.string.dr_snacks'), text: this.drSnacks })
            .onChange((v: string) => { this.drSnacks = v; }).height(38).fontSize(11)
            .backgroundColor('#F7F5FF')
          Text(this.drMealTags().join(' / ')).fontSize(9).fontColor(COLOR_MUTED)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        // 活动与康养运动
        Column({ space: 8 }) {
          Text($r('app.string.dr_activity')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.drActivityLabels(), (label: string, index: number) => {
              Text(label).fontSize(11).padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .margin({ right: 6, top: 4 })
                .backgroundColor(this.drChipBackground(
                  this.drActivityTags.includes(this.drActivityCanonical()[index])))
                .fontColor(this.drChipColor(
                  this.drActivityTags.includes(this.drActivityCanonical()[index])))
                .borderRadius(14)
                .onClick(() => {
                  this.drActivityTags = this.toggleTag(this.drActivityTags,
                    this.drActivityCanonical()[index]);
                })
            }, (label: string, index: number) => `act-${index}`)
          }.width('100%')
          Text(this.tpl($r('app.string.dr_duration'), [`${this.drDuration}`]))
            .fontSize(10).fontColor(COLOR_SUB)
          Slider({ value: this.drDuration, min: 0, max: 180, step: 5 })
            .onChange((v: number) => { this.drDuration = Math.round(v); })
            .width('100%').selectedColor(COLOR_HERMES)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        // 康养
        Column({ space: 8 }) {
          Text('康养调理').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach([
              { value: 'meditation', label: '冥想' },
              { value: 'breathing', label: '呼吸练习' },
              { value: 'foot_soak', label: '泡脚' },
              { value: 'stretch', label: '拉伸' }
            ], (item: Record<string, string>) => {
              Text(item.label).fontSize(10).height(28).padding({ left: 12, right: 12 })
                .borderRadius(14)
                .fontColor(this.drWellness.includes(item.value) ? '#FFFFFF' : COLOR_PURPLE)
                .backgroundColor(this.drWellness.includes(item.value) ? COLOR_PURPLE : '#F4F2FF')
                .margin({ right: 6, bottom: 6 })
                .onClick(() => { this.toggleWellness(item.value); })
            }, (item: Record<string, string>) => item.value)
          }.width('100%')
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        // 身体感觉
        Column({ space: 8 }) {
          Text($r('app.string.dr_symptoms')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.drSymptomLabels(), (label: string, index: number) => {
              Text(label).fontSize(11).padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .margin({ right: 6, top: 4 })
                .backgroundColor(this.drChipBackground(
                  this.drSymptomTags.includes(this.drSymptomCanonical()[index])))
                .fontColor(this.drChipColor(
                  this.drSymptomTags.includes(this.drSymptomCanonical()[index])))
                .borderRadius(14)
                .onClick(() => {
                  this.drSymptomTags = this.toggleTag(this.drSymptomTags,
                    this.drSymptomCanonical()[index]);
                })
            }, (label: string, index: number) => `sym-${index}`)
          }.width('100%')
          Text($r('app.string.dr_severity')).fontSize(10).fontColor(COLOR_SUB)
          Row({ space: 6 }) {
            ForEach(this.drSeverityLabels(), (label: string, index: number) => {
              Text(label).fontSize(11).padding({ left: 12, right: 12, top: 5, bottom: 5 })
                .backgroundColor(this.drChipBackground(this.drSeverity === this.drSeverityCanonical()[index]))
                .fontColor(this.drChipColor(this.drSeverity === this.drSeverityCanonical()[index]))
                .borderRadius(14)
                .onClick(() => { this.drSeverity = this.drSeverityCanonical()[index]; })
            }, (label: string, index: number) => `sev-${index}`)
          }.width('100%')
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        // 心情与睡眠
        Column({ space: 8 }) {
          Text($r('app.string.dr_mood')).fontSize(12).fontColor(COLOR_SUB)
          Row({ space: 6 }) {
            ForEach(this.drMoodLabels(), (label: string, index: number) => {
              Text(label).fontSize(11).padding({ left: 12, right: 12, top: 5, bottom: 5 })
                .backgroundColor(this.drChipBackground(this.drMood === this.drMoodCanonical()[index]))
                .fontColor(this.drChipColor(this.drMood === this.drMoodCanonical()[index]))
                .borderRadius(14)
                .onClick(() => { this.drMood = this.drMoodCanonical()[index]; })
            }, (label: string, index: number) => `mood-${index}`)
          }.width('100%')
          Text($r('app.string.dr_sleep_feel')).fontSize(12).fontColor(COLOR_SUB)
          Row({ space: 6 }) {
            ForEach(this.drSleepLabels(), (label: string, index: number) => {
              Text(label).fontSize(11).padding({ left: 12, right: 12, top: 5, bottom: 5 })
                .backgroundColor(this.drChipBackground(this.drSleepFeeling === this.drSleepCanonical()[index]))
                .fontColor(this.drChipColor(this.drSleepFeeling === this.drSleepCanonical()[index]))
                .borderRadius(14)
                .onClick(() => { this.drSleepFeeling = this.drSleepCanonical()[index]; })
            }, (label: string, index: number) => `sleep-${index}`)
          }.width('100%')
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        // 备注
        Column({ space: 8 }) {
          Text($r('app.string.dr_notes')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          TextArea({ placeholder: $r('app.string.dr_notes_placeholder'), text: this.drNotes })
            .onChange((v: string) => { this.drNotes = v; }).height(88).fontSize(11)
            .backgroundColor('#F7F5FF')
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Button(this.dailyReportSaving ? $r('app.string.an_loading') : $r('app.string.dr_save'))
          .width('100%').height(46).fontSize(13)
          .backgroundColor(COLOR_HERMES).fontColor('#FFFFFF')
          .enabled(!this.dailyReportSaving)
          .onClick(() => { this.saveDailyReportNow(); })
          .margin({ bottom: 30 })
      }.padding({ left: 16, right: 16 }).width('100%')
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
    .onAppear(() => {
      if (this.drAutoVoice) {
        this.drAutoVoice = false;
        this.startDailyReportVoice();
      }
    })
  }

  @Builder
  private bottomNav(): void {
    Stack({ alignContent: Alignment.Top }) {
      Row() {
        this.navItem($r('app.string.nav_home'), 'home', $r('app.media.hp_nav_home_on'),
          $r('app.media.hp_nav_home_off'))
        this.navItem($r('app.string.nav_chat'), 'chat', $r('app.media.hp_nav_chat_on'),
          $r('app.media.hp_nav_chat_off'))
        this.navItem($r('app.string.nav_records'), 'records', $r('app.media.hp_nav_records_on'),
          $r('app.media.hp_nav_records_off'))
        this.navItem($r('app.string.nav_me'), 'me', $r('app.media.hp_nav_me_on'),
          $r('app.media.hp_nav_me_off'))
      }
      .width('100%').height(62)
      .backgroundColor(COLOR_CARD).borderRadius(31)
      .shadow({ radius: 18, color: 'rgba(32,33,47,0.12)', offsetY: 4 })
      .margin({ left: 20, right: 20, top: 24 })
      Column() {
        Image($r('app.media.hp_mic_white')).width(24).height(24)
      }
      .width(60).height(60).borderRadius(30).backgroundColor(COLOR_PURPLE)
      .shadow({ radius: 14, color: 'rgba(108,92,231,0.35)', offsetY: 4 })
      .onClick(() => { this.hpOpenVoiceInquiry(); })
    }
    .width('100%').height(88)
  }

  @Builder
  private navItem(label: ResourceStr, target: string, iconOn: Resource, iconOff: Resource): void {
    Column() {
      Image(this.page === target ? iconOn : iconOff).width(24).height(24)
      Text(label).fontSize(10).margin({ top: 3 })
        .fontColor(this.page === target ? COLOR_PURPLE : COLOR_SUB)
        .fontWeight(this.page === target ? FontWeight.Medium : FontWeight.Normal)
    }
    .layoutWeight(1).height(62).justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (this.page === 'archive') {
        this.stopArchiveAutoRefresh();
      }
      this.page = target;
      if (target === 'home') {
        this.ringConnected = RingSdk.isConnected();
        this.loadHomeSummary();
      }
    })
  }

  // ===================== 首页健康数据卡（对齐 Android cardHomeMetrics） =====================

  @Builder
  private homeHealthCard(): void {
    Column() {
      Row() {
        Text($r('app.string.hp_health_data')).fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).layoutWeight(1)
        Text(this.hpBatteryLabel()).fontSize(9).fontColor(COLOR_PURPLE_DEEP)
      }.width('100%').alignItems(VerticalAlign.Center)
      Row() {
        Text('体质分析').fontSize(9).fontColor(COLOR_PURPLE_DEEP)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor(COLOR_LAVENDER).borderRadius(12)
          .onClick(() => { this.openConstitutionAnalysis(); })
        Text('部分指标为最近记录，非实时').fontSize(9).fontColor(COLOR_MUTED)
          .layoutWeight(1).textAlign(TextAlign.End)
        Text(this.hpUpdatedLabel()).fontSize(9).fontColor(COLOR_MUTED).margin({ left: 6 })
      }.width('100%').alignItems(VerticalAlign.Center).margin({ top: 8 })
      AiProgressRow({ running: this.homeSummaryLoading, template: this.textOf($r('app.string.an_loading')) })
      if (this.homeSummaryError.length > 0) {
        Text(this.homeSummaryError).fontSize(10).fontColor(COLOR_ORANGE).margin({ top: 6 })
      }
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(this.homeMetricCells(), (cell: HomeMetricCell) => {
          this.homeMetricCell(cell)
        }, (cell: HomeMetricCell, index: number) => `${cell.type}-${index}`)
      }
      .width('100%').margin({ top: 12 })
      if (this.hpMetricsAllEmpty()) {
        Text($r('app.string.hp_home_metrics_hint')).fontSize(9).fontColor(COLOR_MUTED)
          .margin({ top: 10 })
      }
      if (this.hasRecentFallback()) {
        Text($r('app.string.hp_fb_partial_recent_hint')).fontSize(9).fontColor(COLOR_MUTED)
          .margin({ top: 6 })
      }
      this.homeMoreMetrics()
      Row() {
        Text($r('app.string.hp_health_ai_detail')).fontSize(12).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_PURPLE_DEEP)
      }
      .width('100%').height(42).justifyContent(FlexAlign.Center)
      .backgroundColor(COLOR_CARD).borderRadius(22)
      .border({ width: 1, color: COLOR_BORDER })
      .margin({ top: 8 })
      .onClick(() => { this.openHealthStatus(false); })
      Text($r('app.string.hp_wearable_caveat')).fontSize(8).fontColor(COLOR_MUTED)
        .lineHeight(12).margin({ top: 8 })
    }
    .alignItems(HorizontalAlign.Start)
    .padding(18).width('100%').backgroundColor(COLOR_CARD).borderRadius(24)
    .border({ width: 1, color: COLOR_BORDER })
    .margin({ top: 14 })
  }

  @Builder
  private homeMetricCell(cell: HomeMetricCell): void {
    Column() {
      Row() {
        Stack() {
          Image(this.hpMetricIcon(cell.type)).width(15).height(15)
        }
        .width(28).height(28).borderRadius(14)
        .backgroundColor(this.hpMetricIconBg(cell.type))
        Text(cell.label).fontSize(10).fontColor(COLOR_SUB).margin({ left: 8 })
      }.width('100%').alignItems(VerticalAlign.Center)
      Row() {
        Text(cell.value).fontSize(18).fontWeight(FontWeight.Bold)
          .fontColor(cell.abnormal ? COLOR_HERMES : COLOR_INK)
        if (cell.unit.length > 0) {
          Text(cell.unit).fontSize(9).fontColor(COLOR_MUTED).margin({ left: 3 })
        }
      }
      .width('100%').margin({ top: 8 })
      if (cell.extra.length > 0) {
        Text(cell.extra).fontSize(8).fontColor(COLOR_MUTED).maxLines(2).margin({ top: 2 })
      }
      if (cell.time.length > 0) {
        Text(cell.time).fontSize(8).fontColor(COLOR_MUTED).margin({ top: 3 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('48.4%').padding(12).margin({ bottom: 8 })
    .backgroundColor('#FBFAFF').borderRadius(18)
    .border({ width: 1, color: '#EDEAF8' })
    .onClick(() => { this.openMetricDetail(cell.type, cell.label, cell.unit); })
  }

  /** 「更多健康指标数据」折叠头 + 展开网格（对齐 Android renderExtraMetrics）。 */
  @Builder
  private homeMoreMetrics(): void {
    Column() {
      Row() {
        Text($r('app.string.hp_more_metrics')).fontSize(12).fontWeight(FontWeight.Medium)
          .fontColor(COLOR_INK).layoutWeight(1)
        Text(this.extraExpanded ? this.textOf($r('app.string.rem_less'))
          : this.textOf($r('app.string.hp_more')))
          .fontSize(12).fontWeight(FontWeight.Medium).fontColor(COLOR_PURPLE)
      }
      .width('100%').height(52).padding({ left: 16, right: 16 })
      .backgroundColor('#F2EEFF').borderRadius(22)
      .onClick(() => { this.extraExpanded = !this.extraExpanded; })
      if (this.extraExpanded) {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
          ForEach(this.extraMetricCards(), (card: ExtraMetricCard) => {
            this.extraMetricCell(card)
          }, (card: ExtraMetricCard, index: number) => `${card.type}-${index}`)
        }
        .width('100%').margin({ top: 8 })
      }
    }
    .alignItems(HorizontalAlign.Start).width('100%').margin({ top: 8 })
  }

  @Builder
  private extraMetricCell(card: ExtraMetricCard): void {
    Column() {
      Row() {
        Stack() {
          Image(this.hpMetricIcon(card.type)).width(15).height(15)
        }
        .width(28).height(28).borderRadius(14)
        .backgroundColor(this.hpMetricIconBg(card.type))
        Text(card.label).fontSize(10).fontColor(COLOR_SUB).margin({ left: 8 })
      }.width('100%').alignItems(VerticalAlign.Center)
      Row() {
        Text(card.value).fontSize(18).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        if (card.unit.length > 0) {
          Text(card.unit).fontSize(9).fontColor(COLOR_MUTED).margin({ left: 3 })
        }
      }
      .width('100%').margin({ top: 8 })
      if (card.time.length > 0) {
        Text(card.time).fontSize(8).fontColor(COLOR_MUTED).margin({ top: 3 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('48.4%').padding(12).margin({ bottom: 8 })
    .backgroundColor('#FBFAFF').borderRadius(18)
    .border({ width: 1, color: '#EDEAF8' })
    .onClick(() => {
      if (card.type === 'ecg_button') {
        this.openEcg();
      } else if (card.type === 'women_button') {
        this.openWomen();
      } else {
        this.openMetricDetail(card.type, card.label, card.unit);
      }
    })
  }

  // ===================== 健康状态页 =====================

  @Builder
  @Builder
  private healthTongueCard(): void {
    Column({ space: 6 }) {
      Text('舌象与体质').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
      if (this.tongueHistoryLoading) {
        AiProgressRow({ running: true, template: '正在读取最近舌象…' })
      } else if (this.tongueHistory.length === 0) {
        Text('还没有舌象记录。拍一张舌象，体质与健康分析会更准确。')
          .fontSize(11).fontColor(COLOR_SUB).lineHeight(17)
      } else {
        Text(this.tongueHistory[0].analysis_summary ?? this.tongueHistory[0].model_summary ?? '最近一次舌象已记录')
          .fontSize(11).fontColor(COLOR_INK).lineHeight(17)
        if ((this.tongueHistory[0].syndrome_hints ?? []).length > 0) {
          ForEach(this.tongueHistory[0].syndrome_hints ?? [], (hint: string) => {
            Text(`· ${hint}`).fontSize(10).fontColor(COLOR_PURPLE_DEEP)
          }, (hint: string, index: number) => `th-${index}`)
        }
        Text(`舌色 ${this.tongueHistory[0].tongue_color ?? '--'} · 苔色 ${this.tongueHistory[0].coating_color ?? '--'}`)
          .fontSize(9).fontColor(COLOR_MUTED)
      }
      Text(`档案体质：${(this.dossier.profile?.constitution ?? '').length > 0 ? this.dossier.profile?.constitution : '未评估'}`)
        .fontSize(9).fontColor(COLOR_SUB)
      Button('去拍舌象 / 查看历史')
        .width('100%').height(38).fontSize(11)
        .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
        .onClick(() => {
          this.page = 'tongue';
          this.loadTongueHistory(1);
        })
    }
    .alignItems(HorizontalAlign.Start)
    .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
  }

  private radarLabels(): string[] {
    const dims = this.healthOverview.dimensions ?? [];
    return dims.slice(0, 6).map((d: HealthDimension) => d.label ?? '');
  }

  private radarValues(): number[] {
    const dims = this.healthOverview.dimensions ?? [];
    const values: number[] = [];
    for (let i = 0; i < 6; i++) values.push(dims[i]?.score ?? 0);
    return values;
  }

  private organScores(): number[] {
    const scores: number[] = [82, 82, 82, 82, 82, 82];
    const text = (this.dossier.profile?.constitution ?? '') + ' '
      + (this.dossier.profile?.notes ?? '');
    if (text.includes('脾') || text.includes('湿') || text.includes('痰')) {
      scores[2] -= 12; scores[5] -= 4;
    }
    if (text.includes('肝') || text.includes('郁') || text.includes('气滞')) {
      scores[0] -= 12; scores[5] -= 6;
    }
    if (text.includes('肾') || text.includes('阳虚') || text.includes('阴虚')) scores[4] -= 12;
    if (text.includes('心') || text.includes('血虚') || text.includes('失眠')) scores[1] -= 10;
    if (text.includes('肺') || text.includes('气短') || text.includes('咳')) scores[3] -= 10;
    if (text.includes('热')) {
      scores[0] -= 4; scores[5] -= 6;
    }
    if (text.includes('血瘀')) {
      scores[0] -= 6; scores[1] -= 4;
    }
    for (let i = 0; i < scores.length; i++) {
      scores[i] = Math.max(40, Math.min(95, scores[i]));
    }
    return scores;
  }

  @Builder
  private constitutionAnalysisView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'home'; })
          Column({ space: 2 }) {
            Text('CONSTITUTION ANALYSIS').fontSize(9).fontColor(COLOR_SUB)
            Text('体质分析').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Text('刷新').fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadTongueHistory(1); this.loadHealthStatus(true); })
        }.width('100%').padding({ top: 14 })
        Column({ space: 4 }) {
          Row() {
            Column({ space: 3 }) {
              Text('综合健康评分').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              Text('结合档案、检查与穿戴数据').fontSize(9).fontColor(COLOR_SUB)
              if ((this.healthOverview.summary ?? '').length > 0) {
                Text(this.healthOverview.summary ?? '').fontSize(10).fontColor(COLOR_INK).lineHeight(16)
              }
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Column({ space: 2 }) {
              Text(this.healthOverview.score === undefined ? '--' : `${this.healthOverview.score}`)
                .fontSize(34).fontWeight(FontWeight.Bold).fontColor(this.scoreColor())
              Text(this.healthScoreLabel()).fontSize(9).fontColor(this.scoreColor())
            }.alignItems(HorizontalAlign.End)
          }.width('100%')
          Text('评分按最近健康记录与风险等级计算，不替代医生判断')
            .fontSize(8).fontColor(COLOR_MUTED)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text('六维健康雷达').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text('根据档案、检查与穿戴数据计算，缺失维度按 0 计').fontSize(9).fontColor(COLOR_MUTED)
          HealthRadarView({ values: this.radarValues(), labels: this.radarLabels() })
        }.alignItems(HorizontalAlign.Center).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text('五脏六腑').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text('脏腑分数由体质倾向与当前状态映射，仅作中医健康参考').fontSize(9).fontColor(COLOR_MUTED)
          HealthRadarView({
            values: this.organScores(),
            labels: ['肝', '心', '脾', '肺', '肾', '胆'],
            accent: '#B4894A'
          })
        }.alignItems(HorizontalAlign.Center).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        this.healthTongueCard()
        Column({ space: 6 }) {
          Text('中医体质').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text((this.dossier.profile?.constitution ?? '').length > 0
            ? `当前体质：${this.dossier.profile?.constitution}`
            : '档案暂无体质记录；建议先完成一次体质测评。')
            .fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          Text('依据：舌象权重最高，结合每日上报、量表与穿戴/档案；不构成诊断。')
            .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text('身体信号（穿戴）').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(`更新于 ${this.homeUpdatedLabel.length > 0 ? this.homeUpdatedLabel : '等待同步'}`)
            .fontSize(9).fontColor(COLOR_SUB)
          ForEach(this.homeMetricCells(), (cell: HomeMetricCell) => {
            this.overviewRow(cell)
          }, (cell: HomeMetricCell, index: number) => `body-${cell.type}-${index}`)
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text('每日健康数据（体质佐证）').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if ((this.dailyReport.symptoms ?? []).length === 0 && (this.dailyReport.sleep_feel ?? '').length === 0) {
            Text('最近暂无每日上报；记录症状、睡眠感受和情绪后，体质判断会更贴近当前状态。')
              .fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
          } else {
            ForEach(this.dailyReport.symptoms ?? [], (s: DailyReportSymptom) => {
              Text(`· ${s.name ?? ''}${(s.severity ?? '').length > 0 ? '（' + s.severity + '）' : ''}`)
                .fontSize(10).fontColor(COLOR_INK)
            }, (s: DailyReportSymptom, index: number) => `sym-${index}`)
            if ((this.dailyReport.sleep_feel ?? '').length > 0) {
              Text(`· 睡眠感受：${this.dailyReport.sleep_feel}`).fontSize(10).fontColor(COLOR_INK)
            }
          }
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text('个性化养生建议').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if ((this.healthOverview.recommendations ?? []).length === 0) {
            Text('暂无个性化建议。').fontSize(10).fontColor(COLOR_SUB)
          } else {
            ForEach(this.healthOverview.recommendations ?? [], (item: string) => {
              Text(`· ${item}`).fontSize(10).fontColor(COLOR_INK).lineHeight(16)
            }, (item: string, index: number) => `reg-${index}`)
          }
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 6 }) {
          Text('AI 参考').fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if (this.healthAiLoading) {
            AiProgressRow({ running: true, template: '正在生成参考…' })
          } else {
            Text((this.healthAi.overall ?? '').length > 0 ? this.healthAi.overall : '暂无 AI 参考')
              .fontSize(11).fontColor(COLOR_INK).lineHeight(17)
          }
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(20)
        Button('查看完整健康状态')
          .width('100%').height(44).fontSize(12)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openHealthStatus(false); })
        Text('体质与脏腑为中医健康参考，不构成诊断；如有不适请就医。')
          .fontSize(9).fontColor(COLOR_MUTED).lineHeight(14)
      }.padding({ left: 16, right: 16, bottom: 90 })
    }.width('100%').height('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private healthStatusView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => {
              this.showBrief = false;
              this.page = 'home';
              this.loadHomeSummary();
            })
          Column({ space: 2 }) {
            Text('HEALTH STATUS').fontSize(9).fontColor(COLOR_SUB)
            Text('健康状态').fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadHealthStatus(true); })
        }
        .width('100%').padding({ top: 14 })
        Column({ space: 8 }) {
          Row() {
            Column({ space: 3 }) {
              Text($r('app.string.h2_comprehensive_score')).fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
              AiProgressRow({ running: this.healthOverviewLoading, template: this.textOf($r('app.string.an_health_status')) })
              if (!this.healthOverviewLoading) {
                Text(this.generatedAtLabel()).fontSize(9).fontColor(COLOR_SUB)
              }
              if ((this.healthOverview.summary ?? '').length > 0 ||
                this.healthOverviewError.length > 0) {
                Text((this.healthOverview.summary ?? '').length > 0 ?
                  (this.healthOverview.summary ?? '') : this.healthOverviewError)
                  .fontSize(11).fontColor(COLOR_INK)
              }
              if (this.healthOverviewError.length > 0 && !this.healthOverviewLoading) {
                Text($r('app.string.g_refresh')).fontSize(10).fontColor(COLOR_PURPLE)
                  .margin({ top: 6 })
                  .onClick(() => { this.loadHealthStatus(true); })
              }
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Column({ space: 2 }) {
              Text(this.healthOverview.score === undefined ? '--' : `${this.healthOverview.score}`)
                .fontSize(40).fontWeight(FontWeight.Bold).fontColor(this.scoreColor())
              Text(this.healthScoreLabel()).fontSize(10).fontWeight(FontWeight.Medium)
                .fontColor(this.scoreColor())
            }
          }
          .width('100%')
          if (this.healthScoreNote().length > 0) {
            Text(this.healthScoreNote()).fontSize(9).fontColor(COLOR_SUB)
          }
          if (this.healthUpdatedLabel.length > 0) {
            Text(this.healthUpdatedLabel).fontSize(9).fontColor(COLOR_MUTED)
          }
          if (this.healthRiskCapReason().length > 0) {
            Row({ space: 8 }) {
              Text($r('app.string.sc_risk_cap')).fontSize(10).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_INK).layoutWeight(1)
              Text(this.healthRiskCapLabel()).fontSize(9).fontColor('#FFFFFF')
                .backgroundColor(this.riskLevelColor(this.healthRiskCapLevel()))
                .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
            }.width('100%')
            Text(this.healthRiskCapReason()).fontSize(10).fontColor(COLOR_INK)
            if (this.healthEvidenceLines().length > 0) {
              Text($r('app.string.sc_basis')).fontSize(9).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              ForEach(this.healthEvidenceLines(), (line: string) => {
                Text(`· ${line}`).fontSize(9).fontColor(COLOR_SUB)
              }, (line: string, index: number) => `he-${index}`)
            }
          }
          if (this.healthAdequacyHint().length > 0) {
            Text(`${this.textOf($r('app.string.sc_hint'))} · ${this.healthAdequacyHint()}`)
              .fontSize(9).fontColor(COLOR_HERMES)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 6 }) {
          Text($r('app.string.h2_focus_risks')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if (this.healthRiskRows().length === 0) {
            Text($r('app.string.h2_no_abnormal')).fontSize(11).fontColor(COLOR_SUB)
          } else {
            ForEach(this.healthRiskRows(), (row: HealthRiskRow) => {
              this.riskRow(row)
            }, (row: HealthRiskRow, index: number) => `${row.label}-${index}`)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text($r('app.string.h2_dimensions')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if ((this.healthOverview.dimensions ?? []).length === 0) {
            Text($r('app.string.h2_no_dimensions')).fontSize(11).fontColor(COLOR_SUB)
          } else {
            ForEach(this.healthOverview.dimensions ?? [], (dim: HealthDimension) => {
              this.dimensionRow(dim)
            }, (dim: HealthDimension, index: number) => `${index}`)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        this.todayRemindersCard()
        this.healthTongueCard()
        Column({ space: 4 }) {
          Text($r('app.string.h2_ai_analysis')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          AiProgressRow({ running: this.healthAiLoading, template: this.textOf($r('app.string.an_ai_overview')) })
          if (!this.healthAiLoading && this.healthAiError.length > 0) {
            Text(this.healthAiError).fontSize(11).fontColor(COLOR_ORANGE)
          } else if (!this.healthAiLoading) {
            this.aiBlock('总体评价', this.healthAi.overall ?? '')
            this.aiBlock('身体状态', this.healthAi.body_quality ?? '')
            this.aiBlock('目前情况', this.healthAi.situation ?? '')
            this.aiListBlock('关键发现', this.healthAi.key_findings ?? [], false)
            this.aiListBlock('行动建议', this.healthAi.suggestions ?? [], false)
            this.aiListBlock('需要关注', this.healthAi.watch_items ?? [], true)
            if ((this.healthAi.model ?? '').length > 0 || this.healthAi.fallback === true) {
              Text(this.tpl($r('app.string.tpl_ai_model'), [`${this.healthAi.model ?? ''}`, `${this.healthAi.fallback === true ? this.textOf($r('app.string.w_rule_fallback')) : ''}`]))
                .fontSize(8).fontColor(COLOR_MUTED).padding({ top: 8 })
            }
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Button($r('app.string.h2_brief_button'))
          .width('100%').height(46).fontSize(13)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => {
            if (this.healthAiLoading) {
              promptAction.showToast({ message: $r('app.string.h2_ai_generating') });
              return;
            }
            this.showBrief = true;
          })
        Column({ space: 6 }) {
          Text($r('app.string.h2_metrics_overview')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(this.tpl($r('app.string.tpl_wearable_note'), [`${this.homeUpdatedLabel.length > 0 ? this.homeUpdatedLabel : this.textOf($r('app.string.w_unsynced'))}`]))
            .fontSize(9).fontColor(COLOR_SUB)
          ForEach(this.homeMetricCells(), (cell: HomeMetricCell) => {
            this.overviewRow(cell)
          }, (cell: HomeMetricCell, index: number) => `${cell.type}-${index}`)
          if (this.hasRecentFallback()) {
            Text($r('app.string.wl_partial_hint')).fontSize(9).fontColor(COLOR_HERMES)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 6 }) {
          Text($r('app.string.h2_weaknesses')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          if ((this.healthOverview.weaknesses ?? []).length === 0 &&
            (this.healthOverview.recommendations ?? []).length === 0) {
            Text($r('app.string.h2_weakness_none')).fontSize(11).fontColor(COLOR_SUB)
          } else {
            ForEach(this.healthOverview.weaknesses ?? [], (item: string) => {
              Text(`· ${item}`).fontSize(11).fontColor(COLOR_INK)
            }, (item: string, index: number) => `w-${index}`)
            if ((this.healthOverview.recommendations ?? []).length > 0) {
              Text($r('app.string.h2_priority_suggestions')).fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
                .padding({ top: 4 })
              ForEach(this.healthOverview.recommendations ?? [], (item: string) => {
                Text(`· ${item}`).fontSize(11).fontColor(COLOR_ORANGE)
              }, (item: string, index: number) => `r-${index}`)
            }
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 4 }) {
          Text($r('app.string.hp_wearable_caveat')).fontSize(9).fontColor(COLOR_SUB)
            .lineHeight(14)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
        Text($r('app.string.h2_health_disclaimer'))
          .fontSize(9).fontColor(COLOR_SUB).padding({ top: 4 })
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private riskRow(row: HealthRiskRow): void {
    Column({ space: 2 }) {
      Row() {
        Text(row.label).fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
        Text(row.value).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_ORANGE)
      }
      .width('100%')
      Text(row.level).fontSize(8).fontColor(COLOR_ORANGE)
    }
    .alignItems(HorizontalAlign.Start).width('100%').padding({ top: 5, bottom: 5 })
    .onClick(() => {
      if (row.metric.length > 0) {
        this.openMetricDetail(row.metric, row.label, '');
      }
    })
  }

  @Builder
  private dimensionRow(dim: HealthDimension): void {
    Column({ space: 4 }) {
      Row() {
        Text(dim.label ?? '维度').fontSize(11).fontColor(COLOR_INK).layoutWeight(1)
        Text(`${dim.score ?? 0}/100`).fontSize(11).fontWeight(FontWeight.Bold)
          .fontColor(this.dimensionColor(dim.score ?? 0))
      }
      .width('100%')
      Progress({ value: dim.score ?? 0, total: 100, type: ProgressType.Linear })
        .color(this.dimensionColor(dim.score ?? 0)).backgroundColor('#EDEBFA')
      if ((dim.detail ?? '').length > 0) {
        Text(dim.detail ?? '').fontSize(9).fontColor(COLOR_SUB)
      }
    }
    .alignItems(HorizontalAlign.Start).width('100%').padding({ top: 6, bottom: 6 })
  }

  @Builder
  private aiBlock(title: string, text: string): void {
    if (text.trim().length > 0) {
      Column({ space: 2 }) {
        Text(title).fontSize(11).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
        Text(text.trim()).fontSize(12).fontColor(COLOR_INK)
      }
      .alignItems(HorizontalAlign.Start).width('100%').padding({ top: 6 })
    }
  }

  @Builder
  private aiListBlock(title: string, items: string[], danger: boolean): void {
    if (items.length > 0) {
      Column({ space: 3 }) {
        Text(title).fontSize(11).fontWeight(FontWeight.Bold)
          .fontColor(danger ? COLOR_ORANGE : COLOR_PURPLE)
        ForEach(items, (item: string) => {
          Text(`· ${item}`).fontSize(12).fontColor(danger ? COLOR_ORANGE : COLOR_INK)
        }, (item: string, index: number) => `${index}`)
      }
      .alignItems(HorizontalAlign.Start).width('100%').padding({ top: 6 })
    }
  }

  @Builder
  private overviewRow(cell: HomeMetricCell): void {
    Row() {
      Column({ space: 2 }) {
        Text(cell.label).fontSize(11).fontColor(COLOR_SUB)
        if (cell.time.length > 0) {
          Text(cell.time).fontSize(8).fontColor(COLOR_MUTED)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Text(`${cell.value}${cell.unit.length > 0 && cell.value !== '--' ? ' ' + cell.unit : ''}`)
        .fontSize(13).fontWeight(FontWeight.Bold)
        .fontColor(cell.abnormal ? COLOR_ORANGE : COLOR_INK)
    }
    .width('100%').padding({ top: 6, bottom: 6 })
    .onClick(() => { this.openMetricDetail(cell.type, cell.label, cell.unit); })
  }

  /** 精简读要：固定 3 段（结论 / 依据 / 行动），底部 Sheet 展示。 */
  @Builder
  private briefSheet(): void {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%').height('100%').backgroundColor('#66000000')
        .onClick(() => { this.showBrief = false; })
      Scroll() {
        Column({ space: 10 }) {
          Row() {
            Text('BRIEF').fontSize(9).fontColor(COLOR_SUB).layoutWeight(1)
            Text($r('app.string.h2_close')).fontSize(11).fontColor(COLOR_PURPLE)
              .onClick(() => { this.showBrief = false; })
          }
          .width('100%')
          Text($r('app.string.h2_brief_title')).fontSize(22).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text($r('app.string.h2_brief_subtitle')).fontSize(11).fontColor(COLOR_SUB)
          Column({ space: 4 }) {
            Text($r('app.string.h2_conclusion')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.briefConclusion()).fontSize(12).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start).width('100%')
          Column({ space: 4 }) {
            Text($r('app.string.h2_basis')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.briefBasis()).fontSize(12).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start).width('100%')
          Column({ space: 4 }) {
            Text($r('app.string.h2_action')).fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_ORANGE)
            Text(this.briefAction()).fontSize(12).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start).width('100%')
          Text($r('app.string.h2_brief_note'))
            .fontSize(9).fontColor(COLOR_SUB).padding({ top: 6 })
          Button($r('app.string.h2_got_it')).width('100%').height(44).fontSize(13)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.showBrief = false; })
        }
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 22, right: 22, top: 20, bottom: 30 })
        .width('100%').backgroundColor(COLOR_CARD)
        .borderRadius({ topLeft: 24, topRight: 24 })
      }
      .width('100%')
      .constraintSize({ maxHeight: '82%' })
      .scrollBar(BarState.Off)
    }
    .width('100%').height('100%')
  }

  // ===================== 心电图测量页 =====================

  @Builder
  private ecgView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'home'; })
          Column({ space: 2 }) {
            Text('ECG').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h2_ecg_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').padding({ top: 14 })
        Column({ space: 8 }) {
          Row() {
            Text(this.ringConnected ? '戒指已连接，可开始单导联节律测量' :
              '戒指未连接：请先连接 IZ18 再测量')
              .fontSize(11).fontColor(this.ringConnected ? COLOR_GREEN : COLOR_ORANGE)
              .layoutWeight(1)
            Text($r('app.string.h2_go_connect')).fontSize(11).fontColor(COLOR_PURPLE)
              .onClick(() => { this.page = 'ring'; })
          }
          .width('100%')
          if (this.ecgError.length > 0) {
            Text(this.ecgError).fontSize(10).fontColor(COLOR_ORANGE)
          }
          Row({ space: 10 }) {
            Button(this.ecgMeasuring ? '测量中…' : '开始测量').height(44).layoutWeight(1)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF').fontSize(13)
              .enabled(!this.ecgMeasuring && this.ringConnected)
              .onClick(() => { this.startEcgMeasure(); })
            Button($r('app.string.h2_stop')).height(44).layoutWeight(1)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE).fontSize(13)
              .enabled(this.ecgMeasuring)
              .onClick(() => { this.stopEcgMeasure(); })
          }
          .width('100%')
          Progress({ value: this.ecgProgress, total: 100, type: ProgressType.Linear })
            .color(COLOR_PURPLE).backgroundColor('#EDEBFA')
          Text(this.tpl($r('app.string.tpl_ecg_progress'), [`${Math.round(this.ecgProgress)}`, `${this.ecgSamples.length}`]))
            .fontSize(9).fontColor(COLOR_SUB)
          Row({ space: 12 }) {
            this.ecgStat('心率', this.ecgHr > 0 ? `${Math.round(this.ecgHr)}` : '--', 'bpm')
            this.ecgStat('HRV', this.ecgHrv > 0 ? `${Math.round(this.ecgHrv)}` : '--', 'ms')
            this.ecgStat('QTc', this.ecgQtc > 0 ? `${Math.round(this.ecgQtc)}` : '--', 'ms')
            this.ecgStat('呼吸', this.ecgResp > 0 ? `${Math.round(this.ecgResp)}` : '--', '次/分')
          }
          .width('100%').padding({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 6 }) {
          Text($r('app.string.h2_live_waveform')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Canvas(this.ecgContext)
            .width('100%').height(120)
            .backgroundColor('#0F172A')
            .borderRadius(12)
            .onReady(() => { this.drawEcgWaveform(); })
        }
        .alignItems(HorizontalAlign.Start)
        .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        if (this.ecgResultText.length > 0) {
          Column({ space: 8 }) {
            Text($r('app.string.h2_result')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text(this.ecgResultText).fontSize(11).fontColor(COLOR_INK)
            AiProgressRow({ running: this.ecgAiLoading, template: this.textOf($r('app.string.an_ecg_ai')) })
            Row({ space: 10 }) {
              Button(this.ecgAiLoading ? 'AI 解读中…' : 'AI 专用解读').height(40).layoutWeight(1)
                .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF').fontSize(12)
                .enabled(!this.ecgAiLoading)
                .onClick(() => { this.requestEcgAi(); })
              Button($r('app.string.h2_archive')).height(40).layoutWeight(1)
                .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE).fontSize(12)
                .onClick(() => {
                  this.archiveEcg();
                  promptAction.showToast({ message: $r('app.string.h2_archived') });
                })
            }
            .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        }
        if (this.ecgAiReply.length > 0) {
          Column({ space: 6 }) {
            Text($r('app.string.h2_ai_interpretation')).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text(this.ecgAiReply).fontSize(11).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
          .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        }
        Text($r('app.string.h2_ecg_disclaimer'))
          .fontSize(9).fontColor(COLOR_SUB)
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private ecgStat(label: string, value: string, unit: string): void {
    Column({ space: 2 }) {
      Text(label).fontSize(9).fontColor(COLOR_SUB)
      Row({ space: 2 }) {
        Text(value).fontSize(16).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
        Text(unit).fontSize(8).fontColor(COLOR_SUB)
      }
    }
    .alignItems(HorizontalAlign.Start)
  }

  // ===================== 指标详情页（10 常规 + 后端额外指标） =====================

  @Builder
  private metricDetailView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = this.metricDetailBackPage || 'home'; })
          Column({ space: 2 }) {
            Text('METRIC DETAIL').fontSize(9).fontColor(COLOR_SUB)
            Text(this.extraMetricLabel.length > 0 ? this.extraMetricLabel :
          $r('app.string.h2_metric_detail'))
              .fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').padding({ top: 14 })
        Column({ space: 6 }) {
          Text(this.extraMetricLatest).fontSize(30).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK)
          if (this.extraMetricLatestAt.length > 0) {
            Text(this.extraMetricLatestAt).fontSize(10).fontColor(COLOR_SUB)
          }
          Text(this.extraMetricAdvice).fontSize(10).fontColor(COLOR_SUB).lineHeight(16)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 8 }) {
          AiProgressRow({ running: this.extraMetricLoading, template: this.textOf($r('app.string.an_loading')) })
          if (!this.extraMetricLoading) {
            Text(this.extraMetricStats).fontSize(11).fontColor(COLOR_INK)
          }
          ForEach(this.extraMetricRows, (row: MetricPointRow) => {
            Row() {
              Text(row.time.length > 0 ? row.time : '时间未知')
                .fontSize(10).fontColor(COLOR_SUB).layoutWeight(1)
              Text(row.value).fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            }
            .width('100%').padding({ top: 5, bottom: 5 })
          }, (row: MetricPointRow, index: number) => `${index}`)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            Button($r('app.string.hp_chart_1d')).height(32).layoutWeight(1).fontSize(11)
              .backgroundColor(this.chartDays === 1 ? COLOR_PURPLE : '#F4F2FF')
              .fontColor(this.chartDays === 1 ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.loadMetricChart(this.extraMetricType, 1); })
            Button($r('app.string.h2_chart_7d')).height(32).layoutWeight(1).fontSize(11)
              .backgroundColor(this.chartDays === 7 ? COLOR_PURPLE : '#F4F2FF')
              .fontColor(this.chartDays === 7 ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.loadMetricChart(this.extraMetricType, 7); })
            Button($r('app.string.h2_chart_30d')).height(32).layoutWeight(1).fontSize(11)
              .backgroundColor(this.chartDays === 30 ? COLOR_PURPLE : '#F4F2FF')
              .fontColor(this.chartDays === 30 ? '#FFFFFF' : COLOR_PURPLE)
              .onClick(() => { this.loadMetricChart(this.extraMetricType, 30); })
          }
          .width('100%')
          AiProgressRow({ running: this.chartLoading, template: this.textOf($r('app.string.an_loading')) })
          if (!this.chartLoading) {
            Canvas(this.chartCtx)
              .width('100%').height(140)
              .onReady(() => { this.drawMetricChart(); })
            if (this.chartRows.length > 0) {
              Row({ space: 10 }) {
                if (this.extraMetricType === 'blood_pressure') {
                  Text('收缩压').fontSize(9).fontColor(COLOR_PURPLE)
                  Text('舒张压').fontSize(9).fontColor('#2E6B57')
                }
                Blank()
                Text(this.chartRows[0].label).fontSize(9).fontColor(COLOR_SUB)
                Text(this.chartRows[this.chartRows.length - 1].label).fontSize(9).fontColor(COLOR_SUB)
              }
              .width('100%')
            }
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 6 }) {
          Text(this.chartDays === 7 ? $r('app.string.h2_week_summary') :
            this.chartDays === 30 ? $r('app.string.h2_month_summary') :
            $r('app.string.hp_metric_stats_title')).fontSize(13).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK)
          Text(this.chartStats.length > 0 ? this.chartStats :
            this.textOf($r('app.string.h2_chart_empty')))
            .fontSize(10).fontColor(COLOR_INK).lineHeight(16)
          if (this.chartDelta.length > 0) {
            Text(`${this.textOf($r('app.string.h2_prev_day'))} ${this.chartDelta}`)
              .fontSize(10).fontColor(COLOR_SUB)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 6 }) {
          Text($r('app.string.hp_metric_advice_title')).fontSize(13).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK)
          Text(this.extraMetricAdvice.length > 0 ? this.extraMetricAdvice :
            this.textOf($r('app.string.hp_metric_advice_empty'))).fontSize(10).fontColor(COLOR_SUB)
            .lineHeight(16)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        if (this.metricProfileTags().length > 0) {
          Column({ space: 6 }) {
            Text(this.textOf($r('app.string.h2_metric_profile_title'))).fontSize(13)
              .fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            Text(this.metricProfileTags().join(' · ')).fontSize(10).fontColor(COLOR_PURPLE)
              .lineHeight(16)
            ForEach(this.metricProfileAdvice(this.extraMetricType), (line: string) => {
              Text(`• ${line}`).fontSize(10).fontColor(COLOR_INK).lineHeight(16)
            }, (line: string, index: number) => `${index}-${line}`)
          }
          .alignItems(HorizontalAlign.Start)
          .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        }
        if (this.extraMetricType === 'blood_pressure') {
          Column({ space: 8 }) {
            Text($r('app.string.h2_bp_calib_title')).fontSize(13).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
            Text($r('app.string.h2_bp_calib_desc')).fontSize(9).fontColor(COLOR_SUB)
            Row() {
              Text($r('app.string.h2_bp_original')).fontSize(10).fontColor(COLOR_SUB)
                .layoutWeight(1)
              Text(this.bpText().length > 0 ? this.bpText() : '--').fontSize(12)
                .fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
            }
            .width('100%')
            if (this.bpCalib !== null) {
              Row() {
                Text($r('app.string.h2_bp_calib_estimate')).fontSize(10).fontColor(COLOR_SUB)
                  .layoutWeight(1)
                Text(this.calibratedBpText()).fontSize(14).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_PURPLE)
                Text(` ${this.bpCalib.sysOffset >= 0 ? '+' : ''}${this.bpCalib.sysOffset}` +
                  `/${this.bpCalib.diaOffset}`)
                  .fontSize(9).fontColor(COLOR_SUB)
              }
              .width('100%')
              Row() {
                Text($r('app.string.h2_bp_confidence')).fontSize(10).fontColor(COLOR_SUB)
                  .layoutWeight(1)
                Text(BpCalibration.confidenceStars(this.bpCalib)).fontSize(12)
                  .fontColor(COLOR_PURPLE)
              }
              .width('100%')
            }
            Row({ space: 8 }) {
              TextInput({ placeholder: this.textOf($r('app.string.h2_bp_calib_ref_sys')), text: this.calibRefSys })
                .onChange((v: string) => { this.calibRefSys = v; }).height(36).fontSize(11).layoutWeight(1)
              TextInput({ placeholder: this.textOf($r('app.string.h2_bp_calib_ref_dia')), text: this.calibRefDia })
                .onChange((v: string) => { this.calibRefDia = v; }).height(36).fontSize(11).layoutWeight(1)
            }
            .width('100%')
            Row({ space: 8 }) {
              Button($r('app.string.h2_bp_calib_apply')).height(36).layoutWeight(1).fontSize(11)
                .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
                .enabled(!this.calibSaving)
                .onClick(() => { this.applyBpCalibration(); })
              Button($r('app.string.h2_bp_calib_clear')).height(36).layoutWeight(1).fontSize(11)
                .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
                .onClick(() => { this.clearBpCalibration(); })
            }
            .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        }
        Row({ space: 10 }) {
          Button($r('app.string.h2_ai_followup')).height(42).layoutWeight(1).fontSize(12)

            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.openMetricAi(this.extraMetricType, this.extraMetricLabel); })
          Button($r('app.string.h2_health_status_title')).height(42).layoutWeight(1).fontSize(12)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.openHealthStatus(false); })
        }
        .width('100%')
        Column({ space: 4 }) {
          Text($r('app.string.hp_wearable_caveat')).fontSize(9).fontColor(COLOR_SUB)
            .lineHeight(14)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
        Text($r('app.string.h2_metric_source_note'))
          .fontSize(9).fontColor(COLOR_SUB)
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 生理期页 =====================

  @Builder
  private womenView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'home'; })
          Column({ space: 2 }) {
            Text('WOMEN HEALTH').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h2_women_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.h2_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.openWomen(); })
        }
        .width('100%').padding({ top: 14 })
        Column({ space: 8 }) {
          AiProgressRow({ running: this.womenLoading, template: this.textOf($r('app.string.an_loading')) })
          if (this.womenStatusText.length > 0) {
            Text(this.womenStatusText).fontSize(12).fontColor(COLOR_INK)
          }
          if (this.womenDetailText.length > 0) {
            Text(this.womenDetailText).fontSize(11).fontColor(COLOR_INK)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Button($r('app.string.h2_women_ai')).width('100%').height(44)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF').fontSize(12)
          .onClick(() => {
            this.input = '我最近生理期不太规律，想了解日常调理方法与需要就医的信号。';
            this.page = 'chat';
          })
        Text($r('app.string.h2_women_note'))
          .fontSize(9).fontColor(COLOR_SUB)
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 异常提醒与后台监测设置页 =====================

  @Builder
  private monitorView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'settings'; })
          Column({ space: 2 }) {
            Text('MONITOR').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h2_monitor_entry')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').padding({ top: 14 })
        Column({ space: 8 }) {
          Text($r('app.string.h2_notifications')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text($r('app.string.h2_monitor_alert_rules'))
            .fontSize(10).fontColor(COLOR_SUB)
          Text(this.notifyEnabled ? this.textOf($r('app.string.h2_notify_on')) :
            this.textOf($r('app.string.h2_notify_off')))
            .fontSize(11).fontColor(this.notifyEnabled ? COLOR_GREEN : COLOR_ORANGE)
          Button(this.notifyEnabled ? $r('app.string.h2_recheck_notify') :
            $r('app.string.h2_enable_notify')).height(40).width('100%').fontSize(12)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .onClick(() => { this.requestNotificationPermission(); })
          Button($r('app.string.h2_check_once')).height(38).width('100%').fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.runMonitorTick(); })
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Column({ space: 8 }) {
          Text($r('app.string.h2_bg_monitor')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text($r('app.string.h2_monitor_bg_desc'))
            .fontSize(10).fontColor(COLOR_SUB)
          Text(this.monitorStatus.length > 0 ? this.monitorStatus :
            (this.bgRunning ? this.textOf($r('app.string.h2_bg_on')) :
              this.textOf($r('app.string.h2_bg_off'))))
            .fontSize(11).fontColor(this.bgRunning ? COLOR_GREEN : COLOR_SUB)
          Button(this.bgRunning ? $r('app.string.h2_stop_bg') : $r('app.string.h2_start_bg')).height(40).width('100%').fontSize(12)
            .backgroundColor(this.bgRunning ? '#FFF1E8' : COLOR_PURPLE)
            .fontColor(this.bgRunning ? '#D95F1A' : '#FFFFFF')
            .onClick(() => { this.toggleBackgroundMonitor(); })
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Text($r('app.string.h2_monitor_bg_note'))
          .fontSize(9).fontColor(COLOR_SUB)
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 加入家庭（邀请码申请） =====================

  @Builder
  private inviteJoinView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'family'; })
          Column({ space: 2 }) {
            Text('JOIN FAMILY').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h3_join_title')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').padding({ top: 14 })
        Text($r('app.string.h3_join_subtitle')).fontSize(11).fontColor(COLOR_SUB)
        Column({ space: 8 }) {
          TextInput({ placeholder: $r('app.string.h3_invite_code'), text: this.joinCode })
            .onChange((v: string) => { this.joinCode = v.toUpperCase(); })
            .height(44).fontSize(13)
          Button(this.joinSubmitting ? $r('app.string.h3_join_submitting') : $r('app.string.h3_submit_join'))
            .height(44).width('100%').fontSize(13)
            .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
            .enabled(!this.joinSubmitting)
            .onClick(() => { this.submitJoinRequest(); })
          if (this.joinStatusText.length > 0) {
            Text(this.joinStatusText).fontSize(11)
              .fontColor(this.joinStatusTone === 'ok' ? COLOR_GREEN :
                (this.joinStatusTone === 'error' ? COLOR_RED : COLOR_ORANGE))
          }
          Text($r('app.string.h3_code_hint')).fontSize(9).fontColor(COLOR_SUB)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 8 }) {
          Text($r('app.string.h3_my_requests')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          AiProgressRow({ running: this.myInviteLoading, template: this.textOf($r('app.string.an_loading')) })
          if (!this.myInviteLoading && this.myInviteRequests.length === 0) {
            Text($r('app.string.h3_join_none')).fontSize(11).fontColor(COLOR_SUB)
          } else if (this.myInviteRequests.length > 0) {
            ForEach(this.myInviteRequests, (request: MyInviteRequestItem) => {
              Row() {
                Column({ space: 2 }) {
                  Text(request.family_name ?? '--').fontSize(12).fontWeight(FontWeight.Bold)
                    .fontColor(COLOR_INK)
                  Text(request.created_at ?? '').fontSize(9).fontColor(COLOR_SUB)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text(this.inviteStatusLabel(request.status ?? '')).fontSize(10)
                  .fontColor(this.inviteStatusColor(request.status ?? ''))
              }
              .width('100%').padding({ top: 6, bottom: 6 })
            }, (request: MyInviteRequestItem, index: number) => `${request.request_id ?? ''}-${index}`)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Button($r('app.string.h3_go_review')).height(40).width('100%').fontSize(12)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.openInviteReview(); })
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 加入申请审核（家庭创建者） =====================

  @Builder
  private inviteReviewView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'family'; })
          Column({ space: 2 }) {
            Text('REVIEW').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h3_review_title')).fontSize(20).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.h3_review_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadInviteRequests(); })
        }
        .width('100%').padding({ top: 14 })
        Text(this.textOf($r('app.string.h3_review_pending_count')) + ` ${this.inviteRequests.length}`)
          .fontSize(11).fontColor(COLOR_SUB)
        AiProgressRow({ running: this.inviteRequestsLoading, template: this.textOf($r('app.string.an_loading')) })
        if (!this.inviteRequestsLoading && this.inviteRequestsError.length > 0) {
          Text(this.inviteRequestsError).fontSize(11).fontColor(COLOR_RED)
          Button($r('app.string.h3_review_refresh')).height(36).width('100%').fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadInviteRequests(); })
        } else if (this.inviteRequests.length === 0) {
          Column({ space: 6 }) {
            Text($r('app.string.h3_review_empty')).fontSize(12).fontColor(COLOR_SUB)
          }
          .alignItems(HorizontalAlign.Start)
          .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        } else {
          ForEach(this.inviteRequests, (request: InviteRequestItem) => {
            Column({ space: 6 }) {
              Row() {
                Text(request.display_name ?? '--').fontSize(14).fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_INK).layoutWeight(1)
                Text(request.family_name ?? '').fontSize(9).fontColor(COLOR_SUB)
              }
              .width('100%')
              Text(this.inviteRequestMeta(request)).fontSize(10).fontColor(COLOR_SUB)
              Text(this.inviteRequestTime(request)).fontSize(9).fontColor(COLOR_SUB)
              Row({ space: 8 }) {
                Button($r('app.string.h3_approve')).height(34).layoutWeight(1).fontSize(11)
                  .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
                  .enabled(this.inviteReviewBusy.length === 0)
                  .onClick(() => { this.reviewInvite(request.request_id ?? '', true); })
                Button($r('app.string.h3_reject')).height(34).layoutWeight(1).fontSize(11)
                  .backgroundColor('#FFF1E8').fontColor('#D95F1A')
                  .enabled(this.inviteReviewBusy.length === 0)
                  .onClick(() => { this.reviewInvite(request.request_id ?? '', false); })
              }
              .width('100%')
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }, (request: InviteRequestItem, index: number) => `${request.request_id ?? ''}-${index}`)
        }
        if (!this.notifyEnabled) {
          Button($r('app.string.h2_enable_notify')).height(38).width('100%').fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.requestNotificationPermission(); })
        }
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 晨起问候弹层 =====================

  @Builder
  private morningSheet(): void {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%').height('100%').backgroundColor('#66000000')
        .onClick(() => { this.closeMorningGreeting(); })
      Scroll() {
        Column({ space: 10 }) {
          Row() {
            Text('AI MORNING CARE').fontSize(9).fontColor(COLOR_SUB).layoutWeight(1)
            Text($r('app.string.h6_close')).fontSize(11).fontColor(COLOR_PURPLE)
              .onClick(() => { this.closeMorningGreeting(); })
          }
          .width('100%')
          Text(`${this.morning.greeting ?? ''}，${this.morning.member_name ?? ''}`)
            .fontSize(22).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text(this.morning.date ?? '').fontSize(10).fontColor(COLOR_SUB)
          if ((this.morning.status_lines ?? []).length > 0) {
            Text($r('app.string.h6_status_title')).fontSize(12).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE)
            ForEach(this.morning.status_lines ?? [], (line: string) => {
              Text(`· ${line}`).fontSize(12).fontColor(COLOR_INK)
            }, (line: string, index: number) => `s-${index}`)
          }
          if ((this.morning.advice ?? []).length > 0) {
            Text($r('app.string.h6_advice_title')).fontSize(12).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE).padding({ top: 6 })
            ForEach(this.morning.advice ?? [], (line: string, index: number) => {
              Text(`${index + 1}. ${line}`).fontSize(12).fontColor(COLOR_INK)
            }, (line: string, index: number) => `a-${index}`)
          }
          Row({ space: 6 }) {
            Checkbox({ name: 'morningVoice' }).select(this.morningVoiceEnabled)
              .onChange((value: boolean) => { this.setMorningVoice(value); })
            Text($r('app.string.h6_voice_toggle')).fontSize(12).fontColor(COLOR_INK)
              .onClick(() => { this.setMorningVoice(!this.morningVoiceEnabled); })
          }
          .width('100%').padding({ top: 8 })
          Text($r('app.string.h6_voice_hint')).fontSize(9).fontColor(COLOR_SUB)
          Row({ space: 10 }) {
            Button($r('app.string.g_open')).height(42).layoutWeight(1).fontSize(12)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.closeMorningGreeting(); this.openDailyGuidance(); })
            Button($r('app.string.h6_got_it')).height(42).layoutWeight(1).fontSize(12)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .onClick(() => { this.closeMorningGreeting(); })
          }
          .width('100%').padding({ top: 6 })
        }
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 22, right: 22, top: 20, bottom: 30 })
        .width('100%').backgroundColor(COLOR_CARD)
        .borderRadius({ topLeft: 24, topRight: 24 })
      }
      .width('100%').constraintSize({ maxHeight: '82%' }).scrollBar(BarState.Off)
    }
    .width('100%').height('100%')
  }

  // ===================== 每日提醒页 =====================

  @Builder
  private dailyCareView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'home'; })
          Column({ space: 2 }) {
            Text('DAILY CARE').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h6_daily_care_entry')).fontSize(20).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.h6_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadTodayReminders(); this.checkNapDetection(); })
        }
        .width('100%').padding({ top: 14 })
        Button($r('app.string.r_guidance_entry')).height(40).width('100%').fontSize(12)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.openDailyGuidance(); })
        if (this.systemReminderStatus.length > 0) {
          Text(this.systemReminderStatus).fontSize(9).fontColor(COLOR_SUB)
        }
        Row() {
          Text($r('app.string.h6_sleep_state')).fontSize(11).fontColor(COLOR_SUB).layoutWeight(1)
          Text(this.sleepModeToday ? $r('app.string.h6_sleep_on_short') : $r('app.string.h6_sleep_off_short'))
            .fontSize(11).fontColor(this.sleepModeToday ? COLOR_GREEN : COLOR_ORANGE)
        }
        .width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)
        Row() {
          Text($r('app.string.h6_nap_state')).fontSize(11).fontColor(COLOR_SUB).layoutWeight(1)
          Text(this.napDetected ? $r('app.string.h6_nap_detected_short') : $r('app.string.h6_nap_none'))
            .fontSize(11).fontColor(this.napDetected ? COLOR_GREEN : COLOR_SUB)
        }
        .width('100%').padding(14).backgroundColor(COLOR_CARD).borderRadius(16)
        Column({ space: 8 }) {
          Text($r('app.string.h6_reminders')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          AiProgressRow({ running: this.remindersLoading, template: this.textOf($r('app.string.an_loading')) })
          if (!this.remindersLoading && this.dailyReminders.length === 0) {
            Text($r('app.string.h6_no_reminders')).fontSize(11).fontColor(COLOR_SUB)
          } else if (this.dailyReminders.length > 0) {
            ForEach(this.dailyReminders, (item: ReminderItem) => {
              Column({ space: 6 }) {
                Row() {
                  Text(item.time ?? '').fontSize(13).fontWeight(FontWeight.Bold)
                    .fontColor(COLOR_PURPLE).width(56)
                  Text(item.title ?? '').fontSize(13).fontWeight(FontWeight.Bold)
                    .fontColor(COLOR_INK).layoutWeight(1)
                }
                .width('100%')
                if ((item.body ?? '').length > 0) {
                  Text(item.body ?? '').fontSize(10).fontColor(COLOR_SUB)
                }
                Row({ space: 6 }) {
                  Button($r('app.string.h6_done')).height(30).layoutWeight(1).fontSize(10)
                    .backgroundColor('#E8F7EF').fontColor('#2E6B57')
                    .onClick(() => { this.handleReminderAction('done', item.id ?? '', item.checkin ?? ''); })
                  Button($r('app.string.h6_snooze')).height(30).layoutWeight(1).fontSize(10)
                    .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
                    .onClick(() => { this.handleReminderAction('snooze', item.id ?? '', item.checkin ?? ''); })
                  if ((item.kind ?? '') === 'sleep' || (item.kind ?? '') === 'wind_down') {
                    Button($r('app.string.h6_sleep_toggle')).height(30).layoutWeight(1).fontSize(10)
                      .backgroundColor('#FFF1E8').fontColor('#B65A1C')
                      .onClick(() => { this.handleReminderAction('sleep', item.id ?? '', item.checkin ?? ''); })
                  }
                }
                .width('100%')
              }
              .alignItems(HorizontalAlign.Start)
              .padding(12).width('100%').backgroundColor(COLOR_CARD).borderRadius(14)
            }, (item: ReminderItem, index: number) => `${item.id ?? ''}-${index}`)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(14).width('100%').backgroundColor('#FAF9FF').borderRadius(20)
        if (!this.notifyEnabled) {
          Button($r('app.string.h2_enable_notify')).height(38).width('100%').fontSize(11)
            .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
            .onClick(() => { this.requestNotificationPermission(); })
        }
        Text($r('app.string.h6_reminder_note')).fontSize(9).fontColor(COLOR_SUB)
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 推荐有礼 =====================

  @Builder
  private referralView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text('SHARE & REWARD').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h6_referral_title')).fontSize(20).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').padding({ top: 14 })
        Text('分享 App 给好友，好友用推荐码注册成功，你得 10 积分；好友得 7 天试用。')
          .fontSize(10).fontColor(COLOR_INK).lineHeight(16)
        Column({ space: 4 }) {
          Text('活动规则').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          Text('· 邀请新用户注册成功，推荐人获得 10 积分').fontSize(9).fontColor(COLOR_INK)
          Text('· 1 积分可兑换 1 元人民币（兑换功能后续开放）').fontSize(9).fontColor(COLOR_INK)
          Text('· 新用户注册成功可获得 7 天试用，无需加入家庭、无需审核').fontSize(9).fontColor(COLOR_INK)
          Text('· 同一新用户仅计一次，禁止自荐与重复注册').fontSize(9).fontColor(COLOR_INK)
          Text('积分与试用由平台规则提供，最终解释权归平台所有。').fontSize(8).fontColor(COLOR_MUTED)
        }.alignItems(HorizontalAlign.Start).padding(14).width('100%')
        .backgroundColor(COLOR_CARD).borderRadius(16)
        Column({ space: 8 }) {
          Text($r('app.string.h6_referral_code')).fontSize(10).fontColor(COLOR_SUB)
          Text((this.referral.code ?? '').length > 0 ? (this.referral.code ?? '') : '------')
            .fontSize(30).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
          Text(this.referral.share_url ?? '').fontSize(9).fontColor(COLOR_SUB).maxLines(2)
          if (this.referralQr !== undefined) {
            Text($r('app.string.f_qr')).fontSize(10).fontColor(COLOR_SUB).padding({ top: 6 })
            Image(this.referralQr).width(168).height(168)
          }
          Row({ space: 10 }) {
            Button($r('app.string.h6_copy_referral')).height(40).layoutWeight(1).fontSize(12)
              .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
              .onClick(() => { this.copyReferral(); })
            Button($r('app.string.f_share')).height(40).layoutWeight(1).fontSize(12)
              .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
              .enabled(!this.shareBusy)
              .onClick(() => { this.shareReferral(); })
          }
          .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Row({ space: 12 }) {
          Column({ space: 2 }) {
            Text(`${this.referral.invited_count ?? 0}`).fontSize(22).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
            Text($r('app.string.h6_invited')).fontSize(9).fontColor(COLOR_SUB)
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)
          Column({ space: 2 }) {
            Text(`${this.referral.points_balance ?? 0} ≈ ¥${this.referral.points_value_cny ?? 0}`)
              .fontSize(18).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            Text($r('app.string.h6_points')).fontSize(9).fontColor(COLOR_SUB)
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Center)
        }
        .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Column({ space: 8 }) {
          Text($r('app.string.h6_invitees')).fontSize(14).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
          AiProgressRow({ running: this.referralLoading, template: this.textOf($r('app.string.an_loading')) })
          if (!this.referralLoading && this.referralInvitees.length === 0) {
            Text($r('app.string.h6_no_invitees')).fontSize(11).fontColor(COLOR_SUB)
          } else if (this.referralInvitees.length > 0) {
            ForEach(this.referralInvitees, (invitee: ReferralInvitee) => {
              Row() {
                Column({ space: 2 }) {
                  Text(invitee.invitee_name ?? '--').fontSize(12).fontWeight(FontWeight.Bold)
                    .fontColor(COLOR_INK)
                  Text(this.formatMetricTime(invitee.created_at ?? '')).fontSize(9)
                    .fontColor(COLOR_SUB)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text(`+${invitee.points_awarded ?? 0}`).fontSize(11).fontColor(COLOR_PURPLE)
              }
              .width('100%').padding({ top: 6, bottom: 6 })
            }, (invitee: ReferralInvitee, index: number) => `${invitee.created_at ?? ''}-${index}`)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Text($r('app.string.h6_referral_rules')).fontSize(10).fontColor(COLOR_SUB)
        Text('https://tend.ldityun.com/referral').fontSize(9).fontColor(COLOR_SUB)
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 每日问候语设置 =====================

  @Builder
  private morningSettingsView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = 'me'; })
          Column({ space: 2 }) {
            Text('MORNING CARE').fontSize(9).fontColor(COLOR_SUB)
            Text($r('app.string.h6_morning_settings')).fontSize(20).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').padding({ top: 14 })
        Text($r('app.string.h6_morning_settings_desc')).fontSize(11).fontColor(COLOR_SUB)
        Text('每天 05:00–11:00 首次打开 App 时，AI 康养师会结合最近睡眠、心率/血氧、近期复查安排，'
          + '给出一句今天的专业重点和建议；默认语音播报，可在此关闭。')
          .fontSize(10).fontColor(COLOR_INK).lineHeight(16)
        Row() {
          Column({ space: 2 }) {
            Text($r('app.string.h6_voice_toggle')).fontSize(14).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
            Text($r('app.string.h6_voice_hint')).fontSize(9).fontColor(COLOR_SUB)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.morningVoiceEnabled })
            .onChange((isOn: boolean) => { this.setMorningVoice(isOn); })
        }
        .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Button(this.morningPreviewBusy ? $r('app.string.h6_previewing') : $r('app.string.h6_preview'))
          .height(42).width('100%').fontSize(12)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .enabled(!this.morningPreviewBusy)
          .onClick(() => { this.previewMorningVoice(); })
        Button($r('app.string.h6_preview_popup')).height(40).width('100%').fontSize(11)
          .backgroundColor('#F4F2FF').fontColor(COLOR_PURPLE)
          .onClick(() => { this.maybeShowMorningGreeting(true); })
        Text($r('app.string.t_lang_note')).fontSize(9).fontColor(COLOR_SUB)
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 加入申请待审核首页 =====================

  @Builder
  private pendingHomeView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text($r('app.string.h6_pending_title')).fontSize(22).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK)
        }
        .width('100%').padding({ top: 30 })
        Column({ space: 8 }) {
          Text($r('app.string.h6_pending_family')).fontSize(11).fontColor(COLOR_SUB)
          Text(this.pendingFamilyName.length > 0 ? this.pendingFamilyName : '--')
            .fontSize(20).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
          Text($r('app.string.h6_pending_desc')).fontSize(12).fontColor(COLOR_INK)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(18).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
        Button($r('app.string.h6_pending_refresh')).height(42).width('100%').fontSize(12)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.checkMyInviteStatusAndNotify(); })
        Button($r('app.string.h6_pending_reapply')).height(40).width('100%').fontSize(11)
          .backgroundColor('#FFF1F0').fontColor('#B42318')
          .onClick(() => { this.openInviteJoin(''); })
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  // ===================== 三列日期选择 =====================

  @Builder
  private datePickerSheet(): void {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%').height('100%').backgroundColor('#66000000')
        .onClick(() => { this.showDatePicker = false; })
      Column({ space: 10 }) {
        Row() {
          Text($r('app.string.h6_date_picker_title')).fontSize(16).fontWeight(FontWeight.Bold)
            .fontColor(COLOR_INK).layoutWeight(1)
          Text($r('app.string.h6_cancel')).fontSize(12).fontColor(COLOR_SUB)
            .onClick(() => { this.showDatePicker = false; })
        }
        .width('100%')
        Row() {
          TextPicker({ range: [this.pickerYears, this.pickerMonths, this.pickerDays],
            value: this.pickerValue })
            .width('100%').height(190)
            .onChange((value: string | string[]) => {
              if (typeof value === 'string') return;
              const values: string[] = value;
              this.pickerValue = values;
              if (values.length >= 3) {
                this.buildPickerRanges(Number(values[0]), Number(values[1]));
              }
            })
        }
        .width('100%')
        Button($r('app.string.h6_confirm')).height(42).width('100%').fontSize(13)
          .backgroundColor(COLOR_PURPLE).fontColor('#FFFFFF')
          .onClick(() => { this.confirmDatePicker(); })
      }
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 20, right: 20, top: 18, bottom: 28 })
      .width('100%').backgroundColor(COLOR_CARD)
      .borderRadius({ topLeft: 24, topRight: 24 })
    }
    .width('100%').height('100%')
  }

  // ===================== 完整康养准则页 =====================

  @Builder
  private guidanceView(): void {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('‹').fontSize(28).fontColor(COLOR_INK).width(36)
            .onClick(() => { this.page = this.guidanceBackPage || 'dailyCare'; })
          Column({ space: 2 }) {
            Text("TODAY'S CARE PLAN").fontSize(9).fontColor(COLOR_SUB)
            Text('今日康养方案').fontSize(20).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_INK)
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Text($r('app.string.g_refresh')).fontSize(11).fontColor(COLOR_PURPLE)
            .onClick(() => { this.loadGuidance(true); })
        }
        .width('100%').padding({ top: 14 })
        if (this.guidanceNotice.length > 0) {
          Text(this.guidanceNotice).fontSize(11).fontColor(COLOR_SUB)
        }
        AiProgressRow({ running: this.guidanceLoading, template: this.textOf($r('app.string.an_guidance')) })
        if (!this.guidanceLoading && this.guidanceError.length > 0) {
          Text(this.guidanceError).fontSize(11).fontColor(COLOR_RED)
        } else if (!this.guidanceLoading) {
          Column({ space: 6 }) {
            Text(this.guidanceSlotTag()).fontSize(10).fontWeight(FontWeight.Medium)
              .fontColor(COLOR_PURPLE_DEEP)
            Text(this.guidance.date ?? '').fontSize(9).fontColor(COLOR_SUB)
            Text(this.guidance.headline ?? this.textOf($r('app.string.g_headline')))
              .fontSize(18).fontWeight(FontWeight.Bold).fontColor(COLOR_PURPLE)
            if (this.guidanceUpdatedLabel().length > 0) {
              Text(this.guidanceUpdatedLabel()).fontSize(9).fontColor(COLOR_MUTED)
            }
          }
          .alignItems(HorizontalAlign.Start)
          .padding(16).width('100%').backgroundColor(COLOR_CARD).borderRadius(20)
          if ((this.guidance.basis ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.g_basis')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              ForEach(this.guidance.basis ?? [], (line: string) => {
                Text(`· ${line}`).fontSize(12).fontColor(COLOR_INK)
              }, (line: string, index: number) => `gb-${index}`)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if (this.guidanceAdviceRows().length > 0) {
            Column({ space: 6 }) {
              Text($r('app.string.hp_gd_ai_tag')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              ForEach(this.guidanceAdviceRows(), (advice: GuidanceAdvice) => {
                Column() {
                  if ((advice.title ?? '').length > 0) {
                    Text(advice.title ?? '').fontSize(11).fontWeight(FontWeight.Bold)
                      .fontColor(COLOR_PURPLE_DEEP)
                  }
                  if ((advice.body ?? '').length > 0) {
                    Text(advice.body ?? '').fontSize(12).fontColor(COLOR_INK).lineHeight(18)
                      .margin({ top: 2 })
                  }
                }.alignItems(HorizontalAlign.Start).width('100%')
              }, (advice: GuidanceAdvice, index: number) => `gv-adv-${index}`)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if ((this.guidance.exercise ?? '').length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.g_exercise')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              Text(this.guidance.exercise ?? '').fontSize(12).fontColor(COLOR_INK)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if (this.guidance.meals) {
            Column({ space: 6 }) {
              Text($r('app.string.g_meals')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              Row() {
                Text($r('app.string.g_breakfast')).fontSize(11).fontColor(COLOR_SUB).width(60)
                Text(this.guidance.meals?.breakfast ?? '--').fontSize(11).fontColor(COLOR_INK)
                  .layoutWeight(1)
              }
              .width('100%')
              Row() {
                Text($r('app.string.g_lunch')).fontSize(11).fontColor(COLOR_SUB).width(60)
                Text(this.guidance.meals?.lunch ?? '--').fontSize(11).fontColor(COLOR_INK)
                  .layoutWeight(1)
              }
              .width('100%')
              Row() {
                Text($r('app.string.g_dinner')).fontSize(11).fontColor(COLOR_SUB).width(60)
                Text(this.guidance.meals?.dinner ?? '--').fontSize(11).fontColor(COLOR_INK)
                  .layoutWeight(1)
              }
              .width('100%')
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if ((this.guidance.energy ?? '').length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.g_energy')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              Text(this.guidance.energy ?? '').fontSize(12).fontColor(COLOR_INK)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if ((this.guidance.personalization ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.hp_benefit_seats')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE)
              ForEach(this.guidance.personalization ?? [], (line: string) => {
                Text(`· ${line}`).fontSize(12).fontColor(COLOR_INK).lineHeight(18)
              }, (line: string, index: number) => `gp-${index}`)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if ((this.guidance.avoid ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.g_avoid')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_ORANGE)
              ForEach(this.guidance.avoid ?? [], (line: string) => {
                Text(`· ${line}`).fontSize(12).fontColor(COLOR_INK)
              }, (line: string, index: number) => `ga-${index}`)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if ((this.guidance.taboo ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.g_taboo')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_ORANGE)
              ForEach(this.guidance.taboo ?? [], (line: string) => {
                Text(`· ${line}`).fontSize(12).fontColor(COLOR_INK)
              }, (line: string, index: number) => `gt-${index}`)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          if ((this.guidance.watch ?? []).length > 0) {
            Column({ space: 4 }) {
              Text($r('app.string.g_watch')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_ORANGE)
              ForEach(this.guidance.watch ?? [], (line: string) => {
                Text(`· ${line}`).fontSize(12).fontColor(COLOR_INK)
              }, (line: string, index: number) => `gw-${index}`)
            }
            .alignItems(HorizontalAlign.Start)
            .padding(14).width('100%').backgroundColor(COLOR_CARD).borderRadius(16)
          }
          Text((this.guidance.disclaimer ?? '').length > 0 ? (this.guidance.disclaimer ?? '') :
            this.textOf($r('app.string.g_disclaimer')))
            .fontSize(9).fontColor(COLOR_SUB)
        }
      }
      .padding({ left: 16, right: 16, bottom: 90 })
    }
    .height('100%').width('100%').backgroundColor(COLOR_BG)
  }

  @Builder
  private riskDetailCard(item: CheckupRiskDetailItem): void {
    Column({ space: 3 }) {
      Row({ space: 6 }) {
        Text((item.name ?? '').length > 0 ? (item.name ?? '') : '--').fontSize(12)
          .fontWeight(FontWeight.Bold).fontColor(COLOR_INK).layoutWeight(1)
        if ((item.risk_label ?? item.risk ?? item.risk_level ?? '').length > 0) {
          Text((item.risk_label ?? '').length > 0 ? (item.risk_label ?? '') :
            this.textOf($r('app.string.c_risk_pending'))).fontSize(9).fontColor('#FFFFFF')
            .backgroundColor(this.riskLevelColor(
              this.normalizeRiskLevel(item.risk ?? item.risk_level ?? '')))
            .padding({ left: 8, right: 8, top: 2, bottom: 2 }).borderRadius(8)
        }
        if (item.verified === false) {
          Text($r('app.string.rp_unverified')).fontSize(9).fontColor(COLOR_HERMES)
            .backgroundColor('#FFF1E8').padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(8)
        }
      }.width('100%')
      if ((item.value ?? '').length > 0) {
        Text(`${item.value ?? ''}${(item.unit ?? '').length > 0 ? ' ' + (item.unit ?? '') : ''}`)
          .fontSize(14).fontWeight(FontWeight.Bold)
          .fontColor(this.riskLevelColor(this.normalizeRiskLevel(item.risk ?? item.risk_level ?? '')))
      }
      if ((item.reference ?? '').length > 0) {
        Text(`${this.textOf($r('app.string.rp_reference'))} ${item.reference ?? ''}`)
          .fontSize(9).fontColor(COLOR_SUB)
      }
      if ((item.status ?? '').length > 0) {
        Text(item.status ?? '').fontSize(9).fontColor(COLOR_SUB)
      }
      if ((item.meaning ?? '').length > 0) {
        Text(`${this.textOf($r('app.string.rp_meaning'))} ${item.meaning ?? ''}`)
          .fontSize(11).fontColor(COLOR_INK)
      }
      if ((item.advice ?? '').length > 0) {
        Text(`${this.textOf($r('app.string.rp_advice'))} ${item.advice ?? ''}`)
          .fontSize(11).fontColor(COLOR_PURPLE)
      }
      if ((item.evidence ?? '').length > 0) {
        Text(`“${item.evidence ?? ''}”`).fontSize(9).fontColor(COLOR_MUTED)
      }
      if ((item.population_comparison ?? '').length > 0) {
        Text($r('app.string.c_cohort_compare')).fontSize(10).fontWeight(FontWeight.Bold)
          .fontColor(COLOR_PURPLE).padding({ top: 4 })
        Text(item.population_comparison ?? '').fontSize(10).lineHeight(16).fontColor(COLOR_INK)
      }
      if ((item.trend_outlook ?? '').length > 0) {
        Text($r('app.string.c_cohort_trend')).fontSize(10).fontWeight(FontWeight.Bold)
          .fontColor(COLOR_PURPLE).padding({ top: 4 })
        Text(item.trend_outlook ?? '').fontSize(10).lineHeight(16).fontColor(COLOR_INK)
      }
      if ((item.control_guidance ?? '').length > 0) {
        Text($r('app.string.c_cohort_control')).fontSize(10).fontWeight(FontWeight.Bold)
          .fontColor(COLOR_PURPLE).padding({ top: 4 })
        Text(item.control_guidance ?? '').fontSize(10).lineHeight(16).fontColor(COLOR_INK)
      }
      if ((item.cohort_disclaimer ?? '').length > 0) {
        Text(item.cohort_disclaimer ?? '').fontSize(9).fontColor(COLOR_MUTED)
          .padding({ top: 3 })
      }
    }
    .alignItems(HorizontalAlign.Start).padding(10).width('100%')
    .backgroundColor('#FAF9FF').borderRadius(12)
    .margin({ top: 6 })
  }

  @Builder
  private riskBadge(analysis: CheckupAnalysis): void {
    Text(this.riskLabelOf(analysis)).fontSize(9).fontColor('#FFFFFF')
      .backgroundColor(this.riskColorOf(analysis))
      .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(8)
  }

  @Builder
  private checkupAnalysisSheet(): void {
    Stack({ alignContent: Alignment.Bottom }) {
      Column().width('100%').height('100%').backgroundColor('#66000000')
        .onClick(() => { this.showCheckupAnalysis = false; })
      Scroll() {
        Column({ space: 8 }) {
          Row() {
            Column({ space: 2 }) {
              Text('MEDICAL REPORT INTERPRETATION').fontSize(9).fontColor(COLOR_SUB)
              Text($r('app.string.c_analysis_title')).fontSize(18).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_INK)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Text($r('app.string.c_close')).fontSize(12).fontColor(COLOR_PURPLE)
              .onClick(() => { this.showCheckupAnalysis = false; })
          }.width('100%')
          if (this.checkupAnalysisTitle.length > 0) {
            Text(this.checkupAnalysisTitle).fontSize(11).fontColor(COLOR_SUB)
          }
          Text(this.tpl($r('app.string.c_overall'), [`${this.riskLabelOf(this.checkupAnalysis)}`]))
            .fontSize(14).fontWeight(FontWeight.Bold)
            .fontColor(this.riskColorOf(this.checkupAnalysis))
          if ((this.checkupAnalysis.risk_summary ?? '').length > 0) {
            Text(this.checkupAnalysis.risk_summary ?? '').fontSize(12).fontColor(COLOR_INK)
          }
          if ((this.checkupAnalysis.cohort_summary ?? '').length > 0) {
            Text(this.checkupAnalysis.cohort_summary ?? '').fontSize(11).lineHeight(17)
              .fontColor(COLOR_INK).padding({ top: 4 })
          }
          if ((this.checkupAnalysis.cohort_disclaimer ?? '').length > 0) {
            Text(`${this.textOf($r('app.string.c_cohort_note'))} ${this.checkupAnalysis.cohort_disclaimer ?? ''}`)
              .fontSize(9).fontColor(COLOR_MUTED).padding({ top: 2 })
          }
          if ((this.checkupAnalysis.risk_detail_items ?? []).length > 0) {
            Text($r('app.string.rp_key_items')).fontSize(12).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE).padding({ top: 8 })
            ForEach(this.checkupAnalysis.risk_detail_items ?? [],
              (item: CheckupRiskDetailItem) => {
                this.riskDetailCard(item)
              }, (item: CheckupRiskDetailItem, index: number) => `rd-${index}`)
          } else {
            if ((this.checkupAnalysis.risk_detail ?? '').length > 0) {
              Text(this.checkupAnalysis.risk_detail ?? '').fontSize(11).fontColor(COLOR_INK)
            }
            if ((this.checkupAnalysis.item_analyses ?? []).length > 0) {
              Text($r('app.string.c_item_analysis')).fontSize(12).fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PURPLE).padding({ top: 8 })
              ForEach(this.checkupAnalysis.item_analyses ?? [], (item: CheckupItemAnalysis, index: number) => {
                Column({ space: 3 }) {
                  Text(this.tpl($r('app.string.c_item_line'), [`${item.name ?? ''}`, `${item.value ?? ''}`,
                    `${item.unit ?? ''}`, `${item.status ?? ''}`]))
                    .fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_INK)
                  if ((item.reference ?? '').length > 0) {
                    Text(this.tpl($r('app.string.c_reference'), [`${item.reference ?? ''}`]))
                      .fontSize(10).fontColor(COLOR_SUB)
                  }
                  if ((item.meaning ?? '').length > 0) {
                    Text(item.meaning ?? '').fontSize(11).fontColor(COLOR_INK)
                  }
                  if ((item.advice ?? '').length > 0) {
                    Text(this.tpl($r('app.string.c_item_advice'), [`${item.advice ?? ''}`]))
                      .fontSize(11).fontColor(COLOR_PURPLE)
                  }
                  if ((item.population_comparison ?? '').length > 0) {
                    Text($r('app.string.c_cohort_compare')).fontSize(10).fontWeight(FontWeight.Bold)
                      .fontColor(COLOR_PURPLE).padding({ top: 4 })
                    Text(item.population_comparison ?? '').fontSize(10).lineHeight(16)
                      .fontColor(COLOR_INK)
                  }
                  if ((item.trend_outlook ?? '').length > 0) {
                    Text($r('app.string.c_cohort_trend')).fontSize(10).fontWeight(FontWeight.Bold)
                      .fontColor(COLOR_PURPLE).padding({ top: 4 })
                    Text(item.trend_outlook ?? '').fontSize(10).lineHeight(16)
                      .fontColor(COLOR_INK)
                  }
                  if ((item.control_guidance ?? '').length > 0) {
                    Text($r('app.string.c_cohort_control')).fontSize(10).fontWeight(FontWeight.Bold)
                      .fontColor(COLOR_PURPLE).padding({ top: 4 })
                    Text(item.control_guidance ?? '').fontSize(10).lineHeight(16)
                      .fontColor(COLOR_INK)
                  }
                  if ((item.cohort_disclaimer ?? '').length > 0) {
                    Text(item.cohort_disclaimer ?? '').fontSize(9).fontColor(COLOR_MUTED)
                      .padding({ top: 3 })
                  }
                }.alignItems(HorizontalAlign.Start).width('100%')
                .padding({ top: 6, bottom: 6 })
                .border({ width: { bottom: 1 }, color: '#EEEDF5' })
              }, (item: CheckupItemAnalysis, index: number) => `ia-${index}`)
            }
          }
          if ((this.checkupAnalysis.care_advice ?? []).length > 0) {
            Text($r('app.string.c_care_section')).fontSize(12).fontWeight(FontWeight.Bold)
              .fontColor(COLOR_PURPLE).padding({ top: 8 })
            ForEach(this.checkupAnalysis.care_advice ?? [], (line: string, index: number) => {
              Text(`${index + 1}. ${line}`).fontSize(11).fontColor(COLOR_INK)
            }, (line: string, index: number) => `ca-${index}`)
          }
          if ((this.checkupAnalysis.report_notes ?? []).length > 0) {
            Text(this.tpl($r('app.string.c_notes'), [`${(this.checkupAnalysis.report_notes ?? []).join('、')}`]))
              .fontSize(10).fontColor(COLOR_SUB)
          }
          if ((this.checkupAnalysis.follow_up ?? '').length > 0) {
            Text(this.checkupAnalysis.follow_up ?? '').fontSize(11).fontColor(COLOR_ORANGE)
          }
          Text((this.checkupAnalysis.disclaimer ?? '').length > 0 ? (this.checkupAnalysis.disclaimer ?? '') :
            this.textOf($r('app.string.g_disclaimer')))
            .fontSize(9).fontColor(COLOR_SUB)
        }
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 20, right: 20, top: 18, bottom: 28 })
        .width('100%').backgroundColor(COLOR_CARD)
        .borderRadius({ topLeft: 24, topRight: 24 })
      }
      .width('100%').constraintSize({ maxHeight: '88%' }).scrollBar(BarState.Off)
    }
    .width('100%').height('100%')
  }

  build() {
    Column() {
      Stack() {
        if (this.loading) {
          Column({ space: 12 }) {
            AiProgressRow({ running: this.loading, template: this.textOf($r('app.string.an_loading')) })
            Text($r('app.string.opening_space')).fontSize(12).fontColor(COLOR_SUB)
          }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor(COLOR_BG)
        } else if (this.page === 'login') {
          this.loginView()
        } else if (this.page === 'register') {
          this.registerView()
        } else if (this.page === 'onboarding') {
          this.onboardingView()
        } else {
          if (this.page === 'home') {
            if (this.elderlyMode) {
              this.elderHomeView()
            } else {
              this.homeView()
            }
          } else if (this.page === 'chat') {
            this.chatView()
          } else if (this.page === 'records') {
            this.recordsView()
          } else if (this.page === 'checkups') {
            this.checkupsView()
          } else if (this.page === 'followUpPlan') {
            this.followUpPlanView()
          } else if (this.page === 'diseaseStrategy') {
            this.diseaseStrategyView()
          } else if (this.page === 'documents') {
            this.documentsView()
          } else if (this.page === 'checkupDetail') {
            this.checkupDetailView()
          } else if (this.page === 'documentDetail') {
            this.documentDetailView()
          } else if (this.page === 'profileEdit') {
            this.profileEditView()
          } else if (this.page === 'history') {
            this.historyView()
          } else if (this.page === 'goals') {
            this.goalsView()
          } else if (this.page === 'timeline') {
            this.timelineView()
          } else if (this.page === 'trends') {
            this.trendsView()
          } else if (this.page === 'clinical') {
            this.clinicalView()
          } else if (this.page === 'mental') {
            this.mentalView()
          } else if (this.page === 'consultationDetail') {
            this.consultationDetailView()
          } else if (this.page === 'tongueDatasets') {
            this.tongueDatasetsView()
          } else if (this.page === 'soap') {
            this.soapView()
          } else if (this.page === 'care') {
            this.careHubView()
          } else if (this.page === 'tongue') {
            this.tongueView()
          } else if (this.page === 'ring') {
            this.ringView()
          } else if (this.page === 'modelSettings') {
            this.modelSettingsView()
          } else if (this.page === 'about') {
            this.aboutView()
          } else if (this.page === 'updates') {
            this.updatesView()
          } else if (this.page === 'persona') {
            this.personaView()
          } else if (this.page === 'family') {
            this.familyView()
          } else if (this.page === 'familyRecords') {
            this.familyRecordsView()
          } else if (this.page === 'settings') {
            this.settingsView()
          } else if (this.page === 'membership') {
            this.membershipView()
          } else if (this.page === 'tokenCenter') {
            this.tokenCenterView()
          } else if (this.page === 'coachMain') {
            this.coachMainView()
          } else if (this.page === 'coachConsultationPro') {
            this.coachConsultationProView()
          } else if (this.page === 'coaches') {
            this.coachesView()
          } else if (this.page === 'coachDetail') {
            this.coachDetailView()
          } else if (this.page === 'coachConsultations') {
            this.coachConsultationsView()
          } else if (this.page === 'coachConsultationDetail') {
            this.coachConsultationDetailView()
          } else if (this.page === 'devices') {
            this.devicesView()
          } else if (this.page === 'archive') {
            this.archiveView()
          } else if (this.page === 'familyAlerts') {
            this.familyAlertsView()
          } else if (this.page === 'voiceFull') {
            this.voiceFullView()
          } else if (this.page === 'voiceRobot') {
            this.voiceRobotView()
          } else if (this.page === 'elderLocation') {
            this.elderLocationView()
          } else if (this.page === 'realtimeVoice') {
            this.realtimeVoiceView()
          } else if (this.page === 'deviceCaps') {
            this.deviceCapabilitiesView()
          } else if (this.page === 'anomalyAlert') {
            this.anomalyAlertView()
          } else if (this.page === 'consentPrivacy') {
            this.consentPrivacyView()
          } else if (this.page === 'avatarCrop') {
            this.avatarCropView()
          } else if (this.page === 'clinicalTools') {
            this.clinicalToolsView()
          } else if (this.page === 'serviceHub') {
            this.serviceHubView()
          } else if (this.page === 'escalations') {
            this.escalationListView()
          } else if (this.page === 'coachRegistration') {
            this.coachRegistrationView()
          } else if (this.page === 'unifiedCoach') {
            this.unifiedCoachView()
          } else if (this.page === 'unifiedUser') {
            this.unifiedUserView()
          } else if (this.page === 'healthStatus') {
            this.healthStatusView()
          } else if (this.page === 'constitutionAnalysis') {
            this.constitutionAnalysisView()
          } else if (this.page === 'ecg') {
            this.ecgView()
          } else if (this.page === 'metricDetail') {
            this.metricDetailView()
          } else if (this.page === 'women') {
            this.womenView()
          } else if (this.page === 'monitor') {
            this.monitorView()
          } else if (this.page === 'inviteJoin') {
            this.inviteJoinView()
          } else if (this.page === 'inviteReview') {
            this.inviteReviewView()
          } else if (this.page === 'dailyCare') {
            this.dailyCareView()
          } else if (this.page === 'wakePhrase') {
          this.wakePhraseView()
        } else if (this.page === 'voiceHistory') {
          this.voiceHistoryView()
        } else if (this.page === 'shareCard') {
            this.shareCardView()
        } else if (this.page === 'referral') {
            this.referralView()
          } else if (this.page === 'morningSettings') {
            this.morningSettingsView()
          } else if (this.page === 'pendingHome') {
            this.pendingHomeView()
          } else if (this.page === 'guidance') {
            this.guidanceView()
          } else if (this.page === 'dailyReport') {
            this.dailyReportView()
          } else if (this.page === 'installHelp') {
            this.installHelpView()
          } else {
            this.meView()
          }
        }
        if (this.showBrief) {
          this.briefSheet()
        }
        if (this.showMorningGreeting) {
          this.morningSheet()
        }
        if (this.showDatePicker) {
          this.datePickerSheet()
        }
        if (this.showCheckupAnalysis) {
          this.checkupAnalysisSheet()
        }
        if (this.updatePromptVisible) {
          this.updatePromptSheet()
        }
        if (this.tokenReqVisible) {
          this.tokenRequiredSheet()
        }
      }
      .layoutWeight(1)
      .width('100%')
      if (!this.loading && this.page !== 'login' &&
        this.page !== 'register' && this.page !== 'onboarding' &&
        this.page !== 'healthStatus' && this.page !== 'ecg' &&
        this.page !== 'metricDetail' && this.page !== 'women' &&
        this.page !== 'dailyReport') {
        this.bottomNav()
      }
    }
    .width('100%').height('100%').backgroundColor(COLOR_BG)
  }
}
