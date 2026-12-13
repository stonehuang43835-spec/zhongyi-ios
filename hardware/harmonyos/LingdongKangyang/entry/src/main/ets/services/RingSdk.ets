import { ble } from '@kit.ConnectivityKit';
import { AuthParams, AuthResult, TimeFormat } from '@veepoo/vpble-sdk';
import {
  VPBleSDK,
  BleDevice,
  HealthData,
  SDKResult,
  DeviceFeatureList,
  DeviceFeature,
  EcgPushEvent,
  EcgResult,
  WomenResult,
  BloodPressureResult,
  BodyTempMeasurement,
  AccurateSleepModel,
  HealthQueryDay,
  HeartRateMeasurement,
  SpO2Result,
  HeartRateBrightness
} from '@veepoo/vpble-sdk';

/**
 * IZ18 / Veepoo 戒指 BLE 封装。
 * SDK 已由 EntryAbility 初始化；本类只负责宿主侧扫描、连接、读取与测量。
 * 不依赖 G Band APP，也不使用 WebView。
 */
export interface RingFreeMetrics {
  steps: number;
  distanceM: number;
  caloriesKcal: number;
  heartRate: number;
  systolicBP: number;
  diastolicBP: number;
  spO2: number;
  ecg: number;
}

/**
 * 电量读数（WEAR-006 五态口径）。
 *
 * `percentMode=false` 时 `percent` 恒为 -1，`level` 是 0–4 的档位，
 * 展示层必须显示「N/4 格」而**不是**百分比。
 */
export interface RingBattery {
  percent: number;
  percentMode: boolean;
  level: number;
  charging: boolean;
  at: number;
}

/** 一次读数快照：用于后端 ingest 的原始指标（未做增量/白名单处理，由 RingSync 负责）。 */
export interface RingSyncSnapshot {
  battery: number;
  steps: number;
  distanceKm: number;
  kcal: number;
  heartRate: number;
  systolic: number;
  diastolic: number;
  spo2: number;
  hrv: number;
  temperature: number;
  stress: number;
  met: number;
  respirationRate: number;
  glucose: number;
  sleepMinutes: number;
  deepMinutes: number;
  lightMinutes: number;
  /** 快速眼动分钟数；精准睡眠曲线可解出，普通睡眠/无曲线为 0。 */
  remMinutes: number;
  sleepDate: string;
  /** 醒来时间（SDK wakeTime，可能是完整日期或 HH:mm）；用于后端区分昨晚整夜/今日午睡。 */
  sleepWakeTime: string;
}

/** 步数/距离/热量汇总。 */
export interface RingStepSummary {
  steps: number;
  distanceKm: number;
  kcal: number;
}

export class RingSdk {
  private static listening: boolean = false;
  private static scanCallback: ((result: ble.ScanResult[]) => void) | null = null;
  private static ecgListener: ((event: EcgPushEvent) => void) | null = null;

  static startScan(onFound: (device: BleDevice) => void): void {
    RingSdk.stopScan();
    const callback = (results: ble.ScanResult[]): void => {
      const found: BleDevice[] = VPBleSDK.getInstance().processScanResults(results);
      for (const device of found) {
        if (device.deviceName && device.deviceName.length > 0) onFound(device);
      }
    };
    RingSdk.scanCallback = callback;
    ble.on('BLEDeviceFind', callback);
    RingSdk.listening = true;
    ble.startBLEScan(
      [{ manufactureId: 0xF8F8 }],
      {
        interval: 100,
        dutyMode: ble.ScanDuty.SCAN_MODE_LOW_LATENCY,
        matchMode: ble.MatchMode.MATCH_MODE_AGGRESSIVE,
      },
    );
  }

  static stopScan(): void {
    if (!RingSdk.listening) return;
    RingSdk.listening = false;
    try {
      if (RingSdk.scanCallback) ble.off('BLEDeviceFind', RingSdk.scanCallback);
      ble.stopBLEScan();
    } catch (e) {
      // 扫描已停止或系统回收，忽略
    }
    RingSdk.scanCallback = null;
  }


