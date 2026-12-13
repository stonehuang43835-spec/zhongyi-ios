package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * 智能穿戴设备注册表（task-74）：内置 IZ18/C16 等 profile，启动拉取后端 profiles 并缓存，
 * 离线回退内置；扫描/连接/读取/上报统一按 profile.capabilities 驱动。
 *
 * <p>后端接口：`GET /api/v1/devices/profiles?lang=`（未部署时静默回退内置）。</p>
 */
public final class WearableProfiles {
    private static final String TAG = "WearableProfiles";
    private static final String PREFS = "wearable_profiles";
    private static final long CACHE_MS = 24 * 60 * 60 * 1000L;

    private static final String BUILTIN_JSON = "["
            + "{\"id\":\"veepoo_iz18\",\"driver_class\":\"com.lingdong.kangyang.voice.VeepooWearableDriver\",\"display_name\":\"IZ18 智能戒指\",\"type\":\"ring\","
            + "\"protocol\":\"veepoo\",\"match\":{\"manufacturer_ids\":[\"0xF8F8\"],"
            + "\"name_patterns\":[\"IZ18\",\"LZ18\",\"Veepoo\"],\"sdk_model_names\":[\"IZ18\"],"
            + "\"mac_known\":[\"EA:53:FE:52:50:28\"]},"
            + "\"capabilities\":{\"device_password\":true,\"battery\":true,\"heart_rate\":true,"
            + "\"blood_pressure\":\"optical_estimate\",\"spo2\":true,\"hrv\":true,\"stress\":true,"
            + "\"temperature\":false,\"sleep\":true,\"steps\":true,\"distance\":true,"
            + "\"active_energy\":true,\"met\":true,\"ecg\":true}},"
            + "{\"id\":\"yucheng_ring\",\"driver_class\":\"com.lingdong.kangyang.voice.YuchengWearableDriver\",\"display_name\":\"玉成智能戒指\",\"type\":\"ring\","
            + "\"protocol\":\"yucheng\",\"match\":{\"name_patterns\":[\"YC\",\"Yucheng\",\"玉成\",\"Smart Ring\"],"
            + "\"sdk_model_names\":[\"YC\",\"Yucheng Ring\"],\"mac_known\":[]},"
            + "\"capabilities\":{\"device_password\":false,\"battery\":true,\"heart_rate\":true,\"blood_pressure\":true,"
            + "\"spo2\":true,\"hrv\":true,\"stress\":true,\"temperature\":true,\"sleep\":true,"
            + "\"steps\":true,\"distance\":true,\"active_energy\":true,\"ecg\":true}},"
            + "{\"id\":\"veepoo_c16\",\"driver_class\":\"com.lingdong.kangyang.voice.VeepooWearableDriver\",\"display_name\":\"C16 智能手环\",\"type\":\"band\","
            + "\"protocol\":\"veepoo\",\"match\":{\"manufacturer_ids\":[\"0xF8F8\"],"
            + "\"name_patterns\":[\"C16\",\"Smart band\",\"SmartBand\"],"
            + "\"sdk_model_names\":[\"C16\",\"SMART BAND\"],"
            + "\"mac_known\":[\"41:42:1D:C0:9C:BA\"]},"
            + "\"capabilities\":{\"device_password\":true,\"battery\":true,\"heart_rate\":true,\"spo2\":true,"
            + "\"temperature\":true,\"sleep\":true,\"steps\":true,\"distance\":true,"
            + "\"active_energy\":true,\"women_health\":true,\"blood_pressure\":false,"
            + "\"hrv\":false,\"stress\":false,\"ecg\":false,\"met\":false}},"
            + "{\"id\":\"coolwear_k6\",\"driver_class\":\"com.lingdong.kangyang.voice.CoolWearWearableDriver\",\"display_name\":\"CoolWear K6 手环\",\"type\":\"band\","
            + "\"protocol\":\"coolwear\",\"match\":{\"name_patterns\":[\"K6\",\"CoolWear\",\"CENewBlue\",\"QW800\"],"
            + "\"sdk_model_names\":[\"K6\",\"CoolWear\"],\"mac_known\":[]},"
            + "\"capabilities\":{\"device_password\":false,\"battery\":true,\"heart_rate\":true,\"spo2\":true,"
            + "\"blood_pressure\":true,\"hrv\":true,\"stress\":true,\"temperature\":true,"
            + "\"sleep\":true,\"steps\":true,\"distance\":true,\"active_energy\":true,"
            + "\"women_health\":true,\"ecg\":true,\"met\":false}}"
            + "]";

