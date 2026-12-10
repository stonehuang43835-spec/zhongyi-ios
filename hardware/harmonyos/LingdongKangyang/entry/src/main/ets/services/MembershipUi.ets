/**
 * 会员「当前权益」卡数据 helper（纯函数，不依赖 Api.ets，UI 由 parity 渲染）
 * 输入来自 membership.status / membership.quota / membership.usage 现有字段。
 */

export interface QuotaRow {
  key: string;        // chat | report | analysis
  label: string;      // 中文标签（UI 可再按语言 key 映射）
  used: number;
  limit: number;
  remaining: number;
  text: string;       // 「已用 X 次 / 剩余 Y 次（共 Z 次）」
}

export interface QuotaFeatureInput {
  key?: string;
  label?: string;
  used?: number;
  limit?: number;
  total?: number;
  remaining?: number;
}

/** 剩余天数 + 有效期文案；无到期数据时返回空串。 */
export function membershipValidityText(daysLeft: number, expiresAt: string): string {
  const expire = formatDate(expiresAt);
  if (daysLeft > 0 && expire.length > 0) {
    return `剩余 ${daysLeft} 天 · 有效期至 ${expire}`;
  }
  if (daysLeft > 0) {
    return `剩余 ${daysLeft} 天`;
  }
  if (expire.length > 0) {
    return `有效期至 ${expire}`;
  }
  return '';
}

/** 把后端 quota.features（数组或对象 map 的 JSON）归一化为三行。 */
export function membershipQuotaRows(featuresJson: string): QuotaRow[] {
  const rows: QuotaRow[] = [];
  if (featuresJson.length === 0) {
    return rows;
  }
  let raw: Object;
  try {
    raw = JSON.parse(featuresJson) as Object;
  } catch (e) {
    return rows;
  }
  const parsed = raw as Record<string, Object>;
  const defaults: string[] = ['chat', 'report', 'analysis'];
  if (Array.isArray(parsed)) {
    const list = parsed as Object[];
    for (const item of list) {
      const feature = item as Record<string, Object>;
      const key = textOf(feature, 'key');
      if (key.length === 0) {
        continue;
      }
      const used = numberOf(feature, 'used', 0);
      const limit = numberOf(feature, 'limit', numberOf(feature, 'total', 0));
      const remaining = numberOf(feature, 'remaining', Math.max(0, limit - used));
      const label = textOf(feature, 'label').length > 0 ? textOf(feature, 'label') :
        quotaDefaultLabel(key);
      rows.push(makeRow(key, label, used, limit, remaining));
    }
    return rows;
  }
  for (const key of defaults) {
    const feature = parsed[key] as Record<string, Object> | undefined;
    if (feature === undefined) {
      continue;
    }
    const used = numberOf(feature, 'used', 0);
    const limit = numberOf(feature, 'limit', numberOf(feature, 'total', 0));
    const remaining = numberOf(feature, 'remaining', Math.max(0, limit - used));
    const label = textOf(feature, 'label').length > 0 ? textOf(feature, 'label') : quotaDefaultLabel(key);
    rows.push(makeRow(key, label, used, limit, remaining));
  }
  return rows;
}

/** 家庭 plan 席位文案；非家庭 plan 返回空串。 */
export function membershipSeatsText(planType: string, seats: number): string {
  if (planType.indexOf('family') >= 0 || planType.indexOf('家庭') >= 0) {
    const count = seats > 0 ? seats : 1;
    return `家庭席位 ${count} 个`;
  }
  return '';
}

/** 无 quota 时的统一提示（不写“暂无额度信息”）。 */
export function membershipNoQuotaHint(): string {
  return '开通会员后可查看年度额度';
}


/** 默认额度标签（避免 Record 字面量触发 arkts-no-untyped-obj-literals）。 */
function quotaDefaultLabel(key: string): string {
  if (key === 'chat') {
    return 'AI 问答';
  }
  if (key === 'report') {
    return '报告解析';
  }
  if (key === 'analysis') {
    return '健康分析';
  }
  return key;
}


function makeRow(key: string, label: string, used: number, limit: number,
  remaining: number): QuotaRow {
  const row: QuotaRow = {
    key: key,
    label: label,
    used: used,
    limit: limit,
    remaining: remaining,
    text: `已用 ${used} 次 / 剩余 ${remaining} 次（共 ${limit} 次）`
  };
  return row;
}

function textOf(map: Record<string, Object>, key: string): string {
  const value = map[key];
  return typeof value === 'string' ? value as string : '';
}

function numberOf(map: Record<string, Object>, key: string, fallback: number): number {
  const value = map[key];
  if (typeof value === 'number') {
    const n = value as number;
    return Number.isFinite(n) ? n : fallback;
  }
  if (typeof value === 'string') {
    const n = Number(value as string);
    return Number.isFinite(n) ? n : fallback;
  }
  return fallback;
}

/** ISO/日期字符串 → YYYY-MM-DD（非法返回空串）。 */
function formatDate(raw: string): string {
  if (raw.length === 0) {
    return '';
  }
  const parsed = new Date(raw);
  if (Number.isNaN(parsed.getTime())) {
    return '';
  }
  const month = parsed.getMonth() + 1;
  const day = parsed.getDate();
  const mm = month < 10 ? `0${month}` : `${month}`;
  const dd = day < 10 ? `0${day}` : `${day}`;
  return `${parsed.getFullYear()}-${mm}-${dd}`;
}