  /**
   * 修改设备连接密码（2026-12-11 P0 安全）。
   *
   * <p>出厂密码 0000 是公开值，任何 App 都能连上已绑定设备。绑定成功后必须让用户
   * 设置 4 位新密码并写入固件；之后客户端用新密码连接，其他 App 用 0000 会被设备拒绝。</p>
   *
   * <p>2026-12-13（REC-016 回合 4，安卓真机实测同一根因）：
   * `authService.setPassword` **依赖"已通过密码校验"的会话**。
   * 直接调用会被设备回 CHECK_FAIL → SETTING_FAIL（安卓日志实测）。
   * 因此这里先用**当前有效密码** `verifyPassword` 建立会话，成功后再 setPassword。
   * 当前密码由调用方传入（来自本地存储，未设置时回落 0000）。</p>
   *
   * @param password    要设置的新密码
   * @param currentPwd  设备**当前**密码，用于先建立会话（可选，默认 0000）
   * @returns true 表示设备已确认写入成功
   */
  static async setDevicePassword(password: string, currentPwd?: string): Promise<boolean> {
    if (!/^\d{4}$/.test(password) || password === '0000') return false;
    try {
      if (VPBleSDK.getInstance().getConnectedDevice() === null) return false;
      // 第 1 步：用当前密码建立会话（否则 setPassword 必被拒）
      const oldPwd: string = currentPwd !== undefined && /^\d{4}$/.test(currentPwd)
        ? currentPwd : '0000';
      const sessionOk: boolean = await RingSdk.verifyDevicePassword(oldPwd);
      console.info(`[RingSdk] pwd session established with current pwd ok=${sessionOk}`);
      if (!sessionOk) {
        console.warn('[RingSdk] 当前密码校验失败，无法改密（设备可能改过密码或已恢复出厂）');
        return false;
      }
      // 第 2 步：会话已建立，写入新密码
      const params: AuthParams = {
        password: parseInt(password, 10),
        connectionConfirmation: true
      };
      // 2026-12-13（REC-032）：同样加超时，避免"正在写入设备"永久转圈
      const TIMEOUT_MS_SET: number = 8000;
      const result: AuthResult | null = await RingSdk.withTimeout<AuthResult>(
        VPBleSDK.getInstance().authService.setPassword(params),
        TIMEOUT_MS_SET, 'setPassword');
      if (result === null) {
        console.warn('[RingSdk] setPassword timeout (device not responding)');
        return false;
      }
      console.info(`[RingSdk] setPassword success=${result.success} ack=${result.data?.ack ?? -1}`);
      return result.success;
    } catch (e) {
      console.warn(`[RingSdk] setPassword failed err=${e}`);
      return false;
    }
  }

  /** 用指定密码校验连接（客户端不再默认 0000）。 */
  static async verifyDevicePassword(password: string): Promise<boolean> {
    const value = /^\d{4}$/.test(password) ? password : '0000';
    try {
      if (VPBleSDK.getInstance().getConnectedDevice() === null) return false;
      const params: AuthParams = {
        password: parseInt(value, 10),
        connectionConfirmation: true,
        timeSync: new Date(),
        timeFormat: TimeFormat.HOUR_24
      };
      // 2026-12-13（REC-032）：加超时，设备不响应时不能永久挂起
      const TIMEOUT_MS_PWD: number = 8000;
      const result: AuthResult | null = await RingSdk.withTimeout<AuthResult>(
        VPBleSDK.getInstance().authService.verifyPassword(params),
        TIMEOUT_MS_PWD, 'verifyPassword');
      if (result === null) {
        console.warn('[RingSdk] verifyPassword timeout');
        return false;
      }
      console.info(`[RingSdk] verifyPassword success=${result.success} ack=${result.data?.ack ?? -1}`);
      return result.success;
    } catch (e) {
      console.warn(`[RingSdk] verifyPassword failed err=${e}`);
      return false;
    }
  }

  static async connect(device: BleDevice): Promise<boolean> {
    try {
      const result: SDKResult = await VPBleSDK.getInstance().connectDevice(device);
      return result.success;
    } catch (e) {
      return false;
    }
  }

  /**
   * 按已保存 MAC 重新扫描并连接。自动同步在“数据还新鲜但连接已断”时调用，
   * 不要求用户先进入戒指页。
   */
  static async reconnect(mac: string): Promise<boolean> {
    const target = (mac ?? '').trim().toLowerCase();
    if (target.length === 0) return false;
    return new Promise<boolean>((resolve) => {
      let settled = false;
      const finish = (ok: boolean): void => {
        if (settled) return;
        settled = true;
        RingSdk.stopScan();
        resolve(ok);
      };
      try {
        RingSdk.startScan((device: BleDevice) => {
          const id = (device.deviceId ?? '').toLowerCase();
          const address = ((device as object)['mac'] as string ?? '').toLowerCase();
          if (id !== target && address !== target) return;
          RingSdk.stopScan();
          RingSdk.connect(device).then((ok: boolean) => finish(ok)).catch(() => finish(false));
        });
        setTimeout(() => finish(false), 8000);
      } catch (e) {
        finish(false);
      }
    });
  }

