import { preferences } from '@kit.ArkData';
import { notificationManager } from '@kit.NotificationKit';
import { common } from '@kit.AbilityKit';
import {
  ApiClient,
  DeviceInfo,
  DevicePasswordPendingData,
  RingDeviceCreateData,
  RingIngestMetric,
  RingIngestPayload,
  RingIngestResult,
  RingPairData
} from './Api';
import { RingSyncSnapshot, RingBattery, RingSdk } from './RingSdk';

const STORE_NAME: string = 'lingdong_ring_sync';
const PLATFORM: string = 'veepoo';
const DEVICE_MODEL: string = 'VEEPOO';
const DEVICE_NAME: string = 'Veepoo 智能设备';

/** 本地持久化的绑定量（device_id / ingest_token / 当日累计基线）。 */
export interface RingSyncState {
  deviceId: string;
  ingestToken: string;
  externalId: string;
  memberId: string;
  counterDate: string;
  stepsBase: number;
  kcalBase: number;
  distanceBase: number;
  lastSleepDate: string;
  lastSleepMinutes: number;
  lastSyncMs: number;
  /** 绑定时刻（ms，0=未知）。绑定之前的设备累计一律不报（对齐 Android bound_at）。 */
  boundAtMs: number;
}

export interface RingSyncResult {
  ok: boolean;
  message: string;
  code: string;
  inserted: number;
  duplicates: number;
  invalid: number;
  usedFallback: boolean;
  syncedAt: number;
}

interface RingBinding {
  deviceId: string;
  pairingCode: string;
}

interface PostOutcome {
  ok: boolean;
  result: RingIngestResult;
  usedFallback: boolean;
  error: string;
}

/**
 * 戒指数据上报：对齐 Android RingSyncManager / RingReader 的后端契约。
 * 路径 A（首选）：登录态创建/复用设备 → pairing_code → /devices/pair 换 ingest_token
 *                 → X-Device-Token POST /devices/ingest
 * 路径 B（兜底）：登录态 POST /devices/{id}/sync（允许 pending 设备）。 
 * 累计型指标（steps/active_energy/distance）只上报当日增量，睡眠按小时、血压带 value_text。
 */
export class RingSync {
  private static async load(context: common.UIAbilityContext): Promise<RingSyncState> {
    const store = await preferences.getPreferences(context, STORE_NAME);
    const state: RingSyncState = {
      deviceId: await store.get('device_id', '') as string,
      ingestToken: await store.get('ingest_token', '') as string,
      externalId: await store.get('external_id', '') as string,
      memberId: await store.get('member_id', '') as string,
      counterDate: await store.get('counter_date', '') as string,
      stepsBase: await store.get('steps_base', 0) as number,
      kcalBase: await store.get('kcal_base', 0) as number,
      distanceBase: await store.get('distance_base', 0) as number,
      lastSleepDate: await store.get('sleep_date', '') as string,
      lastSleepMinutes: await store.get('sleep_minutes', 0) as number,
      lastSyncMs: await store.get('last_sync_ms', 0) as number,
      boundAtMs: await store.get('bound_at_ms', 0) as number
    };
    return state;
  }

  private static async save(context: common.UIAbilityContext, state: RingSyncState): Promise<void> {
    const store = await preferences.getPreferences(context, STORE_NAME);
    await store.put('device_id', state.deviceId);
    await store.put('ingest_token', state.ingestToken);
    await store.put('external_id', state.externalId);
    await store.put('member_id', state.memberId);
    await store.put('counter_date', state.counterDate);
    await store.put('steps_base', state.stepsBase);
    await store.put('kcal_base', state.kcalBase);
    await store.put('distance_base', state.distanceBase);
    await store.put('sleep_date', state.lastSleepDate);
    await store.put('sleep_minutes', state.lastSleepMinutes);
    await store.put('last_sync_ms', state.lastSyncMs);
    await store.put('bound_at_ms', state.boundAtMs);
    await store.flush();
  }

