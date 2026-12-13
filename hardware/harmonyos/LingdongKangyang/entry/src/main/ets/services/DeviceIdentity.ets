import preferences from '@ohos.data.preferences';
import common from '@ohos.app.ability.common';

/**
 * 穿戴设备身份门面（2026-12-13，REC-029）。
 *
 * <p>用户反馈「IZ18 怎么和玉成扯上关系了，每个穿戴设备，不要彼此混淆」。
 * 根因是历史实现用单值（ringCurrentMac / externalId）承载"当前设备"，
 * 多台设备（IZ18 / 玉成 YC / CoolWear K6）共用同一槽位，切设备互相覆盖。</p>
 *
 * <p><b>硬规则</b>：设备身份（平台/画像/名称）必须<b>按 MAC 分槽</b>存取，
 * 禁止再从单值推断"当前是哪台"。</p>
 */
export interface DeviceIdentityRecord {
  platform: string;
  profileId: string;
  name: string;
}

const PREF: string = 'device_identity';

function normMac(mac: string): string {
  return (mac ?? '').trim().toUpperCase();
}

export class DeviceIdentity {
  private static key(mac: string, field: string): string {
    return `${normMac(mac)}|${field}`;
  }

  /** 保存一台设备的身份。platform: veepoo / yucheng / coolwear / unknown */
  static async save(context: common.UIAbilityContext, mac: string,
                    platform: string, profileId: string, name: string): Promise<void> {
    if (normMac(mac).length === 0) return;
    try {
      const pref = await preferences.getPreferences(context, PREF);
      await pref.put(DeviceIdentity.key(mac, 'platform'), platform ?? '');
      await pref.put(DeviceIdentity.key(mac, 'profile_id'), profileId ?? '');
      await pref.put(DeviceIdentity.key(mac, 'name'), name ?? '');
      await pref.flush();
    } catch (e) {
      console.warn(`[DeviceIdentity] save failed err=${e}`);
    }
  }

  static async get(context: common.UIAbilityContext, mac: string): Promise<DeviceIdentityRecord> {
    const empty: DeviceIdentityRecord = { platform: '', profileId: '', name: '' };
    if (normMac(mac).length === 0) return empty;
    try {
      const pref = await preferences.getPreferences(context, PREF);
      return {
        platform: String(await pref.get(DeviceIdentity.key(mac, 'platform'), '')),
        profileId: String(await pref.get(DeviceIdentity.key(mac, 'profile_id'), '')),
        name: String(await pref.get(DeviceIdentity.key(mac, 'name'), ''))
      } as DeviceIdentityRecord;
    } catch (e) {
      return empty;
    }
  }

  /**
   * 这台设备是否需要「设备密码」流程。
   *
   * <p>只有 Veepoo（IZ18/C16）有密码接口；玉成 YC / CoolWear K6 没有，
   * 不能拿它们的校验失败当密码错误。</p>
   */
  static async requiresPassword(context: common.UIAbilityContext, mac: string): Promise<boolean> {
    const record = await DeviceIdentity.get(context, mac);
    if (record.platform.length === 0) return true;
    return record.platform === 'veepoo';
  }

  /** 解绑后清理身份。 */
  static async clear(context: common.UIAbilityContext, mac: string): Promise<void> {
    if (normMac(mac).length === 0) return;
    try {
      const pref = await preferences.getPreferences(context, PREF);
      await pref.delete(DeviceIdentity.key(mac, 'platform'));
      await pref.delete(DeviceIdentity.key(mac, 'profile_id'));
      await pref.delete(DeviceIdentity.key(mac, 'name'));
      await pref.flush();
    } catch (e) {
      console.warn(`[DeviceIdentity] clear failed err=${e}`);
    }
  }
}