  /**
   * 2026-12-12 新功能 2：清空设备端数据 / 恢复出厂。
   *
   * 语义：清的是**设备里的数据**，不是 App 记录；设备会随后关机/断连。
   * 返回值与后端 clear_result 对齐：
   *   cleared       —— SDK 明确 success（Harmony 是唯一能给确定结果的端）
   *   write_failed  —— 调用失败/未连接
   *   unsupported   —— 该型号能力位不支持
   */
  /**
   * 设备端清除（恢复出厂 / 清空全部健康数据）。
   *
   * <p>2026-12-13（REC-016，安卓端实测「点了清除没反应、解绑卡死」）：
   * 设备断连/休眠时 SDK 的 Promise 可能永不 resolve，
   * 所以这里复用 {@link withTimeout} 做 8 秒兜底，超时返回 no_response，
   * 让解绑流程继续走完（解绑本身不能因为清除失败而卡住）。</p>
   *
   * <p>返回值与后端 clear_result 对齐：
   *   cleared / write_failed / no_response / unsupported</p>
   */
  static async factoryReset(): Promise<string> {
    try {
      const sdk = VPBleSDK.getInstance();
      if (sdk.getConnectedDevice() === null) return 'write_failed';
      // 优先用恢复出厂；老固件没有该能力时退回按类型清空全部健康数据。
      const control = sdk.deviceControlService;
      if (control === undefined || control === null) return 'unsupported';
      const CLEAR_TIMEOUT_MS: number = 8000;
      const reset: SDKResult | null = await RingSdk.withTimeout<SDKResult>(
        control.factoryReset(), CLEAR_TIMEOUT_MS, 'factoryReset');
      if (reset !== undefined && reset !== null && reset.success === true) return 'cleared';
      const cleared: SDKResult | null = await RingSdk.withTimeout<SDKResult>(
        control.clearData(255), CLEAR_TIMEOUT_MS, 'clearData');  // ClearDataType.ALL
      if (cleared !== undefined && cleared !== null && cleared.success === true) return 'cleared';
      // 两次都没拿到明确 success：区分"调用异常"与"超时未回执"
      return reset === null && cleared === null ? 'no_response' : 'write_failed';
    } catch (e) {
      return 'write_failed';
    }
  }

  static disconnect(): void {
    try {
      VPBleSDK.getInstance().disconnect();
    } catch (e) {
      // ignore
    }
  }

  /** 当前连接设备的广播名（用于 UI 显示 C16/IZ18 等具体名称）。 */

  /**
   * 当前连接设备的平台标识（2026-12-13，REC-029）。
   *
   * <p>用于按 MAC 记录身份，避免多厂商互相覆盖。
   * 目前鸿蒙只接了 Veepoo SDK，CoolWear/玉成未接入，故默认 veepoo。</p>
   */
  static currentPlatform(): string {
    try {
      const dev = VPBleSDK.getInstance().getConnectedDevice();
      if (dev === null) return '';
      // 名称里带 K6 / QW / CoolWear 的按 coolwear 记（即使未来接入也无需改这里）
      const label: string = dev.deviceName ?? '';
      if (label.indexOf('K6') >= 0 || label.indexOf('QW') >= 0
        || label.indexOf('CoolWear') >= 0) {
        return 'coolwear';
      }
      return 'veepoo';
    } catch (e) {
      return '';
    }
  }

  /** 当前连接设备的画像 id（供身份表使用）。 */
  static currentProfileId(): string {
    const platform: string = RingSdk.currentPlatform();
    if (platform === 'coolwear') return 'coolwear_k6';
    try {
      const dev = VPBleSDK.getInstance().getConnectedDevice();
      const label: string = dev === null ? '' : (dev.deviceName ?? '');
      if (label.toLowerCase().indexOf('c16') >= 0 || label.indexOf('手环') >= 0) {
        return 'veepoo_c16';
      }
    } catch (e) {
      // ignore
    }
    return 'veepoo_iz18';
  }

  static currentName(): string {
    try {
      const device = VPBleSDK.getInstance().getConnectedDevice();
      return device === null ? '' : (device.deviceName ?? '');
    } catch (e) {
      return '';
    }
  }

  /** 当前是否已连接设备（供首页/健康状态/心电图页做能力门控）。 */
  static isConnected(): boolean {
    try {
      const device = VPBleSDK.getInstance().getConnectedDevice();
      return device !== null && device.isConnected();
    } catch (e) {
      return false;
    }
  }

  private static features(): DeviceFeatureList | null {
    try {
      const device = VPBleSDK.getInstance().getConnectedDevice();
      return device === null ? null : device.featureList;
    } catch (e) {
      return null;
    }
  }

  /** 设备能力：是否支持 ECG 测量（能力位 ecgFunction）。 */
  static supportsEcg(): boolean {
    const feature = RingSdk.features();
    return feature !== null && feature.ecgFunction > 0;
  }

  /** 设备能力：是否支持女性健康 / 生理期（能力位 femaleProject）。 */
  static supportsWomen(): boolean {
    const feature = RingSdk.features();
    return feature !== null && feature.femaleProject > 0;
  }

