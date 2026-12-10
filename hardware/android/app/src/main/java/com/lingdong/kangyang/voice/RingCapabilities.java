package com.lingdong.kangyang.voice;

import android.util.Log;

import java.lang.reflect.Method;
import java.util.LinkedHashMap;
import java.util.Map;

import com.veepoo.protocol.model.datas.FunctionDeviceSupportData;

/**
 * 智能穿戴设备设备能力缓存：密码校验时厂商回调的 FunctionDeviceSupportData 里带各项功能是否支持。
 *
 * <p>用于在按钮上提前提示"该智能穿戴设备不支持体温测量"，而不是点下去后静默等超时。
 * IZ18 实测：origin 包体温恒 0、体温历史读取无回调，需要用这里的支持位判断。</p>
 */
public final class RingCapabilities {
    private static final String TAG = "RingCaps";

    public static volatile boolean known;
    public static volatile boolean temperatureSupported;
    public static volatile boolean bpSupported;
    /** 实时点测能力（C16 等手环用于准确读数）：心率/血氧/压力(MET)/HRV APP 点测。 */
    public static volatile boolean heartDetectSupported;
    public static volatile boolean spo2DetectSupported;
    public static volatile boolean metDetectSupported;
    public static volatile boolean hrvAppDetectSupported;
    public static volatile String dump = "";
    /** 厂商 SDK 能力位：methodName -> 是否支持（支持反射到的全部 getter）。 */
    public static final Map<String, Boolean> capabilities = new LinkedHashMap<>();

    private RingCapabilities() {
    }

    public static void update(FunctionDeviceSupportData data) {
        if (data == null) return;
        try {
            boolean temp = data.getTemperatureFunction() != null
                    && data.getTemperatureFunction().isHaveFunction();
            boolean bp = data.getBp() != null && data.getBp().isHaveFunction();
            boolean heartDetect = data.getHeartDetect() != null && data.getHeartDetect().isHaveFunction();
            boolean spo2Detect = data.getSpo2H() != null && data.getSpo2H().isHaveFunction();
            boolean metDetect = data.getMet() != null && data.getMet().isHaveFunction();
            boolean hrvAppDetect = data.getHrvAppDetectFunction() != null
                    && data.getHrvAppDetectFunction().isHaveFunction();
            String text = "tempFn=" + data.getTemperatureFunction()
                    + " tempType=" + data.getTemptureType()
                    + " bp=" + data.getBp()
                    + " heartDetect=" + data.getHeartDetect()
                    + " spo2Detect=" + data.getSpo2H()
                    + " metDetect=" + data.getMet()
                    + " hrvAppDetect=" + data.getHrvAppDetectFunction()
                    + " originProtocol=" + data.getOriginProtcolVersion()
                    + " watchDay=" + data.getWathcDay()
                    + " spo2h=" + data.getSpo2H()
                    + " hrvFn=" + data.getHrvFunction()
                    + " tempFunction.getTemperatureFunction()=" + data.getTemperatureFunction();
            temperatureSupported = temp;
            bpSupported = bp;
            heartDetectSupported = heartDetect;
            spo2DetectSupported = spo2Detect;
            metDetectSupported = metDetect;
            hrvAppDetectSupported = hrvAppDetect;
            dump = text;
            captureAll(data);
            known = true;
            Log.i(TAG, text);
        } catch (Throwable e) {
            Log.e(TAG, "update capability failed", e);
        }
    }

    /** 反射枚举 FunctionDeviceSupportData 的所有能力 getter，避免为每款设备写死栏目。 */
    private static void captureAll(FunctionDeviceSupportData data) {
        Map<String, Boolean> result = new LinkedHashMap<>();
        try {
            for (Method method : data.getClass().getMethods()) {
                if (method.getParameterCount() != 0) continue;
                String name = method.getName();
                if (!(name.startsWith("get") || name.startsWith("is"))) continue;
                if ("getClass".equals(name) || "getSupportFunction".equals(name)) continue;
                Class<?> type = method.getReturnType();
                if (type == boolean.class) {
                    try {
                        result.put(name, (Boolean) method.invoke(data));
                    } catch (Throwable ignored) {
                    }
                    continue;
                }
                if (type.isEnum() || type.getName().startsWith("com.veepoo.protocol.model.enums")) {
                    try {
                        Object value = method.invoke(data);
                        if (value == null) continue;
                        boolean supported = false;
                        try {
                            Object flag = value.getClass().getMethod("isHaveFunction").invoke(value);
                            supported = flag instanceof Boolean && (Boolean) flag;
                        } catch (Throwable noFlag) {
                            supported = value.toString().toUpperCase().contains("SUPPORT")
                                    && !value.toString().toUpperCase().contains("UNSUPPORT");
                        }
                        result.put(name, supported);
                    } catch (Throwable ignored) {
                    }
                }
            }
        } catch (Throwable e) {
            Log.e(TAG, "captureAll failed", e);
        }
        capabilities.clear();
        capabilities.putAll(result);
    }

    /** 厂商 ECG 依赖 native-lib.so；优先按库名加载，失败时回退到 APK 解压目录并记录原因。 */
    public static boolean ecgNativeAvailable(android.content.Context context) {
        try {
            System.loadLibrary("native-lib");
            Log.i(TAG, "native-lib loaded via loadLibrary");
            return true;
        } catch (Throwable e) {
            Log.e(TAG, "loadLibrary(native-lib) failed: " + e);
        }
        try {
            if (context != null) {
                java.io.File file = new java.io.File(
                        context.getApplicationInfo().nativeLibraryDir, "libnative-lib.so");
                Log.i(TAG, "try native-lib path=" + file.getAbsolutePath() + " exists=" + file.exists());
                if (file.exists()) {
                    System.load(file.getAbsolutePath());
                    Log.i(TAG, "native-lib loaded via absolute path");
                    return true;
                }
            }
        } catch (Throwable e) {
            Log.e(TAG, "load native-lib path failed: " + e);
        }
        return false;
    }

    /** 能力位查询：能力未知（未连接）时按 true 返回，由调用方在真实操作时兜底提示。 */
    public static boolean hasFunction(String keyword) {
        if (capabilities.isEmpty()) return true;
        String key = keyword == null ? "" : keyword.toLowerCase();
        boolean matched = false;
        for (java.util.Map.Entry<String, Boolean> entry : capabilities.entrySet()) {
            if (entry.getKey().toLowerCase().contains(key)) {
                matched = true;
                if (entry.getValue()) return true;
            }
        }
        return !matched;
    }

    /** 序列化成 JSON，供设备能力页展示/持久化（不依赖页面写死功能列表）。 */
    public static String capabilitiesJson() {
        org.json.JSONObject json = new org.json.JSONObject();
        try {
            org.json.JSONObject map = new org.json.JSONObject();
            for (Map.Entry<String, Boolean> entry : capabilities.entrySet()) {
                map.put(entry.getKey(), entry.getValue());
            }
            json.put("known", known);
            json.put("items", map);
        } catch (Exception ignored) {
        }
        return json.toString();
    }

    /** 体温是否支持；未读到能力信息时按"未知"处理（返回 true，让用户尝试一次）。 */
    public static boolean temperatureLikelySupported() {
        return !known || temperatureSupported;
    }

    public static boolean bpLikelySupported() {
        return !known || bpSupported;
    }
}
