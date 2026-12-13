package com.lingdong.kangyang.voice;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

import org.json.JSONObject;

/**
 * 通知点击统一路由：任何端口的通知都必须落到对应内容界面，而不是一律回首页。
 *
 * 约定：
 * - 能直接判定 Activity 的（指标详情、家庭预警、位置、报告、SOS、首检）直接打开；
 * - 只能落到主界面的（提醒、家庭关怀）带 {@link #EXTRA_TARGET} + tab，由 MainActivity 兜底；
 * - 未知类型回家庭关怀页，禁止只打开空白首页。
 */
public final class NotificationRouter {
    public static final String EXTRA_TARGET = "notify_target";
    public static final String EXTRA_ALERT_ID = "notify_alert_id";
    public static final String EXTRA_METRIC = "open_metric";
    public static final String TARGET_REMINDERS = "reminders";
    public static final String TARGET_HEALTH_STATUS = "healthStatus";
    public static final String TARGET_RECORDS = "records";
    public static final String TARGET_LOCATION = "location";
    public static final String TARGET_FAMILY_CARE = "familyCare";
    public static final String TARGET_SOS = "sos";
    public static final String TARGET_FIRST_CHECK = "firstCheck";
    public static final String TARGET_BACKGROUND = "background";
    public static final String TARGET_METRIC_PREFIX = "metric:";
    /** 设备密码设置（2026-12-11 P0）。 */
    public static final String TARGET_DEVICE_PWD = "devicePwd";
    /** 穿戴设备页。 */
    public static final String TARGET_DEVICE = "device";

    private static final String[] METRICS = new String[]{
            "heart_rate", "blood_pressure", "spo2", "hrv", "temperature",
            "stress", "sleep", "steps", "active_energy", "distance"
    };

    private NotificationRouter() {
    }

    /** 家庭预警 → 对应内容。 */
    public static Intent forAlert(Context context, JSONObject item) {
        String type = item == null ? "" : item.optString("alert_type", "").toLowerCase();
        String source = item == null ? "" : item.optString("source_id", "");
        String alertId = item == null ? "" : item.optString("id", "");

        Intent intent;
        if ("first_check".equals(type)) {
            intent = new Intent(context, FirstCheckActivity.class);
        } else if ("location".equals(type) || "geofence".equals(type)) {
            intent = new Intent(context, ElderLocationHomeActivity.class);
        } else if ("sos".equals(type)) {
            intent = new Intent(context, SosActivity.class);
        } else if ("report".equals(type)) {
            intent = new Intent(context, RecordsCenterActivity.class);
        } else if ("inactivity".equals(type) || "device_off".equals(type)
                || "check_in".equals(type) || "good_news".equals(type)) {
            intent = new Intent(context, FamilyCareActivity.class);
        } else if (metricOf(source) != null) {
            intent = new Intent(context, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, metricOf(source));
        } else if (type.contains("wearable") || type.contains("health") || type.contains("anomaly")) {
            intent = new Intent(context, HealthStatusActivity.class);
        } else {
            intent = new Intent(context, FamilyCareActivity.class);
        }
        intent.putExtra(EXTRA_ALERT_ID, alertId);
        return intent;
    }

    /** 通用 target（提醒/深链/未来推送共用）。 */
    public static Intent forTarget(Context context, String target) {
        String value = target == null ? "" : target.trim();
        if (value.startsWith(TARGET_METRIC_PREFIX)) {
            String metric = metricOf(value.substring(TARGET_METRIC_PREFIX.length()));
            if (metric != null) {
                return new Intent(context, MetricDetailActivity.class)
                        .putExtra(MetricDetailActivity.EXTRA_METRIC, metric);
            }
        }
        switch (value) {
            case TARGET_HEALTH_STATUS:
                return new Intent(context, HealthStatusActivity.class);
            case TARGET_RECORDS:
                return new Intent(context, RecordsCenterActivity.class);
            case TARGET_LOCATION:
                return new Intent(context, ElderLocationHomeActivity.class);
            case TARGET_FAMILY_CARE:
                return new Intent(context, FamilyCareActivity.class);
            case TARGET_SOS:
                return new Intent(context, SosActivity.class);
            case TARGET_FIRST_CHECK:
                return new Intent(context, FirstCheckActivity.class);
            case TARGET_BACKGROUND:
                return new Intent(context, BackgroundSettingsActivity.class);
            case TARGET_DEVICE_PWD:
                return new Intent(context, DevicePwdSetupActivity.class);
            case TARGET_DEVICE:
                return new Intent(context, YuchengRingActivity.class);
            case TARGET_REMINDERS:
                // 提醒清单落在主界面「我的康养」待办区（无独立列表页）
                return new Intent(context, MainActivity.class)
                        .putExtra("tab", 2)
                        .putExtra(EXTRA_TARGET, TARGET_REMINDERS);
            default:
                return new Intent(context, MainActivity.class)
                        .putExtra("tab", 2)
                        .putExtra(EXTRA_TARGET, value.isEmpty() ? TARGET_FAMILY_CARE : value);
        }
    }


    /** 便捷：按 target 直接生成 PendingIntent（全局通知直达）。 */
    public static PendingIntent pendingFor(Context context, String target, int requestCode) {
        return pending(context, forTarget(context, target), requestCode);
    }

    public static PendingIntent pending(Context context, Intent intent, int requestCode) {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        int flags = PendingIntent.FLAG_UPDATE_CURRENT;
        if (Build.VERSION.SDK_INT >= 23) flags |= PendingIntent.FLAG_IMMUTABLE;
        return PendingIntent.getActivity(context, requestCode, intent, flags);
    }

    private static String metricOf(String raw) {
        String value = raw == null ? "" : raw.trim().toLowerCase();
        for (String metric : METRICS) {
            if (metric.equals(value)) return metric;
        }
        return null;
    }
}