  /**
   * 读取电量。
   *
   * 2026-12-13（WEAR-006）：SDK 的 `level` **只有在 `hasPercentage=true` 时才是百分比**，
   * 否则它是 0–4 的电量档位。旧实现直接 `return result.data.level`，于是 3 格被显示成
   * “3%”，用户以为戒指快没电了。现在按 Android/iOS 同口径返回结构化结果，
   * 让展示层能区分「百分比」与「N/4 格」，绝不会把档位当百分比。
   */
  static async batteryInfo(): Promise<RingBattery> {
    try {
      const result = await VPBleSDK.getInstance().deviceService.getBatteryInfo();
      if (!result.success || !result.data) {
        return { percent: -1, percentMode: false, level: -1, charging: false, at: Date.now() };
      }
      const data = result.data;
      const hasPercent = data.hasPercentage === true;
      return {
        percent: hasPercent ? data.level : -1,
        percentMode: hasPercent,
        level: data.levelGrade >= 0 ? data.levelGrade : data.level,
        charging: data.powerMode > 0,
        at: Date.now()
      };
    } catch (e) {
      return { percent: -1, percentMode: false, level: -1, charging: false, at: Date.now() };
    }
  }

  /** 兼容旧调用点：只有确认是百分比时才返回数值，档位一律返回 -1。 */
  static async batteryLevel(): Promise<number> {
    const info = await RingSdk.batteryInfo();
    return info.percentMode ? info.percent : -1;
  }

  /** 读取厂商确认免费的常规指标（来自当天 5 分钟数据）。 */
  static async readFreeMetrics(): Promise<RingFreeMetrics | null> {
    const data = await RingSdk.todayHealth();
    if (!data || !data.fiveMinuteData || data.fiveMinuteData.length === 0) return null;
    const latest = data.fiveMinuteData[data.fiveMinuteData.length - 1];
    const summary = data.sportSummary;
    return {
      steps: summary ? summary.totalSteps : 0,
      distanceM: summary ? summary.totalDistance : 0,
      caloriesKcal: summary ? summary.totalCalories / 10 : 0,
      heartRate: latest.ppgs && latest.ppgs.length > 0 ? latest.ppgs[latest.ppgs.length - 1] : 0,
      systolicBP: latest.systolicBP,
      diastolicBP: latest.diastolicBP,
      spO2: latest.spO2Values && latest.spO2Values.length > 0 ? latest.spO2Values[latest.spO2Values.length - 1] : 0,
      ecg: latest.ecgs && latest.ecgs.length > 0 ? latest.ecgs[latest.ecgs.length - 1] : 0,
    };
  }

  static async todayHealth(): Promise<HealthData | null> {
    try {
      const sdk = VPBleSDK.getInstance();
      const maxDay = sdk.healthService.getMaxStorageDays();
      const days: number[] = [1];
      if (maxDay > 1) {
        days.push(Math.min(maxDay, 7));
      }
      for (const day of days) {
        try {
          const result = await sdk.healthService.getHealthData(day, 1);
          console.info(`[RingRead] getHealthData day=${day} success=${result.success} hasData=${result.data !== null && result.data !== undefined}`);
          if (result.success && result.data) {
            return result.data;
          }
        } catch (e) {
          console.warn(`[RingRead] getHealthData day=${day} failed: ${e}`);
        }
      }
      return null;
    } catch (e) {
      console.warn(`[RingRead] todayHealth failed: ${e}`);
      return null;
    }
  }

  /**
   * 开始单导联心电测量。事件通过 onEvent 回调（waveform/progress/result/failed/over）。
   * 返回 false 表示指令下发失败（未连接/设备不支持/开测失败）。
   */
  static async startEcg(onEvent: (event: EcgPushEvent) => void): Promise<boolean> {
    const sdk = VPBleSDK.getInstance();
    RingSdk.stopEcgPush();
    RingSdk.ecgListener = onEvent;
    try {
      sdk.ecgService.onEcgPush(onEvent);
      const result: EcgResult = await sdk.ecgService.startMeasurement();
      if (!result.success) {
        RingSdk.stopEcgPush();
        return false;
      }
      return true;
    } catch (e) {
      RingSdk.stopEcgPush();
      return false;
    }
  }

  static stopEcgPush(): void {
    const sdk = VPBleSDK.getInstance();
    if (RingSdk.ecgListener !== null) {
      try {
        sdk.ecgService.offEcgPush(RingSdk.ecgListener);
      } catch (e) {
        // ignore
      }
      RingSdk.ecgListener = null;
    }
  }

  /** 停止心电测量并注销监听。 */
  static async stopEcg(): Promise<void> {
    try {
      await VPBleSDK.getInstance().ecgService.stopMeasurement();
    } catch (e) {
      // 未在测量或链路已断开，忽略
    }
    RingSdk.stopEcgPush();
  }

  /** 读取设备侧女性健康 / 生理期设置。 */
  static async readWomen(): Promise<WomenResult | null> {
    try {
      return await VPBleSDK.getInstance().womenService.readWomenState();
    } catch (e) {
      return null;
    }
  }

  /** 当前已连接设备的地址（MAC 优先，其次 deviceId），用于后端 external_id。 */
  static currentMac(): string {
    try {
      const device = VPBleSDK.getInstance().getConnectedDevice();
      if (device === null) return '';
      const mac = device.mac ?? '';
      return mac.length > 0 ? mac : device.deviceId;
    } catch (e) {
      return '';
    }
  }