    private static final List<WearableProfile> PROFILES = new ArrayList<>();
    private static boolean loaded;
    private static boolean fetching;
    private static long lastFetchAt;

    private WearableProfiles() {
    }

    /** 读内置 + 本地缓存（同步，页面可直接用）；首次调用会触发后端刷新。 */
    public static synchronized void ensureLoaded(Context context) {
        if (!loaded) {
            loaded = true;
            loadBuiltin();
            loadCache(context);
        }
        if (context != null && !fetching
                && System.currentTimeMillis() - lastFetchAt > CACHE_MS) {
            fetch(context.getApplicationContext());
        }
    }

    private static void loadBuiltin() {
        PROFILES.clear();
        try {
            JSONArray array = new JSONArray(BUILTIN_JSON);
            for (int i = 0; i < array.length(); i++) {
                JSONObject item = array.optJSONObject(i);
                if (item != null) PROFILES.add(WearableProfile.parse(item));
            }
        } catch (Exception e) {
            Log.e(TAG, "load builtin failed: " + e.getMessage());
        }
    }

    private static void loadCache(Context context) {
        try {
            SharedPreferences prefs = prefs(context);
            lastFetchAt = prefs.getLong("fetched_at", 0L);
            String raw = prefs.getString("cache", "");
            if (raw == null || raw.isEmpty()) return;
            JSONArray array = new JSONArray(raw);
            List<WearableProfile> remote = new ArrayList<>();
            for (int i = 0; i < array.length(); i++) {
                JSONObject item = array.optJSONObject(i);
                if (item != null && !item.optString("id", "").isEmpty()) {
                    remote.add(WearableProfile.parse(item));
                }
            }
            if (!remote.isEmpty()) {
                // 远端优先覆盖同 id，其余内置保留
                for (WearableProfile profile : remote) {
                    boolean replaced = false;
                    for (int i = 0; i < PROFILES.size(); i++) {
                        if (PROFILES.get(i).id.equals(profile.id)) {
                            PROFILES.set(i, profile);
                            replaced = true;
                            break;
                        }
                    }
                    if (!replaced) PROFILES.add(profile);
                }
                Log.i(TAG, "cache profiles=" + remote.size() + " total=" + PROFILES.size());
            }
        } catch (Exception e) {
            Log.w(TAG, "load cache failed: " + e.getMessage());
        }
    }

    /** 启动后拉取后端 profiles（失败静默保留内置/缓存）。 */
    private static void fetch(Context context) {
        fetching = true;
        String lang = new SessionStore(context).language();
        if (lang == null || lang.isEmpty()) lang = "zh-CN";
        String url = "/api/v1/devices/profiles?lang=" + android.net.Uri.encode(lang);
        new ApiClient(context).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                fetching = false;
                JSONArray array = data == null ? null : data.optJSONArray("items");
                if (array == null) return;
                try {
                    prefs(context).edit().putString("cache", array.toString())
                            .putLong("fetched_at", System.currentTimeMillis()).apply();
                    lastFetchAt = System.currentTimeMillis();
                    Log.i(TAG, "remote profiles=" + array.length());
                    synchronized (WearableProfiles.class) {
                        loadBuiltin();
                        loadCache(context);
                    }
                } catch (Exception ignored) {
                }
            }

