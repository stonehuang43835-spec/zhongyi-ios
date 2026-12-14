import { http } from '@kit.NetworkKit';
import { rcp } from '@kit.RemoteCommunicationKit';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

// 1.2.18：登录页「连接设置」支持自定义服务地址（对齐 Android SessionStore.server()）。
// 仅登录前可由页面覆盖；默认仍为生产地址，所有请求都在本模块内读取该变量。
export let BASE_URL: string = 'https://tend.ldityun.com';

export function setBaseUrl(url: string): void {
  const trimmed = url.trim();
  if (trimmed.length > 0) {
    BASE_URL = trimmed;
  }
}

export function getBaseUrl(): string {
  return BASE_URL;
}

export interface LoginData {
  access_token?: string;
  refresh_token?: string;
  user_id?: string;
}

export interface OnboardingData {
  member_id?: string;
  family_id?: string;
  family_name?: string;
  completed?: boolean;
}

export interface ProfileItem {
  name?: string;
  drug?: string;
  value?: string;
}

export interface BasicInfo {
  height_cm?: string | number;
  weight_kg?: string | number;
  address?: string;
  occupation?: string;
  marital_status?: string;
  emergency_contact?: string;
  emergency_phone?: string;
  /** 常驻地城市（建档写在档案；成员表同名字段双写保证一致）。 */
  city?: string;
}

export interface MemberProfile {
  constitution?: string;
  notes?: string;
  allergies?: ProfileItem[];
  medications?: ProfileItem[];
  past_history?: ProfileItem[];
  family_history?: ProfileItem[];
  surgeries?: ProfileItem[];
  vaccinations?: ProfileItem[];
  supplements?: ProfileItem[];
  tags?: string[];
  lifestyle?: Record<string, string>;
  basic_info?: BasicInfo;
}

export interface Member {
  id?: string;
  name?: string;
  relation?: string;
  gender?: string;
  age?: number;
  birth_date?: string;
  phone?: string;
  blood_type?: string;
  /** 2026-12-13（IDENT-003）脱敏身份证号（后端 serialize_member 输出）。 */
  id_no_masked?: string | null;
  /** 是否已绑定身份证。 */
  id_no_bound?: boolean;
  /** 国籍（ISO 3166-1 alpha-2）。 */
  nationality?: string | null;
  /** 常驻地城市。 */
  city?: string | null;
}

export interface Family {
  id?: string;
  name?: string;
  member_count?: number;
}

export interface CheckupItem {
  id?: string;
  category?: string;
  item_name?: string;
  ref_text?: string;
  value_num?: number;
  value_text?: string;
  unit?: string;
  flag?: string;
  abnormal?: boolean;
}

export interface Checkup {
  id?: string;
  checkup_date?: string;
  institution?: string;
  summary?: string;
  items?: CheckupItem[];
  analysis?: CheckupAnalysis;
}

export interface CheckupItemInput {
  item_name: string;
  value_text?: string;
  value_num?: number;
  unit?: string;
  category?: string;
}

export interface CheckupCreateInput {
  checkup_date?: string;
  institution?: string;
  checkup_type?: string;
  summary?: string;
  items?: CheckupItemInput[];
}

export interface HealthDocument {
  id?: string;
  title?: string;
  file_name?: string;
  status?: string;
  raw_text?: string;
  error?: string;
  created_at?: string;
}

export interface Dossier {
  member?: Member;
  family?: Family;
  profile?: MemberProfile;
  checkups?: Checkup[];
  documents?: HealthDocument[];
}

export interface SessionData {
  phone: string;
  token: string;
  name: string;
  language?: string;
}

export interface PreferencesData {
  language?: string;
  wake_word?: string;
  end_phrase?: string;
}

export interface PreferencesEnvelope {
  Data?: PreferencesData;
  data?: PreferencesData;
  message?: string;
}

export interface BasicInfoPatch {
  height_cm?: string | number;
  weight_kg?: string | number;
  address?: string;
  occupation?: string;
  marital_status?: string;
  emergency_contact?: string;
  emergency_phone?: string;
}

export interface ProfileItemInput {
  name?: string;
  drug?: string;
  value?: string;
}

export interface LifestylePatch {
  sleep?: string;
  diet?: string;
  exercise?: string;
  smoking?: string;
  alcohol?: string;
  mood?: string;
}

export interface ProfileArrayReplace {
  tags?: string[];
  allergies?: ProfileItemInput[];
  medications?: ProfileItemInput[];
  past_history?: ProfileItemInput[];
  family_history?: ProfileItemInput[];
  surgeries?: ProfileItemInput[];
  vaccinations?: ProfileItemInput[];
  supplements?: ProfileItemInput[];
}

export interface ProfilePatch {
  constitution?: string;
  notes?: string;
  basic_info?: BasicInfoPatch;
  allergies?: ProfileItemInput[];
  medications?: ProfileItemInput[];
  past_history?: ProfileItemInput[];
  family_history?: ProfileItemInput[];
  surgeries?: ProfileItemInput[];
  vaccinations?: ProfileItemInput[];
  supplements?: ProfileItemInput[];
  tags?: string[];
  lifestyle?: LifestylePatch;
  replace?: ProfileArrayReplace;
}

export interface MemberPatch {
  name?: string;
  relation?: string;
  gender?: string;
  birth_date?: string;
  phone?: string;
  blood_type?: string;
  /** 2026-12-13（IDENT-003）个人信息补全：身份证号原文。
   *  仅用于后端校验与绑定，服务端只存哈希与脱敏值，不回传或不入日志。 */
  id_no?: string;
  /** 国籍（ISO 3166-1 alpha-2，缺省 CN）。 */
  nationality?: string;
  /** 常驻地城市。 */
  city?: string;
}

/** 成员（family_members）读模型补充字段（2026-12-13 IDENT-003）。 */
export interface MemberIdentityFields {
  /** 脱敏身份证号，如 1101**********6931；未绑定为 null。 */
  id_no_masked?: string | null;
  /** 是否已绑定身份证（前端据此显示"已绑定/去绑定"）。 */
  id_no_bound?: boolean;
  nationality?: string | null;
  city?: string | null;
}

export interface OnboardingPersonal {
  name: string;
  gender: string;
  birth_date: string;
  phone: string;
  height_cm?: string | number;
  weight_kg?: string | number;
  city?: string;
}

export interface OnboardingSubmit {
  personal: OnboardingPersonal;
}

export interface OnboardingPersonalPayload {
  name: string;
  gender: string;
  birth_date: string;
  phone: string;
  height_cm?: string | number;
  weight_kg?: string | number;
  city?: string;
}

export interface OnboardingHistoryItem {
  condition: string;
  year?: string;
  status?: string;
  notes?: string;
}

/** 建档-病例记录（三端统一，见 docs/onboarding-parity-spec-2026-12-12.md）。 */
export interface OnboardingCaseItem {
  date?: string;
  title: string;
  description?: string;
  outcome?: string;
}

/** 建档-体检记录（三端统一）。items 为异常项列表。 */
export interface OnboardingCheckupItem {
  date?: string;
  institution?: string;
  summary?: string;
  items?: string[];
}

/** 建档提交的可选参数（家庭模式与体检/病例记录）。 */
export interface OnboardingSubmitOptions {
  creation_mode?: string;
  family_name?: string;
  family_size?: number;
  checkups?: OnboardingCheckupItem[];
  cases?: OnboardingCaseItem[];
}

export interface OnboardingCompleteBody {
  creation_mode: string;
  personal: OnboardingPersonalPayload;
  medical_history: OnboardingHistoryItem[];
  checkups: OnboardingCheckupItem[];
  cases: OnboardingCaseItem[];
  family_name?: string;
  family_size?: number;
}

export interface HistoryItem {
  id?: string;
  type?: string;
  title?: string;
  summary?: string;
  occurred_at?: string;
}

export interface HistoryResult {
  items?: HistoryItem[];
  total?: number;
}

export interface HealthGoal {
  id?: string;
  title?: string;
  category?: string;
  current_value?: number;
  target_value?: number;
  baseline_value?: number;
  unit?: string;
  status?: string;
  due_date?: string;
  note?: string;
}

export interface RebuildGoalsResult {
  created?: number;
  updated?: number;
  total?: number;
}

export interface PersonaConcern {
  topic?: string;
  count?: number;
  source?: string;
}

export interface WeeklyReport {
  week_start?: string;
  week_end?: string;
  task_total?: number;
  task_completed?: number;
  completion_rate?: number;
  overdue_count?: number;
  achieved_goal_count?: number;
}

export interface HealthTask {
  id?: string;
  title?: string;
  task_type?: string;
  frequency?: string;
  due_at?: string;
  next_due_at?: string;
  priority?: string | number;
  status?: string;
  notes?: string;
}

export interface TimelineItem {
  id?: string;
  event_type?: string;
  event_time?: string;
  title?: string;
  summary?: string;
}

export interface ProfileUpdate {
  id?: string;
  field?: string;
  title?: string;
  summary?: string;
  status?: string;
}

export interface PersonaGoalItem {
  name?: string;
  source?: string;
  priority?: number;
}

export interface MemberPersona {
  summary?: string;
  health_score?: number;
  health_literacy?: string;
  adherence?: number;
  goals?: PersonaGoalItem[];
  concerns?: PersonaConcern[];
  trust_level?: number;
  emotional_state?: string;
  source?: string;
  context?: string;
  created_at?: string;
  risk_tags?: string[];
  lifestyle_tags?: string[];
  traits?: Record<string, Object>;
  version?: number;
  updated_at?: string;
}

export interface PersonaPatch {
  health_literacy?: string;
  adherence?: number;
  goals?: PersonaGoalItem[];
  risk_tags?: string[];
  summary?: string;
}

export interface TrendIndicator {
  item_name?: string;
  category?: string;
  unit?: string;
  point_count?: number;
  analysis?: string;
}

export interface TrendsData {
  indicators?: TrendIndicator[];
  abnormal_count?: number;
  suggestions?: string[];
}

export interface DeviceEnvelope {
  Data?: DeviceData;
  data?: DeviceData;
}

export interface DeviceCreateResult {
  device?: DeviceInfo;
  pairing_code?: string;
  pairing_expires_at?: string;
}

interface DeviceCreateEnvelope {
  Data?: DeviceCreateResult;
  data?: DeviceCreateResult;
}

interface DeviceData {
  device?: DeviceInfo;
  id?: string;
}

export interface BleMetric {
  type: string;
  value: number;
  unit: string;
  start_at: string;
  value_text?: string;
}

export interface DeviceInfo {
  id?: string;
  name?: string;
  platform?: string;
  device_model?: string;
  external_id?: string;
  status?: string;
  last_sync_at?: string;
  last_metric_at?: string;
  pairing_code?: string;
  pairing_expires_at?: string;
  has_ingest_token?: boolean;
}

export interface MembershipFeatureUsage {
  label?: string;
  used?: number;
  remaining?: number;
  limit?: number;
}

export interface MembershipFeatures {
  ai_chat?: MembershipFeatureUsage;
  report_parse?: MembershipFeatureUsage;
  health_analysis?: MembershipFeatureUsage;
}

export interface MembershipQuota {
  tier_yuan?: number;
  year?: number;
  note?: string;
  seats?: number;
  family_ai_chat_bonus_per_seat?: number;
  features?: MembershipFeatures;
}

export interface CheckupItemAnalysis {
  name?: string;
  value?: string;
  unit?: string;
  status?: string;
  reference?: string;
  meaning?: string;
  advice?: string;
  risk_level?: string;
  risk?: string;
  population_comparison?: string;
  trend_outlook?: string;
  control_guidance?: string;
  cohort_disclaimer?: string;
  cohort_evidence?: string;
}

export interface CheckupRiskDetailItem {
  name?: string;
  value?: string;
  unit?: string;
  reference?: string;
  status?: string;
  risk?: string;
  risk_level?: string;
  risk_label?: string;
  meaning?: string;
  advice?: string;
  evidence?: string;
  source?: string;
  verified?: boolean;
  population_comparison?: string;
  trend_outlook?: string;
  control_guidance?: string;
  cohort_disclaimer?: string;
  cohort_evidence?: string;
}

export interface CheckupAnalysis {
  risk_level?: string;
  risk_label?: string;
  risk_summary?: string;
  risk_detail?: string;
  risk_detail_items?: CheckupRiskDetailItem[];
  item_analyses?: CheckupItemAnalysis[];
  care_advice?: string[];
  follow_up?: string;
  report_notes?: string[];
  disclaimer?: string;
  cohort_summary?: string;
  cohort_disclaimer?: string;
  analyzed_count?: number;
  verified_count?: number;
  unverified_count?: number;
}

export interface MembershipPlan {
  plan_type?: string;
  label?: string;
  unit_price_cents?: number;
  per_person?: boolean;
  tier_yuan?: number;
  year_price_yuan?: number;
  description?: string;
  quota?: MembershipQuota;
}

export interface MembershipStatus {
  has_access?: boolean;
  status?: string;
  plan_type?: string;
  expires_at?: string;
  days_left?: number;
  trial?: boolean;
  tier_yuan?: number;
  quota?: MembershipQuota;
  usage?: MembershipFeatures;
}

export interface MemberArchiveCounts {
  events?: number;
  event_types?: Record<string, number>;
  checkups?: number;
  abnormal_reports?: number;
  documents?: number;
  daily_reports?: number;
}

export interface MemberArchiveMetrics {
  sleep_hours?: number;
  steps?: number;
  heart_rate?: number;
  blood_pressure?: string;
  daily_report_count?: number;
}

export interface ScoreRiskEvidence {
  source?: string;
  source_id?: string;
  date?: string;
  title?: string;
  risk_level?: string;
  risk_label?: string;
  detail?: string;
}

export interface ScoreRiskCap {
  level?: string;
  cap?: number;
  label?: string;
  high_count?: number;
  medium_count?: number;
  deduction?: number;
  reason?: string;
  evidence?: ScoreRiskEvidence[];
}

export interface ScoreDataAdequacy {
  sufficient?: boolean;
  partial_day?: boolean;
  partial_reason?: string;
  has_report?: boolean;
  has_sleep?: boolean;
  has_activity?: boolean;
  has_heart_rate?: boolean;
  document_count?: number;
  reasons?: string[];
}