  /** 设备能力：体温（IZ18 可能不支持，需能力位判断后再调用）。 */
  static supportsTemperature(): boolean {
    const feature = RingSdk.features();
    if (feature !== null && feature.bodyTemp > 0) return true;
    try {
      const device = VPBleSDK.getInstance().getConnectedDevice();
      return device !== null && device.hasFeature(DeviceFeature.TEMPERATURE);
    } catch (e) {
      return false;
    }
  }

  /** 设备能力：静息血压实测。 */
  static supportsBloodPressure(): boolean {
    const feature = RingSdk.features();
    if (feature !== null && feature.bloodPressure > 0) return true;
    try {
      const device = VPBleSDK.getInstance().getConnectedDevice();
      return device !== null && device.hasFeature(DeviceFeature.BLOOD_PRESSURE);
    } catch (e) {
      return false;
    }
  }

  private static lastValid(values: number[], min: number, max: number): number {
    for (let i = values.length - 1; i >= 0; i--) {
      const value = values[i];
      if (value >= min && value <= max) return value;
    }
    return 0;
  }

  private static sleepMinutesOf(raw: number): number {
    if (raw <= 0) return 0;
    // 与 Android 一致：SDK 的 sleepDuration/deepDuration 等均为分钟。
    // 原实现把 <=24 当小时×60，会把 20 分钟午睡算成 20 小时。
    return Math.round(raw);
  }

  /**
   * 从精准睡眠曲线解析 REM（快速眼动）分钟数。
   *
   * HarmonyOS SDK 的 sleepLine 是 hex 串：每 4 个 hex 字符（2 字节）一个点，
   * 取高字节 >> 5 再 & 0x07 得到阶段（0 深睡 / 1 浅睡 / 2 REM / 3 失眠 / 4 清醒），
   * 每个点持续 onePointDuration 秒。普通睡眠（accurateType=0）不解析，返回 0。
   */
  private static remMinutesOf(sleep: AccurateSleepModel, totalMinutes: number): number {
    try {
      if (!sleep || sleep.accurateType === 0) return 0;
      const line = (sleep.sleepLine ?? '').trim();
      if (line.length < 4) return 0;
      const pointSeconds = sleep.onePointDuration > 0 ? sleep.onePointDuration : 60;
      let remPoints = 0;
      for (let i = 0; i + 3 < line.length; i += 4) {
        const highByte = parseInt(line.substring(i, i + 2), 16);
        if (Number.isNaN(highByte)) continue;
        const stage = (highByte >> 5) & 0x07;
        if (stage === 2) remPoints++;
      }
      if (remPoints <= 0) return 0;
      let minutes = Math.round(remPoints * pointSeconds / 60);
      if (totalMinutes > 0 && minutes > totalMinutes) minutes = totalMinutes;
      console.info(`[RingRead] sleep rem=${minutes}min points=${remPoints} pointSeconds=${pointSeconds}`);
      return Math.max(0, minutes);
    } catch (e) {
      console.warn(`[RingRead] sleep rem parse failed: ${e}`);
      return 0;
    }
  }

  /** 读取最近三天睡眠，多段全收；按醒来时间新→同时间更长选段（对齐 Android）。 */
  static async readSleepSummary(): Promise<AccurateSleepModel | null> {
    try {
      const days: HealthQueryDay[] = [
        HealthQueryDay.TODAY,
        HealthQueryDay.YESTERDAY,
        HealthQueryDay.DAY_BEFORE_YESTERDAY
      ];
      let best: AccurateSleepModel | null = null;
      let bestWake = -1;
      for (const day of days) {
        const result = await VPBleSDK.getInstance().healthService.getSleepData(day);
        if (!result.success || !result.data || result.data.length === 0) continue;
        for (const item of result.data) {
          if (!item || item.sleepDuration <= 0) continue;
          const wake = RingSdk.sleepWakeValue(item);
          if (best === null || wake > bestWake ||
            (wake === bestWake && item.sleepDuration > best.sleepDuration)) {
            best = item;
            bestWake = wake;
          }
        }
      }
      return best;
    } catch (e) {
      return null;
    }
  }

  /** 醒来时间转可比较数值：完整日期用毫秒，只有 HH:mm 用当日分钟。 */
  private static sleepWakeValue(sleep: AccurateSleepModel): number {
    const raw = `${sleep.wakeTime ?? ''}`.trim();
    if (raw.length === 0) return 0;
    const full = Date.parse(raw.replace(' ', 'T'));
    if (!Number.isNaN(full)) return full;
    const hm = raw.match(/(\d{1,2}):(\d{2})/);
    if (hm) return parseInt(hm[1], 10) * 60 + parseInt(hm[2], 10);
    return 0;
  }

  /** 读取当天 5 分钟数据 + 睡眠，汇总成 ingest 前的指标快照。 */

