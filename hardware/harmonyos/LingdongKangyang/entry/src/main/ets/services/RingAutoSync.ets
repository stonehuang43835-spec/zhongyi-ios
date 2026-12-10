/**
 * 可穿戴设备自动同步（对齐 Android RingAutoSync 参数）
 * - App 回前台 2 秒后触发 maybeAutoSync；成功 <5 分钟（数据新鲜）跳过 BLE；
 * - 未连接最小间隔 5 分钟；连续失败退避 2 分钟 / 5 分钟；成功清零；
 * - 戒指页可见或手动同步中让路；force=true（手动同步）不受新鲜/间隔门控；
 * - 只对已绑定设备静默重连，不扫描、不弹提示；无绑定直接返回；
 * - 成功后调用 handler() 并 emitter.emit('ring_auto_sync_completed', ...)，供 UI 刷新首页/档案。
 */
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

const FRESH_MS: number = 5 * 60 * 1000;
const MIN_ATTEMPT_MS: number = 5 * 60 * 1000;
const BACKOFF_1_MS: number = 2 * 60 * 1000;
const BACKOFF_2_MS: number = 5 * 60 * 1000;
const PREF_NAME: string = 'ring_auto_sync';

export interface RingAutoSyncHooks {
  /** 当前 member 是否有已绑定设备（无绑定则直接跳过，不扫描）。 */
  hasBinding: () => boolean;
  /** 静默连接已绑定设备 → 读取 → 上报；返回是否成功。 */
  connectAndSync: () => Promise<boolean>;
  /** 当前 BLE 是否真的连着（避免“数据新鲜但已断连”被跳过）。 */
  isConnected?: () => boolean;
  /** 连接已断时，按已保存 MAC 主动扫描/重连；没有该钩子则只读不重连。 */
  reconnect?: () => Promise<boolean>;
  /** 戒指页是否可见（可见则让路给手动/页面逻辑）。 */
  ringPageVisible?: () => boolean;
  /** 手动同步是否进行中（进行中则跳过）。 */
  manualSyncing?: () => boolean;
}

/** 自动同步事件负载（emitter 'ring_auto_sync_completed'）。 */
export interface RingAutoSyncEvent {
  memberId: string;
  at: number;
  ok: boolean;
  skipped: boolean;
  reason: string;
}

export class RingAutoSync {
  /** 成功后回调（Index 可设置一次：RingAutoSync.handler = () => this.onRingAutoSyncCompleted()）。 */
  static handler: (() => void) | null = null;
  /** 由 Index 注入的连接/绑定钩子。 */
  static hooks: RingAutoSyncHooks | null = null;
  private static running: boolean = false;

  private static async store(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    return await preferences.getPreferences(context, PREF_NAME);
  }

  private static async number(store: preferences.Preferences, key: string,
    fallback: number): Promise<number> {
    const value = await store.get(key, fallback) as number;
    return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
  }

  private static log(message: string): void {
    console.info(`[RingAutoSync] ${message}`);
  }


