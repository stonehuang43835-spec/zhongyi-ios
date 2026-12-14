import { common, wantAgent } from '@kit.AbilityKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { geoLocationManager } from '@kit.LocationKit';
import { ApiClient, LocationSettingData } from './Api';

/**
 * 老人外出定位：开启系统定位长时任务，每 30 分钟取一次位置；
 * 离开家庭位置且移动时上报后端（后端写记录并通知全家）。
 */
export class ElderLocationTracker {
  private static api: ApiClient | null = null;
  private static ctx: common.UIAbilityContext | null = null;
  private static setting: LocationSettingData = {};
  private static memberId: string = '';
  private static memberName: string = '';
  private static timer: number = -1;
  private static liveTimer: number = -1;
  private static running: boolean = false;
  private static busy: boolean = false;
  private static liveBusy: boolean = false;
  /** 上一次成功定位点，GPS/网络都失败时兜底（对齐 Android 缓存兜底）。 */
  private static lastGood: geoLocationManager.Location | null = null;

  static isRunning(): boolean {
    return ElderLocationTracker.running;
  }

  static currentMemberId(): string {
    return ElderLocationTracker.memberId;
  }

  static async start(context: common.UIAbilityContext, api: ApiClient,
    memberId: string, memberName: string, setting: LocationSettingData): Promise<void> {
    ElderLocationTracker.stop();
    if (!setting.enabled || memberId.length === 0) return;
    ElderLocationTracker.ctx = context;
    ElderLocationTracker.api = api;
    ElderLocationTracker.memberId = memberId;
    ElderLocationTracker.memberName = memberName;
    ElderLocationTracker.setting = setting;
    try {
      const agent = await wantAgent.getWantAgent({
        wants: [{
          bundleName: 'com.lingdong.kangyang.voice',
          abilityName: 'EntryAbility'
        }],
        actionType: wantAgent.OperationType.START_ABILITY,
        requestCode: 0,
        wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
      });
      await backgroundTaskManager.startBackgroundRunning(
        context, backgroundTaskManager.BackgroundMode.LOCATION, agent);
    } catch (e) {
      // 无系统长时任务授权时仍在前台继续计时
    }
    ElderLocationTracker.running = true;
    const interval = Math.max(10, Math.min(120, setting.interval_minutes ?? 30));
    ElderLocationTracker.timer = setInterval(() => {
      ElderLocationTracker.sample();
    }, interval * 60 * 1000);
    // 与 Android 一致：每 15 秒检查一次家属发起的实时位置请求。
    ElderLocationTracker.liveTimer = setInterval(() => {
      ElderLocationTracker.pollLiveRequest();
    }, 15000);
    await ElderLocationTracker.sample();
  }

  static stop(): void {
    if (ElderLocationTracker.timer >= 0) {
      clearInterval(ElderLocationTracker.timer);
      ElderLocationTracker.timer = -1;
    }
    if (ElderLocationTracker.liveTimer >= 0) {
      clearInterval(ElderLocationTracker.liveTimer);
      ElderLocationTracker.liveTimer = -1;
    }
    if (ElderLocationTracker.running && ElderLocationTracker.ctx !== null) {
      backgroundTaskManager.stopBackgroundRunning(ElderLocationTracker.ctx).catch(() => {
      });
    }
    ElderLocationTracker.running = false;
    ElderLocationTracker.busy = false;
    ElderLocationTracker.liveBusy = false;
  }