  private static async withTimeout<T>(promise: Promise<T>, ms: number, label: string): Promise<T | null> {
    try {
      return await Promise.race([
        promise,
        new Promise<T | null>((resolve) => {
          setTimeout(() => {
            console.warn(`[RingRead] ${label} timeout after ${ms}ms`);
            resolve(null);
          }, ms);
        })
      ]);
    } catch (e) {
      console.warn(`[RingRead] ${label} failed: ${e}`);
      return null;
    }
  }

  /** 电量（C16/IZ18 通用）。 */
  static async readBatteryLevel(): Promise<number> {
    try {
      const result = await VPBleSDK.getInstance().deviceService.getBatteryInfo();
      const level = result.success && result.data ? result.data.level : -1;
      console.info(`[RingRead] battery success=${result.success} level=${level}`);
      return level;
    } catch (e) {
      console.warn(`[RingRead] battery failed: ${e}`);
      return -1;
    }
  }

  /** 步数/距离/热量（健康存储数据）。 */
  static async readStepSummary(): Promise<RingStepSummary | null> {
    const sdk = VPBleSDK.getInstance();
    const days: HealthQueryDay[] = [HealthQueryDay.TODAY, HealthQueryDay.YESTERDAY];
    for (const day of days) {
      try {
        const result = await sdk.healthService.getStepData(day);
        if (result.success && result.data) {
          const data = result.data;
          console.info(`[RingRead] steps day=${day} steps=${data.steps} distance=${data.distance} calories=${data.calories}`);
          const summary: RingStepSummary = {
            steps: data.steps,
            distanceKm: data.distance / 1000,
            kcal: data.calories
          };
          return summary;
        }
        console.info(`[RingRead] steps day=${day} empty success=${result.success} err=${result.errorMessage ?? ''}`);
      } catch (e) {
        console.warn(`[RingRead] steps day=${day} failed: ${e}`);
      }
    }
    return null;
  }

  /** 心率点测（C16 支持点测+自动监测）。 */
  /** 心率点测：startMeasurement 只回 ack，最终值走 onHeartRatePush；监听 push + 超时兜底。 */
  static async readHeartRatePoint(): Promise<number> {
    return new Promise<number>((resolve) => {
      let finished = false;
      let timer = -1;
      const finish = (value: number, reason: string): void => {
        if (finished) return;
        finished = true;
        if (timer >= 0) clearTimeout(timer);
        try { VPBleSDK.getInstance().heartRateService.offHeartRatePush(listener); } catch (e) { }
        try { VPBleSDK.getInstance().heartRateService.stopMeasurement(); } catch (e) { }
        console.info(`[RingRead] heart_rate result=${value} reason=${reason}`);
        resolve(value);
      };
      const listener = (data: HeartRateMeasurement): void => {
        const value = data ? data.heartRate : 0;
        console.info(`[RingRead] heart_rate push value=${value}`);
        if (value > 0) finish(value, 'push');
      };
      try {
        VPBleSDK.getInstance().heartRateService.onHeartRatePush(listener);
        VPBleSDK.getInstance().heartRateService.startMeasurement(HeartRateBrightness.HIGH).then((result) => {
          const value = result.success && result.data ? result.data.heartRate : 0;
          console.info(`[RingRead] heart_rate start success=${result.success} value=${value}`);
          if (value > 0) finish(value, 'result');
        }).catch((e: Error) => console.warn(`[RingRead] heart_rate start failed: ${e}`));
      } catch (e) {
        console.warn(`[RingRead] heart_rate setup failed: ${e}`);
      }
      timer = setTimeout(() => finish(0, 'timeout'), 20000);
    });
  }

  /** 血氧点测：ack 后值走 onSpO2Push；监听 push + 超时兜底。 */
  static async readSpo2Point(): Promise<number> {
    return new Promise<number>((resolve) => {
      let finished = false;
      let timer = -1;
      const finish = (value: number, reason: string): void => {
        if (finished) return;
        finished = true;
        if (timer >= 0) clearTimeout(timer);
        try { VPBleSDK.getInstance().bloodOxygenService.offSpO2Push(listener); } catch (e) { }
        try { VPBleSDK.getInstance().bloodOxygenService.stopMeasurement(); } catch (e) { }
        console.info(`[RingRead] spo2 result=${value} reason=${reason}`);
        resolve(value);
      };
      const listener = (data: SpO2Result): void => {
        const value = data && data.data ? data.data.spO2 : 0;
        console.info(`[RingRead] spo2 push value=${value}`);
        if (value > 0) finish(value, 'push');
      };
      try {
        VPBleSDK.getInstance().bloodOxygenService.onSpO2Push(listener);
        VPBleSDK.getInstance().bloodOxygenService.startMeasurement().then((result) => {
          const value = result.success && result.data ? result.data.spO2 : 0;
          console.info(`[RingRead] spo2 start success=${result.success} value=${value}`);
          if (value > 0) finish(value, 'result');
        }).catch((e: Error) => console.warn(`[RingRead] spo2 start failed: ${e}`));
      } catch (e) {
        console.warn(`[RingRead] spo2 setup failed: ${e}`);
      }
      timer = setTimeout(() => finish(0, 'timeout'), 20000);
    });
  }

