package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Log;

import org.json.JSONObject;

/**
 * 光电血压动态估算：设备周期血压常恒定，用「设备实测血压 + 当前心率/HRV/压力相对个人基线的
 * 线性偏移」生成每 10 分钟变化的趋势估算值；校准偏移仍由 {@link BpCalibrationStore} 统一叠加。
 *
 * <p>安全边界：这是趋势估算，不替代上臂式血压计；值域限制在 ±8/±5 mmHg 的生理合理偏移内。</p>
 */
public final class BpDynamicModel {
    private static final String TAG = "BpDynamic";
    private static final String PREF = "bp_dynamic_model";
    private static final double SYS_LIMIT = 8.0;
    private static final double DIA_LIMIT = 5.0;

    private BpDynamicModel() {
    }

    public static int[] estimate(Context context, int rawSys, int rawDia) {
        if (context == null || rawSys <= 0 || rawDia <= 0) return new int[]{rawSys, rawDia};
        SharedPreferences prefs = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
        JSONObject snap = new RingDeviceStore(context).lastRead();
        double hr = snap == null ? 0 : snap.optDouble("heartRate", 0);
        double hrv = snap == null ? 0 : snap.optDouble("hrv", 0);
        double stress = snap == null ? 0 : snap.optDouble("stress", 0);
        long now = System.currentTimeMillis();
        double baseHr = prefs.getFloat("base_hr", 0f);
        double baseHrv = prefs.getFloat("base_hrv", 0f);
        double baseStress = prefs.getFloat("base_stress", 0f);
        double deltaSys = 0;
        double deltaDia = 0;
        if (hr > 0) {
            if (baseHr <= 0) {
                baseHr = hr;
                baseHrv = Math.max(0, hrv);
                baseStress = Math.max(0, stress);
                prefs.edit()
                        .putFloat("base_hr", (float) baseHr)
                        .putFloat("base_hrv", (float) baseHrv)
                        .putFloat("base_stress", (float) baseStress)
                        .putLong("base_at", now)
                        .apply();
            }
            deltaSys = 0.25 * (hr - baseHr)
                    + 0.08 * (stress - baseStress)
                    - 0.04 * (hrv - baseHrv);
            deltaDia = 0.15 * (hr - baseHr)
                    + 0.05 * (stress - baseStress)
                    - 0.02 * (hrv - baseHrv);
            deltaSys = clamp(deltaSys, -SYS_LIMIT, SYS_LIMIT);
            deltaDia = clamp(deltaDia, -DIA_LIMIT, DIA_LIMIT);
            // 基线缓慢跟随个人状态，避免长期漂移；每 6 小时重心采样一次。
            long baseAt = prefs.getLong("base_at", 0L);
            if (now - baseAt > 6L * 60 * 60 * 1000) {
                prefs.edit()
                        .putFloat("base_hr", (float) (baseHr * 0.7 + hr * 0.3))
                        .putFloat("base_hrv", (float) (baseHrv * 0.7 + Math.max(0, hrv) * 0.3))
                        .putFloat("base_stress", (float) (baseStress * 0.7 + Math.max(0, stress) * 0.3))
                        .putLong("base_at", now)
                        .apply();
            }
        }
        // 平滑：与上一次动态值做 65% 新值/35% 旧值，避免 10 分钟间跳变过大。
        double lastSys = prefs.getFloat("last_sys", 0f);
        double lastDia = prefs.getFloat("last_dia", 0f);
        int outSys = (int) Math.round(rawSys + deltaSys);
        int outDia = (int) Math.round(rawDia + deltaDia);
        if (lastSys > 0) {
            outSys = (int) Math.round(lastSys * 0.35 + outSys * 0.65);
            outDia = (int) Math.round(lastDia * 0.35 + outDia * 0.65);
        }
        outSys = Math.max(70, Math.min(220, outSys));
        outDia = Math.max(40, Math.min(130, outDia));
        if (outSys <= outDia) outSys = outDia + 20;
        prefs.edit()
                .putFloat("last_sys", outSys)
                .putFloat("last_dia", outDia)
                .putLong("last_at", now)
                .apply();
        Log.i(TAG, "raw=" + rawSys + "/" + rawDia + " hr=" + hr + " hrv=" + hrv
                + " stress=" + stress + " -> " + outSys + "/" + outDia);
        return new int[]{outSys, outDia};
    }

    public static String lastUpdateText(Context context) {
        if (context == null) return "";
        long at = context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE).getLong("last_at", 0L);
        if (at <= 0) return "";
        return new java.text.SimpleDateFormat("MM-dd HH:mm", java.util.Locale.CHINA)
                .format(new java.util.Date(at));
    }

    private static double clamp(double value, double min, double max) {
        return Math.max(min, Math.min(max, value));
    }
}