  /** 清空本地绑定（解绑后不再复用旧 device_id/token）。 */
  /**
   * 清空指定 MAC 的设备密码缓存（2026-12-13，REC-016）。
   *
   * <p>解绑/解绑并清除后必须调用：设备恢复出厂后固件密码回到 0000，
   * 本地若仍留着旧密码，下次连接会用旧密码校验 → 必然失败，
   * 用户看到的是「设备连不上」。清掉后下次自动回落到出厂值 0000，
   * 绑定成功后再强制设置新密码（防止他人用 0000 连接）。</p>
   */
  static async clearDevicePwd(context: common.UIAbilityContext, mac: string): Promise<void> {
    try {
      const pref = await preferences.getPreferences(context, 'device_pwd');
      const key: string = `mac:${(mac ?? '').toUpperCase()}`;
      await pref.delete(key);
      await pref.flush();
    } catch (e) {
      // 密码清理失败不影响解绑结果
    }
  }

  /**
   * 解绑后清理本地绑定状态。
   *
   * <p>2026-12-13（REC-016，真机教训）：密码清理必须**按清除结果分情况**——
   * 设备实际没恢复出厂时（no_response / write_failed），固件里仍是旧密码，
   * 清掉本地缓存会让下次用出厂值 0000 去连 → 全程 CHECK_FAIL（连不上、改密也失败）。
   * 只有 clearResult === 'cleared' 才清密码。</p>
   */
  static async clearBinding(context: common.UIAbilityContext,
    clearResult: string = 'not_attempted'): Promise<void> {
    const state = await RingSync.load(context);
    const previousMac: string = state.externalId ?? '';
    if (clearResult === 'cleared' && previousMac.length > 0) {
      await RingSync.clearDevicePwd(context, previousMac);
    }
    state.deviceId = '';
    state.ingestToken = '';
    state.externalId = '';
    state.memberId = '';
    state.counterDate = '';
    state.stepsBase = 0;
    state.kcalBase = 0;
    state.distanceBase = 0;
    state.lastSleepDate = '';
    state.lastSleepMinutes = 0;
    state.lastSyncMs = 0;
    await RingSync.save(context, state);
  }

  /** 上次同步时间戳（毫秒），UI 显示用。 */
  /** 2026-12-12 新功能 2：当前已绑定设备的 device_id（服务端解绑/清除需要）。 */
  static async boundDeviceId(context: common.UIAbilityContext): Promise<string> {
    try {
      const state: RingSyncState = await RingSync.load(context);
      return state.deviceId ?? '';
    } catch (e) {
      return '';
    }
  }

  static async lastSyncMs(context: common.UIAbilityContext): Promise<number> {
    try {
      const state = await RingSync.load(context);
      return state.lastSyncMs;
    } catch (e) {
      return 0;
    }
  }

  /**
   * 手机安装标识（2026-12-11 硬规则）：一台穿戴设备只能绑定一台手机。
   * 首次调用生成并持久化；卸载重装会重新生成，属于换机场景需原机解绑。
   */

  /** 出厂密码；未改密码的设备用它连接（2026-12-11 P0 安全）。 */
  private static readonly FACTORY_PWD: string = '0000';

  /**
   * 读取该设备的连接密码。未设置过返回 0000（保持向后兼容）。
   *
   * <p>出厂密码是公开值，任何 App 都能连上已绑定设备；绑定后必须让用户设置新密码，
   * 由 {@link RingSdk.setDevicePassword} 写入固件。</p>
   */
  static async devicePassword(context: common.UIAbilityContext, mac: string): Promise<string> {
    const pref = await preferences.getPreferences(context, 'device_pwd');
    const value = String(await pref.get(`mac:${(mac ?? '').toUpperCase()}`, ''));
    return /^\d{4}$/.test(value) ? value : RingSync.FACTORY_PWD;
  }

  /** 是否已完成「非出厂密码」设置。 */
  static async devicePasswordConfigured(context: common.UIAbilityContext,
                                        mac: string): Promise<boolean> {
    const value = await RingSync.devicePassword(context, mac);
    return value !== RingSync.FACTORY_PWD;
  }

  static async saveDevicePassword(context: common.UIAbilityContext, mac: string,
                                  password: string): Promise<void> {
    if (!/^\d{4}$/.test(password) || password === RingSync.FACTORY_PWD) return;
    const pref = await preferences.getPreferences(context, 'device_pwd');
    await pref.put(`mac:${(mac ?? '').toUpperCase()}`, password);
    await pref.flush();
  }

  /** 校验输入的 4 位密码；返回空字符串表示通过。 */
  static validateDevicePassword(password: string): string {
    if (!/^\d{4}$/.test(password ?? '')) return '密码必须是 4 位数字';
    if (password === RingSync.FACTORY_PWD) return '不能使用出厂密码 0000，请设置其他 4 位数字';
    return '';
  }