  /** 体温点测：ack 后值走 onBodyTempPush；监听 push + 超时兜底。 */
  static async readTemperaturePoint(): Promise<number> {
    return new Promise<number>((resolve) => {
      let finished = false;
      let timer = -1;
      const finish = (value: number, reason: string): void => {
        if (finished) return;
        finished = true;
        if (timer >= 0) clearTimeout(timer);
        try { VPBleSDK.getInstance().bodyTemperatureService.offBodyTempPush(listener); } catch (e) { }
        try { VPBleSDK.getInstance().bodyTemperatureService.stopMeasurement(); } catch (e) { }
        console.info(`[RingRead] temperature result=${value} reason=${reason}`);
        resolve(value);
      };
      const listener = (data: BodyTempMeasurement): void => {
        const value = data ? data.bodyTemp : 0;
        console.info(`[RingRead] temperature push value=${value}`);
        if (value > 0) finish(value, 'push');
      };
      try {
        VPBleSDK.getInstance().bodyTemperatureService.onBodyTempPush(listener);
        VPBleSDK.getInstance().bodyTemperatureService.startMeasurement().then((result) => {
          const value = result.success && result.data ? result.data.bodyTemp : 0;
          console.info(`[RingRead] temperature start success=${result.success} value=${value}`);
          if (value > 0) finish(value, 'result');
        }).catch((e: Error) => console.warn(`[RingRead] temperature start failed: ${e}`));
      } catch (e) {
        console.warn(`[RingRead] temperature setup failed: ${e}`);
      }
      timer = setTimeout(() => finish(0, 'timeout'), 20000);
    });
  }

  static async readSyncSnapshot(): Promise<RingSyncSnapshot | null> {
    const data = await RingSdk.todayHealth();
    const summary = data ? data.sportSummary : null;
    const snapshot: RingSyncSnapshot = {
      battery: 0,
      steps: summary ? summary.totalSteps : 0,
      distanceKm: summary ? summary.totalDistance / 1000 : 0,
      kcal: summary ? summary.totalCalories / 10 : 0,
      heartRate: 0,
      systolic: 0,
      diastolic: 0,
      spo2: 0,
      hrv: 0,
      temperature: 0,
      stress: 0,
      met: 0,
      respirationRate: 0,
      glucose: 0,
      sleepMinutes: 0,
      deepMinutes: 0,
      lightMinutes: 0,
      remMinutes: 0,
      sleepDate: '',
      sleepWakeTime: ''
    };
    if (data && data.fiveMinuteData) {
      const slots = data.fiveMinuteData;
      for (let i = slots.length - 1; i >= 0; i--) {
        const slot = slots[i];
        if (snapshot.heartRate === 0 && slot.ppgs && slot.ppgs.length > 0) {
          snapshot.heartRate = RingSdk.lastValid(slot.ppgs, 30, 210);
        }
        if (snapshot.systolic === 0 && slot.systolicBP >= 60 && slot.systolicBP <= 260 &&
          slot.diastolicBP >= 30 && slot.diastolicBP <= 160 && slot.systolicBP > slot.diastolicBP) {
          snapshot.systolic = slot.systolicBP;
          snapshot.diastolic = slot.diastolicBP;
        }
        if (snapshot.spo2 === 0 && slot.spO2Values && slot.spO2Values.length > 0) {
          snapshot.spo2 = RingSdk.lastValid(slot.spO2Values, 2, 100);
        }
        if (snapshot.hrv === 0 && slot.hrvs && slot.hrvs.length > 0) {
          snapshot.hrv = RingSdk.lastValid(slot.hrvs, 2, 300);
        }
        if (snapshot.temperature === 0) {
          const bodyTemp = slot.bodyTemp;
          const originTemp = slot.origTemp;
          if (bodyTemp > 30 && bodyTemp < 45) {
            snapshot.temperature = bodyTemp;
          } else if (originTemp > 30 && originTemp < 45) {
            snapshot.temperature = originTemp;
          }
        }
        if (snapshot.stress === 0 && slot.stress > 0 && slot.stress <= 100) {
          snapshot.stress = slot.stress;
        }
        if (snapshot.met === 0 && slot.met > 0 && slot.met <= 25) {
          snapshot.met = slot.met;
        }
        if (snapshot.respirationRate === 0 && slot.respirationRates && slot.respirationRates.length > 0) {
          snapshot.respirationRate = RingSdk.lastValid(slot.respirationRates, 1, 60);
        }
        if (snapshot.glucose === 0 && slot.bloodGlucose > 0 && slot.bloodGlucose <= 33) {
          snapshot.glucose = slot.bloodGlucose;
        }
      }
    }
    // C16/IZ18：电量、步数、心率、血氧、体温（按设备能力读取，失败不影响其它项）
    try {
      const battery = await RingSdk.readBatteryLevel();
      if (battery >= 0) snapshot.battery = battery;
    } catch (e) {
      console.warn(`[RingRead] battery outer failed: ${e}`);
    }
    if (snapshot.steps === 0) {
      try {
        const stepSummary = await RingSdk.readStepSummary();
        if (stepSummary !== null) {
          snapshot.steps = stepSummary.steps;
          snapshot.distanceKm = stepSummary.distanceKm;
          snapshot.kcal = stepSummary.kcal;
        }
      } catch (e) {
        console.warn(`[RingRead] steps outer failed: ${e}`);
      }
    }
    if (snapshot.heartRate === 0) {
      snapshot.heartRate = await RingSdk.readHeartRatePoint();
    }
    if (snapshot.spo2 === 0) {
      snapshot.spo2 = await RingSdk.readSpo2Point();
    }
    if (snapshot.temperature === 0) {
      snapshot.temperature = await RingSdk.readTemperaturePoint();
    }
    const sleep = await RingSdk.readSleepSummary();
    if (sleep) {
      snapshot.sleepMinutes = RingSdk.sleepMinutesOf(sleep.sleepDuration);
      snapshot.deepMinutes = RingSdk.sleepMinutesOf(sleep.deepDuration);
      snapshot.lightMinutes = RingSdk.sleepMinutesOf(sleep.lightDuration);
      snapshot.remMinutes = RingSdk.remMinutesOf(sleep, snapshot.sleepMinutes);
      snapshot.sleepDate = sleep.sleepTime ?? '';
      snapshot.sleepWakeTime = sleep.wakeTime ?? '';
    }
    console.info(`[RingSyncRead] hasData=${data !== null && data !== undefined} summary=${summary !== null && summary !== undefined} hr=${snapshot.heartRate} steps=${snapshot.steps} sleepMin=${snapshot.sleepMinutes} spo2=${snapshot.spo2} bp=${snapshot.systolic}/${snapshot.diastolic}`);
    if (summary === null && snapshot.heartRate === 0 && snapshot.steps === 0 &&
      snapshot.sleepMinutes === 0 && snapshot.spo2 === 0 && snapshot.systolic === 0) {
      console.warn('[RingSyncRead] no usable health data from connected device');
      return null;
    }
    return snapshot;
  }

