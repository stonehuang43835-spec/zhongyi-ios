package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * 智能穿戴设备血压个人校准：用上臂式血压计做 2–3 次对照，计算个人偏移（参考值 - 智能穿戴设备估算值）。
 * 只影响 App 展示与趋势解读，不改写后端原始记录。
 */
public final class BpCalibrationStore {
    private static final String PREF = "bp_calibration";
    private static final String KEY_DATA = "data";

    private final Context context;
    private final SharedPreferences prefs;

    public BpCalibrationStore(Context context) {
        this.context = context.getApplicationContext();
        prefs = this.context.getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    /**
     * 把本地校准上传到服务端（2026-12-12 用户强制规则，P0）。
     *
     * <p>校准原先只存在手机 SharedPreferences：App 内显示是校准值，但 ESP（小智官方
     * MCP / 语音网关）、Web、综合评估等端口只拿到后端原始穿戴值，于是同一句
     * “我的血压是多少”在不同端口答案不一致。服务端 `member_bp_calibrations`
     * 是唯一事实来源，这里在每次保存/清除以及 App 回前台时同步一次。
     */
    public void syncToServer() {
        String memberId = new RingDeviceStore(context).memberId();
        if (memberId == null || memberId.isEmpty()) {
            memberId = new SessionStore(context).memberId();
        }
        if (memberId == null || memberId.isEmpty()) return;
        JSONObject payload = new JSONObject();
        try {
            payload.put("sys_offset", sysOffset());
            payload.put("dia_offset", diaOffset());
            payload.put("samples", sampleCount());
            JSONObject data = data();
            if (data != null) {
                if (data.has("refSys")) payload.put("ref_sys", data.optDouble("refSys"));
                if (data.has("refDia")) payload.put("ref_dia", data.optDouble("refDia"));
            }
        } catch (Exception ignored) {
            return;
        }
        try {
            new ApiClient(context).put(
                    "/api/v1/records/members/" + memberId + "/bp-calibration",
                    payload, null);
        } catch (Throwable ignored) {
            // 同步失败不影响本地展示；下次回前台会再试一次。
        }
    }

    public boolean hasCalibration() {
        return data() != null;
    }

    public JSONObject data() {
        String raw = prefs.getString(KEY_DATA, "");
        if (raw == null || raw.isEmpty()) return null;
        try {
            return new JSONObject(raw);
        } catch (Exception e) {
            return null;
        }
    }

    /** 把 "117/84" 这类血压文本应用个人偏移；未校准时原样返回。 */
    public String applyToText(String valueText) {
        if (valueText == null || valueText.isEmpty() || !hasCalibration()) return valueText;
        String[] parts = valueText.split("/");
        if (parts.length != 2) return valueText;
        try {
            int sys = Integer.parseInt(parts[0].trim());
            int dia = Integer.parseInt(parts[1].trim());
            return calibratedSys(sys) + "/" + calibratedDia(dia);
        } catch (NumberFormatException e) {
            return valueText;
        }
    }

    public synchronized void save(int sysOffset, int diaOffset, int refSys, int refDia,
                                  int ringSys, int ringDia, int sampleCount) {
        JSONObject json = new JSONObject();
        try {
            json.put("sysOffset", sysOffset);
            json.put("diaOffset", diaOffset);
            json.put("refSys", refSys);
            json.put("refDia", refDia);
            json.put("ringSys", ringSys);
            json.put("ringDia", ringDia);
            json.put("samples", sampleCount);
            json.put("at", System.currentTimeMillis());
            org.json.JSONArray history = history();
            org.json.JSONObject pair = new org.json.JSONObject();
            pair.put("refSys", refSys);
            pair.put("refDia", refDia);
            pair.put("ringSys", ringSys);
            pair.put("ringDia", ringDia);
            pair.put("at", System.currentTimeMillis());
            history.put(pair);
            while (history.length() > 20) history.remove(0);
            json.put("history", history);
        } catch (Exception ignored) {
        }
        prefs.edit().putString(KEY_DATA, json.toString()).apply();
        // 校准是全局规则的一部分：保存后立刻同步到服务端，ESP/Web 才会用同一套偏移。
        syncToServer();
    }

    public synchronized void clear() {
        prefs.edit().remove(KEY_DATA).apply();
        // 清除后同步 0/0，让服务端也不再套用旧偏移。
        syncToServer();
    }

    public int sysOffset() {
        JSONObject json = data();
        return json == null ? 0 : json.optInt("sysOffset", 0);
    }

    public int diaOffset() {
        JSONObject json = data();
        return json == null ? 0 : json.optInt("diaOffset", 0);
    }

    public int sampleCount() {
        JSONObject json = data();
        return json == null ? 0 : json.optInt("samples", 0);
    }

    public long calibratedAt() {
        JSONObject json = data();
        return json == null ? 0 : json.optLong("at", 0);
    }

    /** 校准置信度：无校准=低，1–2 次=中，≥3 次且 30 天内=较高，过期=中。 */
    public String confidenceLabel() {
        JSONObject json = data();
        if (json == null) return "低（未校准）";
        int samples = json.optInt("samples", 0);
        long at = json.optLong("at", 0);
        boolean stale = at > 0 && System.currentTimeMillis() - at > 30L * 24 * 3600 * 1000;
        if (stale) return "中（校准已超过 30 天，建议复校）";
        if (samples >= 3) return "较高";
        return "中";
    }

    public String calibratedDate() {
        long at = calibratedAt();
        if (at <= 0) return "";
        return new SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.CHINA).format(new Date(at));
    }

    private org.json.JSONArray history() {
        JSONObject json = data();
        if (json == null) return new org.json.JSONArray();
        org.json.JSONArray history = json.optJSONArray("history");
        return history == null ? new org.json.JSONArray() : history;
    }

    /** 最近一次对照：血压计 136/99 vs 智能穿戴设备 117/84（+19/+15）。 */
    public String lastPairText() {
        org.json.JSONArray history = history();
        if (history.length() == 0) return "";
        org.json.JSONObject pair = history.optJSONObject(history.length() - 1);
        if (pair == null) return "";
        int refSys = pair.optInt("refSys", 0);
        int refDia = pair.optInt("refDia", 0);
        int ringSys = pair.optInt("ringSys", 0);
        int ringDia = pair.optInt("ringDia", 0);
        return String.format(Locale.CHINA, "最近对照：血压计 %d/%d vs 智能穿戴设备 %d/%d（%+d/%+d）",
                refSys, refDia, ringSys, ringDia, sysOffset(), diaOffset());
    }

    /** 多次对照的平均偏差，用于提示校准稳定性。 */
    public String averageDeviationText() {
        org.json.JSONArray history = history();
        if (history.length() < 2) return "";
        double sumSys = 0, sumDia = 0;
        for (int i = 0; i < history.length(); i++) {
            org.json.JSONObject pair = history.optJSONObject(i);
            if (pair == null) continue;
            sumSys += pair.optInt("refSys", 0) - pair.optInt("ringSys", 0);
            sumDia += pair.optInt("refDia", 0) - pair.optInt("ringDia", 0);
        }
        return String.format(Locale.CHINA, "平均偏差 %+.0f/%+.0f mmHg（%d 次对照）",
                sumSys / history.length(), sumDia / history.length(), history.length());
    }

    public int calibratedSys(int ringSys) {
        return ringSys <= 0 ? ringSys : Math.max(60, Math.min(260, ringSys + sysOffset()));
    }

    public int calibratedDia(int ringDia) {
        return ringDia <= 0 ? ringDia : Math.max(30, Math.min(160, ringDia + diaOffset()));
    }
}