export interface MemberArchive {
  period?: string;
  start?: string;
  end?: string;
  score?: number;
  score_label?: string;
  score_delta_note?: string;
  score_insufficient?: boolean;
  risk_cap?: ScoreRiskCap;
  risk_level?: string;
  risk_evidence?: ScoreRiskEvidence[];
  data_adequacy?: ScoreDataAdequacy;
  tone?: string;
  summary?: string;
  focus?: string[];
  counts?: MemberArchiveCounts;
  metrics?: MemberArchiveMetrics;
  updated_at?: string;
  cache_seconds?: number;
}

export interface FamilyAlertItem {
  id?: string;
  family_id?: string;
  member_id?: string;
  member_name?: string;
  alert_type?: string;
  severity?: string;
  title?: string;
  body?: string;
  source_id?: string;
  created_at?: string;
}

export interface TongueHistoryItem {
  id?: string;
  created_at?: string;
  image_url?: string;
  tongue_color?: string;
  tongue_shape?: string;
  coating_color?: string;
  coating_texture?: string;
  syndrome_hints?: string[];
  suggestions?: string[];
  analysis?: string;
  analysis_summary?: string;
  model_summary?: string;
  member_id?: string;
  analyzed_at?: string;
}

export interface TongueHistoryPage {
  total?: number;
  items?: TongueHistoryItem[];
  page?: number;
  page_size?: number;
}

export interface RawCoach {
  id?: string;
  accountId?: string;
  account_id?: string;
  realName?: string;
  real_name?: string;
  city?: string;
  yearsExperience?: number;
  years_experience?: number;
  specialties?: string[];
  introduction?: string;
  rating?: number;
  consultationCount?: number;
  consultation_count?: number;
  isOnline?: boolean;
  is_online?: boolean;
}

export interface CoachListItem {
  accountId?: string;
  realName?: string;
  city?: string;
  yearsExperience?: number;
  specialties?: string[];
  introduction?: string;
  rating?: number;
  consultationCount?: number;
  isOnline?: boolean;
}

export interface ConsentDetail {
  source: string;
  client_version: string;
}

export interface ConsentBody {
  consent_type: string;
  version: string;
  detail: ConsentDetail;
}

export interface ConsentStatus {
  accepted?: boolean;
  version?: string;
  accepted_at?: string;
}

export interface TriageResult {
  level?: string;
  blocked?: boolean;
  advice?: string;
  emergency_advice?: string;
  actions?: string[];
  matched_rules?: string[];
  disclaimer?: string;
  crisis?: boolean;
}

export interface MedicationSafetyData {
  risk_level?: string;
  advice?: string[];
  interactions?: string[];
  allergy_hits?: string[];
  contraindications?: string[];
  prescription_boundary?: string[];
}

export interface PreventiveItem {
  title?: string;
  name?: string;
  description?: string;
  advice?: string;
  category?: string;
  when?: string;
  why?: string;
  level?: string;
  source?: string;
  next_due?: string;
  note?: string;
}

export interface QuestionnaireResult {
  score?: number;
  max_score?: number;
  level?: string;
  severity?: string;
  interpretation?: string;
  suggestions?: string[];
  advice?: string;
}

export interface EmptyMap {
}

export interface ConsultationIntakeBody {
  chief_complaint: string;
  present_history: string;
  past_history: string;
  family_history: string;
  allergies: string[];
  medications: string[];
  lifestyle: EmptyMap;
  vitals: EmptyMap;
  age: string;
  sex: string;
}

export interface ConsultationBody {
  intake: ConsultationIntakeBody;
}

export interface ConsultationSoap {
  subjective?: string;
  objective?: string;
  assessment?: string;
  plan?: string;
}

export interface ConsultationRecord {
  id?: string;
  status?: string;
  triage_level?: string;
  chief_complaint?: string;
  subjective?: string;
  objective?: string;
  assessment?: string;
  plan?: string;
  soap?: ConsultationSoap;
  created_at?: string;
}

export interface CoachDetail {
  accountId?: string;
  realName?: string;
  city?: string;
  yearsExperience?: number;
  specialties?: string[];
  introduction?: string;
  rating?: number;
  consultationCount?: number;
  isOnline?: boolean;
}

export interface CoachConsultationResult {
  id?: string;
  title?: string;
  status?: string;
  question?: string;
}

export interface CoachMessage {
  id?: string;
  sender_role?: string;
  content?: string;
  created_at?: string;
}

export interface CoachConsultation {
  id?: string;
  title?: string;
  status?: string;
  question?: string;
  coach_name?: string;
  final_advice?: string;
  messages?: CoachMessage[];
}

export interface MembershipOrder {
  id?: string;
  order_no?: string;
  status?: string;
  total_cents?: number;
}

export interface TongueAnalysis {
  tongue_color?: string;
  tongue_shape?: string;
  coating_color?: string;
  coating_texture?: string;
  analysis?: string;
  syndrome_hints?: string[];
  suggestions?: string[];
  saved?: boolean;
  record_id?: string;
  save_error?: string;
}

export interface FamilyMemberInfo {
  id?: string;
  name?: string;
  relation?: string;
  gender?: string;
  age?: number;
  birth_date?: string;
  is_default?: boolean;
  account_bound?: boolean;
  account_id?: string;
  role?: string;
  is_creator?: boolean;
  role_label?: string;
  is_self?: boolean;
  location_updated_at?: string;
}

export interface FamilyInfo {
  id?: string;
  name?: string;
  remark?: string;
  member_count?: number;
  seat_limit?: number;
  remaining_slots?: number;
  default_member_id?: string;
  default_member_name?: string;
  members?: FamilyMemberInfo[];
}

export interface CreateFamilyInput {
  name: string;
  remark?: string;
}

export interface CreateMemberInput {
  name: string;
  relation?: string;
  gender?: string;
  birth_date?: string;
}

export interface TongueDatasetStat {
  dataset?: string;
  count?: number;
  label_count?: number;
  labels_distinct?: string[];
}

export interface TongueDatasetStats {
  dataset_count?: number;
  total_samples?: number;
  generated_at?: string;
  datasets?: Record<string, TongueDatasetStat>;
}

export interface TongueSampleItem {
  id?: string;
  dataset?: string;
  image_url?: string;
  labels?: string[];
  tags?: string[];
  age?: number;
  gender?: string;
  split?: string;
}

export interface TongueSamplePage {
  total?: number;
  items?: TongueSampleItem[];
}

export interface TongueBenchmarkDataset {
  dataset?: string;
  rule_baseline?: Record<string, Object>;
  feature_logit?: Record<string, Object>;
  samples?: number;
}

export interface TongueBenchmark {
  available?: boolean;
  generated_at?: string;
  datasets?: Record<string, TongueBenchmarkDataset>;
}

export interface InviteValidation {
  valid?: boolean;
  code?: string;
  invite_type?: string;
  family_name?: string;
  message?: string;
}

export interface InviteInfo {
  code?: string;
  invite_code?: string;
  share_url?: string;
  expires_at?: string;
  max_uses?: number;
  used_count?: number;
}

export interface InviteRequestItem {
  request_id?: string;
  display_name?: string;
  relation?: string;
  gender?: string;
  phone?: string;
  family_name?: string;
  created_at?: string;
  status?: string;
  note?: string;
}

export interface MyInviteRequestItem {
  request_id?: string;
  status?: string;
  family_name?: string;
  created_at?: string;
  reviewed_at?: string;
  note?: string;
  display_name?: string;
}

export interface GuidanceMeals {
  breakfast?: string;
  lunch?: string;
  dinner?: string;
}

export interface GuidanceSlot {
  index?: number;
  start?: string;
  end?: string;
  label?: string;
  period?: string;
  local_hour?: number;
}

export interface GuidanceAdvice {
  title?: string;
  body?: string;
}

export interface DailyGuidance {
  date?: string;
  headline?: string;
  basis?: string[];
  exercise?: string;
  meals?: GuidanceMeals;
  energy?: string;
  avoid?: string[];
  taboo?: string[];
  watch?: string[];
  disclaimer?: string;
  // 1.2.18 时段准则（后端 task-39）
  slot?: GuidanceSlot;
  valid_from?: string;
  valid_until?: string;
  next_update_at?: string;
  slot_advice?: GuidanceAdvice[];
  personalization?: string[];
  model?: string;
  fallback?: boolean;
  generated_at?: string;
}

interface GuidanceEnvelope {
  Data?: DailyGuidance;
  data?: DailyGuidance;
}

export interface DailyCareMorning {
  greeting?: string;
  member_name?: string;
  date?: string;
  status_lines?: string[];
  advice?: string[];
  voice_text?: string;
}

export interface ReminderItem {
  id?: string;
  time?: string;
  kind?: string;
  title?: string;
  body?: string;
  priority?: string;
  checkin?: string;
}

// ===== 1.2.17 今日情况上报 / 久坐提醒 =====
export interface DailyReportMeals {
  breakfast?: string;
  lunch?: string;
  dinner?: string;
  snacks?: string;
}

export interface DailyReportActivity {
  name?: string;
  duration_min?: number;
}

export interface DailyReportSymptom {
  name?: string;
  severity?: string;
}

export interface DailyReport {
  id?: string;
  member_id?: string;
  report_date?: string;
  meals?: DailyReportMeals;
  activities?: DailyReportActivity[];
  wellness?: string[];
  symptoms?: DailyReportSymptom[];
  mood?: string;
  sleep_feel?: string;
  notes?: string;
  source?: string;
  created_at?: string;
  updated_at?: string;
  saved?: boolean;
}

export interface DailyReportInput {
  report_date?: string;
  meals?: DailyReportMeals;
  activities?: DailyReportActivity[];
  wellness?: string[];
  symptoms?: DailyReportSymptom[];
  mood?: string;
  sleep_feel?: string;
  notes?: string;
  source?: string;
}

export interface SedentaryReminder {
  should_remind?: boolean;
  inactive_minutes?: number;
  last_active_at?: string;
  title?: string;
  message?: string;
  suggestion?: string;
  actions?: string[];
}

export interface DailyReportPrompt {
  title?: string;
  message?: string;
}

export interface TodayRemindersData {
  items?: ReminderItem[];
  sedentary?: SedentaryReminder;
  daily_report_prompt?: DailyReportPrompt;
  tips?: ReminderItem[];
}

export interface HealthOverviewDailyReport {
  today_done?: boolean;
  today_summary?: string;
  count_7d?: number;
  last_at?: string;
}

export interface ReferralSummary {
  code?: string;
  share_url?: string;
  invited_count?: number;
  points_balance?: number;
  points_value_cny?: number;
}

export interface ReferralInvitee {
  invitee_name?: string;
  created_at?: string;
  points_awarded?: number;
}

interface MorningEnvelope {
  Data?: DailyCareMorning;
  data?: DailyCareMorning;
}

interface RemindersData {
  items?: ReminderItem[];
}

interface RemindersEnvelope {
  Data?: RemindersData;
  data?: RemindersData;
}

interface TodayRemindersEnvelope {
  Data?: TodayRemindersData;
  data?: TodayRemindersData;
}

interface DailyReportEnvelope {
  Data?: DailyReport;
  data?: DailyReport;
  report?: DailyReport;
}

interface NapStatusData {
  detected?: boolean;
}

interface NapStatusEnvelope {
  Data?: NapStatusData;
  data?: NapStatusData;
}

interface ReferralSummaryEnvelope {
  Data?: ReferralSummary;
  data?: ReferralSummary;
}

interface ReferralInviteesData {
  items?: ReferralInvitee[];
}

interface ReferralInviteesEnvelope {
  Data?: ReferralInviteesData;
  data?: ReferralInviteesData;
}

export interface InviteRedeemResult {
  status?: string;
  pending?: boolean;
  message?: string;
  family_name?: string;
}

interface InviteRequestsData {
  items?: InviteRequestItem[];
}

interface InviteRequestsEnvelope {
  Data?: InviteRequestsData;
  data?: InviteRequestsData;
}

interface MyInviteRequestsData {
  items?: MyInviteRequestItem[];
}

interface MyInviteRequestsEnvelope {
  Data?: MyInviteRequestsData;
  data?: MyInviteRequestsData;
}

interface InviteRedeemEnvelope {
  Data?: InviteRedeemResult;
  data?: InviteRedeemResult;
}



export interface ChatMessage {
  role: string;
  text: string;
  id?: string;
  /** 本地时间标签（MM-dd HH:mm） */
  time?: string;
}

interface LoginEnvelope {
  Data?: LoginData;
  data?: LoginData;
  message?: string;
}

export interface VoiceUtteranceItem {
  id?: string;
  transcript?: string;
  intent?: string;
  status?: string;
  occurred_at?: string;
  created_at?: string;
}

interface VoiceUtteranceListData {
  items?: VoiceUtteranceItem[];
}

interface VoiceUtteranceEnvelope {
  Data?: VoiceUtteranceListData;
  data?: VoiceUtteranceListData;
}

interface SyncStateData {
  version?: string;
}

interface SyncStateEnvelope {
  Data?: SyncStateData;
  data?: SyncStateData;
}

interface OnboardingEnvelope {
  Data?: OnboardingData;
  data?: OnboardingData;
  message?: string;
}

interface DossierEnvelope {
  Data?: Dossier;
  data?: Dossier;
  message?: string;
}

interface CheckupsEnvelope {
  Data?: CheckupsData;
  data?: CheckupsData;
}

interface CheckupsData {
  items?: Checkup[];
  total?: number;
}

interface DocumentEnvelope {
  Data?: HealthDocument;
  data?: HealthDocument;
  message?: string;
}

interface DocumentsEnvelope {
  Data?: DocumentsData;
  data?: DocumentsData;
}

interface DocumentsData {
  items?: HealthDocument[];
  total?: number;
}

interface ProfileEnvelope {
  Data?: MemberProfile;
  data?: MemberProfile;
  message?: string;
}

interface CoachConsultationData {
  items?: CoachConsultation[];
  consultations?: CoachConsultation[];
}

interface CoachConsultationsEnvelope {
  Data?: CoachConsultationData;
  data?: CoachConsultationData;
}

interface CoachConsultationDetailEnvelope {
  Data?: CoachConsultation;
  data?: CoachConsultation;
}

interface CoachDetailEnvelope {
  Data?: CoachDetail;
  data?: CoachDetail;
}