  // ---- 静息血压实测 ----
  private static bpListener: ((result: BloodPressureResult) => void) | null = null;

  static async startBpMeasurement(onEvent: (result: BloodPressureResult) => void): Promise<boolean> {
    RingSdk.stopBpPush();
    const sdk = VPBleSDK.getInstance();
    RingSdk.bpListener = onEvent;
    try {
      sdk.bloodPressureService.onBloodPressurePush(onEvent);
      const result: BloodPressureResult = await sdk.bloodPressureService.startMeasurement(false);
      if (!result.success) {
        RingSdk.stopBpPush();
        return false;
      }
      return true;
    } catch (e) {
      RingSdk.stopBpPush();
      return false;
    }
  }

  static stopBpPush(): void {
    const sdk = VPBleSDK.getInstance();
    if (RingSdk.bpListener !== null) {
      try {
        sdk.bloodPressureService.offBloodPressurePush(RingSdk.bpListener);
      } catch (e) {
        // ignore
      }
      RingSdk.bpListener = null;
    }
  }

  static async stopBpMeasurement(): Promise<void> {
    try {
      await VPBleSDK.getInstance().bloodPressureService.stopMeasurement();
    } catch (e) {
      // ignore
    }
    RingSdk.stopBpPush();
  }

  // ---- 体温实测 ----
  private static tempListener: ((data: BodyTempMeasurement) => void) | null = null;

  static async startTempMeasurement(onEvent: (data: BodyTempMeasurement) => void): Promise<boolean> {
    RingSdk.stopTempPush();
    const sdk = VPBleSDK.getInstance();
    RingSdk.tempListener = onEvent;
    try {
      sdk.bodyTemperatureService.onBodyTempPush(onEvent);
      const result = await sdk.bodyTemperatureService.startMeasurement();
      if (!result.success) {
        RingSdk.stopTempPush();
        return false;
      }
      return true;
    } catch (e) {
      RingSdk.stopTempPush();
      return false;
    }
  }

  static stopTempPush(): void {
    const sdk = VPBleSDK.getInstance();
    if (RingSdk.tempListener !== null) {
      try {
        sdk.bodyTemperatureService.offBodyTempPush(RingSdk.tempListener);
      } catch (e) {
        // ignore
      }
      RingSdk.tempListener = null;
    }
  }

  static async stopTempMeasurement(): Promise<void> {
    try {
      await VPBleSDK.getInstance().bodyTemperatureService.stopMeasurement();
    } catch (e) {
      // ignore
    }
    RingSdk.stopTempPush();
  }
}
