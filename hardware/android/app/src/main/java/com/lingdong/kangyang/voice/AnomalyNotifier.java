package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.Intent;
import android.app.AlarmManager;
import android.app.PendingIntent;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.SharedPreferences;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;

import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/** 异常检测 + 手机通知（用户未主动查看时提醒，点击进入对应指标页）。 */
@android.annotation.SuppressLint("MissingPermission")
public final class AnomalyNotifier {
    private static final String CHANNEL = "health_anomaly";
    private static final String PREF = "anomaly_notify";
    private static final long MIN_INTERVAL_MS = 6L * 3600 * 1000;
    private static final int MAX_REPEATS = 4;
    private static final long REPEAT_MS = 2L * 60 * 1000;

    private AnomalyNotifier() {
    }

    public static final class Anomaly {
        final String metric;
        final String label;
        final String valueText;
        final String level;
        final String message;

        Anomaly(String metric, String label, String valueText, String level, String message) {
            this.metric = metric;
            this.label = label;
            this.valueText = valueText;
            this.level = level;
            this.message = message;
        }
    }

    public static void ensureChannel(Context context) {
        try {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL, "健康异常提醒",
                    NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription("检测到血压/心率/血氧等异常时提醒，点击可进入对应指标页面");
            channel.enableVibration(true);
            channel.setVibrationPattern(new long[]{0, 250, 150, 250});
            manager.createNotificationChannel(channel);
        } catch (Throwable ignored) {
        }
    }