  private static async pollLiveRequest(): Promise<void> {
    if (!ElderLocationTracker.running || ElderLocationTracker.liveBusy) return;
    if (ElderLocationTracker.api === null || ElderLocationTracker.memberId.length === 0) return;
    ElderLocationTracker.liveBusy = true;
    try {
      const items = await ElderLocationTracker.api.pendingLiveRequests();
      if (items.length === 0) return;
      const requestId = items[0].request_id ?? '';
      if (requestId.length === 0) return;
      const location = await geoLocationManager.getCurrentLocation({
        priority: geoLocationManager.LocationRequestPriority.ACCURACY,
        timeoutMs: 15000,
        maxAccuracy: 100
      });
      let address = '';
      try {
        address = await ElderLocationTracker.api.reverseLocation(
          location.latitude, location.longitude);
      } catch (ignored) {
      }
      await ElderLocationTracker.api.postLocationRecord(
        ElderLocationTracker.memberId, location.latitude, location.longitude,
        location.accuracy ?? 0, location.speed ?? 0, false, address, requestId);
    } catch (e) {
      // 请求过期/网络失败：下一轮继续查，不打断周期采样
    } finally {
      ElderLocationTracker.liveBusy = false;
    }
  }

  private static async sample(): Promise<void> {
    if (!ElderLocationTracker.running || ElderLocationTracker.busy) return;
    if (ElderLocationTracker.api === null || ElderLocationTracker.memberId.length === 0) return;
    ElderLocationTracker.busy = true;
    try {
      const location = await ElderLocationTracker.acquireLocation();
      if (location === null) return;
      const homeLat = ElderLocationTracker.setting.home_lat ?? 0;
      const homeLng = ElderLocationTracker.setting.home_lng ?? 0;
      const distance = ElderLocationTracker.distance(homeLat, homeLng, location.latitude, location.longitude);
      const radius = ElderLocationTracker.setting.radius_m ?? 300;
      const speed = location.speed ?? 0;
      const moving = distance > radius || speed > 0.6;
      if (!moving) return;
      ElderLocationTracker.lastGood = location;
      await ElderLocationTracker.api.postLocationRecord(
        ElderLocationTracker.memberId, location.latitude, location.longitude,
        location.accuracy ?? 0, speed, true);
    } catch (e) {
      // 定位失败/权限不足：等下一周期，不伪造位置
    } finally {
      ElderLocationTracker.busy = false;
    }
  }

  /**
   * 取当前位置：先高精度（GPS+网络），失败降级到低功耗（网络定位）。
   *
   * 对齐 Android 2026-12-14 修复：室内/车内 GPS 常 20 秒拿不到点，
   * 而网络定位几秒就有（40–80 米精度，对「离家 100 米」判定足够）；
   * 死等 GPS 会导致「用户看到已开启、实际永远没有记录」。
   */
  private static async acquireLocation(): Promise<geoLocationManager.Location | null> {
    // 1) 高精度优先
    try {
      const loc = await geoLocationManager.getCurrentLocation({
        priority: geoLocationManager.LocationRequestPriority.ACCURACY,
        timeoutMs: 20000,
        maxAccuracy: 200
      });
      if (loc !== null && loc !== undefined) return loc;
    } catch (e) {
      // 继续降级
    }
    // 2) 降级：网络定位（省电、快）
    try {
      const loc = await geoLocationManager.getCurrentLocation({
        priority: geoLocationManager.LocationRequestPriority.LOW_POWER,
        timeoutMs: 12000,
        maxAccuracy: 500
      });
      if (loc !== null && loc !== undefined) return loc;
    } catch (e) {
      // 继续兜底
    }
    // 3) 兜底：上一次成功的点（避免整周期无记录）
    return ElderLocationTracker.lastGood;
  }

  private static distance(lat1: number, lng1: number, lat2: number, lng2: number): number {
    if (lat1 === 0 && lng1 === 0) return 0;
    const radius = 6371000;
    const p1 = lat1 * Math.PI / 180;
    const p2 = lat2 * Math.PI / 180;
    const dp = (lat2 - lat1) * Math.PI / 180;
    const dl = (lng2 - lng1) * Math.PI / 180;
    const a = Math.sin(dp / 2) * Math.sin(dp / 2)
      + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) * Math.sin(dl / 2);
    return radius * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(Math.max(0, 1 - a)));
  }
}
