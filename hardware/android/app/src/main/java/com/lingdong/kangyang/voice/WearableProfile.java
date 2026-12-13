package com.lingdong.kangyang.voice;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * 智能穿戴设备档案（task-74，与 docs/wearable-device-registry.md 对齐）。
 *
 * <p>同一份 profile 驱动三端识别 / 连接 / 能力判断 / 数据读取与上报；
 * 新增设备只需补 profile，不需要为每个型号写 if/else。</p>
 */
public final class WearableProfile {
    public final String id;
    public final String displayName;
    public final String type;
    public final String protocol;
    /** 统一驱动类名；新 SDK 在 profile 里声明后由 Registry 反射实例化。 */
    public final String driverClass;
    public final JSONObject capabilities;
    public final List<String> namePatterns = new ArrayList<>();
    public final List<String> sdkModelNames = new ArrayList<>();
    public final List<String> macKnown = new ArrayList<>();
    public final List<String> manufacturerIds = new ArrayList<>();
    public final boolean generic;

    private WearableProfile(JSONObject json, boolean generic) {
        this.generic = generic;
        id = json.optString("id", generic ? "generic_veepoo" : "");
        displayName = json.optString("display_name", "智能穿戴设备");
        type = json.optString("type", "wearable");
        protocol = json.optString("protocol", "veepoo");
        driverClass = json.optString("driver_class", "");
        capabilities = json.optJSONObject("capabilities") == null
                ? new JSONObject() : json.optJSONObject("capabilities");
        JSONObject match = json.optJSONObject("match");
        if (match != null) {
            addAll(namePatterns, match.optJSONArray("name_patterns"));
            addAll(sdkModelNames, match.optJSONArray("sdk_model_names"));
            addAll(macKnown, match.optJSONArray("mac_known"));
            addAll(manufacturerIds, match.optJSONArray("manufacturer_ids"));
        }
    }

    public static WearableProfile parse(JSONObject json) {
        return new WearableProfile(json == null ? new JSONObject() : json, false);
    }

    public static WearableProfile generic() {
        JSONObject json = new JSONObject();
        try {
            json.put("id", "generic_veepoo");
            json.put("display_name", "智能穿戴设备");
            json.put("type", "wearable");
            json.put("protocol", "veepoo");
        } catch (Exception ignored) {
        }
        return new WearableProfile(json, true);
    }

    private static void addAll(List<String> target, JSONArray array) {
        if (array == null) return;
        for (int i = 0; i < array.length(); i++) {
            String value = array.optString(i, "");
            if (!value.trim().isEmpty()) target.add(value.trim());
        }
    }

    /** 能力位：true / "optical_estimate" 视为支持；false/缺失视为不支持（generic 交给设备能力位判定）。 */
    /**
     * 这台设备是否支持「设备密码」（2026-12-13，REC-021）。
     *
     * <p>Veepoo（IZ18/C16）支持 confirmDevicePwd/modifyDevicePwd；
     * CoolWear K6、玉成 YC 的 SDK **没有任何密码/认证接口**，物理上无密码。
     * 统一绑定流程据此决定第一步校验是否直接放行（等价"密码是 0000"）。</p>
     */
    public boolean requiresPassword() {
        return supports("device_password");
    }

    public boolean supports(String metric) {
        if (metric == null || metric.isEmpty()) return false;
        if (generic) return true;
        if (!capabilities.has(metric)) return false;
        Object value = capabilities.opt(metric);
        if (value instanceof Boolean) return (Boolean) value;
        String text = String.valueOf(value);
        return !("false".equalsIgnoreCase(text) || text.isEmpty());
    }

    /** 扫描预匹配：名称/型号/MAC 任一命中。 */
    public boolean matchesScan(String name, String mac) {
        if (matchesMac(mac)) return true;
        String lowerName = name == null ? "" : name.toLowerCase(java.util.Locale.ROOT);
        for (String pattern : namePatterns) {
            if (lowerName.contains(pattern.toLowerCase(java.util.Locale.ROOT))) return true;
        }
        for (String model : sdkModelNames) {
            if (lowerName.contains(model.toLowerCase(java.util.Locale.ROOT))) return true;
        }
        return false;
    }

    /** 连接后权威匹配：SDK modelName/feature 行为准。 */
    public boolean matchesConnected(String modelName) {
        if (modelName == null || modelName.trim().isEmpty()) return false;
        String lower = modelName.toLowerCase(java.util.Locale.ROOT);
        for (String model : sdkModelNames) {
            if (lower.contains(model.toLowerCase(java.util.Locale.ROOT))) return true;
        }
        for (String pattern : namePatterns) {
            if (lower.contains(pattern.toLowerCase(java.util.Locale.ROOT))) return true;
        }
        return false;
    }

    public boolean matchesMac(String mac) {
        if (mac == null) return false;
        for (String known : macKnown) {
            if (known.equalsIgnoreCase(mac.trim())) return true;
        }
        return false;
    }

    /** 用于 UI 的短名称：优先型号（如 C16/IZ18），否则通用文案。 */
    public String shortLabel() {
        if (generic || id.isEmpty()) return "智能穿戴设备";
        for (String model : sdkModelNames) {
            if (!model.isEmpty()) return model;
        }
        String name = displayName;
        int space = name.indexOf(' ');
        return space > 0 ? name.substring(0, space) : name;
    }

    public JSONObject toJson() {
        JSONObject json = new JSONObject();
        try {
            json.put("id", id);
            json.put("display_name", displayName);
            json.put("type", type);
            json.put("protocol", protocol);
            json.put("driver_class", driverClass);
            json.put("capabilities", capabilities);
        } catch (Exception ignored) {
        }
        return json;
    }
}