interface CoachConsultationEnvelope {
  Data?: CoachConsultationResult;
  data?: CoachConsultationResult;
}

interface FamiliesEnvelope {
  Data?: FamiliesData;
  data?: FamiliesData;
}

interface FamiliesData {
  items?: FamilyInfo[];
  default_family_id?: string;
  default_member_id?: string;
}

interface FamilyDetailEnvelope {
  Data?: FamilyInfo;
  data?: FamilyInfo;
}

interface FamilyMembersEnvelope {
  Data?: FamilyMemberInfo[];
  data?: FamilyMemberInfo[];
}

interface ModelProvidersEnvelope {
  Data?: ModelProvidersData;
  data?: ModelProvidersData;
}

interface AnalyzeTonguePayload {
  image_url: string;
  additional_info?: string;
  member_id?: string;
}

interface TongueEnvelope {
  Data?: TongueAnalysis;
  data?: TongueAnalysis;
}

interface MemberArchiveEnvelope {
  Data?: MemberArchive;
  data?: MemberArchive;
}

interface FamilyAlertsData {
  items?: FamilyAlertItem[];
}

interface FamilyAlertsEnvelope {
  Data?: FamilyAlertsData;
  data?: FamilyAlertsData;
}

interface TongueHistoryEnvelope {
  Data?: TongueHistoryPage;
  data?: TongueHistoryPage;
}

interface ConsultationEnvelope {
  Data?: ConsultationRecord;
  data?: ConsultationRecord;
}

interface ConsultationsData {
  items?: ConsultationRecord[];
}

interface ConsultationsEnvelope {
  Data?: ConsultationsData;
  data?: ConsultationsData;
}

interface QuestionnaireEnvelope {
  Data?: QuestionnaireResult;
  data?: QuestionnaireResult;
}

interface TriageEnvelope {
  Data?: TriageResult;
  data?: TriageResult;
}

interface MedicationEnvelope {
  Data?: MedicationSafetyData;
  data?: MedicationSafetyData;
}

interface PreventiveEnvelope {
  Data?: PreventiveData;
  data?: PreventiveData;
}

interface PreventiveData {
  items?: PreventiveItem[];
  recommendations?: PreventiveItem[];
  risk_factors?: string[];
  disclaimer?: string;
}

interface ConsentEnvelope {
  Data?: ConsentStatus;
  data?: ConsentStatus;
}

interface PlansEnvelope {
  Data?: PlansData;
  data?: PlansData;
}

interface PlansData {
  plans?: MembershipPlan[];
  tiers_yuan?: number[];
}

interface OrderEnvelope {
  Data?: MembershipOrder;
  data?: MembershipOrder;
}

interface MembershipEnvelope {
  Data?: MembershipStatus;
  data?: MembershipStatus;
}

interface CoachesEnvelope {
  Data?: CoachesData;
  data?: CoachesData;
}

interface CoachesData {
  coaches?: CoachListItem[];
  items?: CoachListItem[];
}

interface TrendsEnvelope {
  Data?: TrendsData;
  data?: TrendsData;
}

interface DevicesData {
  items?: DeviceInfo[];
  total?: number;
}

interface DevicesEnvelope {
  Data?: DevicesData;
  data?: DevicesData;
}

interface TimelineEnvelope {
  Data?: TimelineData;
  data?: TimelineData;
}

interface TimelineData {
  items?: TimelineItem[];
  total?: number;
}

interface UpdatesEnvelope {
  Data?: UpdatesData;
  data?: UpdatesData;
}

interface UpdatesData {
  items?: ProfileUpdate[];
  total?: number;
}

interface GoalsEnvelope {
  Data?: HealthGoalsData;
  data?: HealthGoalsData;
}

interface HealthGoalsData {
  items?: HealthGoal[];
  total?: number;
}

interface TasksEnvelope {
  Data?: HealthTasksData;
  data?: HealthTasksData;
}

interface HealthTasksData {
  items?: HealthTask[];
  total?: number;
}

interface HistoryEnvelope {
  Data?: HistoryResult;
  data?: HistoryResult;
}

interface ChatEnvelope {
  Data?: ChatData;
  data?: ChatData;
  message?: string;
}

export interface StreamEvent {
  type?: string;
  text?: string;
  reply?: string;
  message?: string;
  conversation_id?: string;
}

export interface ModelItem {
  id?: string;
  name?: string;
  model_id?: string;
  model_name?: string;
  model_config_id?: string;
  model_type?: string;
  is_builtin?: boolean;
  provider_id?: string;
}

export interface ModelProviderItem {
  id?: string;
  name?: string;
  label?: string;
  api_key?: string;
  base_url?: string;
  provider_type?: string;
  is_builtin?: boolean;
  models?: ModelItem[];
}

export interface ModelProvidersData {
  providers?: ModelProviderItem[];
  items?: ModelProviderItem[];
}

export interface ConversationItem {
  id?: string | number;
  conversation_id?: string | number;
  session_id?: string;
  title?: string;
  conversation_type?: string;
  status?: string;
  total_messages?: number;
  created_at?: string;
  updated_at?: string;
}

export interface ConversationMessage {
  id?: string | number;
  message_id?: string | number;
  conversation_id?: string | number;
  role?: string;
  content?: string;
  message_type?: string;
  created_at?: string;
}

export interface EscalationTicket {
  id?: string;
  level?: string;
  level_label?: string;
  status?: string;
  reason?: string;
  conversation_id?: string;
  member_id?: string;
  contact?: string;
  created_at?: string;
  updated_at?: string;
}

export interface ProviderConfigItem {
  id?: string;
  name?: string;
  label?: string;
  api_key?: string;
  base_url?: string;
  has_default_key?: boolean;
  provider_type?: string;
  is_builtin?: boolean;
  models?: ModelItem[];
}

export interface ProviderApiKeyVerify {
  provider_id?: string;
  api_key?: string;
  base_url?: string;
  model_name?: string;
}

export interface VerifyResult {
  valid?: boolean;
  message?: string;
}

export interface ModelConfigInput {
  provider_id?: string;
  model_type?: string;
  model_name?: string;
  label?: string;
  api_key?: string;
  base_url?: string;
  is_enabled?: boolean;
}

export interface MembershipOrderCreatePayload {
  plan_type: string;
  seats: number;
  family_id?: string;
  tier_yuan?: number;
}

export interface TimeoutConfig {
  connectMs: number;
  transferMs: number;
  inactivityMs: number;
}

export interface TransferConfig {
  timeout: TimeoutConfig;
}

export interface RequestConfig {
  transfer: TransferConfig;
}

export interface ModelSetting {
  provider_id: string;
  model_id: string;
  model_name: string;
  temperature?: number;
  top_p?: number;
  max_tokens?: number;
}

export interface ChatAttachment {
  type: string;
  url: string;
  name: string;
}

export interface ChatData {
  reply?: string;
  conversation_id?: string;
}

export interface HealthDimension {
  label?: string;
  score?: number;
  detail?: string;
}

export interface HealthAbnormalItem {
  name?: string;
  value_text?: string;
  value_num?: number;
  unit?: string;
  flag?: string;
  metric_type?: string;
}

export interface HealthOverview {
  score?: number;
  label?: string;
  score_label?: string;
  score_delta_note?: string;
  score_insufficient?: boolean;
  risk_cap?: ScoreRiskCap;
  risk_level?: string;
  risk_evidence?: ScoreRiskEvidence[];
  data_adequacy?: ScoreDataAdequacy;
  tone?: string;
  summary?: string;
  generated_at?: string;
  dimensions?: HealthDimension[];
  abnormal_items?: HealthAbnormalItem[];
  weaknesses?: string[];
  recommendations?: string[];
  daily_report?: HealthOverviewDailyReport;
}

export interface HealthOverviewAi {
  available?: boolean;
  fallback?: boolean;
  error?: string;
  model?: string;
  overall?: string;
  body_quality?: string;
  situation?: string;
  key_findings?: string[];
  suggestions?: string[];
  watch_items?: string[];
}

export interface CareModeOption {
  mode: string;
  label: string;
}

export interface CareModeState {
  member_id?: string;
  care_mode?: string;
  care_mode_label?: string;
  options?: CareModeOption[];
  mode?: string;
  focus?: string[];
  daily_actions?: string[];
  avoid?: string[];
  red_flags?: string[];
  disclaimer?: string;
}

export interface WearableTypeSummary {
  value?: number;
  latest?: number;
  total?: number;
  value_text?: string;
  latest_text?: string;
  unit?: string;
  latest_at?: string;
  /** 睡眠专用：night / nap / none；summary 已带整夜/午睡小时数。 */
  sleep_kind?: string;
  sleep_night_hours?: number;
  sleep_nap_hours?: number;
}

export interface WearableBloodPressure {
  value_text?: string;
  systolic?: number;
  diastolic?: number;
  at?: string;
  latest_at?: string;
}

export interface WearablesSummary {
  types?: Record<string, WearableTypeSummary>;
  blood_pressure_latest?: WearableBloodPressure;
}

export interface WearableMetricItem {
  metric_type?: string;
  value?: number;
  value_text?: string;
  systolic?: number;
  diastolic?: number;
  unit?: string;
  measured_at?: string;
  start_at?: string;
}

export interface WearableMetricsData {
  items?: WearableMetricItem[];
}

export interface WearableDailySeriesPoint {
  date?: string;
  value?: number;
  count?: number;
}

interface WearableDailySeriesData {
  series?: WearableDailySeriesPoint[];
}

interface WearableDailySeriesEnvelope {
  Data?: WearableDailySeriesData;
  data?: WearableDailySeriesData;
}

/** 在线版本清单 app-version.json：Android/HarmonyOS 版本与签名信息。 */
export interface AppVersionManifest {
  versionName?: string;
  versionCode?: number;
  url?: string;
  sha256?: string;
  changelog?: string;
  force?: boolean;
  harmonyVersion?: string;
  harmonyVersionCode?: number;
  harmonyUrl?: string;
  harmonySha256?: string;
  harmonySize?: number;
  iosUrl?: string;
}

export interface DeviceInterpretInput {
  device?: string;
  metric_name?: string;
  hr?: number;
  hrv?: number;
  resp?: number;
  qt?: number;
  qrs?: number;
  pwv?: number;
  st?: number;
  codes?: number[];
  local_analysis?: string;
  measured_at?: string;
  lang?: string;
}

export interface DeviceInterpretResult {
  interpretation?: string;
  fallback?: boolean;
  error?: string;
}

export interface HealthEventInput {
  event_type?: string;
  title?: string;
  summary?: string;
  event_time?: string;
  details?: Record<string, string | number>;
  source_type?: string;
}

interface HealthOverviewEnvelope {
  Data?: HealthOverview;
  data?: HealthOverview;
}

interface HealthOverviewAiEnvelope {
  Data?: HealthOverviewAi;
  data?: HealthOverviewAi;
}

interface CareModeEnvelope {
  Data?: CareModeState;
  data?: CareModeState;
}

interface WearablesSummaryEnvelope {
  Data?: WearablesSummary;
  data?: WearablesSummary;
}

interface WearableMetricsEnvelope {
  Data?: WearableMetricsData;
  data?: WearableMetricsData;
}

interface DeviceInterpretEnvelope {
  Data?: DeviceInterpretResult;
  data?: DeviceInterpretResult;
  interpretation?: string;
  fallback?: boolean;
}

export interface RingDeviceCreateData {
  device?: DeviceInfo;
  pairing_code?: string;
  pairing_expires_at?: string;
  expires_in_seconds?: number;
}

export interface RingPairData {
  device_id?: string;
  member_id?: string;
  platform?: string;
  status?: string;
  ingest_token?: string;
  token_type?: string;
  paired_at?: string;
  device?: DeviceInfo;
}

export interface RingIngestMetric {
  metric_type: string;
  value?: number;
  value_text?: string;
  unit?: string;
  start_at: string;
  source?: string;
  systolic?: number;
  diastolic?: number;
}

/**
 * 设备电量上报（WEAR-006）。
 *
 * `percentMode=false` 表示 `percent` 不可用，只有 `level`（0–4 档）——
 * 后端会把这类读数判为 `unknown`，绝不会把 3 格显示成 3%。
 */
export interface RingBatteryUpload {
  percent: number;
  percent_mode: boolean;
  level: number;
  charging: boolean;
  at: string;
}

export interface RingIngestPayload {
  source: string;
  data_type: string;
  metrics: RingIngestMetric[];
  /** 电量随上报一起带上，服务端写 device_meta.battery_*（鸿蒙此前完全没带）。 */
  battery?: RingBatteryUpload;
}

export interface RingIngestResult {
  device_id?: string;
  member_id?: string;
  source?: string;
  total?: number;
  inserted?: number;
  skipped?: number;
  duplicates?: number;
  invalid?: number;
  status?: string;
  errors?: Record<string, string>[];
  last_sync_at?: string;
  goals_updated?: number;
}

interface RingDeviceCreateEnvelope {
  Data?: RingDeviceCreateData;
  data?: RingDeviceCreateData;
}

interface RingPairEnvelope {
  Data?: RingPairData;
  data?: RingPairData;
}

interface RingIngestEnvelope {
  Data?: RingIngestResult;
  data?: RingIngestResult;
}

export interface VoicePreset {
  id: string;
  name: string;
  gender?: string;
  age?: string;
  engine?: string;
  tone?: string;
}

export interface VoiceRobotData {
  voice_id?: string;
  voice_name?: string;
  voice_gender?: string;
  voice_age?: string;
  voice_engine?: string;
  voice_clone_status?: string;
  voice_clone_note?: string;
  presets?: VoicePreset[];
  single_voice?: boolean;
}

interface VoiceRobotEnvelope {
  Data?: VoiceRobotData;
  data?: VoiceRobotData;
}

export interface VoiceSampleResult {
  sample_id?: string;
  clone_status?: string;
  note?: string;
  voice_robot?: VoiceRobotData;
}

export interface MedicationRecordItem {
  id?: string;
  content?: string;
  record_date?: string;
  record_time?: string;
  source?: string;
  document_id?: string;
  parsed_text?: string;
  reminder_completed?: boolean;
  created_at?: string;
}

