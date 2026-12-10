import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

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

  static async save(context: common.UIAbilityContext, data: BpCalibrationData): Promise<boolean> {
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
      return true;
    } catch (e) {
      return false;
    }
  }

  static async clear(context: common.UIAbilityContext): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, STORE_NAME);
      await store.clear();
      await store.flush();
    } catch (e) {
      // ignore
    }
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
