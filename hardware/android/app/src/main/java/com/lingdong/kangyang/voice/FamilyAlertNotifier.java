package com.lingdong.kangyang.voice;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.util.Log;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.HashSet;
import java.util.Set;

/** 家庭健康异常广播：家人数据异常/检查报告风险时，通知全家（含本人）。 */
public final class FamilyAlertNotifier {
    private static final String TAG = "FamilyAlertNotifier";
    private static final String PREF = "family_alerts";
    /** seen_ids 按账号隔离（避免换账号后被旧账号的已读集合吞掉）。 */
    private static final String KEY_SEEN_PREFIX = "seen_ids_";
    private static final String CHANNEL = "family_health_alert";

    private FamilyAlertNotifier() {
    }

    public static void publish(Context context, String memberId, String alertType, String severity,
                               String title, String body, String sourceId) {
        if (context == null) return;
        JSONObject payload = new JSONObject();
        try {
            payload.put("member_id", memberId == null ? "" : memberId);
            payload.put("alert_type", alertType);
            payload.put("severity", severity);
            payload.put("title", title);
            payload.put("body", body);
            payload.put("source_id", sourceId);
        } catch (Exception ignored) {
        }
        new ApiClient(context).post("/api/v1/notifications/family-alerts", payload,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) { }
                    @Override public void onError(String message) { }
                });
    }

    public static void poll(Context context) {
        if (context == null) return;
        String token = new SessionStore(context).token();
        if (token == null || token.trim().isEmpty()) return;
        new ApiClient(context).get("/api/v1/notifications/family-alerts?limit=30",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONArray items = data == null ? null : data.optJSONArray("items");
                        if (items == null) return;
                        SharedPreferences prefs = context.getSharedPreferences(PREF, Context.MODE_PRIVATE);
                        String seenKey = KEY_SEEN_PREFIX + accountKey(context);
                        boolean baseline = !prefs.contains(seenKey);
                        Set<String> seen = new HashSet<>();
                        try {
                            JSONArray old = new JSONArray(prefs.getString(seenKey, "[]"));
                            for (int i = 0; i < old.length(); i++) seen.add(old.optString(i));
                        } catch (Exception ignored) {
                        }
                        int newCount = 0;
                        int notified = 0;
                        for (int i = 0; i < items.length(); i++) {
                            JSONObject item = items.optJSONObject(i);
                            if (item == null) continue;
                            String id = item.optString("id", "");
                            if (id.isEmpty() || seen.contains(id)) continue;
                            newCount++;
                            if (baseline) {
                                // 首轮基线：老预警只记为已读，不补发；但最近 30 分钟内的
                                // 新预警仍要通知，否则刚登录/刚装 App 会吞掉正在发生的
                                // 提醒（例如老人刚刚离家）。
                                if (isRecent(item, 30L * 60L * 1000L)) {
                                    if (notifyAlert(context, item)) {
                                        seen.add(id);
                                        notified++;
                                    }
                                } else {
                                    seen.add(id);
                                }
                                continue;
                            }
                            // 通知权限/渠道关闭时不能吞预警：成功投递后才写 seen，
                            // 否则下次轮询仍视为新预警，恢复权限后可补发。
                            if (notifyAlert(context, item)) {
                                seen.add(id);
                                notified++;
                            }
                        }
                        JSONArray keep = new JSONArray();
                        int count = 0;
                        for (String id : seen) {
                            if (count++ >= 300) break;
                            keep.put(id);
                        }
                        prefs.edit().putString(seenKey, keep.toString()).apply();
                        Log.i(TAG, "poll items=" + items.length() + " new=" + newCount
                                + " notified=" + notified + " seen=" + seen.size());
                    }

                    @Override public void onError(String message) {
                    }
                });
    }

    /**
     * 投递本地通知。
     *
     * @return true 表示已成功投递；通知权限/渠道被关闭或投递异常时返回 false，
     *         调用方不得把该预警写进 seen_ids（否则恢复权限后永不补发）。
     */
    private static boolean notifyAlert(Context context, JSONObject item) {
        NotificationManagerCompat manager = NotificationManagerCompat.from(context);
        if (!manager.areNotificationsEnabled()) return false;
        ensureChannel(context);
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationManager nm = context.getSystemService(NotificationManager.class);
            if (nm != null) {
                NotificationChannel channel = nm.getNotificationChannel(CHANNEL);
                if (channel != null && channel.getImportance() == NotificationManager.IMPORTANCE_NONE) {
                    return false;
                }
            }
        }
        String member = NotificationText.clean(item.optString("member_name", "家人"), "家人");
        String title = NotificationText.clean(item.optString("title", "家庭健康预警"), "家庭健康预警");
        String body = NotificationText.clean(item.optString("body", ""), "");
        String severity = item.optString("severity", "medium");
        int notificationId = Math.abs(item.optString("id", "").hashCode());
        // 统一通知路由：首检/报告/位置/SOS/指标异常都落到对应内容页，禁止一律回首页。
        Intent open = NotificationRouter.forAlert(context, item);
        open.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent pi = NotificationRouter.pending(context, open, notificationId);
        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle("家庭健康预警 · " + member)
                .setContentText(title + (body.isEmpty() ? "" : "：" + body))
                .setStyle(new NotificationCompat.BigTextStyle().bigText(title + "\n" + body))
                .setPriority("high".equals(severity) ? NotificationCompat.PRIORITY_MAX : NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setAutoCancel(true)
                .setContentIntent(pi);
        try {
            manager.notify(notificationId, builder.build());
            return true;
        } catch (SecurityException ignored) {
            // 权限被撤回/被系统拒绝：按“未投递”处理，调用方不写入 seen_ids，恢复权限后可补发。
            return false;
        } catch (Throwable ignored) {
            return false;
        }
    }

    /**
     * 首轮基线时判断预警是否“刚刚发生”。
     *
     * <p>后端 created_at 可能是带时区 ISO，也可能是 UTC 裸时间；两种都兼容。
     * 解析失败按“旧预警”处理，避免把脏数据补发成通知。</p>
     */
    private static boolean isRecent(JSONObject item, long windowMs) {
        String raw = item == null ? "" : item.optString("created_at", "").trim();
        if (raw.isEmpty()) return false;
        long atMs = 0L;
        try {
            atMs = java.time.OffsetDateTime.parse(raw.replace(' ', 'T'))
                    .toInstant().toEpochMilli();
        } catch (Throwable ignored) {
            try {
                atMs = java.time.LocalDateTime.parse(raw.replace(' ', 'T'))
                        .toInstant(java.time.ZoneOffset.UTC).toEpochMilli();
            } catch (Throwable ignoredToo) {
                return false;
            }
        }
        return System.currentTimeMillis() - atMs <= windowMs;
    }

    /** seen_ids 按账号隔离：email 的 SHA-1 前 16 hex；未登录时用 anonymous。 */
    private static String accountKey(Context context) {
        String email = new SessionStore(context).email();
        if (email == null || email.trim().isEmpty()) return "anonymous";
        String normalized = email.trim().toLowerCase(java.util.Locale.ROOT);
        try {
            java.security.MessageDigest digest = java.security.MessageDigest.getInstance("SHA-1");
            byte[] bytes = digest.digest(normalized.getBytes(java.nio.charset.StandardCharsets.UTF_8));
            StringBuilder builder = new StringBuilder();
            for (int i = 0; i < 8; i++) {
                builder.append(String.format(java.util.Locale.ROOT, "%02x", bytes[i]));
            }
            return builder.toString();
        } catch (Exception e) {
            return "h" + Integer.toHexString(normalized.hashCode());
        }
    }

    private static void ensureChannel(Context context) {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL,
                    "家庭健康预警", NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription("任一家人的穿戴数据异常或检查报告风险时，通知家庭全体成员");
            channel.enableVibration(true);
            manager.createNotificationChannel(channel);
        }
    }
}