  /**
   * 是否还有「已绑定但未设置密码」的设备（用于登录后强制补设）。
   */
  static async pendingPasswordDevice(context: common.UIAbilityContext,
                                     api: ApiClient, memberId: string): Promise<boolean> {
    if (memberId.length === 0) return false;
    try {
      const data = await api.devicePasswordPending(memberId);
      return data.pending === true;
    } catch (e) {
      console.warn(`[RingSync] pendingPasswordDevice failed err=${e}`);
      return false;
    }
  }


  /** 设备密码 4 小时巡检间隔（2026-12-11 P0 安全）。 */
  static readonly DEVICE_PWD_INTERVAL_MS: number = 4 * 60 * 60 * 1000;
  private static devicePwdTimer: number = -1;

  /**
   * 启动设备密码巡检：只要有「已绑定但未设新密码」的设备，每 4 小时提醒一次。
   * 出厂密码 0000 是公开值，不设新密码等于设备对任何 App 敞开。
   */
  static startDevicePwdWatcher(context: common.UIAbilityContext,
                               api: ApiClient, memberId: string): void {
    RingSync.stopDevicePwdWatcher();
    const tick = async (): Promise<void> => {
      if (memberId.length === 0) return;
      try {
        const data = await api.devicePasswordPending(memberId);
        if (data.pending === true) {
          await RingSync.notifyDevicePwd(context, data);
        }
      } catch (e) {
        console.warn(`[RingSync] device pwd check failed err=${e}`);
      }
    };
    tick();
    RingSync.devicePwdTimer = setInterval(() => { tick(); },
      RingSync.DEVICE_PWD_INTERVAL_MS);
  }

  static stopDevicePwdWatcher(): void {
    if (RingSync.devicePwdTimer >= 0) {
      clearInterval(RingSync.devicePwdTimer);
      RingSync.devicePwdTimer = -1;
    }
  }

