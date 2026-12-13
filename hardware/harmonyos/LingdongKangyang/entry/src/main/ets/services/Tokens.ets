/**
 * 设计令牌（DesignTokens）· 与 Android `res/values/colors.xml` 的 care_* 一一对应。
 *
 * ⚠️ 唯一事实来源是 Android 端：
 *   hardware/android/app/src/main/res/values/colors.xml
 *   hardware/android/app/src/main/java/com/lingdong/kangyang/voice/NativeUi.java
 *
 * 规则（2026-12-13 用户强制「鸿蒙与安卓 100% 一致」）：
 *   1. 页面里**禁止**再写 `'#RRGGBB'` 字面色值，一律用本文件常量；
 *   2. 字号只能用 FONT_* 六档，禁止散写 `.fontSize(13)` 这类数字；
 *   3. 按钮高度只用 BTN_H_*，圆角只用 RADIUS_*；
 *   4. 新增令牌前先加到 Android colors.xml，再同步到本文件。
 */
export class Tokens {
  // ---------- 颜色：与 Android care_* 逐项对应 ----------
  /** care_bg */
  static readonly BG: string = '#F6F5FD';
  /** care_surface / care_white / care_ai_bubble */
  static readonly SURFACE: string = '#FFFFFF';
  /** care_soft */
  static readonly SOFT: string = '#F9F8FF';
  /** care_ink */
  static readonly INK: string = '#20212F';
  /** care_sub */
  static readonly SUB: string = '#73758A';
  /** care_muted */
  static readonly MUTED: string = '#A6A8BA';
  /** care_border */
  static readonly BORDER: string = '#E9E7F5';
  /** care_lavender */
  static readonly LAVENDER: string = '#EEECFF';
  /** care_lilac */
  static readonly LILAC: string = '#DCD7FF';
  /** care_purple */
  static readonly PURPLE: string = '#6C5CE7';
  /** care_purple_deep */
  static readonly PURPLE_DEEP: string = '#5140C8';
  /** care_mint */
  static readonly MINT: string = '#DFF2EA';
  /** care_green */
  static readonly GREEN: string = '#2E6B57';
  /** care_green_deep */
  static readonly GREEN_DEEP: string = '#1C4A3B';
  /** care_orange */
  static readonly ORANGE: string = '#F39A5C';
  /** care_peach */
  static readonly PEACH: string = '#FFF0E6';
  /** care_dark */
  static readonly DARK: string = '#171826';
  /** care_sos */
  static readonly SOS: string = '#C8554B';
  /** care_online */
  static readonly ONLINE: string = '#42B883';
  /** care_user_bubble */
  static readonly USER_BUBBLE: string = '#6C5CE7';
  /** care_voice_bg */
  static readonly VOICE_BG: string = '#17142B';
  /** care_voice_soft */
  static readonly VOICE_SOFT: string = '#2A2545';
  /** care_warning */
  static readonly WARNING: string = '#B8791A';
  /** care_hermes_orange */
  static readonly HERMES_ORANGE: string = '#F37021';
  /** care_risk_high */
  static readonly RISK_HIGH: string = '#B3261E';
  /** care_risk_medium */
  static readonly RISK_MEDIUM: string = '#F37021';
  /** care_risk_low */
  static readonly RISK_LOW: string = '#6E8A7D';
  /** care_risk_unknown */
  static readonly RISK_UNKNOWN: string = '#8A87A0';

  // ---------- 字号：对齐 NativeUi（eyebrow 9 / body 12 / sectionTitle 15 / title 24） ----------
  /** eyebrow 小标签，等同 NativeUi.eyebrow */
  static readonly FONT_EYEBROW: number = 9;
  /** 辅助说明，等同 NativeUi.body 的下限 */
  static readonly FONT_CAPTION: number = 11;
  /** 正文，等同 NativeUi.body */
  static readonly FONT_BODY: number = 12;
  /** 分区标题，等同 NativeUi.sectionTitle */
  static readonly FONT_SECTION: number = 15;
  /** 卡片主数值 */
  static readonly FONT_METRIC: number = 20;
  /** 页面标题，等同 NativeUi.title */
  static readonly FONT_TITLE: number = 24;

  // ---------- 按钮高度：对齐 NativeUi.primaryButton(46) / ghostButton(42) ----------
  /** 主按钮，等同 NativeUi.primaryButton */
  static readonly BTN_H_PRIMARY: number = 46;
  /** 次按钮，等同 NativeUi.ghostButton */
  static readonly BTN_H_GHOST: number = 42;
  /** 小号按钮（列表内） */
  static readonly BTN_H_SMALL: number = 32;

  // ---------- 圆角 ----------
  /** 卡片圆角（对齐 NativeUi.rounded 默认 16） */
  static readonly RADIUS_CARD: number = 16;
  /** 输入/小卡圆角 */
  static readonly RADIUS_INPUT: number = 12;
  /** 药丸按钮圆角 */
  static readonly RADIUS_PILL: number = 999;
}