            @Override public void onError(String message) {
                fetching = false;
                Log.i(TAG, "profiles fetch fallback builtin: " + message);
            }
        });
    }

    /** 扫描预匹配（0xF8F8 / name_patterns / sdk model / MAC known）；未知 → generic。 */
    public static WearableProfile matchScan(Context context, String name, String mac) {
        ensureLoaded(context);
        // QW800 是 CoolWear K6 的广播名，但远端旧 profile 缓存里可能还没有这个别名；
        // 本地先兜底，保证「智能穿戴设备」单页也能自动识别到 K6。
        if (name != null && name.toUpperCase(java.util.Locale.ROOT).contains("QW800")) {
            WearableProfile k6 = byId("coolwear_k6");
            if (k6 != null) return k6;
        }
        synchronized (WearableProfiles.class) {
            for (WearableProfile profile : PROFILES) {
                if (profile.matchesScan(name, mac)) {
                    Log.i(TAG, "matchScan name=" + name + " mac=" + mac + " -> " + profile.id);
                    return profile;
                }
            }
        }
        Log.i(TAG, "matchScan name=" + name + " mac=" + mac + " -> generic");
        return WearableProfile.generic();
    }

    /** 连接后权威匹配：优先 SDK modelName；其次根据能力位推断（温度+bp 互斥特征）。 */
    public static WearableProfile matchConnected(Context context, String modelName) {
        ensureLoaded(context);
        synchronized (WearableProfiles.class) {
            for (WearableProfile profile : PROFILES) {
                if (profile.matchesConnected(modelName)) {
                    Log.i(TAG, "matchConnected model=" + modelName + " -> " + profile.id);
                    return profile;
                }
            }
        }
        // 能力位推断：C16 有体温无血压；IZ18 有血压无体温；都无 → generic
        if (RingCapabilities.known) {
            boolean temp = RingCapabilities.temperatureSupported;
            boolean bp = RingCapabilities.bpSupported;
            String targetId = null;
            if (temp && !bp) targetId = "veepoo_c16";
            else if (bp && !temp) targetId = "veepoo_iz18";
            if (targetId != null) {
                WearableProfile matched = byId(targetId);
                if (matched != null) {
                    Log.i(TAG, "matchConnected capability-infer temp=" + temp + " bp=" + bp
                            + " -> " + matched.id);
                    return matched;
                }
            }
        }
        Log.i(TAG, "matchConnected model=" + modelName + " -> generic");
        return WearableProfile.generic();
    }

    /** 当前设备的 metric source；用于前端按 active device 过滤历史。 */
    public static String activeSource(Context context) {
        try {
            return sourceForProfile(current(context));
        } catch (Throwable ignored) {
            return "";
        }
    }

    public static String sourceForProfile(WearableProfile profile) {
        if (profile == null) return "";
        if ("veepoo_iz18".equalsIgnoreCase(profile.id)) return "iz18";
        if ("veepoo_c16".equalsIgnoreCase(profile.id)) return "c16";
        if ("yucheng_ring".equalsIgnoreCase(profile.id)) return "yucheng";
        if ("coolwear_k6".equalsIgnoreCase(profile.id)) return "coolwear";
        if ("yucheng".equalsIgnoreCase(profile.protocol)) return "yucheng";
        if ("coolwear".equalsIgnoreCase(profile.protocol)) return "coolwear";
        return "";
    }

    public static WearableProfile byId(String id) {        if (id == null || id.isEmpty()) return null;
        synchronized (WearableProfiles.class) {
            for (WearableProfile profile : PROFILES) {
                if (id.equals(profile.id)) return profile;
            }
        }
        return null;
    }

    public static WearableProfile current(Context context) {
        ensureLoaded(context);
        if (context == null) return WearableProfile.generic();
        RingDeviceStore store = new RingDeviceStore(context);
        String id = store.profileId();
        WearableProfile profile = byId(id);
        if (profile == null || profile.generic) {
            // 旧版本/后端 generic_wearable 可能把已绑定 YC 降级；本机快照里有 yucheng source 就恢复内置画像。
            String metrics = store.lastMetricsJson();
            if (metrics != null && metrics.contains("\"source\":\"yucheng\"")) {
                WearableProfile yc = byId("yucheng_ring");
                if (yc != null) return yc;
            }
            // K6 同样可能被后端 generic_wearable 降级；用 k6_connection 的 MAC 恢复。
            try {
                String k6Mac = context.getSharedPreferences("k6_connection", Context.MODE_PRIVATE)
                        .getString("mac", "");
                if (k6Mac != null && !k6Mac.isEmpty()
                        && k6Mac.equalsIgnoreCase(store.mac())) {
                    WearableProfile k6 = byId("coolwear_k6");
                    if (k6 != null) {
                        store.saveProfileId("coolwear_k6");
                        String name = store.displayName();
                        if (name == null || name.isEmpty()
                                || "智能穿戴设备".equals(name)
                                || "Smart wearable".equalsIgnoreCase(name)) {
                            store.saveDisplayName("CoolWear K6 手环");
                        }
                        return k6;
                    }
                }
            } catch (Throwable ignored) {
            }
            if (metrics != null && metrics.contains("\"source\":\"coolwear\"")) {
                WearableProfile k6 = byId("coolwear_k6");
                if (k6 != null) return k6;
            }
        }
        return profile == null ? WearableProfile.generic() : profile;
    }


    /**
     * 当前设备是否是玉成（YC）设备 —— 必须"明确是"，不能靠"不是手环就当成 YC"推断。
     *
     * <p>2026-12-12 事故：黄磊账号戴的是 IZ18 戒指，心电图页却提示
     * "玉成设备重连失败（code=1）"。根因是 EcgMeasureActivity 用
     * {@code !isBandDevice()} 反推 YC，于是 IZ18 也被当成玉成设备走 YC SDK 重连。
     *
     * <p>这里改为正向判定：profile.protocol=yucheng / profile.id 含 yucheng /
     * 设备名含 YC、玉成、Yucheng，任一成立才算 YC。
     */
    public static boolean isYuchengDevice(Context context) {
        if (context == null) return false;
        try {
            WearableProfile profile = current(context);
            if (profile != null && !profile.generic) {
                if ("yucheng".equalsIgnoreCase(profile.protocol)) return true;
                String id = profile.id == null ? ""
                        : profile.id.toLowerCase(java.util.Locale.ROOT);
                if (id.contains("yucheng")) return true;
                // profile 明确是其它型号（IZ18/C16/K6）时直接否定，避免设备名误判。
                String upperId = id.toUpperCase(java.util.Locale.ROOT);
                if (upperId.contains("IZ18") || upperId.contains("C16")
                        || upperId.contains("COOLWEAR") || upperId.contains("K6")) {
                    return false;
                }
            }
        } catch (Throwable ignored) {
        }
        String name = deviceNameForProfile(context);
        String upper = name.toUpperCase(java.util.Locale.ROOT);
        return upper.contains("YC") || name.contains("玉成") || upper.contains("YUCHENG");
    }

    /** 当前设备展示名（store 优先，回退连接态），供型号判定复用。 */
    private static String deviceNameForProfile(Context context) {
        String name = "";
        try {
            name = new RingDeviceStore(context).displayName();
        } catch (Throwable ignored) {
        }
        if (name == null || name.trim().isEmpty()) {
            try {
                name = RingConnectionState.deviceName();
            } catch (Throwable ignored) {
            }
        }
        return name == null ? "" : name;
    }

    /**
     * 当前设备是否手环型（C16/Smart band）。
     *
     * <p>用途：手环的产品能力不含血压/HRV/压力（这些来自同协议 origin 包的历史估算位），
     * UI 不应展示、读取侧也不应上报这些值；同时步数等累计指标按设备自身当日累计展示。</p>
     */
    public static boolean isBandDevice(Context context) {
        if (context == null) return false;
        try {
            WearableProfile profile = current(context);
            if (profile != null && !profile.generic) {
                if ("band".equalsIgnoreCase(profile.type)) return true;
                if (profile.id != null && profile.id.toLowerCase(java.util.Locale.ROOT).contains("c16")) {
                    return true;
                }
            }
        } catch (Throwable ignored) {
        }
        String name = "";
        try {
            name = new RingDeviceStore(context).displayName();
        } catch (Throwable ignored) {
        }
        if (name == null || name.trim().isEmpty()) {
            try {
                name = RingConnectionState.deviceName();
            } catch (Throwable ignored) {
            }
        }
        String upper = name == null ? "" : name.toUpperCase(java.util.Locale.ROOT);
        return upper.contains("C16") || upper.contains("SMART BAND") || upper.contains("SMARTBAND");
    }

    /** 当前设备是否支持某指标：优先用实连设备的能力位（固件差异 > 型号静态登记）；否则用 profile。 */
    public static boolean supports(Context context, String metric) {
        // IZ18 硬件支持 ECG，但旧版后端 profile / 本地缓存的 ecg=false 曾把入口整体隐藏。
        // 以 APK 内置 native-lib + 设备真实能力位为准，不能再用静态 profile 屏蔽。
        if (context != null && "ecg".equals(metric)) {
            WearableProfile ecgProfile = current(context);
            if (ecgProfile != null && "veepoo_iz18".equals(ecgProfile.id)) {
                // 入口不能因 native 库加载失败而消失；测量页会给出明确不可用原因。
                return true;
            }
        }
        // YC 不同固件能力位不同（实测 YC121 hrv=false、压力=false）；连接时已把能力位写入本地。
        if (context != null && ("hrv".equals(metric) || "stress".equals(metric))) {
            WearableProfile capProfile = current(context);
            if (capProfile != null && "yucheng".equalsIgnoreCase(capProfile.protocol)) {
                try {
                    String raw = new RingDeviceStore(context).capabilities();
                    if (raw != null && !raw.isEmpty()) {
                        org.json.JSONObject caps = new org.json.JSONObject(raw);
                        if (caps.has(metric)) return caps.optBoolean(metric, false);
                    }
                } catch (Throwable ignored) {
                }
            }
        }
        // 2026-11-30：手环（C16）以产品 profile 为准，**不要**用 origin/能力位推断——
        // 实测 C16 能力位会报 bp/HRV/stress=SUPPORT、体温=UNSUPPORT，与产品能力相反；
        // 若按能力位判断，自动血压监控会把手环"估算位"当真实血压上传（曾产生 70/40 假血压）。
        if (isBandDevice(context)) {
            WearableProfile bandProfile = current(context);
            if (!bandProfile.supports(metric)) return false;
            // 体温：C16 固件能力位不支持时不调用厂商接口（否则厂商英文 Toast + 无数据）。
            if ("temperature".equals(metric)) {
                return RingCapabilities.known && RingCapabilities.temperatureSupported;
            }
            return true;
        }
        // 2026-11-30：不同批次/固件的同型号设备能力可能不同（实测 C16 "Smart band" 报 bp=SUPPORT、temp=UNSUPPORT，
        // 与静态 profile 登记相反）。连接后能力位已就绪时，以设备真实能力为准，避免错误丢指标/上报不支持指标。
        if (RingCapabilities.known) {
            if ("blood_pressure".equals(metric)) return RingCapabilities.bpSupported;
            if ("temperature".equals(metric)) return RingCapabilities.temperatureSupported;
            if ("hrv".equals(metric) || "stress".equals(metric)) return RingCapabilities.hasFunction(metric);
            // MET 是 origin 数据包里的活动强度估算，非型号专属能力；有值即可（>0 由读取侧过滤）。
            if ("met".equals(metric)) return true;
        }
        WearableProfile profile = current(context);
        if (!profile.supports(metric)) return false;
        if (profile.generic) {
            if ("temperature".equals(metric)) return RingCapabilities.temperatureLikelySupported();
            if ("blood_pressure".equals(metric)) return RingCapabilities.bpLikelySupported();
            if ("hrv".equals(metric) || "stress".equals(metric)) {
                return RingCapabilities.hasFunction(metric);
            }
            return true;
        }
        return true;
    }

    /** 连接能力位就绪后调用：权威 profile 落盘 + 设备名持久化。 */
    public static void applyAuthoritative(Context context) {
        if (context == null) return;
        RingDeviceStore store = new RingDeviceStore(context);
        // 2026-11-30：优先按设备名/MAC 匹配型号（如「Smart band」→ C16）；能力位推断作为兜底。
        // 同协议多型号且固件能力位与静态登记不一致时，型号名比能力位更可靠，避免 C16 被误判成 IZ18。
        WearableProfile byName = matchScan(context, store.displayName(), store.mac());
        WearableProfile profile = byName != null && !byName.generic
                ? byName : matchConnected(context, "");
        String existingName = store.displayName();
        store.saveProfileId(profile.id);
        store.saveCapabilities(RingCapabilities.capabilitiesJson());
        // 已有名称（如后端返回的「C16 智能手环」）不被短标签覆盖；仅空/通用时补一个。
        if (!profile.generic && (existingName == null || existingName.isEmpty()
                || existingName.equals(WearableProfile.generic().shortLabel()))) {
            store.saveDisplayName(profile.shortLabel());
        }
        List<String> support = new ArrayList<>();
        for (String metric : new String[]{"heart_rate", "blood_pressure", "spo2", "hrv",
                "stress", "temperature", "sleep", "steps"}) {
            support.add(metric + "=" + (supports(context, metric) ? "yes" : "unsupported"));
        }
        Log.i("WearableProfiles", "authoritative profile=" + profile.id
                + " name=" + profile.displayName + " matrix=" + support);
    }

    public static JSONArray builtinProfilesJson() {
        try {
            return new JSONArray(BUILTIN_JSON);
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    /**
     * 当前设备的显示名（2026-12-13，REC-029）。
     *
     * <p>读取顺序：按 MAC 分槽的身份表 → 全局单值兜底。
     * 这样多设备切换时不会把上一台的名字显示到当前设备上。</p>
     */
    public static String currentDisplayName(android.content.Context context) {
        try {
            WearableProfile profile = current(context);
            String mac = "";
            try {
                mac = new RingDeviceStore(context).mac();
            } catch (Throwable ignored) {
            }
            if (mac != null && !mac.isEmpty()) {
                String fromIdentity = DeviceIdentity.name(context, mac);
                if (fromIdentity != null && !fromIdentity.isEmpty()) {
                    return fromIdentity;
                }
            }
            String name = new RingDeviceStore(context).displayName();
            if (name != null && !name.isEmpty()) return name;
            return profile == null ? "智能穿戴设备" : profile.displayName;
        } catch (Throwable e) {
            return "智能穿戴设备";
        }
    }

}