  /** 发一条可点击直达「设备密码设置页」的系统通知。 */
  private static async notifyDevicePwd(context: common.UIAbilityContext,
                                       data: DevicePasswordPendingData): Promise<void> {
    try {
      const params: notificationManager.NotificationRequest = {
        id: 9421,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: '为穿戴设备设置专属密码',
            text: '出厂密码 0000 是公开的，其他 App 也能连上你的设备。点此设置 4 位新密码。',
            additionalText: data.name ?? ''
          }
        },
        wantAgent: {
          pkgName: 'com.lingdong.kangyang.voice',
          abilityName: 'EntryAbility',
          parameters: {
            'dshPage': 'devicePwd',
            'deviceMac': data.external_id ?? '',
            'deviceId': data.device_id ?? '',
            'deviceName': data.name ?? ''
          }
        }
      };
      await notificationManager.publish(params);
    } catch (e) {
      console.warn(`[RingSync] publish device pwd notification failed err=${e}`);
    }
  }

  static async installId(context: common.UIAbilityContext): Promise<string> {
    const pref = await preferences.getPreferences(context, 'install_identity');
    let value = String(await pref.get('install_id', ''));
    if (value.length === 0) {
      value = 'hm-' + Date.now().toString(36) + Math.random().toString(36).slice(2, 10);
      await pref.put('install_id', value);
      await pref.flush();
    }
    return value;
  }

  private static normalizeMac(mac: string): string {
    return (mac ?? '').trim().toUpperCase();
  }

  private static localDayKey(): string {
    const now = new Date();
    const month = now.getMonth() + 1;
    const day = now.getDate();
    const monthText = month < 10 ? `0${month}` : `${month}`;
    const dayText = day < 10 ? `0${day}` : `${day}`;
    return `${now.getFullYear()}-${monthText}-${dayText}`;
  }

  private static messageOf(error: Object): string {
    return `${error}`;
  }

  private static async ensureBinding(context: common.UIAbilityContext, api: ApiClient,
    memberId: string, mac: string, state: RingSyncState, deviceName: string = DEVICE_NAME): Promise<RingBinding> {
    const binding: RingBinding = { deviceId: '', pairingCode: '' };
    const target = RingSync.normalizeMac(mac);
    const localTarget = RingSync.normalizeMac(state.externalId);
    // 只有本地绑定 MAC 与本次实际 MAC 一致时才复用 deviceId；否则必须重新查/创建
    if (state.deviceId.length > 0 && localTarget === target) {
      binding.deviceId = state.deviceId;
      console.info(`[RingSync] reuse local deviceId=${state.deviceId} mac=${target}`);
      return binding;
    }
    try {
      const list: DeviceInfo[] = await api.devices(memberId);
      console.info(`[RingSync] devices count=${list.length} targetMac=${target}`);
      for (const device of list) {
        const externalId = RingSync.normalizeMac(device.external_id ?? '');
        const platform = device.platform ?? '';
        const status = device.status ?? '';
        if (externalId === target && platform === PLATFORM && status !== 'revoked') {
          binding.deviceId = device.id ?? '';
          console.info(`[RingSync] found existing device=${binding.deviceId} mac=${target}`);
          break;
        }
      }
    } catch (e) {
      console.warn(`[RingSync] list devices failed: ${e}`);
    }
    if (binding.deviceId.length === 0) {
      console.info(`[RingSync] create device mac=${target} member=${memberId}`);
      const created: RingDeviceCreateData =
        await api.createRingDevice(memberId, deviceName.length > 0 ? deviceName : DEVICE_NAME,
          PLATFORM, DEVICE_MODEL, mac);
      binding.deviceId = created.device?.id ?? '';
      binding.pairingCode = created.pairing_code ?? '';
      console.info(`[RingSync] create device ok id=${binding.deviceId} pairing=${binding.pairingCode.length > 0}`);
    }
    return binding;
  }

  private static async post(context: common.UIAbilityContext, api: ApiClient,
    state: RingSyncState, payload: RingIngestPayload): Promise<PostOutcome> {
    const outcome: PostOutcome = { ok: false, result: {}, usedFallback: false, error: '' };
    if (state.ingestToken.length > 0) {
      try {
        const result = await api.ingestRingMetrics(state.ingestToken, payload);
        console.info(`[RingSync] ingest ok inserted=${result.inserted ?? 0} status=${result.status ?? ''}`);
        outcome.ok = true;
        outcome.result = result;
        return outcome;
      } catch (e) {
        // token 失效则清空，转兜底
        state.ingestToken = '';
        await RingSync.save(context, state);
      }
    }
    if (state.deviceId.length > 0) {
      try {
        const result = await api.syncRingDevice(state.deviceId, payload);
        console.info(`[RingSync] fallback sync ok device=${state.deviceId} inserted=${result.inserted ?? 0}`);
        outcome.ok = true;
        outcome.usedFallback = true;
        outcome.result = result;
        return outcome;
      } catch (e) {
        outcome.error = RingSync.messageOf(e);
      }
    }
    return outcome;
  }

  /** 读电量：失败返回 null，绝不让“读不到电量”阻断整轮数据上报。 */
  private static async readBatterySafely(): Promise<RingBattery | null> {
    try {
      const info = await RingSdk.batteryInfo();
      if (info.at <= 0) return null;
      return info;
    } catch (e) {
      console.warn(`[RingSync] battery read failed: ${e}`);
      return null;
    }
  }

  private static buildUploadPayload(metrics: RingIngestMetric[],
    battery: RingBattery | null = null): RingIngestPayload {
    const payload: RingIngestPayload = {
      source: 'app',
      data_type: 'iz18',
      metrics: metrics
    };
    // 2026-12-13（WEAR-006）：电量必须随上报走，否则服务端 device_meta.battery_*
    // 永远是空，五态判定对鸿蒙恒为 unknown，用户看到的是「未同步」。
    if (battery !== null && battery.at > 0) {
      payload.battery = {
        percent: battery.percent,
        percent_mode: battery.percentMode,
        level: battery.level,
        charging: battery.charging,
        at: new Date(battery.at).toISOString()
      };
    }
    return payload;
  }

  private static nowIso(): string {
    return new Date().toISOString();
  }

  private static todayStartIso(): string {
    const start = new Date();
    start.setHours(0, 0, 0, 0);
    return start.toISOString();
  }

  /**
   * 睡眠 start_at = 睡眠日期 + 醒来时间；不能用当天 00:00，
   * 否则后端无法区分「昨晚整夜」与「今日午睡」，7/30 天也全叠在一天。
   */
  private static sleepStartIso(snapshot: RingSyncSnapshot, today: string): string {
    const sleepDate = (snapshot.sleepDate || today).trim();
    const wake = (snapshot.sleepWakeTime || '').trim();
    if (wake.length > 0) {
      const full = new Date(wake.replace(' ', 'T'));
      if (!Number.isNaN(full.getTime())) return full.toISOString();
      const hm = wake.match(/(\d{1,2}):(\d{2})/);
      if (hm) {
        const datePart = /^\d{4}-\d{2}-\d{2}/.test(sleepDate)
          ? sleepDate.substring(0, 10) : today;
        const hh = (`0${hm[1]}`).slice(-2);
        const mm = (`0${hm[2]}`).slice(-2);
        const combined = new Date(`${datePart}T${hh}:${mm}:00`);
        if (!Number.isNaN(combined.getTime())) return combined.toISOString();
      }
    }
    return RingSync.todayStartIso();
  }

  private static round(value: number, decimals: number): number {
    const factor = decimals === 1 ? 10 : decimals === 2 ? 100 : 1;
    return Math.round(value * factor) / factor;
  }

  /** 把读数快照转成后端白名单内的 ingest metrics（含当日增量规则）。 */
  private static buildMetrics(state: RingSyncState, snapshot: RingSyncSnapshot,
    today: string): RingIngestMetric[] {
    const metrics: RingIngestMetric[] = [];
    const now = RingSync.nowIso();
    const isNewDay = state.counterDate !== today;
    // 2026-12-13（P0，bound_at）：绑定之前的数据一律不报。
    //
    // 旧实现首次绑定当天 `counterDate=''`、`stepsBase=0`，`isNewDay=true` 分支直接把设备
    // **当天全天累计**当增量上报——把绑定前（甚至别人戴的）时段也算给用户，
    // 与 Android `RingReader.java:964`（`slotEpochMs >= boundAtMs` 才收）相反。
    // 现在的口径：
    //   · 绑定时（`beginBaseline`）就把当时累计写成基线，因此首轮只报“绑定之后”的增量；
    //   · 跨天由设备自身清零，基线归零；
    //   · 没有绑定时刻（老数据）时退回旧口径，但不会负值。
    const boundAtMs = state.boundAtMs;
    const boundToday = boundAtMs > 0 && RingSync.dateKeyOf(boundAtMs) === today;
    let baseSteps = state.stepsBase;
    let baseKcal = state.kcalBase;
    let baseDistance = state.distanceBase;
    if (isNewDay) {
      // 新的一天：设备当日累计从 0 起，基线也归零；
      // 但若当天才绑定，基线保留绑定时刻的累计（绑定时已写入 stepsBase）。
      if (!boundToday) {
        baseSteps = 0;
        baseKcal = 0;
        baseDistance = 0;
      }
    }
    const stepsDelta = Math.max(0, snapshot.steps - baseSteps);
    const kcalDelta = Math.max(0, snapshot.kcal - baseKcal);
    const distanceDelta = Math.max(0, snapshot.distanceKm - baseDistance);
    if (stepsDelta > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'steps',
        value: Math.round(stepsDelta),
        unit: 'count',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (kcalDelta > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'active_energy',
        value: RingSync.round(kcalDelta, 1),
        unit: 'kcal',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (distanceDelta > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'distance',
        value: RingSync.round(distanceDelta, 2),
        unit: 'km',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (snapshot.sleepMinutes > 0) {
      const sleepDate = snapshot.sleepDate.length > 0 ? snapshot.sleepDate : today;
      const duplicate = sleepDate === state.lastSleepDate && state.lastSleepMinutes > 0 &&
        Math.abs(snapshot.sleepMinutes - state.lastSleepMinutes) <= 15;
      if (!duplicate) {
        const metric: RingIngestMetric = {
          metric_type: 'sleep',
          value: RingSync.round(snapshot.sleepMinutes / 60, 1),
          unit: 'h',
          start_at: RingSync.sleepStartIso(snapshot, today),
          source: 'iz18'
        };
        if (snapshot.deepMinutes > 0 || snapshot.lightMinutes > 0 || snapshot.remMinutes > 0) {
          let stageText = `深睡 ${RingSync.round(snapshot.deepMinutes, 0)}m / 浅睡 ` +
            `${RingSync.round(snapshot.lightMinutes, 0)}m`;
          if (snapshot.remMinutes > 0) {
            stageText += ` / 快速眼动 ${RingSync.round(snapshot.remMinutes, 0)}m`;
          }
          metric.value_text = stageText;
        }
        metrics.push(metric);
      }
    }
    if (snapshot.heartRate > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'heart_rate',
        value: Math.round(snapshot.heartRate),
        unit: 'bpm',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (snapshot.systolic > 0 && snapshot.diastolic > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'blood_pressure',
        value_text: `${snapshot.systolic}/${snapshot.diastolic}`,
        systolic: snapshot.systolic,
        diastolic: snapshot.diastolic,
        unit: 'mmHg',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (snapshot.temperature > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'temperature',
        value: RingSync.round(snapshot.temperature, 1),
        unit: '°C',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (snapshot.spo2 > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'spo2',
        value: Math.round(snapshot.spo2),
        unit: '%',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (snapshot.hrv > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'hrv',
        value: Math.round(snapshot.hrv),
        unit: 'ms',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (snapshot.stress > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'stress',
        value: Math.round(snapshot.stress),
        unit: 'score',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    if (snapshot.met > 0) {
      const metric: RingIngestMetric = {
        metric_type: 'met',
        value: RingSync.round(snapshot.met, 1),
        unit: 'MET',
        start_at: now,
        source: 'iz18'
      };
      metrics.push(metric);
    }
    return metrics;
  }

  private static dateKeyOf(ms: number): string {
    const d = new Date(ms);
    return `${d.getFullYear()}-${`0${d.getMonth() + 1}`.slice(-2)}-${`0${d.getDate()}`.slice(-2)}`;
  }

  private static successOf(result: RingIngestResult): boolean {
    const status = result.status ?? '';
    const invalid = result.invalid ?? 0;
    return (status === 'ok' || status === 'partial') && invalid === 0;
  }

  private static resultMessage(result: RingIngestResult, usedFallback: boolean): string {
    const inserted = result.inserted ?? 0;
    const duplicates = result.duplicates ?? 0;
    const skipped = result.skipped ?? 0;
    const suffix = usedFallback ? '（登录态兜底）' : '';
    return `上报成功：新增 ${inserted} 条` +
      `${duplicates > 0 ? `，重复 ${duplicates}` : ''}` +
      `${skipped > 0 ? `，跳过 ${skipped}` : ''}${suffix}`;
  }

  private static async commitCounters(context: common.UIAbilityContext, state: RingSyncState,
    snapshot: RingSyncSnapshot, today: string): Promise<void> {
    state.counterDate = today;
    state.stepsBase = snapshot.steps;
    state.kcalBase = snapshot.kcal;
    state.distanceBase = snapshot.distanceKm;
    if (snapshot.sleepMinutes > 0) {
      state.lastSleepDate = snapshot.sleepDate.length > 0 ? snapshot.sleepDate : today;
      state.lastSleepMinutes = snapshot.sleepMinutes;
    }
    state.lastSyncMs = Date.now();
    await RingSync.save(context, state);
  }

  /** 连接戒指后自动上报：读快照 → 构造白名单指标 → 绑定/配对 → ingest（兜底 /sync）。 */
  static async upload(context: common.UIAbilityContext, api: ApiClient, memberId: string,
    mac: string, snapshot: RingSyncSnapshot, deviceName: string = ''): Promise<RingSyncResult> {
    const result: RingSyncResult = {
      ok: false,
      message: '',
      code: '',
      inserted: 0,
      duplicates: 0,
      invalid: 0,
      usedFallback: false,
      syncedAt: 0
    };
    if (memberId.length === 0) {
      result.message = '未登录或未选择成员，无法上报';
      result.code = 'no_member';
      return result;
    }
    const state = await RingSync.load(context);
    const actualMac = RingSync.normalizeMac(mac);
    const oldMac = RingSync.normalizeMac(state.externalId);
    if (oldMac.length > 0 && oldMac !== actualMac) {
      // 关键修复：本次连接的设备 MAC 与本地旧绑定不一致（例如从 IZ18 换成 C16）→ 清空旧绑定，禁止复用
      console.info(`[RingSync] actual mac=${actualMac} != local old mac=${oldMac} -> reset binding`);
      state.deviceId = '';
      state.ingestToken = '';
      state.counterDate = '';
      state.stepsBase = 0;
      state.kcalBase = 0;
      state.distanceBase = 0;
      state.lastSleepDate = '';
      state.lastSleepMinutes = 0;
      state.lastSyncMs = 0;
      // 换绑后重新记绑定时刻：旧设备的历史不能被当成新设备的。
      state.boundAtMs = 0;
    }
    if (state.memberId.length > 0 && state.memberId !== memberId) {
      // 切换成员后旧绑定属于别人，重置
      state.deviceId = '';
      state.ingestToken = '';
      state.counterDate = '';
      state.stepsBase = 0;
      state.kcalBase = 0;
      state.distanceBase = 0;
      state.lastSyncMs = 0;
      state.boundAtMs = 0;
    }
    // 首次绑定/换绑：记下绑定时刻并把它写成当日基线，
    // 这样第一轮上报只算「绑定之后」的增量（对齐 Android bound_at 口径）。
    if (state.boundAtMs <= 0) {
      state.boundAtMs = Date.now();
      state.counterDate = RingSync.localDayKey();
      state.stepsBase = snapshot.steps;
      state.kcalBase = snapshot.kcal;
      state.distanceBase = snapshot.distanceKm;
      console.info(`[RingSync] bound_at set steps_base=${state.stepsBase} ` +
        `kcal_base=${RingSync.round(state.kcalBase, 1)}`);
    }
    state.memberId = memberId;
    state.externalId = mac;
    console.info(`[RingSync] upload start member=${memberId} actualMac=${actualMac} oldMac=${oldMac} deviceId=${state.deviceId}`);
    // 绑定归属前置校验：已绑定其他账号的设备禁止连接/绑定/上报
    try {
      const installId: string = await RingSync.installId(context);
      const bindStatus = await api.deviceBindingStatus(actualMac, installId);
      console.info(`[RingSync] binding-status mac=${actualMac} status=${bindStatus.status ?? ''} mine=${bindStatus.mine ?? false}`);
      if (bindStatus.status === 'bound_to_other' || bindStatus.status === 'bound_to_other_phone') {
        result.message = bindStatus.message && bindStatus.message.length > 0 ? bindStatus.message :
          '该设备已绑定其他账号，请先在原账号解绑后再连接';
        result.code = 'bound_to_other';
        return result;
      }
    } catch (e) {
      console.warn(`[RingSync] binding-status failed mac=${actualMac} err=${e}`);
    }
    const today = RingSync.localDayKey();
    const metrics = RingSync.buildMetrics(state, snapshot, today);
    if (metrics.length === 0) {
      result.ok = true;
      result.message = '没有新的可上报指标';
      result.code = 'no_new';
      return result;
    }
    // 首次或无 token：解析/创建设备并尝试配对拿 ingest_token
    if (state.deviceId.length === 0 || state.ingestToken.length === 0) {
      try {
        const binding = await RingSync.ensureBinding(context, api, memberId, mac, state,
          deviceName.length > 0 ? deviceName : DEVICE_NAME);
        if (binding.deviceId.length > 0) {
          state.deviceId = binding.deviceId;
        }
        if (state.ingestToken.length === 0 && binding.pairingCode.length > 0 && mac.length > 0) {
          try {
            const pair: RingPairData = await api.pairRingDevice(binding.pairingCode, mac, await RingSync.installId(context));
            console.info(`[RingSync] pair result token=${(pair.ingest_token ?? '').length > 0} deviceId=${pair.device_id ?? ''}`);
            if ((pair.ingest_token ?? '').length > 0) {
              state.ingestToken = pair.ingest_token ?? '';
              if ((pair.device_id ?? '').length > 0) {
                state.deviceId = pair.device_id ?? '';
              }
            }
          } catch (e) {
            // 配对失败不阻塞，后面走登录态兜底
          }
        }
        await RingSync.save(context, state);
      } catch (e) {
        // 创建设备失败也不阻塞：有 deviceId 时仍可走 /sync，否则报错
      }
    }
    const payload = RingSync.buildUploadPayload(metrics, await RingSync.readBatterySafely());
    const outcome = await RingSync.post(context, api, state, payload);
    if (!outcome.ok) {
      result.message = `上报失败：${outcome.error.length > 0 ? outcome.error : '未绑定设备或网络异常'}`;
      result.code = 'failed';
      await RingSync.save(context, state);
      return result;
    }
    result.inserted = outcome.result.inserted ?? 0;
    result.duplicates = outcome.result.duplicates ?? 0;
    result.invalid = outcome.result.invalid ?? 0;
    result.usedFallback = outcome.usedFallback;
    result.ok = RingSync.successOf(outcome.result);
    result.code = result.ok ? 'ok' : 'rejected';
    result.syncedAt = Date.now();
    if (result.ok) {
      await RingSync.commitCounters(context, state, snapshot, today);
    } else {
      await RingSync.save(context, state);
    }
    result.message = result.ok ? RingSync.resultMessage(outcome.result, result.usedFallback) :
      `上报未完全接受：status=${outcome.result.status ?? 'unknown'} invalid=${result.invalid}`;
    return result;
  }

  /** 实测血压/体温等单次指标上报（无累计基线逻辑）。 */
  static async uploadManual(context: common.UIAbilityContext, api: ApiClient, memberId: string,
    mac: string, metrics: RingIngestMetric[]): Promise<RingSyncResult> {
    const result: RingSyncResult = {
      ok: false,
      message: '',
      code: '',
      inserted: 0,
      duplicates: 0,
      invalid: 0,
      usedFallback: false,
      syncedAt: 0
    };
    if (memberId.length === 0 || metrics.length === 0) {
      result.message = memberId.length === 0 ? '未登录，无法上报' : '没有可上报的数据';
      result.code = memberId.length === 0 ? 'no_member' : 'no_new';
      return result;
    }
    // 2026-12-11 硬规则：手动点测上报同样必须过归属校验，
    // 否则另一台手机可以在未绑定的情况下把数据写进别人账号。
    try {
      const actualMac = RingSync.normalizeMac(mac);
      const installId: string = await RingSync.installId(context);
      const bindStatus = await api.deviceBindingStatus(actualMac, installId);
      if (bindStatus.status === 'bound_to_other' || bindStatus.status === 'bound_to_other_phone') {
        result.message = bindStatus.message && bindStatus.message.length > 0 ? bindStatus.message :
          '该设备已经绑定其他用户（另一台手机），请先在原手机的设备页解绑后再连接';
        result.code = 'bound_to_other';
        return result;
      }
    } catch (e) {
      console.warn(`[RingSync] uploadManual binding-status failed err=${e}`);
      result.message = '无法校验设备归属，请检查网络后重试';
      result.code = 'guard_unavailable';
      return result;
    }
    const state = await RingSync.load(context);
    if (state.memberId.length > 0 && state.memberId !== memberId) {
      state.deviceId = '';
      state.ingestToken = '';
    }
    state.memberId = memberId;
    state.externalId = mac;
    if (state.deviceId.length === 0 || state.ingestToken.length === 0) {
      try {
        const binding = await RingSync.ensureBinding(context, api, memberId, mac, state);
        if (binding.deviceId.length > 0) state.deviceId = binding.deviceId;
        if (state.ingestToken.length === 0 && binding.pairingCode.length > 0 && mac.length > 0) {
          try {
            const pair: RingPairData = await api.pairRingDevice(binding.pairingCode, mac, await RingSync.installId(context));
            if ((pair.ingest_token ?? '').length > 0) {
              state.ingestToken = pair.ingest_token ?? '';
              if ((pair.device_id ?? '').length > 0) state.deviceId = pair.device_id ?? '';
            }
          } catch (e) {
            // ignore
          }
        }
        await RingSync.save(context, state);
      } catch (e) {
        // ignore
      }
    }
    const outcome = await RingSync.post(context, api, state,
      RingSync.buildUploadPayload(metrics, await RingSync.readBatterySafely()));
    if (!outcome.ok) {
      result.message = `上报失败：${outcome.error.length > 0 ? outcome.error : '未绑定设备或网络异常'}`;
      result.code = 'failed';
      return result;
    }
    result.inserted = outcome.result.inserted ?? 0;
    result.duplicates = outcome.result.duplicates ?? 0;
    result.invalid = outcome.result.invalid ?? 0;
    result.usedFallback = outcome.usedFallback;
    result.ok = RingSync.successOf(outcome.result);
    result.code = result.ok ? 'ok' : 'rejected';
    if (result.ok) {
      state.lastSyncMs = Date.now();
      await RingSync.save(context, state);
    }
    result.message = result.ok ? '已上报到健康档案' : '上报未被后端接受';
    return result;
  }
}