    /** 从后端 summary 评估异常（智能穿戴设备同步后调用）。 */
    public static void checkFromBackend(Context context, String mac) {
        String memberId = new RingDeviceStore(context).memberId();
        if (memberId == null || memberId.isEmpty()) {
            memberId = new SessionStore(context).memberId();
        }
        if (memberId == null || memberId.isEmpty()) return;
        final String finalMember = memberId;
        // 2026-12-12：这里原来写成 /api/v1/records/members/.../wearables/summary，
        // 该路由不存在（后端返回 404），导致每次穿戴同步后的异常提醒从未触发过。
        // 正确路径与首页/档案页一致：/api/v1/members/{id}/wearables/summary。
        new ApiClient(context).get("/api/v1/members/" + memberId + "/wearables/summary?days=1",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        List<Anomaly> anomalies = fromSummary(data);
                        notifyAnomalies(context, anomalies, "智能穿戴设备数据");
                    }

                    @Override public void onError(String message) {
                    }
                });
    }

    public static void checkBp(Context context, int high, int low) {
        List<Anomaly> anomalies = new ArrayList<>();
        if (high >= 140 || low >= 90) {
            String level = high >= 160 || low >= 100 ? "明显偏高" : "偏高";
            anomalies.add(new Anomaly("blood_pressure", "血压", high + "/" + low + " mmHg", level,
                    "血压" + level + "，建议安静休息后复测；持续偏高请就医。"));
        } else if (high < 90 || low < 60) {
            anomalies.add(new Anomaly("blood_pressure", "血压", high + "/" + low + " mmHg", "偏低",
                    "血压偏低，若伴头晕/乏力请坐下休息并复测。"));
        }
        notifyAnomalies(context, anomalies, "血压实测");
    }

    public static void checkTemperature(Context context, float value) {
        List<Anomaly> anomalies = new ArrayList<>();
        if (value >= 37.3f) {
            String level = value >= 38.5f ? "发热" : "低热";
            anomalies.add(new Anomaly("temperature", "体温", String.format(java.util.Locale.CHINA, "%.1f ℃", value),
                    level, "体温" + level + "，注意补水休息；持续或加重请就医。"));
        } else if (value < 36.0f) {
            anomalies.add(new Anomaly("temperature", "体温", String.format(java.util.Locale.CHINA, "%.1f ℃", value),
                    "偏低", "体温偏低，注意保暖；若持续偏低伴不适请就医。"));
        }
        notifyAnomalies(context, anomalies, "体温实测");
    }

    public static void checkEcg(Context context, int hr, int hrv, int qt, int[] codes) {
        List<Anomaly> anomalies = new ArrayList<>();
        if (hr > 0 && (hr < 50 || hr > 110)) {
            anomalies.add(new Anomaly("heart_rate", "心率",
                    hr + " bpm", hr < 50 ? "偏慢" : "偏快",
                    "本次节律记录心率" + (hr < 50 ? "偏慢" : "偏快") + "，建议静息复测；伴不适请就医。"));
        }
        if (qt > 440) {
            anomalies.add(new Anomaly("heart_rate", "心电图", "QT " + qt + " ms", "偏长",
                    "本次记录 QT 偏长，建议携带记录咨询医生。"));
        }
        boolean hasCode = false;
        if (codes != null) for (int code : codes) if (code != 0) hasCode = true;
        if (hasCode) {
            anomalies.add(new Anomaly("heart_rate", "心电图", "设备分类提示", "需关注",
                    "设备对本次节律给出了分类提示，建议携带记录咨询医生。"));
        }
        notifyAnomalies(context, anomalies, "心电测量");
    }

    /** 详情页/卡片展示值是否异常（用于爱马仕橙加粗显示）。 */
    public static boolean isAbnormalDisplay(String metric, String text) {
        if (metric == null || text == null) return false;
        try {
            if ("blood_pressure".equals(metric)) {
                String[] parts = text.replace("mmHg", "").trim().split("/");
                if (parts.length != 2) return false;
                int high = Integer.parseInt(parts[0].trim());
                int low = Integer.parseInt(parts[1].trim());
                return high >= 140 || low >= 90 || high < 90 || low < 60;
            }
            double v = Double.parseDouble(text.replaceAll("[^0-9.]", ""));
            if ("heart_rate".equals(metric)) return v < 50 || v > 110;
            if ("spo2".equals(metric)) return v <= 93;
            if ("temperature".equals(metric)) return v >= 37.3 || v < 36.0;
            if ("stress".equals(metric)) return v >= 80;
            if ("sleep".equals(metric)) return v < 5;
            if ("hrv".equals(metric)) return v < 15;
        } catch (Exception ignored) {
        }
        return false;
    }

    public static List<Anomaly> fromSummary(JSONObject data) {
        List<Anomaly> out = new ArrayList<>();
        if (data == null) return out;
        JSONObject types = data.optJSONObject("types");
        if (types != null) {
            double hr = firstValue(types, "heart_rate");
            if (hr > 0 && (hr < 50 || hr > 110)) {
                out.add(new Anomaly("heart_rate", "心率", String.format(java.util.Locale.CHINA, "%.0f bpm", hr),
                        hr < 50 ? "偏慢" : "偏快", "最近记录心率" + (hr < 50 ? "偏慢" : "偏快") + "，建议复测观察。"));
            }
            double spo2 = firstValue(types, "spo2");
            if (spo2 > 0 && spo2 <= 93) {
                out.add(new Anomaly("spo2", "血氧", String.format(java.util.Locale.CHINA, "%.0f%%", spo2),
                        spo2 <= 90 ? "明显偏低" : "偏低", "最近血氧偏低，请确认佩戴贴合后复测。"));
            }
            double stress = firstValue(types, "stress");
            if (stress >= 80) {
                out.add(new Anomaly("stress", "压力", String.format(java.util.Locale.CHINA, "%.0f", stress),
                        "偏高", "近期压力偏高，注意休息与放松。"));
            }
            double sleep = firstValue(types, "sleep");
            if (sleep > 0 && sleep < 5) {
                out.add(new Anomaly("sleep", "睡眠", String.format(java.util.Locale.CHINA, "%.1f h", sleep),
                        "偏少", "最近睡眠时长偏少，建议调整作息。"));
            }
        }
        JSONObject bp = data.optJSONObject("blood_pressure_latest");
        if (bp != null) {
            int high = bp.optInt("systolic", bp.optInt("value", 0));
            int low = bp.optInt("diastolic", 0);
            if (high >= 140 || low >= 90) {
                out.add(new Anomaly("blood_pressure", "血压", high + "/" + low + " mmHg",
                        high >= 160 || low >= 100 ? "明显偏高" : "偏高", "最近血压偏高，建议静息复测并记录趋势。"));
            }
        }
        return out;
    }

    private static double firstValue(JSONObject types, String type) {
        JSONObject item = types.optJSONObject(type);
        if (item == null) return 0;
        double v = item.optDouble("value", 0);
        if (v == 0) v = item.optDouble("latest", 0);
        if (v == 0) v = item.optDouble("avg", 0);
        return v;
    }

    private static void notifyAnomalies(Context context, List<Anomaly> anomalies, String source) {
        if (anomalies == null || anomalies.isEmpty()) return;
        ensureChannel(context);
        Anomaly top = anomalies.get(0);
        if (AppForeground.isForeground()) return; // 用户正在看 App 时不打扰
        SharedPreferences prefs = context.getSharedPreferences(PREF, Context.MODE_PRIVATE);
        String key = "last_" + top.metric;
        String lastValue = prefs.getString(key + "_value", "");
        long lastAt = prefs.getLong(key + "_at", 0);
        long now = System.currentTimeMillis();
        if (top.valueText.equals(lastValue) && now - lastAt < MIN_INTERVAL_MS) return;
        prefs.edit().putString(key + "_value", top.valueText).putLong(key + "_at", now).apply();
        try {
            String memberId = new SessionStore(context).memberId();
            String memberName = new SessionStore(context).displayName();
            FamilyAlertNotifier.publish(context, memberId, "wearable",
                    "high".equals(top.level) ? "high" : "medium",
                    "家人" + memberName + "出现" + top.label + top.level,
                    top.valueText + " · " + top.message,
                    "wearable:" + top.metric + ":" + top.valueText);
        } catch (Throwable ignored) {
        }

        try {
            context.getSharedPreferences(PREF, Context.MODE_PRIVATE).edit()
                    .putString("active_metric", top.metric)
                    .putString("active_value", top.valueText)
                    .apply();
            sendStrong(context, top, 0);
        } catch (Throwable ignored) {
        }
    }

    /** 发送强提醒（全屏 Intent + 响铃振动 + 查看/知道了操作），并在未确认时每 2 分钟重复。 */
    private static void sendStrong(Context context, Anomaly a, int repeat) {
        try {
            int request = 8000 + Math.abs(a.metric.hashCode()) % 1000;
            int notificationId = request;

            Intent alert = new Intent(context, AnomalyAlertActivity.class);
            alert.putExtra("metric", a.metric);
            alert.putExtra("label", a.label);
            alert.putExtra("value", a.valueText);
            alert.putExtra("message", a.message);
            alert.putExtra("level", a.level);
            alert.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            PendingIntent fullScreen = PendingIntent.getActivity(context, request, alert,
                    PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);

            Intent dismiss = new Intent(context, AnomalyDismissReceiver.class);
            dismiss.putExtra("metric", a.metric);
            PendingIntent dismissPi = PendingIntent.getBroadcast(context, request + 500, dismiss,
                    PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);

            String title = NotificationText.clean("健康异常提醒：" + a.label + " " + a.level,
                    "健康异常提醒");
            String content = NotificationText.clean(a.valueText + " · " + a.message, "点开查看健康异常详情");
            NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(R.drawable.ic_bell)
                    .setContentTitle(title)
                    .setContentText(content)
                    .setStyle(new NotificationCompat.BigTextStyle().bigText(content))
                    .setPriority(NotificationCompat.PRIORITY_MAX)
                    .setCategory(NotificationCompat.CATEGORY_ALARM)
                    .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                    .setFullScreenIntent(fullScreen, true)
                    .setAutoCancel(false)
                    .setDefaults(NotificationCompat.DEFAULT_ALL)
                    .setVibrate(new long[]{0, 400, 200, 400})
                    .setContentIntent(fullScreen)
                    .addAction(0, "知道了", dismissPi);
            NotificationManagerCompat.from(context).notify(notificationId, builder.build());

            if (repeat < MAX_REPEATS) {
                Intent again = new Intent(context, AnomalyRepeatReceiver.class);
                again.putExtra("metric", a.metric);
                again.putExtra("label", a.label);
                again.putExtra("value", a.valueText);
                again.putExtra("message", a.message);
                again.putExtra("repeat", repeat + 1);
                PendingIntent repeatPi = PendingIntent.getBroadcast(context, request + 100 + repeat, again,
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
                AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
                if (am != null) {
                    am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP,
                            android.os.SystemClock.elapsedRealtime() + REPEAT_MS, repeatPi);
                }
            }
        } catch (Throwable ignored) {
        }
    }

    /** 重复提醒：用户未点「知道了」就继续响铃/亮屏。 */
    public static void repeatStrong(Context context, String metric, String label, String value,
                                    String message, int repeat) {
        SharedPreferences prefs = context.getSharedPreferences(PREF, Context.MODE_PRIVATE);
        String active = prefs.getString("active_metric", "");
        if (active == null || !active.equals(metric)) return;
        Anomaly a = new Anomaly(metric, label, value, "", message);
        sendStrong(context, a, repeat);
    }

    /** 用户确认后取消通知与后续重复。 */
    public static void dismissActive(Context context, String metric) {
        try {
            int request = 8000 + Math.abs((metric == null ? "" : metric).hashCode()) % 1000;
            NotificationManagerCompat.from(context).cancel(request);
            AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
            for (int i = 0; i <= MAX_REPEATS; i++) {
                Intent again = new Intent(context, AnomalyRepeatReceiver.class);
                PendingIntent pi = PendingIntent.getBroadcast(context, request + 100 + i, again,
                        PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
                if (am != null) am.cancel(pi);
                pi.cancel();
            }
            context.getSharedPreferences(PREF, Context.MODE_PRIVATE).edit()
                    .remove("active_metric").remove("active_value").apply();
        } catch (Throwable ignored) {
        }
    }
}
