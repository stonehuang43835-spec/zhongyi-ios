package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Iterator;
import java.util.Map;

/**
 * 多设备本地列表：保留每台设备的完整 RingDeviceStore 快照 + active mac。
 *
 * <p>兼容现有单设备代码：RingDeviceStore 仍是“当前设备”的扁平存储；
 * 本类在每次绑定/同步/电量写入后镜像快照，切换设备时把目标快照写回 RingDeviceStore。</p>
 */
public final class WearableDeviceList {
    private static final String TAG = "WearableDeviceList";
    private static final String PREF = "wearable_device_list";
    private static final String KEY_DEVICES = "devices";
    private static final String KEY_ACTIVE = "active_mac";

    private WearableDeviceList() {
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    /** 把当前 RingDeviceStore 的完整快照按 mac 存入列表，并置为 active。 */
    public static synchronized void capture(Context context, RingDeviceStore store) {
        if (context == null || store == null) return;
        String mac = store.mac();
        if (mac == null || mac.trim().isEmpty()) return;
        try {
            JSONObject devices = devices(context);
            JSONObject snapshot = store.snapshotAll();
            snapshot.put("mac", mac);
            // 2026-12-13（REC-028，真机实测严重缺陷）：**防止身份张冠李戴**。
            //
            // 旧实现把 store 的 profile_id / display_name 原样复制到当前 mac 名下。
            // 当 RingDeviceStore 残留的是上一台设备（如 QW800 / coolwear_k6）的身份时，
            // 新连接的 IZ18 就会在列表里显示成「CoolWear K6 手环」并套用 K6 画像，
            // 导致后续按错误驱动读数、设密失败。
            //
            // 规则：快照里的身份字段只有在「store 自己记录的 mac 与目标 mac 一致」时才可信；
            // 不一致就丢弃，由调用方（连接/绑定流程）显式写入正确身份。
            String storeMac = store.mac();
            boolean sameDevice = storeMac != null && !storeMac.isEmpty()
                    && storeMac.trim().equalsIgnoreCase(mac.trim());
            String profileId = store.profileId();
            String displayName = snapshot.optString("display_name", "");
            if (!sameDevice) {
                snapshot.remove("profile_id");
                snapshot.remove("display_name");
                snapshot.remove("device_id");
                snapshot.remove("ingest_token");
                Log.i(TAG, "capture: dropped stale identity from " + storeMac + " for " + mac);
            } else {
                if (profileId != null) snapshot.put("profile_id", profileId);
                if (displayName != null && !displayName.isEmpty()) {
                    snapshot.put("display_name", displayName);
                }
            }
            // 已有记录里更可靠的身份要保留（避免被空值覆盖）
            JSONObject existingRecord = devices.optJSONObject(mac);
            if (existingRecord != null) {
                String keepName = existingRecord.optString("display_name", "");
                String keepProfile = existingRecord.optString("profile_id", "");
                if (keepName != null && !keepName.isEmpty()
                        && snapshot.optString("display_name", "").isEmpty()) {
                    snapshot.put("display_name", keepName);
                }
                if (keepProfile != null && !keepProfile.isEmpty()
                        && snapshot.optString("profile_id", "").isEmpty()) {
                    snapshot.put("profile_id", keepProfile);
                }
            }
            devices.put(mac, snapshot);
            prefs(context).edit()
                    .putString(KEY_DEVICES, devices.toString())
                    .putString(KEY_ACTIVE, mac)
                    .apply();
        } catch (Throwable e) {
            Log.w(TAG, "capture failed: " + e.getMessage());
        }
    }

    /** 登记一台尚未绑定的设备（例如 K6 刚连上、还没 device_id）。 */
    public static synchronized void ensure(Context context, String mac, String profileId, String name) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        try {
            JSONObject devices = devices(context);
            JSONObject existing = devices.optJSONObject(mac);
            if (existing != null) {
                // 后端 generic_wearable 曾覆盖本地驱动画像；ensure 时用内置 profile 修正。
                if (profileId != null && !profileId.isEmpty()
                        && (existing.optString("profile_id", "").isEmpty()
                        || "generic_wearable".equalsIgnoreCase(existing.optString("profile_id", "")))) {
                    existing.put("profile_id", profileId);
                }
                if (name != null && !name.isEmpty()) existing.put("display_name", name);
                devices.put(mac, existing);
                prefs(context).edit().putString(KEY_DEVICES, devices.toString()).apply();
                return;
            }
            JSONObject record = new JSONObject();
            record.put("mac", mac);
            record.put("profile_id", profileId == null ? "" : profileId);
            record.put("display_name", name == null ? "" : name);
            record.put("bound_at", System.currentTimeMillis());
            devices.put(mac, record);
            prefs(context).edit().putString(KEY_DEVICES, devices.toString()).apply();
        } catch (Throwable e) {
            Log.w(TAG, "ensure failed: " + e.getMessage());
        }
    }