export interface LocationSettingData {
  enabled?: boolean;
  notify_family?: boolean;
  home_lat?: number;
  home_lng?: number;
  home_address?: string;
  radius_m?: number;
  interval_minutes?: number;
  min_age?: number;
  member_id?: string;
  member_name?: string;
  age?: number;
  eligible?: boolean;
  can_edit?: boolean;
  updated_at?: string;
}

interface LocationSettingEnvelope {
  Data?: LocationSettingData;
  data?: LocationSettingData;
}

export interface LocationLiveRecord {
  lat?: number;
  lng?: number;
  address?: string;
  accuracy_m?: number;
  recorded_at?: string;
  distance_from_home_m?: number;
}

export interface LocationLiveData {
  status?: string;
  request_id?: string;
  expires_in?: number;
  member_name?: string;
  record?: LocationLiveRecord;
}

export interface LocationLiveRequest {
  request_id?: string;
  member_id?: string;
  requested_at?: string;
}

interface LocationLiveEnvelope {
  Data?: LocationLiveData;
  data?: LocationLiveData;
}

interface LocationPendingData {
  items?: LocationLiveRequest[];
}

interface LocationPendingEnvelope {
  Data?: LocationPendingData;
  data?: LocationPendingData;
}

interface LocationReverseData {
  label?: string;
  name?: string;
}

interface LocationReverseEnvelope {
  Data?: LocationReverseData;
  data?: LocationReverseData;
}

interface LocationRecordsData {
  items?: LocationLiveRecord[];
}

interface LocationRecordsEnvelope {
  Data?: LocationRecordsData;
  data?: LocationRecordsData;
}

export interface BpCalibrationInput {
  sysOffset: number;
  diaOffset: number;
}

/** 服务端 `member_bp_calibrations` 的写入体（与后端 BpCalibrationPatch 同名字段）。 */
export interface BpCalibrationPatchBody {
  sys_offset: number;
  dia_offset: number;
  ref_sys?: number;
  ref_dia?: number;
  samples: number;
}

/** 档案四版块中的一条要点（highlights / items 元素）。 */
export interface ArchiveBlockItem {
  date?: string;
  text?: string;
}

/** 档案四版块（饮食/运动/用药/其他）。 */
export interface ArchiveBlock {
  key: string;
  label: string;
  count: number;
  days?: number;
  highlights?: string[];
  /** 「其他记录」保留子分类：{子类 key: 条数 或 列表}。 */
  groups?: Record<string, number>;
  items?: ArchiveBlockItem[];
}

/** 档案四版块接口返回（对齐后端 archive_blocks_service.period_blocks）。 */
export interface ArchiveBlocksData {
  period: string;
  start_date: string;
  end_date: string;
  days: number;
  total: number;
  blocks: ArchiveBlock[];
}

/**
 * 血压校准上传端口。
 *
 * `BpCalibration.ets` 不直接依赖 ApiClient（避免服务层互相 import 成环），
 * 由页面把实现了该端口的 ApiClient 传进去。
 */
export interface ApiBpCalibrationPort {
  calibrationMemberId(): string;

  putBpCalibration(memberId: string, body: BpCalibrationPatchBody): Promise<string>;

  /** 拉取服务端校准（换机恢复 / 他端校准同步）。 */
  getBpCalibration(memberId: string): Promise<string>;
}

/** 用药咨询请求体（对齐 Android /voice/medicine）。 */
export interface MedicineConsultInput {
  question: string;
  member_id: string;
  image_base64?: string;
}

interface VoiceSampleEnvelope {
  Data?: VoiceSampleResult;
  data?: VoiceSampleResult;
}

export class ApiClient implements ApiBpCalibrationPort {
  private token: string = '';
  private language: string = 'zh-CN';
  private memberId: string = '';

  /**
   * 血压校准上传用的成员 ID。
   *
   * 与其它接口一致由页面注入（`setMemberId`），不在这里猜归属；
   * 为空时上传会被跳过，绝不写到别的成员名下。
   */
  calibrationMemberId(): string {
    return this.memberId;
  }

  setMemberId(memberId: string): void {
    this.memberId = memberId;
  }

  /** PUT /records/members/{id}/bp-calibration：血压个人校准的唯一事实来源。 */
  async putBpCalibration(memberId: string,
    body: BpCalibrationPatchBody): Promise<string> {
    return await this.request(
      `/api/v1/records/members/${memberId}/bp-calibration`,
      http.RequestMethod.PUT, JSON.stringify(body));
  }

  /** 拉取服务端血压校准（对齐 Android BpCalibrationStore.fetchFromServer）。 */
  async getBpCalibration(memberId: string): Promise<string> {
    return await this.request(`/api/v1/records/members/${memberId}/bp-calibration`,
      http.RequestMethod.GET);
  }

  setToken(token: string): void {
    this.token = token;
  }

  getToken(): string {
    return this.token;
  }