  /**
   * 自动同步入口（App 回前台 2 秒后调用；force=手动同步时传 true）。
   * 返回 true 表示本次成功同步；false 表示跳过或失败。
   */
  static async maybeAutoSync(context: common.UIAbilityContext, memberId: string,
    force: boolean = false): Promise<boolean> {
    const hooks = RingAutoSync.hooks;
    if (hooks === null) {
      RingAutoSync.log('skip reason=no-hooks');
      return false;
    }
    if (RingAutoSync.running) {
      RingAutoSync.log('skip reason=already-running');
      return false;
    }
    if (memberId.length === 0 || !hooks.hasBinding()) {
      RingAutoSync.log('skip reason=no-binding');
      return false;
    }
    if (!force) {
      if (hooks.ringPageVisible !== undefined && hooks.ringPageVisible()) {
        RingAutoSync.log('skip reason=ring-page-visible');
        return false;
      }
      if (hooks.manualSyncing !== undefined && hooks.manualSyncing()) {
        RingAutoSync.log('skip reason=manual-syncing');
        return false;
      }
    }
    const store = await RingAutoSync.store(context);
    const now = Date.now();
    const lastSyncMs = await RingAutoSync.number(store, `lastSync_${memberId}`, 0);
    const lastAttemptMs = await RingAutoSync.number(store, `lastAttempt_${memberId}`, 0);
    const failures = await RingAutoSync.number(store, `failures_${memberId}`, 0);
    const connected = hooks.isConnected !== undefined ? hooks.isConnected() : false;
    if (!force) {
      // 只有“连接正常且数据新鲜”才跳过；断连时必须主动重连。
      if (connected && lastSyncMs > 0 && now - lastSyncMs < FRESH_MS) {
        RingAutoSync.log(`skip reason=fresh&connected age_ms=${now - lastSyncMs}`);
        return false;
      }
      const backoff = failures >= 2 ? BACKOFF_2_MS : (failures >= 1 ? BACKOFF_1_MS : MIN_ATTEMPT_MS);
      if (lastAttemptMs > 0 && now - lastAttemptMs < backoff) {
        RingAutoSync.log(`skip reason=backoff failures=${failures} age_ms=${now - lastAttemptMs}`);
        return false;
      }
    }
    RingAutoSync.running = true;
    await store.put(`lastAttempt_${memberId}`, now);
    await store.flush();
    RingAutoSync.log(`start member=${memberId} force=${force} failures=${failures} connected=${connected}`);
    let ok = false;
    try {
      if (!connected && hooks.reconnect !== undefined) {
        const reconnected = await hooks.reconnect();
        RingAutoSync.log(`reconnect result=${reconnected}`);
        if (!reconnected) {
          ok = false;
          throw new Error('reconnect_failed');
        }
      }
      ok = await hooks.connectAndSync();
    } catch (e) {
      RingAutoSync.log(`fail reason=exception ${e}`);
      ok = false;
    } finally {
      RingAutoSync.running = false;
    }
    if (ok) {
      await store.put(`lastSync_${memberId}`, Date.now());
      await store.put(`failures_${memberId}`, 0);
      await store.flush();
      RingAutoSync.log('success');
      if (RingAutoSync.handler !== null) {
        RingAutoSync.handler();
      }
      return true;
    }
    await store.put(`failures_${memberId}`, failures + 1);
    await store.flush();
    RingAutoSync.log(`fail reason=connect-or-sync failures=${failures + 1}`);
    return false;
  }

  /** 手动同步完成后由 Index 调用，刷新新鲜度并通知 UI（避免自动同步紧接着重复连）。 */
  static async markSynced(context: common.UIAbilityContext, memberId: string): Promise<void> {
    if (memberId.length === 0) {
      return;
    }
    const store = await RingAutoSync.store(context);
    await store.put(`lastSync_${memberId}`, Date.now());
    await store.put(`failures_${memberId}`, 0);
    await store.flush();
    RingAutoSync.log('markSynced');
  }

  /** App 回前台触发：延迟 2 秒后执行（对齐 Android MainActivity.onResume 2s）。 */
  static scheduleOnForeground(context: common.UIAbilityContext, memberId: string): void {
    setTimeout(() => {
      RingAutoSync.maybeAutoSync(context, memberId, false);
    }, 2000);
  }

  private static periodicTimer: number = -1;

  /** 前台常驻：每 5 分钟检查一次连接/同步，断连时主动重连。 */
  static startPeriodic(context: common.UIAbilityContext, memberId: string): void {
    if (RingAutoSync.periodicTimer >= 0) return;
    RingAutoSync.periodicTimer = setInterval(() => {
      if (memberId.length > 0) {
        RingAutoSync.maybeAutoSync(context, memberId, false);
      }
    }, 5 * 60 * 1000);
  }

  static stopPeriodic(): void {
    if (RingAutoSync.periodicTimer >= 0) {
      clearInterval(RingAutoSync.periodicTimer);
      RingAutoSync.periodicTimer = -1;
    }
  }
}

function RuntimeErrorLog(e: Object): void {
  console.info(`[RingAutoSync] emit-fail ${e}`);
}