    /** 后端账号设备列表回填：不覆盖本地 token，只补 profile/name/device_id，供多设备列表展示。 */
    public static synchronized void seed(Context context, String mac, String profileId,
                                         String deviceId, String name, String memberId, long boundAt) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        try {
            JSONObject devices = devices(context);
            JSONObject record = devices.optJSONObject(mac);
            if (record == null) record = new JSONObject();
            record.put("mac", mac);
            if (profileId != null && !profileId.isEmpty()
                    && (record.optString("profile_id", "").isEmpty()
                    || "generic_wearable".equalsIgnoreCase(record.optString("profile_id", "")))) {
                record.put("profile_id", profileId);
            }
            if (deviceId != null && !deviceId.isEmpty()) record.put("device_id", deviceId);
            if (name != null && !name.isEmpty()) record.put("display_name", name);
            if (memberId != null && !memberId.isEmpty()) record.put("member_id", memberId);
            if (boundAt > 0 && record.optLong("bound_at", 0) <= 0) record.put("bound_at", boundAt);
            devices.put(mac, record);
            prefs(context).edit().putString(KEY_DEVICES, devices.toString()).apply();
        } catch (Throwable e) {
            Log.w(TAG, "seed failed: " + e.getMessage());
        }
    }

    /** 切换当前设备：把目标快照写回 RingDeviceStore。 */
    public static synchronized boolean activate(Context context, String mac) {
        if (context == null || mac == null || mac.trim().isEmpty()) return false;
        try {
            // 切走前先保存当前设备，否则 IZ18 的 device_id/token 会被目标快照覆盖后丢失。
            RingDeviceStore current = new RingDeviceStore(context);
            String currentMac = current.mac();
            if (currentMac != null && !currentMac.isEmpty()
                    && !currentMac.equalsIgnoreCase(mac)) {
                capture(context, current);
            }
            JSONObject record = devices(context).optJSONObject(mac);
            if (record == null) return false;
            new RingDeviceStore(context).applySnapshot(record);
            prefs(context).edit().putString(KEY_ACTIVE, mac).apply();
            RingConnectionState.load(context);
            WearableLatest.invalidate();
            LastKnownStore.invalidateWearable(context);
            Log.i(TAG, "active -> " + mac + " profile=" + record.optString("profile_id"));
            return true;
        } catch (Throwable e) {
            Log.w(TAG, "activate failed: " + e.getMessage());
            return false;
        }
    }

    /** 内部完整记录（含 token，不直接给 UI）。 */
    public static synchronized JSONObject record(Context context, String mac) {
        if (context == null || mac == null) return null;
        return devices(context).optJSONObject(mac);
    }

    /** UI 列表：去掉 ingest_token，避免泄漏。 */
    public static synchronized JSONArray list(Context context) {
        JSONArray out = new JSONArray();
        if (context == null) return out;
        JSONObject devices = devices(context);
        Iterator<String> keys = devices.keys();
        while (keys.hasNext()) {
            String mac = keys.next();
            JSONObject record = devices.optJSONObject(mac);
            if (record == null) continue;
            try {
                JSONObject safe = new JSONObject(record.toString());
                safe.remove("ingest_token");
                out.put(safe);
            } catch (Throwable ignored) {
            }
        }
        return out;
    }

    public static synchronized String activeMac(Context context) {
        if (context == null) return "";
        return prefs(context).getString(KEY_ACTIVE, "");
    }

    /** 启动恢复：当前扁平 store 没有 mac 时，把 active 快照写回；有绑定则先补进列表。 */
    public static synchronized void ensureActive(Context context) {
        if (context == null) return;
        try {
            // P0（2026-12-11）：换账号时列表可能残留上一账号的设备（含 active_mac），
            // 必须先按当前登录成员裁剪，否则新账号会把别人的 IZ18 显示成"当前设备"。
            pruneByMember(context);
            RingDeviceStore store = new RingDeviceStore(context);
            String mac = store.mac();
            if (mac != null && !mac.isEmpty() && store.isBound()
                    && devices(context).optJSONObject(mac) == null) {
                capture(context, store);
            }
            if (mac != null && !mac.isEmpty()) return;
            String active = activeMac(context);
            if (!active.isEmpty()) activate(context, active);
        } catch (Throwable e) {
            Log.w(TAG, "ensureActive failed: " + e.getMessage());
        }
    }

    /** 只保留属于当前登录成员的设备记录；不属于的连带清掉 active_mac。 */
    public static synchronized void pruneByMember(Context context) {
        if (context == null) return;
        try {
            String memberId = new SessionStore(context).memberId();
            if (memberId == null || memberId.trim().isEmpty()) return;
            JSONObject all = devices(context);
            JSONObject kept = new JSONObject();
            Iterator<String> keys = all.keys();
            int dropped = 0;
            while (keys.hasNext()) {
                String mac = keys.next();
                JSONObject record = all.optJSONObject(mac);
                if (record == null) continue;
                String owner = record.optString("member_id", "").trim();
                // 没有 member_id 的旧记录无法判定归属，保留（由 binding-status 复核）。
                if (!owner.isEmpty() && !owner.equals(memberId)) {
                    dropped++;
                    continue;
                }
                kept.put(mac, record);
            }
            String active = activeMac(context);
            boolean activeDropped = false;
            if (!active.isEmpty() && kept.optJSONObject(active) == null) activeDropped = true;
            SharedPreferences.Editor editor = prefs(context).edit();
            if (dropped > 0) editor.putString(KEY_DEVICES, kept.toString());
            if (activeDropped) {
                editor.remove(KEY_ACTIVE);
                RingConnectionState.clear(context);
            }
            editor.apply();
            if (dropped > 0 || activeDropped) {
                Log.i(TAG, "prune devices for member=" + memberId
                        + " dropped=" + dropped + " activeDropped=" + activeDropped);
            }
        } catch (Throwable e) {
            Log.w(TAG, "prune failed: " + e.getMessage());
        }
    }

    /**
     * 按 MAC 移除一台设备（2026-12-13，REC-014）。
     *
     * <p>解绑/解绑并清除后必须调用：旧实现只清当前槽，列表里这条记录还在，
     * 于是「我的设备」里那台已解绑设备不会消失。</p>
     *
     * <p>若被移除的正是 active，把 active 改指向剩余第一台（没有就清空）。</p>
     */
    public static synchronized void remove(Context context, String mac) {
        if (context == null || mac == null || mac.trim().isEmpty()) return;
        String target = mac.trim().toUpperCase();
        try {
            JSONObject devices = devices(context);
            String matchedKey = null;
            Iterator<String> keys = devices.keys();
            while (keys.hasNext()) {
                String key = keys.next();
                if (key != null && key.trim().equalsIgnoreCase(target)) {
                    matchedKey = key;
                    break;
                }
            }
            if (matchedKey == null) return;
            devices.remove(matchedKey);
            String active = prefs(context).getString(KEY_ACTIVE, "");
            String nextActive = active == null ? "" : active;
            if (nextActive.trim().equalsIgnoreCase(target)) {
                nextActive = "";
                Iterator<String> remain = devices.keys();
                if (remain.hasNext()) nextActive = remain.next();
            }
            prefs(context).edit()
                    .putString(KEY_DEVICES, devices.toString())
                    .putString(KEY_ACTIVE, nextActive)
                    .apply();
            Log.i(TAG, "removed device " + matchedKey + " nextActive=" + nextActive);
        } catch (Throwable e) {
            Log.w(TAG, "remove failed: " + e.getMessage());
        }
    }

    /**
     * 是否已绑定到云端（决定能否出现在「我的设备」）。
     *
     * <p>2026-12-13（REC-014）：只有拿到 device_id（云端已建记录）才算「我的设备」；
     * 仅蓝牙连上、未走绑定流程的设备（如刚连上的 K6）只能出现在「附近设备」。</p>
     */
    public static boolean isBound(JSONObject record) {
        if (record == null) return false;
        String deviceId = record.optString("device_id", "");
        return deviceId != null && !deviceId.trim().isEmpty();
    }

    public static synchronized void clear(Context context) {
        if (context == null) return;
        prefs(context).edit().clear().apply();
    }

    private static JSONObject devices(Context context) {
        try {
            String raw = prefs(context).getString(KEY_DEVICES, "");
            if (raw == null || raw.isEmpty()) return new JSONObject();
            return new JSONObject(raw);
        } catch (Throwable e) {
            return new JSONObject();
        }
    }
}
