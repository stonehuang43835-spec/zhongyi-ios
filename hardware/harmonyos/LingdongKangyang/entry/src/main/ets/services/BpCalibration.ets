import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { ApiBpCalibrationPort } from './Api';

const STORE_NAME: string = 'bp_calibration';

/** 血压个人校准：只保存展示/解读用的偏移，不写设备端私有模型。 */
export interface BpCalibrationData {
  sysOffset: number;
  diaOffset: number;
  refSys: number;
  refDia: number;
  ringSys: number;
  ringDia: number;
  samples: number;
  at: number;
}

/** 校准后的估算值。 */
export interface BpEstimate {
  sys: number;
  dia: number;
  text: string;
}

/**
 * 对齐 Android BpCalibrationStore 的最小闭环：
 * 用诊室/家用血压计读数与戒指同期读数求偏移，后续展示与 AI prompt 应用偏移；
 * 不改写后端原始 metric，也不写设备（设备私有模型需真机验证，未启用）。
 */
export class BpCalibration {
  static async load(context: common.UIAbilityContext): Promise<BpCalibrationData | null> {
    try {
      const store = await preferences.getPreferences(context, STORE_NAME);
      const samples = await store.get('samples', 0) as number;
      if (samples <= 0) return null;
      const data: BpCalibrationData = {
        sysOffset: await store.get('sys_offset', 0) as number,
        diaOffset: await store.get('dia_offset', 0) as number,
        refSys: await store.get('ref_sys', 0) as number,
        refDia: await store.get('ref_dia', 0) as number,
        ringSys: await store.get('ring_sys', 0) as number,
        ringDia: await store.get('ring_dia', 0) as number,
        samples: samples,
        at: await store.get('at', 0) as number
      };
      return data;
    } catch (e) {
      return null;
    }
  }

  static async save(context: common.UIAbilityContext, data: BpCalibrationData,
    port: ApiBpCalibrationPort | null = null): Promise<boolean> {
    try {
      const store = await preferences.getPreferences(context, STORE_NAME);
      await store.put('sys_offset', data.sysOffset);
      await store.put('dia_offset', data.diaOffset);
      await store.put('ref_sys', data.refSys);
      await store.put('ref_dia', data.refDia);
      await store.put('ring_sys', data.ringSys);
      await store.put('ring_dia', data.ringDia);
      await store.put('samples', data.samples);
      await store.put('at', data.at);
      await store.flush();
      // 2026-12-13（BP-002）：校准是全局规则，唯一事实来源是服务端
      // `member_bp_calibrations`。原先这里只写本地 preferences，导致鸿蒙上
      // 校准过血压后，ESP/小智、Web、综合评估仍拿原始穿戴值，同一句
      // “我的血压是多少”在不同端口答案不一致（BP-001 事故形态）。
      await BpCalibration.syncToServer(data, port);
      return true;
    } catch (e) {
      return false;
    }
  }

  /** 把本地校准上传服务端；data 为 null 时上传 0/0，让服务端不再套用旧偏移。 */
  static async syncToServer(data: BpCalibrationData | null,
    port: ApiBpCalibrationPort | null): Promise<boolean> {
    if (port === null) return false;
    try {
      const memberId: string = port.calibrationMemberId();
      if (memberId.length === 0) return false;
      await port.putBpCalibration(memberId, data === null
        ? { sys_offset: 0, dia_offset: 0, samples: 0 }
        : {
          sys_offset: data.sysOffset,
          dia_offset: data.diaOffset,
          ref_sys: data.refSys,
          ref_dia: data.refDia,
          samples: data.samples
        });
      return true;
    } catch (e) {
      // 同步失败不影响本地展示；下次保存/回前台会再试。
      return false;
    }
  }

  /** 回前台补同步：已校准却因网络失败没传上去时兜底一次。 */
  /**
   * 从服务端拉取校准并写入本地（换机恢复 / 他端校准同步）。
   *
   * 为什么必须有（对齐 Android 1.5.479）：
   * 此前只上传不下载，换新手机或在他端校准后本机仍用旧偏移，
   * 同一用户在两个端看到不同的「校准后血压」。
   *
   * @returns true=拉到并写入；false=无数据/失败（保留本地）
   */
  static async pullFromServer(context: common.UIAbilityContext,
    port: ApiBpCalibrationPort | null): Promise<boolean> {
    if (port === null) return false;
    try {
      const memberId: string = port.calibrationMemberId();
      if (memberId.length === 0) return false;
      const text = await port.getBpCalibration(memberId);
      const env = JSON.parse(text) as Record<string, Object>;
      const data = (env.Data ?? env.data) as Record<string, Object> | null;
      if (data === null) return false;
      const samples = Number(data.samples ?? 0);
      if (samples <= 0) return false;   // 服务端没校准，保持本地
      const local = await BpCalibration.load(context);
      // 本地更新（at 更大）时不覆盖，避免把本机刚校准的冲掉
      const remoteAt = Number(data.updated_at_ms ?? data.at ?? 0);
      if (local !== null && local.at > 0 && remoteAt > 0 && local.at >= remoteAt) {
        return false;
      }
      const store = await preferences.getPreferences(context, STORE_NAME);
      await store.put('sys_offset', Number(data.sys_offset ?? 0));
      await store.put('dia_offset', Number(data.dia_offset ?? 0));
      await store.put('ref_sys', Number(data.ref_sys ?? 0));
      await store.put('ref_dia', Number(data.ref_dia ?? 0));
      await store.put('samples', samples);
      await store.put('at', remoteAt);
      await store.flush();
      return true;
    } catch (e) {
      return false;
    }
  }

  static async syncIfCalibrated(context: common.UIAbilityContext,
    port: ApiBpCalibrationPort | null): Promise<void> {
    if (port === null) return;
    const data = await BpCalibration.load(context);
    if (data === null) return;
    await BpCalibration.syncToServer(data, port);
  }

  static async clear(context: common.UIAbilityContext,
    port: ApiBpCalibrationPort | null = null): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, STORE_NAME);
      await store.clear();
      await store.flush();
    } catch (e) {
      // ignore
    }
    // 清除后同步 0/0，让服务端也不再套用旧偏移（与 Android clear() 一致）。
    await BpCalibration.syncToServer(null, port);
  }

  /** 把偏移应用到戒指值并 clamp 到合理范围。 */
  static apply(systolic: number, diastolic: number, data: BpCalibrationData | null): BpEstimate {
    const estimate: BpEstimate = { sys: systolic, dia: diastolic, text: '' };
    if (data !== null && data.samples > 0) {
      estimate.sys = Math.max(60, Math.min(260, Math.round(systolic + data.sysOffset)));
      estimate.dia = Math.max(30, Math.min(160, Math.round(diastolic + data.diaOffset)));
    }
    estimate.text = `${estimate.sys}/${estimate.dia}`;
    return estimate;
  }

  /** 置信度用星级表示（1 星=低，2 星=中，3 星=较高），避免为 3 个词各加 9 语言资源。 */
  static confidenceStars(data: BpCalibrationData | null): string {
    if (data === null || data.samples <= 0) return '☆';
    if (data.samples >= 3) return '★★★';
    if (data.samples === 2) return '★★';
    return '★';
  }
}