  private headers(): Record<string, string> {
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Accept-Language': this.language
    };
    if (this.token.length > 0) {
      headers['Authorization'] = `Bearer ${this.token}`;
    }
    return headers;
  }

  private async request(path: string, method: http.RequestMethod, body?: string,
    deviceToken?: string): Promise<string> {
    // 2026-12-12 修复：新账号/建档阶段 memberId 可能为空串，拼出
    // `/records/members//updates` 这类无意义路径，后端会返回 404 Not Found，
    // 用户就在档案页看到「读取待确认更新失败：HTTP 404」。
    // 这类请求本身没有意义，直接在客户端拦掉并返回空信封，
    // 既不污染界面错误提示，也省一次网络往返。
    if (path.indexOf('/members//') >= 0) {
      return '{"Data":{"items":[],"total":0}}';
    }
    const request = http.createHttp();
    try {
      const headers = this.headers();
      if (deviceToken !== undefined && deviceToken.length > 0) {
        headers['X-Device-Token'] = deviceToken;
      }
      const response = await request.request(BASE_URL + path, {
        method: method,
        header: headers,
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 20000,
        readTimeout: 90000
      });
      const text = response.result as string;
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(`HTTP ${response.responseCode}: ${text}`);
      }
      return text;
    } finally {
      request.destroy();
    }
  }

  // 康养关怀（与 Android/Web 同一后端契约）
  async firstCheckAnalyze(faceBase64: string, tongueBase64: string): Promise<string> {
    const payload = JSON.stringify({
      face_image: 'data:image/jpeg;base64,' + faceBase64,
      tongue_image: 'data:image/jpeg;base64,' + tongueBase64
    });
    return this.request('/api/v1/first-check/analyze', http.RequestMethod.POST, payload);
  }

  async firstCheckHistory(): Promise<string> {
    return this.request('/api/v1/first-check/history?limit=7', http.RequestMethod.GET);
  }

  async careDialect(): Promise<string> {
    return this.request('/api/v1/care/dialect', http.RequestMethod.GET);
  }

  async saveCareDialect(dialect: string): Promise<string> {
    return this.request('/api/v1/care/dialect', http.RequestMethod.PUT, JSON.stringify({ dialect }));
  }

  async careBurnout(): Promise<string> {
    return this.request('/api/v1/care/burnout', http.RequestMethod.GET);
  }

  async submitCareBurnout(answers: string): Promise<string> {
    return this.request('/api/v1/care/burnout', http.RequestMethod.POST, answers);
  }

  async careReferral(): Promise<string> {
    return this.request('/api/v1/care/referral', http.RequestMethod.GET);
  }

  async privacyStatus(): Promise<string> {
    return this.request('/api/v1/privacy/status', http.RequestMethod.GET);
  }

  async privacyWithdraw(kind: string = 'location'): Promise<string> {
    return this.request('/api/v1/privacy/withdraw', http.RequestMethod.POST, JSON.stringify({ kind }));
  }

  async privacyGrant(kind: string = 'location'): Promise<string> {
    return this.request('/api/v1/privacy/grant', http.RequestMethod.POST, JSON.stringify({ kind }));
  }

  async sendSos(message: string): Promise<string> {
    return this.request('/api/v1/sos', http.RequestMethod.POST, JSON.stringify({ message }));
  }

  /**
   * 2026-12-14（HARMONY-002）家庭位置：经纬度反查地址。
   * 返回 JSON 文本（与 locationSetting 等既有方法一致），调用方自行 JSON.parse。
   */
  async locationReverse(lat: number, lng: number): Promise<string> {
    return this.request(
      `/api/v1/locations/reverse?lat=${lat}&lng=${lng}`,
      http.RequestMethod.GET);
  }

  /**
   * 2026-12-14（HARMONY-002）家庭位置：关键词搜索地址。
   * 返回 JSON 文本，items 里每项含 name/address/lat/lng（坐标已转 WGS-84）。
   */
  async locationSearch(q: string, limit: number = 8): Promise<string> {
    return this.request(
      `/api/v1/locations/search?q=${encodeURIComponent(q)}&limit=${limit}`,
      http.RequestMethod.GET);
  }

  async weeklyStory(): Promise<string> {
    return this.request('/api/v1/care/weekly-story?days=7', http.RequestMethod.GET);
  }

  async careCheckIn(type: string): Promise<string> {
    return this.request('/api/v1/care/check-in', http.RequestMethod.POST, JSON.stringify({ type }));
  }

  async familyMessages(limit: number = 20): Promise<string> {
    return this.request(`/api/v1/care/messages?limit=${limit}`, http.RequestMethod.GET);
  }

  async celebrations(): Promise<string> {
    return this.request('/api/v1/care/celebrations', http.RequestMethod.GET);
  }

  /** 照护话术卡（对齐 Android CaregiverScriptsActivity /care/scripts）。 */
  async careScripts(): Promise<string> {
    return this.request('/api/v1/care/scripts', http.RequestMethod.GET);
  }

  /** 家人留言（对齐 Android FamilyCareActivity /care/messages）。 */
  async postFamilyMessage(memberId: string, text: string, fromName: string): Promise<string> {
    const body = JSON.stringify({ member_id: memberId, text: text, from_name: fromName });
    return this.request('/api/v1/care/messages', http.RequestMethod.POST, body);
  }

  /** 我的知识库：文档列表（私有 RAG）。 */
  async privateKbDocs(): Promise<string> {
    return this.request('/api/v1/private-kb/docs?limit=200', http.RequestMethod.GET);
  }

  /** 我的知识库：RAG-Wiki。 */
  async privateKbWiki(): Promise<string> {
    return this.request('/api/v1/private-kb/wiki', http.RequestMethod.GET);
  }

  /** 我的知识库：问我的私库（返回 answer + citations）。 */
  async privateKbAsk(query: string): Promise<string> {
    return this.request('/api/v1/private-kb/ask', http.RequestMethod.POST, JSON.stringify({ query }));
  }

  /** 我的知识库：新增一条笔记。 */
  async privateKbAddNote(title: string, content: string): Promise<string> {
    const body = JSON.stringify({ title, content, doc_type: 'wiki', tags: [] });
    return this.request('/api/v1/private-kb/notes', http.RequestMethod.POST, body);
  }

  /** 灵动机器人：已绑定设备列表。 */
  async xiaozhiBindings(): Promise<string> {
    return this.request('/api/v1/xiaozhi/bindings', http.RequestMethod.GET);
  }

  /** 灵动机器人：扫码/输入设备号生成绑定确认。 */
  async xiaozhiPairScan(deviceId: string): Promise<string> {
    const body = JSON.stringify({ device_id: deviceId, qr: '' });
    return this.request('/api/v1/xiaozhi/pair/scan', http.RequestMethod.POST, body);
  }

  /** 灵动机器人：绑定会话状态。 */
  async xiaozhiPairStatus(sessionId: string): Promise<string> {
    return this.request(`/api/v1/xiaozhi/pair/status?session_id=${encodeURIComponent(sessionId)}`,
      http.RequestMethod.GET);
  }

  /** 老人外出：多区域围栏列表（对齐 Android GeofenceActivity）。 */
  async locationFences(memberId: string): Promise<string> {
    return this.request(`/api/v1/locations/members/${memberId}/fences`, http.RequestMethod.GET);
  }

  /** 老人外出：新增围栏。 */
  async createLocationFence(memberId: string, name: string, lat: number, lng: number,
    radiusM: number): Promise<string> {
    const body = JSON.stringify({
      name, lat, lng, radius_m: radiusM,
      notify_enter: true, notify_leave: true, enabled: true
    });
    return this.request(`/api/v1/locations/members/${memberId}/fences`, http.RequestMethod.POST, body);
  }

  /** 老人外出：删除围栏。 */
  async deleteLocationFence(fenceId: string): Promise<string> {
    return this.request(`/api/v1/locations/fences/${fenceId}`, http.RequestMethod.DELETE);
  }

  /** 用药咨询（对齐 Android MedicineConsultActivity /voice/medicine）。 */
  async medicineConsult(question: string, memberId: string, imageBase64: string = ''): Promise<string> {
    const payload: MedicineConsultInput = {
      question: question.length > 0 ? question : '这个药适合我吗？',
      member_id: memberId
    };
    if (imageBase64.length > 0) payload.image_base64 = imageBase64;
    return this.request('/api/v1/voice/medicine', http.RequestMethod.POST, JSON.stringify(payload));
  }

  private async requestBytes(path: string, method: http.RequestMethod, body?: string): Promise<ArrayBuffer> {
    const request = http.createHttp();
    try {
      const response = await request.request(BASE_URL + path, {
        method: method,
        header: this.headers(),
        extraData: body,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 20000,
        readTimeout: 30000
      });
      const data = response.result as ArrayBuffer;
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(`HTTP ${response.responseCode}`);
      }
      return data;
    } finally {
      request.destroy();
    }
  }

  async voiceRobot(): Promise<VoiceRobotData> {
    const text = await this.request('/api/v1/voice/robot', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as VoiceRobotEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async selectVoice(voiceId: string): Promise<VoiceRobotData> {
    const body = JSON.stringify({ voice_id: voiceId });
    const text = await this.patchRequest('/api/v1/voice/robot', body);
    const envelope = JSON.parse(text) as VoiceRobotEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async previewVoice(text: string, voiceId: string): Promise<ArrayBuffer> {
    const body = JSON.stringify({ text: text, voice_id: voiceId });
    return await this.requestBytes('/api/v1/voice/robot/preview', http.RequestMethod.POST, body);
  }

  async cloudTts(text: string, speed: number = 0.95): Promise<ArrayBuffer> {
    const body = JSON.stringify({ text: text, speed: speed });
    return await this.requestBytes('/api/v1/voice/tts', http.RequestMethod.POST, body);
  }

  async uploadVoiceSample(sampleBase64: string, filename: string): Promise<VoiceSampleResult> {
    const body = JSON.stringify({ sample_base64: sampleBase64, filename: filename });
    const text = await this.request('/api/v1/voice/robot/sample', http.RequestMethod.POST, body);
    const envelope = JSON.parse(text) as VoiceSampleEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async locationSetting(memberId: string): Promise<LocationSettingData> {
    const text = await this.request(`/api/v1/locations/members/${memberId}/setting`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as LocationSettingEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async saveLocationSetting(memberId: string, input: LocationSettingData): Promise<LocationSettingData> {
    const session = rcp.createSession();
    try {
      const request = new rcp.Request(BASE_URL + `/api/v1/locations/members/${memberId}/setting`,
        'PUT', this.headers(), JSON.stringify(input));
      const response = await session.fetch(request);
      const text = response.toString() ?? '';
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw new Error(`HTTP ${response.statusCode}: ${text}`);
      }
      const envelope = JSON.parse(text) as LocationSettingEnvelope;
      return envelope.Data ?? envelope.data ?? {};
    } finally {
      session.close();
    }
  }

  async postLocationRecord(memberId: string, lat: number, lng: number, accuracy: number,
    speed: number, isMoving: boolean, address: string = '', requestId: string = ''): Promise<void> {
    const body = JSON.stringify({
      lat: lat,
      lng: lng,
      accuracy_m: accuracy,
      speed_mps: speed,
      is_moving: isMoving,
      address: address,
      request_id: requestId,
      recorded_at: new Date().toISOString()
    });
    await this.request(`/api/v1/locations/members/${memberId}/records`, http.RequestMethod.POST, body);
  }

  async pendingLiveRequests(): Promise<LocationLiveRequest[]> {
    const text = await this.request('/api/v1/locations/live-request/pending', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as LocationPendingEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.items ?? [];
  }

  async reverseLocation(lat: number, lng: number): Promise<string> {
    const text = await this.request(
      `/api/v1/locations/reverse?lat=${lat}&lng=${lng}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as LocationReverseEnvelope;
    const data = envelope.Data ?? envelope.data;
    return (data?.label ?? data?.name ?? '').trim();
  }

  /** 语音设备配对码（对齐 Android XiaozhiBindActivity，后端 create_bind_code）。 */
  async voiceDeviceCode(memberId: string): Promise<string> {
    const body = JSON.stringify({ member_id: memberId });
    return await this.request('/api/v1/xiaozhi/device-bind-code',
      http.RequestMethod.POST, body);
  }

  /** 用药记录列表（对齐 Android MedicationRecordActivity）。 */
  async medicationRecords(memberId: string): Promise<string> {
    return await this.request(`/api/v1/records/members/${memberId}/medication-records?limit=100`,
      http.RequestMethod.GET);
  }

  /** 新增用药记录。 */
  async createMedicationRecord(memberId: string, body: string): Promise<string> {
    return await this.request(`/api/v1/records/members/${memberId}/medication-records`,
      http.RequestMethod.POST, body);
  }

  /** 删除用药记录。 */
  async deleteMedicationRecord(memberId: string, recordId: string): Promise<string> {
    return await this.request(`/api/v1/records/members/${memberId}/medication-records/${recordId}`,
      http.RequestMethod.DELETE);
  }

  /** 健康分析概览（对齐 Android HealthAnalysisActivity，后端 health_overview）。 */
  async analysisOverview(memberId: string): Promise<string> {
    return await this.request(`/api/v1/records/members/${memberId}/health-overview`,
      http.RequestMethod.GET);
  }

  /** 家庭里开启外出定位的成员（对齐 Android /api/v1/locations/family/members）。 */
  async locationFamilyMembers(): Promise<FamilyMemberInfo[]> {
    const text = await this.request('/api/v1/locations/family/members', http.RequestMethod.GET);
    const env = JSON.parse(text) as Record<string, Object>;
    const data = (env.Data ?? env.data) as Record<string, Object> | null;
    const items: FamilyMemberInfo[] = [];
    const raw = data?.items;
    if (raw !== undefined) {
      const list = raw as FamilyMemberInfo[];
      for (const one of list) {
        items.push(one);
      }
    }
    return items;
  }

  async locationRecords(memberId: string): Promise<LocationLiveRecord[]> {
    const text = await this.request(
      `/api/v1/locations/members/${memberId}/records?hours=168&limit=500`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as LocationRecordsEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.items ?? [];
  }

  async requestLiveLocation(memberId: string): Promise<LocationLiveData> {
    const session = rcp.createSession();
    try {
      const request = new rcp.Request(BASE_URL + `/api/v1/locations/members/${memberId}/live-request`,
        'POST', this.headers(), '{}');
      const response = await session.fetch(request);
      const text = response.toString() ?? '';
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw new Error(`HTTP ${response.statusCode}: ${text}`);
      }
      const envelope = JSON.parse(text) as LocationLiveEnvelope;
      return envelope.Data ?? envelope.data ?? {};
    } finally {
      session.close();
    }
  }

  async liveLocationResult(memberId: string, requestId: string): Promise<LocationLiveData> {
    const text = await this.request(
      `/api/v1/locations/members/${memberId}/live-request/${requestId}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as LocationLiveEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  private async patchRequest(path: string, body: string): Promise<string> {
    const session = rcp.createSession();
    try {
      const request = new rcp.Request(BASE_URL + path, 'PATCH', this.headers(), body);
      const response = await session.fetch(request);
      const text = response.toString() ?? '';
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw new Error(`HTTP ${response.statusCode}: ${text}`);
      }
      return text;
    } finally {
      session.close();
    }
  }

  async login(phone: string, password: string): Promise<LoginData> {
    const payload: string = JSON.stringify({ phone: phone, password: password });
    const text = await this.request('/api/v1/users/login', http.RequestMethod.POST, payload);
    const envelope = JSON.parse(text) as LoginEnvelope;
    const data = envelope.Data ?? envelope.data;
    if (!data || !data.access_token) {
      throw new Error(envelope.message ?? '登录失败，服务未返回登录凭证');
    }
    this.token = data.access_token;
    return data;
  }

  async preferences(): Promise<PreferencesData> {
    const text = await this.request('/api/v1/users/preferences', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as PreferencesEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  setLanguage(language: string): void {
    this.language = language || 'zh-CN';
  }

  async updateLanguage(language: string): Promise<void> {
    const body: string = JSON.stringify({ language: language });
    await this.patchRequest('/api/v1/users/preferences', body);
  }

  async updateWakePhrases(wakeWord: string, endPhrase: string): Promise<void> {
    const body: string = JSON.stringify({ wake_word: wakeWord, end_phrase: endPhrase });
    await this.patchRequest('/api/v1/users/preferences', body);
  }

  async register(username: string, phone: string, password: string, inviteCode: string = '',
    referralCode: string = ''): Promise<void> {
    const payload: string = JSON.stringify({
      username: username,
      phone: phone,
      password: password,
      role: 'patient',
      invite_code: inviteCode.length > 0 ? inviteCode : undefined,
      referral_code: referralCode.length > 0 ? referralCode : undefined
    });
    await this.request('/api/v1/users/register', http.RequestMethod.POST, payload);
  }

  /**
 * 提交建档资料（三端统一契约，见 docs/onboarding-parity-spec-2026-12-12.md）。
 *
 * 2026-12-12 修复：旧实现把 `creation_mode` 硬编码成 'personal'、
 * 把 `checkups`/`cases` 硬编码成空数组，导致**用户在 UI 里填的体检与病例被静默丢弃**，
 * 与 Android 的 4 步流程完全不一致（用户要求三端建档一致，便于低成本导入期初资料）。
 * 现在全部按入参真实提交。
 */
  async completeOnboarding(
  personal: OnboardingPersonal,
  history: OnboardingHistoryItem[] = [],
  options?: OnboardingSubmitOptions
): Promise<void> {
  const personalBody: OnboardingPersonalPayload = {
    name: personal.name,
    gender: personal.gender,
    birth_date: personal.birth_date,
    phone: personal.phone
  };
  if (personal.height_cm !== undefined && `${personal.height_cm}`.trim().length > 0) {
    personalBody.height_cm = personal.height_cm;
  }
  if (personal.weight_kg !== undefined && `${personal.weight_kg}`.trim().length > 0) {
    personalBody.weight_kg = personal.weight_kg;
  }
  if (personal.city !== undefined && personal.city.trim().length > 0) {
    personalBody.city = personal.city;
  }
  const opts: OnboardingSubmitOptions = options ?? {};
  const mode: string = opts.creation_mode === 'family' ? 'family' : 'personal';
  const body: OnboardingCompleteBody = {
    creation_mode: mode,
    personal: personalBody,
    medical_history: history,
    checkups: opts.checkups ?? [],
    cases: opts.cases ?? []
  };
  if (mode === 'family') {
    body.family_name = (opts.family_name ?? '').trim().length > 0 ? opts.family_name!.trim() : '我的家庭';
    body.family_size = opts.family_size ?? 3;
  }
  await this.request('/api/v1/onboarding/complete', http.RequestMethod.POST, JSON.stringify(body));
}

  async history(memberId: string): Promise<HistoryItem[]> {
    const text = await this.request(
      `/api/v1/records/members/${memberId}/history?limit=50`,
      http.RequestMethod.GET
    );
    const envelope = JSON.parse(text) as HistoryEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  async coachDetail(coachId: string): Promise<CoachDetail> {
    const text = await this.request(`/api/v1/coaches/${coachId}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as CoachDetailEnvelope;
    const raw = (envelope.Data ?? envelope.data ?? {}) as RawCoach;
    return this.normalizeCoach(raw);
  }

  async myCoachConsultations(): Promise<CoachConsultation[]> {
    const text = await this.request('/api/v1/coach-consultations', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as CoachConsultationsEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.items ?? data?.consultations ?? [];
  }

  async coachConsultation(id: string): Promise<CoachConsultation> {
    const text = await this.request(`/api/v1/coach-consultations/${id}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as CoachConsultationDetailEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async sendCoachMessage(id: string, content: string): Promise<void> {
    const body: string = JSON.stringify({ content: content });
    await this.request(`/api/v1/coach-consultations/${id}/messages`, http.RequestMethod.POST, body);
  }

  async createCoachConsultation(coachId: string, memberId: string, question: string): Promise<CoachConsultationResult> {
    const body: string = JSON.stringify({
      coach_account_id: coachId,
      title: '康养咨询',
      question: question,
      member_id: memberId
    });
    const response = await this.request('/api/v1/coach-consultations', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as CoachConsultationEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 晨起 AI 问候（greeting/member_name/date/status_lines/advice/voice_text）。 */
  async morningCare(): Promise<DailyCareMorning> {
    const text = await this.request('/api/v1/daily-care/morning', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as MorningEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 今日完整康养准则（daily-guidance）。 */
  async dailyGuidance(memberId: string, lang: string, refresh: boolean, slot?: number): Promise<DailyGuidance> {
    let path = `/api/v1/daily-guidance/members/${memberId}?lang=${encodeURIComponent(lang)}`;
    if (refresh) path += '&refresh=true';
    if (slot !== undefined && slot >= 0 && slot <= 11) path += `&slot=${slot}`;
    const text = await this.request(path, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as GuidanceEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 今日康养提醒计划。 */
  async todayReminders(): Promise<ReminderItem[]> {
    const text = await this.request('/api/v1/reminders/today', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as RemindersEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  /** 1.2.17：今日提醒（items + sedentary + daily_report_prompt + tips，后端扩展字段可选）。 */
  async remindersToday(memberId: string, lang: string, lastActiveAt: string,
    inactiveMinutes: number): Promise<TodayRemindersData> {
    let path = `/api/v1/reminders/today?lang=${encodeURIComponent(lang)}`;
    if (memberId.length > 0) path += `&member_id=${encodeURIComponent(memberId)}`;
    if (lastActiveAt.length > 0) path += `&last_active_at=${encodeURIComponent(lastActiveAt)}`;
    if (inactiveMinutes > 0) path += `&inactive_minutes=${inactiveMinutes}`;
    const text = await this.request(path, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as TodayRemindersEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data ?? {};
  }

  /** 1.2.17：今日情况上报（读取）。 */
  async dailyReportToday(memberId: string): Promise<DailyReport> {
    const text = await this.request(
      `/api/v1/records/members/${memberId}/daily-reports/today`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as DailyReportEnvelope;
    return envelope.Data ?? envelope.data ?? envelope.report ?? {};
  }

  /** 1.2.17：保存/更新今日情况上报（同日 upsert）。 */
  async saveDailyReport(memberId: string, input: DailyReportInput): Promise<DailyReport> {
    const body: string = JSON.stringify(input);
    const text = await this.request(
      `/api/v1/records/members/${memberId}/daily-reports`, http.RequestMethod.POST, body);
    const envelope = JSON.parse(text) as DailyReportEnvelope;
    return envelope.Data ?? envelope.data ?? envelope.report ?? {};
  }

  /** 打卡（nap / dinner / sleep）。 */
  async postCheckin(checkinType: string): Promise<void> {
    const body: string = JSON.stringify({ checkin_type: checkinType, status: 'done' });
    await this.request('/api/v1/daily-care/checkins', http.RequestMethod.POST, body);
  }

  /** 午睡检测（戒指/手环睡眠记录）。 */
  async napStatus(): Promise<boolean> {
    const text = await this.request('/api/v1/daily-care/nap-status', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as NapStatusEnvelope;
    return (envelope.Data ?? envelope.data)?.detected === true;
  }

  /** 推荐有礼：汇总（推荐码/邀请数/积分）。 */
  async referralSummary(): Promise<ReferralSummary> {
    const text = await this.request('/api/v1/referral/summary', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as ReferralSummaryEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 推荐有礼：受邀列表。 */
  async referralInvitees(): Promise<ReferralInvitee[]> {
    const text = await this.request('/api/v1/referral/invitees', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as ReferralInviteesEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  /** 家庭创建者：待审核的加入申请列表。 */
  async inviteRequests(): Promise<InviteRequestItem[]> {
    const text = await this.request('/api/v1/invites/requests', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as InviteRequestsEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  /** 家庭创建者：同意 / 拒绝加入申请。 */
  async reviewInviteRequest(requestId: string, approve: boolean, note: string): Promise<void> {
    const body: string = JSON.stringify({ approve: approve, note: note });
    await this.request(`/api/v1/invites/requests/${requestId}/review`,
      http.RequestMethod.POST, body);
  }

  /** 申请人：我的加入申请状态（pending/approved/rejected）。 */
  async myInviteRequests(): Promise<MyInviteRequestItem[]> {
    const text = await this.request('/api/v1/invites/my-requests', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as MyInviteRequestsEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  /** 申请人：用邀请码提交加入申请（后端返回 pending，需创建者审核）。 */
  async redeemInvite(code: string): Promise<InviteRedeemResult> {
    const text = await this.request(
      `/api/v1/invites/${encodeURIComponent(code)}/redeem`, http.RequestMethod.POST);
    const envelope = JSON.parse(text) as InviteRedeemEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async families(): Promise<FamilyInfo[]> {
    const text = await this.request('/api/v1/records/families', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as FamiliesEnvelope;
    const payload = envelope.Data ?? envelope.data;
    return payload?.items ?? [];
  }

  async createFamily(name: string, remark: string): Promise<FamilyInfo> {
    const payload: CreateFamilyInput = { name: name, remark: remark };
    const body: string = JSON.stringify(payload);
    const text = await this.request('/api/v1/records/families', http.RequestMethod.POST, body);
    const data = JSON.parse(text) as FamilyDetailEnvelope;
    return data.Data ?? data.data ?? {};
  }

  async updateFamily(familyId: string, name: string, remark: string): Promise<void> {
    const body: string = JSON.stringify({ name: name, remark: remark });
    await this.patchRequest(`/api/v1/records/families/${familyId}`, body);
  }

  async deleteFamily(familyId: string): Promise<void> {
    await this.request(`/api/v1/records/families/${familyId}`, http.RequestMethod.DELETE);
  }

  async createMember(familyId: string, name: string, relation: string, gender: string,
    birthDate: string): Promise<FamilyMemberInfo> {
    const payload: CreateMemberInput = {
      name: name,
      relation: relation,
      gender: gender,
      birth_date: birthDate
    };
    const body: string = JSON.stringify(payload);
    const text = await this.request(`/api/v1/records/families/${familyId}/members`,
      http.RequestMethod.POST, body);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as FamilyMemberInfo;
  }

  async validateInvite(code: string): Promise<InviteValidation> {
    const text = await this.request(`/api/v1/invites/validate?code=${encodeURIComponent(code)}`,
      http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as InviteValidation;
  }

  async inviteFamily(familyId: string): Promise<InviteInfo> {
    const body: string = JSON.stringify({
      invite_type: 'family',
      family_id: familyId,
      role: 'user',
      max_uses: 20,
      expires_days: 30
    });
    const text = await this.request('/api/v1/invites', http.RequestMethod.POST, body);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as InviteInfo;
  }

  async family(familyId: string): Promise<FamilyInfo> {
    const text = await this.request(`/api/v1/records/families/${familyId}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as FamilyDetailEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async setDefaultMember(memberId: string): Promise<void> {
    await this.request(`/api/v1/records/members/${memberId}/set-default`, http.RequestMethod.POST);
  }

  async modelProviders(): Promise<ModelProviderItem[]> {
    const response = await this.request('/api/v1/builtin/providers_with_models', http.RequestMethod.GET);
    const envelope = JSON.parse(response) as ModelProvidersEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.providers ?? data?.items ?? [];
  }

  async conversations(): Promise<ConversationItem[]> {
    const text = await this.request('/api/v1/conversations/me', http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    const list = (data.Data ?? data.data) as ConversationItem[] | null;
    return list ?? [];
  }

  async conversationMessages(conversationId: string): Promise<ConversationMessage[]> {
    const body: string = JSON.stringify({ conversation_id: conversationId });
    const text = await this.request('/api/v1/conversations/messages', http.RequestMethod.POST, body);
    const data = JSON.parse(text) as Record<string, Object>;
    const list = (data.Data ?? data.data) as ConversationMessage[] | null;
    return list ?? [];
  }

  async deleteConversation(conversationId: string): Promise<void> {
    const body: string = JSON.stringify({ conversation_id: conversationId });
    await this.request('/api/v1/conversations/delete', http.RequestMethod.POST, body);
  }

  async deleteChatMessage(messageId: string): Promise<void> {
    const body: string = JSON.stringify({ message_id: messageId });
    await this.request('/api/v1/conversations/messages/delete', http.RequestMethod.POST, body);
  }

  async escalations(): Promise<EscalationTicket[]> {
    const text = await this.request('/api/v1/clinical/escalations?limit=20', http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    const payload = (data.Data ?? data.data) as Record<string, Object> | null;
    if (payload) {
      const list = (payload.items ?? payload.escalations ?? payload.tickets) as EscalationTicket[] | undefined;
      if (list) return list;
    }
    return [];
  }

  async createEscalation(level: string, reason: string, conversationId: string, memberId: string,
    contact: string): Promise<EscalationTicket> {
    const body: string = JSON.stringify({
      level: level,
      source: 'chat',
      reason: reason,
      conversation_id: conversationId,
      member_id: memberId,
      contact: contact
    });
    const text = await this.request('/api/v1/clinical/escalations', http.RequestMethod.POST, body);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as EscalationTicket;
  }

  async providersFiltered(): Promise<ProviderConfigItem[]> {
    const text = await this.request('/api/v1/providers/filter?type=all', http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    const list = (data.Data ?? data.data) as ProviderConfigItem[] | null;
    return list ?? [];
  }

  async tongueDatasetStats(): Promise<TongueDatasetStats> {
    const text = await this.request('/api/v1/tongue/datasets/stats', http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as TongueDatasetStats;
  }

  async tongueDatasetSamples(limit: number, offset: number): Promise<TongueSamplePage> {
    const text = await this.request(
      `/api/v1/tongue/datasets/samples?limit=${limit}&offset=${offset}`, http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as TongueSamplePage;
  }

  async tongueDatasetBenchmark(): Promise<TongueBenchmark> {
    const text = await this.request('/api/v1/tongue/datasets/benchmark', http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as TongueBenchmark;
  }

  async persona(memberId: string): Promise<MemberPersona> {
    const text = await this.request(`/api/v1/records/members/${memberId}/persona`, http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as MemberPersona;
  }

  async rebuildPersona(memberId: string): Promise<MemberPersona> {
    const text = await this.request(`/api/v1/records/members/${memberId}/persona/rebuild`,
      http.RequestMethod.POST);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as MemberPersona;
  }

  async updatePersona(memberId: string, patch: PersonaPatch): Promise<MemberPersona> {
    const body: string = JSON.stringify(patch);
    const text = await this.patchRequest(`/api/v1/records/members/${memberId}/persona`, body);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as MemberPersona;
  }

  async updateProvider(providerId: string, apiKey: string, baseUrl: string): Promise<void> {
    const body: string = JSON.stringify({ provider_id: providerId, api_key: apiKey, base_url: baseUrl });
    await this.request('/api/v1/provider/update', http.RequestMethod.POST, body);
  }

  async createProvider(name: string, label: string, baseUrl: string): Promise<void> {
    const body: string = JSON.stringify({
      name: name,
      label: label,
      base_url: baseUrl,
      provider_type: 'custom'
    });
    await this.request('/api/v1/provider/create', http.RequestMethod.POST, body);
  }

  async deleteProvider(providerId: string): Promise<void> {
    const body: string = JSON.stringify({ provider_id: providerId });
    await this.request('/api/v1/provider/delete', http.RequestMethod.POST, body);
  }

  async verifyApiKey(payload: ProviderApiKeyVerify): Promise<Record<string, Object>> {
    const body: string = JSON.stringify(payload);
    const text = await this.request('/api/v1/provider/verify_api_key', http.RequestMethod.POST, body);
    return JSON.parse(text) as Record<string, Object>;
  }

  async createModelConfig(payload: ModelConfigInput): Promise<void> {
    const body: string = JSON.stringify(payload);
    await this.request('/api/v1/model/config/create', http.RequestMethod.POST, body);
  }

  async updateModelConfig(modelConfigId: string, label: string, modelName: string,
    apiKey: string, baseUrl: string): Promise<void> {
    const body: string = JSON.stringify({
      model_config_id: modelConfigId,
      label: label,
      model_name: modelName,
      api_key: apiKey,
      base_url: baseUrl
    });
    await this.request('/api/v1/model/config/update', http.RequestMethod.POST, body);
  }

  async deleteModelConfig(modelConfigId: string): Promise<void> {
    const body: string = JSON.stringify({ model_config_id: modelConfigId });
    await this.request('/api/v1/model/config/delete', http.RequestMethod.POST, body);
  }

  async analyzeTongue(imageDataUrl: string, info: string, memberId: string = ''): Promise<TongueAnalysis> {
    const payload: AnalyzeTonguePayload = { image_url: imageDataUrl, additional_info: info };
    if (memberId.length > 0) payload.member_id = memberId;
    const body: string = JSON.stringify(payload);
    const response = await this.request('/api/v1/tongue/analyze', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as TongueEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async tongueHistory(page: number, pageSize: number): Promise<TongueHistoryPage> {
    const text = await this.request(
      `/api/v1/tongue/history?page=${page}&page_size=${pageSize}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as TongueHistoryEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 历史档案：refresh=true 强制后端重算（设备同步后立即看到最新数据）。 */
  /**
   * 档案四版块（日/周/月/年同一结构）。
   *
   * 后端复用 build_daily_archive 逐日取 sections 再聚合，
   * 与每日档案、AI 上下文同一口径（不另造取数）。
   */
  async archiveBlocks(memberId: string, period: string = 'week',
    date: string = ''): Promise<ArchiveBlocksData> {
    let url: string = `/api/v1/records/members/${memberId}/archive-blocks?period=${period}`;
    if (date.length > 0) url += `&date=${date}`;
    const text = await this.request(url, http.RequestMethod.GET);
    const env = JSON.parse(text) as Record<string, Object>;
    const data = (env.Data ?? env.data) as ArchiveBlocksData | null;
    if (data === null || data === undefined) {
      const empty: ArchiveBlocksData = {
        period: period, start_date: '', end_date: '', days: 0, total: 0, blocks: []
      };
      return empty;
    }
    return data;
  }

  async memberArchive(memberId: string, period: string, refresh: boolean = false): Promise<MemberArchive> {
    const flag = refresh ? '&refresh=true' : '';
    const text = await this.request(
      `/api/v1/records/members/${memberId}/archive?period=${period}${flag}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as MemberArchiveEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async familyAlerts(limit: number): Promise<FamilyAlertItem[]> {
    const text = await this.request(
      `/api/v1/notifications/family-alerts?limit=${limit}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as FamilyAlertsEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.items ?? [];
  }

  async createConsultation(
    chief: string, present: string, past: string, family: string, age: string, sex: string
  ): Promise<ConsultationRecord> {
    const empty: EmptyMap = {};
    const intake: ConsultationIntakeBody = {
      chief_complaint: chief,
      present_history: present,
      past_history: past,
      family_history: family,
      allergies: [],
      medications: [],
      lifestyle: empty,
      vitals: empty,
      age: age,
      sex: sex
    };
    const payload: ConsultationBody = { intake: intake };
    const body: string = JSON.stringify(payload);
    const response = await this.request('/api/v1/clinical/consultations', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as ConsultationEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  private normalizeConsultation(raw: ConsultationRecord): ConsultationRecord {
    const soap = raw.soap;
    if (soap) {
      raw.subjective = raw.subjective ?? soap.subjective;
      raw.objective = raw.objective ?? soap.objective;
      raw.assessment = raw.assessment ?? soap.assessment;
      raw.plan = raw.plan ?? soap.plan;
    }
    return raw;
  }

  async consultationDetail(consultationId: string): Promise<ConsultationRecord> {
    const text = await this.request(`/api/v1/clinical/consultations/${consultationId}`,
      http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    const record = (data.Data ?? data.data) as ConsultationRecord;
    return this.normalizeConsultation(record);
  }

  async exportConsultation(consultationId: string): Promise<string> {
    const text = await this.request(
      `/api/v1/clinical/consultations/${consultationId}/export?format=markdown`, http.RequestMethod.GET);
    return text;
  }

  async consultations(): Promise<ConsultationRecord[]> {
    const response = await this.request('/api/v1/clinical/consultations?limit=20', http.RequestMethod.GET);
    const envelope = JSON.parse(response) as ConsultationsEnvelope;
    const items = (envelope.Data ?? envelope.data)?.items ?? [];
    return items.map((item: ConsultationRecord) => this.normalizeConsultation(item));
  }

  async questionnaire(instrument: string, answers: number[], memberId: string): Promise<QuestionnaireResult> {
    const path = instrument === 'PHQ-9' ? '/api/v1/clinical/mental/phq9' : '/api/v1/clinical/mental/gad7';
    const body: string = JSON.stringify({ answers: answers, member_id: memberId });
    const response = await this.request(path, http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as QuestionnaireEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async triage(text: string, memberId: string): Promise<TriageResult> {
    const body: string = JSON.stringify({ text: text, member_id: memberId });
    const response = await this.request('/api/v1/clinical/triage', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as TriageEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async checkMedication(drugs: string[], memberId: string): Promise<MedicationSafetyData> {
    const body: string = JSON.stringify({ drugs: drugs, member_id: memberId });
    const response = await this.request('/api/v1/clinical/medication/check', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as MedicationEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async preventive(age: number, sex: string): Promise<PreventiveItem[]> {
    const response = await this.request(
      `/api/v1/clinical/preventive/recommendations?age=${age}&sex=${sex}`,
      http.RequestMethod.GET
    );
    const envelope = JSON.parse(response) as PreventiveEnvelope;
    const payload = envelope.Data ?? envelope.data;
    return payload?.recommendations ?? payload?.items ?? [];
  }

  async consentStatus(): Promise<ConsentStatus> {
    const text = await this.request('/api/v1/clinical/consent/status', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as ConsentEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async revokeConsent(): Promise<void> {
    const body: string = JSON.stringify({ consent_type: 'health_consultation', reason: '用户主动撤回' });
    await this.request('/api/v1/clinical/consent/revoke', http.RequestMethod.POST, body);
  }

  async acceptConsent(): Promise<void> {
    const detail: ConsentDetail = { source: 'harmony_app', client_version: '1.0.0' };
    const consent: ConsentBody = {
      consent_type: 'health_consultation',
      version: '2026-11-v1',
      detail: detail
    };
    const body: string = JSON.stringify(consent);
    await this.request('/api/v1/clinical/consent', http.RequestMethod.POST, body);
  }

  /** 导出已脱敏个人健康数据（对齐 Android /clinical/privacy/export）。 */
  async privacyExport(): Promise<string> {
    return await this.request('/api/v1/clinical/privacy/export', http.RequestMethod.GET);
  }

  /** 删除个人健康数据；确认文案必须为「确认删除」。 */
  async privacyDelete(): Promise<string> {
    const body: string = JSON.stringify({ confirm_text: '确认删除' });
    return await this.request('/api/v1/clinical/privacy/delete', http.RequestMethod.POST, body);
  }

  async membershipPlans(): Promise<MembershipPlan[]> {
    const text = await this.request('/api/v1/membership/plans', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as PlansEnvelope;
    return (envelope.Data ?? envelope.data)?.plans ?? [];
  }

  async createMembershipOrder(planType: string, seats: number, familyId: string,
    tierYuan: number): Promise<MembershipOrder> {
    const payload: MembershipOrderCreatePayload = {
      plan_type: planType, seats: Math.max(1, seats), tier_yuan: tierYuan
    };
    if (familyId.length > 0) payload.family_id = familyId;
    const body: string = JSON.stringify(payload);
    const response = await this.request('/api/v1/membership/orders', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as OrderEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async payMembershipOrder(orderId: string): Promise<void> {
    await this.request(`/api/v1/membership/orders/${orderId}/pay`, http.RequestMethod.POST);
  }

  async membershipStatus(): Promise<MembershipStatus> {
    const text = await this.request('/api/v1/membership/status', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as MembershipEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  private normalizeCoach(raw: RawCoach): CoachListItem {
    const coach: CoachListItem = {
      accountId: raw.account_id ?? raw.accountId ?? raw.id ?? '',
      realName: raw.real_name ?? raw.realName ?? '',
      city: raw.city ?? '',
      yearsExperience: raw.years_experience ?? raw.yearsExperience ?? 0,
      specialties: raw.specialties ?? [],
      introduction: raw.introduction ?? '',
      rating: raw.rating ?? 0,
      consultationCount: raw.consultation_count ?? raw.consultationCount ?? 0,
      isOnline: raw.is_online ?? raw.isOnline ?? false
    };
    return coach;
  }

  async coaches(): Promise<CoachListItem[]> {
    const text = await this.request('/api/v1/coaches', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as CoachesEnvelope;
    const data = envelope.Data ?? envelope.data;
    const items = data?.coaches ?? data?.items ?? [];
    return items.map((item: RawCoach) => this.normalizeCoach(item));
  }

  async trends(memberId: string): Promise<TrendsData> {
    const text = await this.request(`/api/v1/records/members/${memberId}/trends`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as TrendsEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async createDevice(memberId: string, name: string): Promise<string> {
    const body: string = JSON.stringify({
      member_id: memberId,
      name: name,
      platform: 'generic',
      device_model: 'HarmonyOS BLE'
    });
    const response = await this.request('/api/v1/devices', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as DeviceEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.device?.id ?? data?.id ?? '';
  }

  async syncMetric(deviceId: string, type: string, value: number, unit: string, valueText: string): Promise<void> {
    const metric: BleMetric = {
      type: type,
      value: value,
      unit: unit,
      start_at: new Date().toISOString()
    };
    if (valueText.length > 0) {
      metric.value_text = valueText;
    }
    const body: string = JSON.stringify({ metrics: [metric], source: 'ble' });
    await this.request(`/api/v1/devices/${deviceId}/sync`, http.RequestMethod.POST, body);
  }

  async devices(memberId: string): Promise<DeviceInfo[]> {
    const text = await this.request(`/api/v1/devices?member_id=${memberId}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as DevicesEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  /** 创建待配对设备并返回 6 位配对码（对齐 Android DevicesActivity.createDevice）。 */
  async createDevicePairing(memberId: string, name: string): Promise<DeviceCreateResult> {
    const body: string = JSON.stringify({
      member_id: memberId,
      name: name,
      platform: 'generic'
    });
    const text = await this.request('/api/v1/devices', http.RequestMethod.POST, body);
    const envelope = JSON.parse(text) as DeviceCreateEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 输入设备端配对码完成绑定（对齐 Android DevicesActivity.pairDevice）。 */
  async pairDeviceByCode(code: string): Promise<void> {
    const body: string = JSON.stringify({ pairing_code: code });
    await this.request('/api/v1/devices/pair', http.RequestMethod.POST, body);
  }

  /** 解绑设备（对齐 Android DevicesActivity.revoke：PATCH status=revoked）。 */
  async revokeDevice(deviceId: string): Promise<void> {
    const body: string = JSON.stringify({ status: 'revoked' });
    await this.patchRequest(`/api/v1/devices/${deviceId}`, body);
  }

  /** 解绑穿戴设备（对齐 Android /devices/unbind-external）。 */
  async unbindDevice(externalId: string, memberId: string): Promise<void> {
    const body: string = JSON.stringify({ external_id: externalId, member_id: memberId });
    await this.request('/api/v1/devices/unbind-external', http.RequestMethod.POST, body);
  }

  /**
   * 2026-12-12 新功能 2：解绑第 1 步 —— 校验归属并（可选）签发设备端清除令牌。
   * 返回 {ok, device, action, clear_supported, clear_method, clear_token, message}
   */
  async prepareUnbind(deviceId: string, clearDeviceData: boolean): Promise<string> {
    const body: string = JSON.stringify({ device_id: deviceId, clear_device_data: clearDeviceData, ios: false });
    return await this.request('/api/v1/devices/unbind/prepare', http.RequestMethod.POST, body);
  }

  /**
   * 解绑第 2 步 —— 落审计并置设备为已解绑。
   * clearResult: cleared/unsupported/write_failed/no_response/not_attempted
   */
  async confirmUnbind(deviceId: string, clearToken: string, clearResult: string,
    clearDetail: string): Promise<string> {
    const body: string = JSON.stringify({
      device_id: deviceId, clear_token: clearToken,
      clear_result: clearResult, clear_detail: clearDetail
    });
    return await this.request('/api/v1/devices/unbind/confirm', http.RequestMethod.POST, body);
  }

  async updateGoal(goalId: string, currentValue: string): Promise<void> {
    const body: string = JSON.stringify({ current_value: Number(currentValue) });
    await this.patchRequest(`/api/v1/records/goals/${goalId}`, body);
  }

  async createGoal(memberId: string, title: string, target: string, unit: string): Promise<void> {
    const body: string = JSON.stringify({
      title: title,
      category: 'other',
      target_value: Number(target),
      unit: unit
    });
    await this.request(`/api/v1/records/members/${memberId}/goals`, http.RequestMethod.POST, body);
  }

  async createTask(memberId: string, title: string): Promise<void> {
    const body: string = JSON.stringify({
      title: title,
      task_type: 'other',
      frequency: 'once'
    });
    await this.request(`/api/v1/records/members/${memberId}/tasks`, http.RequestMethod.POST, body);
  }

  async deleteGoal(goalId: string): Promise<void> {
    await this.request(`/api/v1/records/goals/${goalId}`, http.RequestMethod.DELETE);
  }

  async cancelTask(taskId: string): Promise<void> {
    await this.request(`/api/v1/records/tasks/${taskId}/cancel`, http.RequestMethod.POST);
  }

  async completeTask(taskId: string): Promise<void> {
    await this.request(`/api/v1/records/tasks/${taskId}/complete`, http.RequestMethod.POST);
  }

  async skipTask(taskId: string): Promise<void> {
    await this.request(`/api/v1/records/tasks/${taskId}/skip`, http.RequestMethod.POST);
  }

  async applyUpdate(updateId: string): Promise<void> {
    await this.request(`/api/v1/records/updates/${updateId}/apply`, http.RequestMethod.POST);
  }

  async timeline(memberId: string): Promise<TimelineItem[]> {
    const text = await this.request(`/api/v1/records/members/${memberId}/timeline?limit=30`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as TimelineEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  async updates(memberId: string): Promise<ProfileUpdate[]> {
    const text = await this.request(`/api/v1/records/members/${memberId}/updates`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as UpdatesEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  async rebuildGoals(memberId: string): Promise<RebuildGoalsResult> {
    const text = await this.request(`/api/v1/records/members/${memberId}/goals/rebuild`,
      http.RequestMethod.POST);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as RebuildGoalsResult;
  }

  async weeklyReport(memberId: string): Promise<WeeklyReport> {
    const text = await this.request(`/api/v1/records/members/${memberId}/goals/weekly-report`,
      http.RequestMethod.GET);
    const data = JSON.parse(text) as Record<string, Object>;
    return (data.Data ?? data.data) as WeeklyReport;
  }

  async goals(memberId: string): Promise<HealthGoal[]> {
    const text = await this.request(`/api/v1/records/members/${memberId}/goals`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as GoalsEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  async tasks(memberId: string): Promise<HealthTask[]> {
    const text = await this.request(`/api/v1/records/members/${memberId}/tasks`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as TasksEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  async syncState(): Promise<string> {
    const text = await this.request('/api/v1/sync/state', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as SyncStateEnvelope;
    return (envelope.Data ?? envelope.data)?.version ?? '';
  }

  async voiceUtterances(limit: number = 50): Promise<VoiceUtteranceItem[]> {
    const text = await this.request(`/api/v1/voice/utterances?limit=${limit}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as VoiceUtteranceEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  async onboarding(): Promise<OnboardingData> {
    const text = await this.request('/api/v1/onboarding/status', http.RequestMethod.GET);
    const envelope = JSON.parse(text) as OnboardingEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async dossier(memberId: string): Promise<Dossier> {
    const text = await this.request(`/api/v1/records/members/${memberId}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as DossierEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async patchMember(memberId: string, patch: MemberPatch): Promise<void> {
    await this.patchRequest(`/api/v1/records/members/${memberId}`, JSON.stringify(patch));
  }

  async patchProfile(memberId: string, patch: ProfilePatch): Promise<MemberProfile> {
    const text = await this.patchRequest(`/api/v1/records/members/${memberId}/profile`, JSON.stringify(patch));
    const envelope = JSON.parse(text) as ProfileEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async createCheckup(memberId: string, date: string, institution: string, summary: string,
    itemName: string, itemValue: string, unit: string): Promise<void> {
    const items: CheckupItemInput[] = [];
    if (itemName.trim().length > 0) {
      items.push({
        item_name: itemName.trim(),
        value_text: itemValue.trim(),
        unit: unit.trim(),
        category: 'manual'
      });
    }
    const payload: CheckupCreateInput = {
      checkup_date: date.trim(),
      institution: institution.trim(),
      checkup_type: 'physical',
      summary: summary.trim(),
      items: items
    };
    const body: string = JSON.stringify(payload);
    await this.request(`/api/v1/records/members/${memberId}/checkups`, http.RequestMethod.POST, body);
  }

  async checkups(memberId: string): Promise<Checkup[]> {
    const text = await this.request(`/api/v1/records/members/${memberId}/checkups`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as CheckupsEnvelope;
    const payload = envelope.Data ?? envelope.data;
    return payload?.items ?? [];
  }

  async documents(memberId: string): Promise<HealthDocument[]> {
    const text = await this.request(`/api/v1/records/members/${memberId}/documents`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as DocumentsEnvelope;
    const payload = envelope.Data ?? envelope.data;
    return payload?.items ?? [];
  }

  async uploadDocument(memberId: string, uri: string, fileName: string,
    docType: string = 'checkup'): Promise<HealthDocument> {
    const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    let buffer: ArrayBuffer;
    try {
      const stat = fileIo.statSync(file.fd);
      buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
    } finally {
      fileIo.closeSync(file);
    }
    const fields: rcp.MultipartFormFields = {
      file: {
        contentOrPath: { content: buffer },
        remoteFileName: fileName,
        contentType: 'application/octet-stream'
      },
      doc_type: docType,
      title: fileName
    };
    const form = new rcp.MultipartForm(fields);
    const session = rcp.createSession();
    try {
      const headers: Record<string, string> = {};
      if (this.token.length > 0) {
        headers['Authorization'] = `Bearer ${this.token}`;
      }
      const request = new rcp.Request(
        BASE_URL + `/api/v1/records/members/${memberId}/documents`,
        'POST',
        headers,
        form
      );
      const response = await session.fetch(request);
      const text = response.toString() ?? '';
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw new Error(`HTTP ${response.statusCode}: ${text}`);
      }
      const envelope = JSON.parse(text) as DocumentEnvelope;
      return envelope.Data ?? envelope.data ?? {};
    } finally {
      session.close();
    }
  }

  async parseDocument(documentId: string): Promise<void> {
    await this.request(`/api/v1/records/documents/${documentId}/parse`, http.RequestMethod.POST);
  }

  async document(documentId: string): Promise<HealthDocument> {
    const text = await this.request(`/api/v1/records/documents/${documentId}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as DocumentEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async chatTurn(
    text: string, memberId: string, conversationId: string, attachments: ChatAttachment[],
    modelSetting: ModelSetting | null, tongueAnalysis: TongueAnalysis | null,
    enableThinking: boolean = false,
    bpCalibration: BpCalibrationInput | null = null
  ): Promise<ChatData> {
    const body: string = JSON.stringify({
      text: text,
      member_id: memberId,
      conversation_id: conversationId,
      include_audio: false,
      attachments: attachments,
      model_configuration: modelSetting,
      tongue_analysis: tongueAnalysis,
      enable_thinking: enableThinking,
      language: this.language,
      bp_calibration: bpCalibration
    });
    const session = rcp.createSession();
    try {
      const headers: Record<string, string> = { 'Content-Type': 'application/json' };
      if (this.token.length > 0) {
        headers['Authorization'] = `Bearer ${this.token}`;
      }
      const timeout: TimeoutConfig = { connectMs: 20000, transferMs: 60000, inactivityMs: 30000 };
      const transfer: TransferConfig = { timeout: timeout };
      const configuration: RequestConfig = { transfer: transfer };
      const request = new rcp.Request(
        BASE_URL + '/api/v1/voice/turn', 'POST', headers, body,
        undefined, undefined, configuration
      );
      const response = await session.fetch(request);
      const text = response.toString() ?? '';
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw new Error(`HTTP ${response.statusCode}: ${text}`);
      }
      const envelope = JSON.parse(text) as ChatEnvelope;
      return envelope.Data ?? envelope.data ?? { reply: '暂时没有返回内容' };
    } finally {
      session.close();
    }
  }

  async chatStream(
    text: string, memberId: string, conversationId: string, attachments: ChatAttachment[],
    modelSetting: ModelSetting | null, tongueAnalysis: TongueAnalysis | null,
    onSentence: (sentence: string) => void, enableThinking: boolean = false,
    bpCalibration: BpCalibrationInput | null = null
  ): Promise<ChatData> {
    const request = http.createHttp();
    const decoder = util.TextDecoder.create('utf-8');
    let buffer = '';
    let full = '';
    let result: ChatData = { conversation_id: conversationId };
    const body: string = JSON.stringify({
      text: text,
      member_id: memberId,
      conversation_id: conversationId,
      include_audio: false,
      attachments: attachments,
      model_configuration: modelSetting,
      tongue_analysis: tongueAnalysis,
      enable_thinking: enableThinking,
      language: this.language,
      bp_calibration: bpCalibration
    });
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
      'Accept': 'text/event-stream'
    };
    if (this.token.length > 0) {
      headers['Authorization'] = `Bearer ${this.token}`;
    }
    const handleData = (data: ArrayBuffer): void => {
      buffer += decoder.decodeWithStream(new Uint8Array(data), { stream: true });
      let boundary = buffer.indexOf('\n\n');
      while (boundary >= 0) {
        const chunk = buffer.substring(0, boundary).trim();
        buffer = buffer.substring(boundary + 2);
        if (chunk.startsWith('data:')) {
          const payload = chunk.substring(5).trim();
          if (payload !== '[DONE]') {
            try {
              const parsed = JSON.parse(payload) as StreamEvent;
              if (parsed.type === 'sentence' && parsed.text) {
                full += parsed.text;
                onSentence(parsed.text);
              } else if (parsed.type === 'done') {
                result = {
                  reply: parsed.reply ?? full,
                  conversation_id: parsed.conversation_id ?? conversationId
                };
              } else if (parsed.type === 'error') {
                result = { reply: parsed.message ?? '流式问询失败', conversation_id: conversationId };
              }
            } catch (ignored) {
            }
          }
        }
        boundary = buffer.indexOf('\n\n');
      }
    };
    request.on('dataReceive', handleData);
    try {
      const status = await request.requestInStream(BASE_URL + '/api/v1/voice/turn/text-stream', {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 20000,
        readTimeout: 120000
      });
      if (status < 200 || status >= 300) {
        throw new Error(`HTTP ${status}`);
      }
      return result;
    } finally {
      request.off('dataReceive');
      request.destroy();
    }
  }

  async chat(text: string, memberId: string, conversationId: string, enableThinking: boolean = false): Promise<ChatData> {
    const body: string = JSON.stringify({
      text: text,
      member_id: memberId,
      conversation_id: conversationId,
      include_audio: false,
      enable_thinking: enableThinking
    });
    const response = await this.request('/api/v1/voice/turn', http.RequestMethod.POST, body);
    const envelope = JSON.parse(response) as ChatEnvelope;
    return envelope.Data ?? envelope.data ?? { reply: '暂时没有返回内容' };
  }

  /** 健康状态页：综合分 / 风险 / 维度 / 短板 / 建议（档案+体检+可穿戴聚合）。 */
  async healthOverview(memberId: string, refresh: boolean = false): Promise<HealthOverview> {
    const flag = refresh ? '?refresh=true' : '';
    const text = await this.request(
      `/api/v1/records/members/${memberId}/health-overview${flag}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as HealthOverviewEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 健康状态页：AI 深度解析（结论/依据/行动来源）。 */
  async healthOverviewAi(memberId: string, lang: string): Promise<HealthOverviewAi> {
    const text = await this.request(
      `/api/v1/records/members/${memberId}/health-overview/ai?lang=${encodeURIComponent(lang)}`,
      http.RequestMethod.GET);
    const envelope = JSON.parse(text) as HealthOverviewAiEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 康养陪伴方式：后端自动定位 + 手动切换；标签由后端按 lang 返回。 */
  async careMode(memberId: string, lang: string): Promise<CareModeState> {
    const text = await this.request(
      `/api/v1/records/members/${memberId}/care-mode?lang=${encodeURIComponent(lang)}`,
      http.RequestMethod.GET);
    const envelope = JSON.parse(text) as CareModeEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  async updateCareMode(memberId: string, mode: string, lang: string): Promise<CareModeState> {
    const body = JSON.stringify({ mode });
    const text = await this.request(
      `/api/v1/records/members/${memberId}/care-mode?lang=${encodeURIComponent(lang)}`,
      http.RequestMethod.PUT, body);
    const envelope = JSON.parse(text) as CareModeEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 可穿戴汇总：types[*] + blood_pressure_latest。 */
  async wearablesSummary(memberId: string, days: number): Promise<WearablesSummary> {
    const text = await this.request(
      `/api/v1/members/${memberId}/wearables/summary?days=${days}`, http.RequestMethod.GET);
    const envelope = JSON.parse(text) as WearablesSummaryEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** summary 缺项兜底：取某指标最近一条记录（后端 /wearables/metrics?days=7&limit=1）。 */
  async wearableLatest(memberId: string, metricType: string): Promise<WearableMetricItem | undefined> {
    const text = await this.request(
      `/api/v1/members/${memberId}/wearables/metrics?metric_type=${metricType}&days=7&limit=1`,
      http.RequestMethod.GET);
    const envelope = JSON.parse(text) as WearableMetricsEnvelope;
    const data = envelope.Data ?? envelope.data;
    const items = data?.items ?? [];
    return items.length > 0 ? items[0] : undefined;
  }

  /** 可穿戴明细（按 measured_at 过滤/汇总用）。 */
  async wearablesMetrics(memberId: string, days: number, limit: number): Promise<WearableMetricItem[]> {
    const text = await this.request(
      `/api/v1/members/${memberId}/wearables/metrics?days=${days}&limit=${limit}`,
      http.RequestMethod.GET);
    const envelope = JSON.parse(text) as WearableMetricsEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.items ?? [];
  }

  /** 可穿戴日序列（周/月趋势兜底；后端按天聚合）。 */
  async wearablesDaily(memberId: string, metricType: string, days: number): Promise<WearableDailySeriesPoint[]> {
    const text = await this.request(
      `/api/v1/members/${memberId}/wearables/daily?metric_type=${encodeURIComponent(metricType)}&days=${days}`,
      http.RequestMethod.GET);
    const envelope = JSON.parse(text) as WearableDailySeriesEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.series ?? [];
  }

  /** 在线版本清单（app-version.json，免登录；用于提示更新与安装引导）。 */
  async appVersionManifest(): Promise<AppVersionManifest> {
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = { 'Cache-Control': 'no-cache' };
      const url = `${BASE_URL}/downloads/app-version.json?ts=${Date.now()}`;
      const response = await request.request(url, {
        method: http.RequestMethod.GET,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 20000
      });
      const text = response.result as string;
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(`HTTP ${response.responseCode}`);
      }
      return JSON.parse(text) as AppVersionManifest;
    } finally {
      request.destroy();
    }
  }

  /** 设备数据专用 AI 解读（ECG 等，非诊断、独立提示词）。 */
  async deviceInterpret(payload: DeviceInterpretInput): Promise<DeviceInterpretResult> {
    const text = await this.request(
      '/api/v1/device-interpret', http.RequestMethod.POST, JSON.stringify(payload));
    const envelope = JSON.parse(text) as DeviceInterpretEnvelope;
    const data = envelope.Data ?? envelope.data;
    if (data) return data;
    const direct: DeviceInterpretResult = {
      interpretation: envelope.interpretation,
      fallback: envelope.fallback
    };
    return direct;
  }

  /** 写入健康档案时间线事件（ECG 记录 / 健康状态解读自动归档）。 */
  async createEvent(memberId: string, event: HealthEventInput): Promise<void> {
    await this.request(
      `/api/v1/records/members/${memberId}/events`, http.RequestMethod.POST, JSON.stringify(event));
  }

  /** 创建/获取戒指设备绑定（登录态），返回 device 与 pairing_code。 */
  async createRingDevice(memberId: string, name: string, platform: string,
    deviceModel: string, externalId: string): Promise<RingDeviceCreateData> {
    const body: string = JSON.stringify({
      member_id: memberId,
      name: name,
      platform: platform,
      device_model: deviceModel,
      external_id: externalId
    });
    const text = await this.request('/api/v1/devices', http.RequestMethod.POST, body);
    const envelope = JSON.parse(text) as RingDeviceCreateEnvelope;
    const data = envelope.Data ?? envelope.data;
    if (!data) {
      throw new Error('创建设备未返回数据');
    }
    return data;
  }

  /** 查询设备 MAC 的绑定归属（unbound / bound / bound_to_other）。 */

  /** 是否还有「已绑定但未设置密码」的设备（2026-12-11 P0 安全）。 */
  async devicePasswordPending(memberId: string): Promise<DevicePasswordPendingData> {
    const text = await this.request(
      `/api/v1/devices/password-pending?member_id=${encodeURIComponent(memberId)}`,
      http.RequestMethod.GET);
    const envelope = JSON.parse(text) as DevicePasswordPendingEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 保存设备新密码（固件已写入成功后调用）。 */
  async saveDevicePassword(deviceId: string, password: string): Promise<boolean> {
    const body: string = JSON.stringify({ password: password });
    try {
      await this.request(`/api/v1/devices/${encodeURIComponent(deviceId)}/password`,
        http.RequestMethod.PUT, body);
      return true;
    } catch (e) {
      console.warn(`[Api] saveDevicePassword failed err=${e}`);
      return false;
    }
  }

  /** 读取后端保存的设备密码（换机/重装恢复）。 */
  async devicePassword(deviceId: string): Promise<string> {
    try {
      const text = await this.request(
        `/api/v1/devices/${encodeURIComponent(deviceId)}/password`,
        http.RequestMethod.GET);
      const envelope = JSON.parse(text) as DevicePasswordEnvelope;
      const data = envelope.Data ?? envelope.data ?? {};
      return data.password ?? '';
    } catch (e) {
      return '';
    }
  }

  async deviceBindingStatus(externalId: string, installId: string = ''): Promise<DeviceBindingStatusData> {
    // 硬规则：一台设备只绑定一台手机；带本机标识，换机必须先在原机解绑
    const installQuery: string = installId.length > 0
      ? `&install_id=${encodeURIComponent(installId)}` : '';
    const text = await this.request(
      `/api/v1/devices/binding-status?external_id=${encodeURIComponent(externalId)}${installQuery}`,
      http.RequestMethod.GET);
    const envelope = JSON.parse(text) as DeviceBindingStatusEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 用 pairing_code 换取 ingest_token（免登录，token 仅返回一次）。 */
  async pairRingDevice(pairingCode: string, externalId: string,
                       installId: string = ''): Promise<RingPairData> {
    const body: string = JSON.stringify({
      pairing_code: pairingCode,
      external_id: externalId,
      install_id: installId
    });
    const text = await this.request('/api/v1/devices/pair', http.RequestMethod.POST, body);
    const envelope = JSON.parse(text) as RingPairEnvelope;
    const data = envelope.Data ?? envelope.data;
    if (!data) {
      throw new Error('配对未返回数据');
    }
    return data;
  }

  /** 设备侧上报（X-Device-Token，免登录）。 */
  async ingestRingMetrics(ingestToken: string, payload: RingIngestPayload): Promise<RingIngestResult> {
    const text = await this.request(
      '/api/v1/devices/ingest', http.RequestMethod.POST, JSON.stringify(payload), ingestToken);
    const envelope = JSON.parse(text) as RingIngestEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 登录态兜底上报：POST /devices/{id}/sync（允许 pending 设备）。 */
  async syncRingDevice(deviceId: string, payload: RingIngestPayload): Promise<RingIngestResult> {
    const text = await this.request(
      `/api/v1/devices/${deviceId}/sync`, http.RequestMethod.POST, JSON.stringify(payload));
    const envelope = JSON.parse(text) as RingIngestEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }
}

export class SessionStore {
  static async save(context: common.UIAbilityContext, phone: string, token: string, name: string): Promise<void> {
    const store = await preferences.getPreferences(context, 'lingdong_session');
    await store.put('phone', phone);
    await store.put('token', token);
    await store.put('name', name);
    await store.flush();
  }

  static async load(context: common.UIAbilityContext): Promise<SessionData> {
    const store = await preferences.getPreferences(context, 'lingdong_session');
    const phone = await store.get('phone', '') as string;
    const token = await store.get('token', '') as string;
    const name = await store.get('name', '') as string;
    const language = await store.get('language', '') as string;
    const result: SessionData = { phone: phone, token: token, name: name, language: language };
    return result;
  }

  static async saveLanguage(context: common.UIAbilityContext, language: string): Promise<void> {
    const store = await preferences.getPreferences(context, 'lingdong_session');
    await store.put('language', language);
    await store.flush();
  }

  static async clear(context: common.UIAbilityContext): Promise<void> {
    const store = await preferences.getPreferences(context, 'lingdong_session');
    await store.clear();
    await store.flush();
  }
}

/** 设备绑定归属查询结果。 */

export interface DevicePasswordPendingData {
  pending?: boolean;
  device_id?: string;
  external_id?: string;
  name?: string;
}

interface DevicePasswordPendingEnvelope {
  Data?: DevicePasswordPendingData;
  data?: DevicePasswordPendingData;
}

export interface DevicePasswordData {
  password?: string;
  configured?: boolean;
}

interface DevicePasswordEnvelope {
  Data?: DevicePasswordData;
  data?: DevicePasswordData;
}

export interface DeviceBindingStatusData {
  bound?: boolean;
  status?: string;
  mine?: boolean;
  message?: string;
}

interface DeviceBindingStatusEnvelope {
  Data?: DeviceBindingStatusData;
  data?: DeviceBindingStatusData;
}
