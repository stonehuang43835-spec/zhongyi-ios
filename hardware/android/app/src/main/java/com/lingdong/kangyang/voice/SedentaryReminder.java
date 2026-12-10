package com.lingdong.kangyang.voice;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.util.Log;

import androidx.core.app.NotificationCompat;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;

/**
 * 久坐/每日个性化提醒（task-35）。
 *
 * <p>由 HealthMonitorService 的 step counter 更新 lastMovementAt，tick 时判定：
 * 08:00–21:30 且连续 ≥60 分钟无活动（用户要求超过 1 小时） → 请求后端 `/api/v1/reminders/today`
 * （带 last_active_at/inactive_minutes，成功结果缓存 4h）→ HIGH 通知「久坐提醒」；
 * 60 分钟内不重复，支持「已起身/去上报/稍后30分钟」动作。
 * 每天 09:00–10:30 发一次「今日康养提醒」（tips 前 2 条）。</p>
 */
public final class SedentaryReminder {
    private static final String TAG = "SedentaryReminder";
    private static final String PREFS = "sedentary_state";
    private static final String CHANNEL = "care_reminders";
    /** 用户明确要求：久坐超过 1 小时就提醒；不再用 90 分钟。 */
    private static final long INACTIVE_THRESHOLD_MS = 60 * 60 * 1000L;
    private static final long REPEAT_GAP_MS = 60 * 60 * 1000L;
    private static final long SNOOZE_MS = 30 * 60 * 1000L;
    private static final long REMINDERS_CACHE_MS = 4 * 60 * 60 * 1000L;
    private static final int SEDENTARY_NOTIFY_ID = 7201;
    private static final int DAILY_TIP_NOTIFY_ID = 7202;
    // 提醒前先强制刷新一次穿戴设备步数（用户反馈：中途走动了却仍被提醒 120 分钟没动）。
    // 只有刷新后步数确实没有变化，才允许发久坐提醒。
    private static final long PRE_REFRESH_WAIT_MS = 90_000L;
    private static final long PRE_REFRESH_MAX_MS = 180_000L;
    /** 手环/戒指步数至少增加 10 步才算"起身走动"，避免设备微动把计时清零。 */
    private static final int MIN_WEARABLE_STEPS = 10;
    /** 手机计步至少增加 5 步才算活动（部分机型传感器会按 1~2 步回调）。 */
    private static final int MIN_PHONE_STEPS = 5;
    private static final String KEY_PRE_REFRESH_AT = "pre_refresh_at";
    private static final String KEY_PRE_REFRESH_MOVEMENT = "pre_refresh_movement";
    private static final String KEY_PRE_REFRESH_WEARABLE = "pre_refresh_wearable_steps";
    private static final String KEY_PRE_REFRESH_PHONE = "pre_refresh_phone_steps";
    private static LocalTts voiceTts;

    public static final String ACTION_MOVED = "com.lingdong.kangyang.voice.REMINDER_MOVED";
    public static final String ACTION_SNOOZE = "com.lingdong.kangyang.voice.REMINDER_SNOOZE";

    private SedentaryReminder() {
    }

    /** 用户可在「后台监测与自启动」里关闭久坐提醒或语音，默认都开。 */
    public static boolean enabled(Context context) {
        return context == null || prefs(context).getBoolean("reminder_enabled", true);
    }

    public static void setEnabled(Context context, boolean value) {
        if (context == null) return;
        prefs(context).edit().putBoolean("reminder_enabled", value).apply();
        if (!value) {
            cancelSedentary(context);
            stopVoice();
        }
    }

    public static boolean voiceEnabled(Context context) {
        return context == null || prefs(context).getBoolean("voice_enabled", true);
    }

    public static void setVoiceEnabled(Context context, boolean value) {
        if (context == null) return;
        prefs(context).edit().putBoolean("voice_enabled", value).apply();
        if (!value) stopVoice();
    }

    // ------------------------------------------------------------------
    // 状态更新入口
    // ------------------------------------------------------------------

    /** step counter 累计值变化（≥5 步）视为活动。 */
    public static void onStepCounter(Context context, long totalSteps) {
        if (context == null) return;
        long last = prefs(context).getLong("step_total", -1L);
        if (last >= 0 && totalSteps - last >= MIN_PHONE_STEPS) {
            onMovement(context);
        }
        prefs(context).edit().putLong("step_total", totalSteps).apply();
    }

    /**
     * 打开 App 不等于起身走动：绑定手环时不再重置久坐计时。
     * 只有没有手环的旧场景才保留"打开 App 作为活动"的兜底，避免无传感器用户被误提醒到崩溃。
     */
    public static void onAppOpened(Context context) {
        if (context == null) return;
        boolean hasWearable = new RingDeviceStore(context).isBound();
        prefs(context).edit().putLong("last_app_open", System.currentTimeMillis()).apply();
        if (!hasWearable) onMovement(context);
    }

    /**
     * 手环/戒指当日累计步数变化（RingDeviceStore.saveDayTotals 调用）。
     * 只有"同一天、步数增加 ≥10 步"才算活动；跨天/设备重置只更新基线，不误判。
     * 1.5.382 起戒指（IZ18/YC）也会保存 day totals，修复"戒指用户走动了却仍被久坐提醒"。
     */
    public static void onWearableDaySteps(Context context, int totalSteps) {
        if (context == null) return;
        try {
            String today = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
            SharedPreferences p = prefs(context);
            String date = p.getString("wearable_steps_date", "");
            int previous = p.getInt("wearable_steps_total", -1);
            if (today.equals(date) && previous >= 0) {
                int delta = totalSteps - previous;
                if (delta >= MIN_WEARABLE_STEPS) {
                    Log.i(TAG, "wearable movement +" + delta + " steps (" + previous + "->"
                            + totalSteps + "), reset sedentary timer");
                    onMovement(context);
                }
            }
            p.edit().putString("wearable_steps_date", today)
                    .putInt("wearable_steps_total", totalSteps).apply();
        } catch (Throwable ignored) {
        }
    }

    public static void onReportSaved(Context context) {
        onMovement(context);
    }

    public static void onMovement(Context context) {
        if (context == null) return;
        prefs(context).edit().putLong("last_movement", System.currentTimeMillis())
                .remove(KEY_PRE_REFRESH_AT)
                .remove(KEY_PRE_REFRESH_MOVEMENT)
                .remove(KEY_PRE_REFRESH_WEARABLE)
                .remove(KEY_PRE_REFRESH_PHONE)
                .apply();
        cancelSedentary(context);
        stopVoice();
        Log.i(TAG, "movement reset");
    }

    public static long lastMovementAt(Context context) {
        return prefs(context).getLong("last_movement", System.currentTimeMillis());
    }

    public static void snooze(Context context) {
        if (context == null) return;
        prefs(context).edit().putLong("snooze_until", System.currentTimeMillis() + SNOOZE_MS).apply();
        cancelSedentary(context);
        stopVoice();
        Log.i(TAG, "snoozed 30min");
    }

    // ------------------------------------------------------------------
    // 判定与通知
    // ------------------------------------------------------------------

    /** HealthMonitorService tick 调用：判断久坐 + 每日康养提醒。 */
    public static void check(Context context) {
        if (context == null) return;
        if (!enabled(context)) {
            clearPreRefresh(context);
            return;
        }
        try {
            long now = System.currentTimeMillis();
            boolean inWindow = inSedentaryWindow(now);
            long lastMovement = Math.max(lastMovementAt(context), 0L);
            long inactive = now - lastMovement;
            long snoozeUntil = prefs(context).getLong("snooze_until", 0L);
            long lastNotify = prefs(context).getLong("last_notify", 0L);
            boolean due = inWindow && inactive >= INACTIVE_THRESHOLD_MS && now >= snoozeUntil
                    && (lastNotify == 0L || now - lastNotify >= REPEAT_GAP_MS);

            // 提醒前刷新状态机：达到阈值后先强制同步一次设备步数，
            // 等同步结果回来再决定"提醒"还是"用户其实走动了，取消提醒"。
            long pendingAt = prefs(context).getLong(KEY_PRE_REFRESH_AT, 0L);
            if (pendingAt > 0) {
                if (!due) {
                    // 已经检测到活动/不在提醒窗口/刚提醒过：取消这次待发提醒。
                    clearPreRefresh(context);
                } else if (evaluatePreRefresh(context, now)) {
                    return;
                }
            }

            if (due) {
                startPreRefresh(context, now, inactive);
            }
            maybeDailyTip(context, now);
        } catch (Throwable e) {
            Log.w(TAG, "check error: " + e.getMessage());
        }
    }

    /**
     * 达到久坐阈值后的第一步：记录当前步数基线并强制刷新设备数据，本轮不提醒。
     * 设备同步完成后，onWearableDaySteps/onStepCounter 会调用 onMovement 重置计时；
     * 下一轮 tick 的 evaluatePreRefresh 若仍无步数变化才真正提醒。
     */
    private static void startPreRefresh(Context context, long now, long inactiveMs) {
        SharedPreferences p = prefs(context);
        int wearable = todayWearableSteps(context);
        long phone = p.getLong("step_total", -1L);
        long movement = Math.max(lastMovementAt(context), 0L);
        p.edit()
                .putLong(KEY_PRE_REFRESH_AT, now)
                .putLong(KEY_PRE_REFRESH_MOVEMENT, movement)
                .putInt(KEY_PRE_REFRESH_WEARABLE, wearable)
                .putLong(KEY_PRE_REFRESH_PHONE, phone)
                .apply();
        Log.i(TAG, "pre-refresh: request device sync before remind inactiveMin="
                + Math.max(1, inactiveMs / 60000L) + " wearable=" + wearable + " phone=" + phone);
        try {
            RingAutoSync.syncNow(context);
        } catch (Throwable e) {
            Log.w(TAG, "pre-refresh syncNow failed: " + e.getMessage());
        }
    }

    /**
     * 评估"提醒前刷新"结果。
     *
     * @return true 表示本轮已处理（等待同步中、或已提醒、或已取消），调用方直接返回。
     */
    private static boolean evaluatePreRefresh(Context context, long now) {
        SharedPreferences p = prefs(context);
        long pendingAt = p.getLong(KEY_PRE_REFRESH_AT, 0L);
        long pendingMovement = p.getLong(KEY_PRE_REFRESH_MOVEMENT, 0L);
        int pendingWearable = p.getInt(KEY_PRE_REFRESH_WEARABLE, -1);
        long pendingPhone = p.getLong(KEY_PRE_REFRESH_PHONE, -1L);

        long movementNow = Math.max(lastMovementAt(context), 0L);
        int wearableNow = todayWearableSteps(context);
        long phoneNow = p.getLong("step_total", -1L);

        boolean moved = movementNow > pendingMovement;
        if (!moved && pendingWearable >= 0 && wearableNow >= 0) {
            moved = wearableNow - pendingWearable >= MIN_WEARABLE_STEPS;
        }
        if (!moved && pendingPhone >= 0 && phoneNow >= 0) {
            moved = phoneNow - pendingPhone >= MIN_PHONE_STEPS;
        }
        if (moved) {
            clearPreRefresh(context);
            onMovement(context);
            Log.i(TAG, "pre-refresh: movement detected, reminder cancelled"
                    + " movement=" + pendingMovement + "->" + movementNow
                    + " wearable=" + pendingWearable + "->" + wearableNow
                    + " phone=" + pendingPhone + "->" + phoneNow);
            return true;
        }

        long waited = now - pendingAt;
        boolean syncRunning = RingAutoSync.isRunning();
        boolean shouldNotify = waited >= PRE_REFRESH_MAX_MS
                || (waited >= PRE_REFRESH_WAIT_MS && !syncRunning);
        if (!shouldNotify) {
            Log.i(TAG, "pre-refresh: waiting for device sync before remind waitedMs=" + waited
                    + " syncRunning=" + syncRunning + " wearable=" + pendingWearable
                    + "->" + wearableNow);
            return true;
        }

        clearPreRefresh(context);
        long inactive = now - movementNow;
        Log.i(TAG, "pre-refresh: no step change after " + waited + "ms ("
                + (inactive / 60000L) + "min inactive), remind now");
        fetchAndNotifySedentary(context, inactive);
        return true;
    }

    private static void clearPreRefresh(Context context) {
        prefs(context).edit()
                .remove(KEY_PRE_REFRESH_AT)
                .remove(KEY_PRE_REFRESH_MOVEMENT)
                .remove(KEY_PRE_REFRESH_WEARABLE)
                .remove(KEY_PRE_REFRESH_PHONE)
                .apply();
    }

    /** 当日设备累计步数；日期不是今天/没有设备时返回 -1。 */
    private static int todayWearableSteps(Context context) {
        try {
            RingDeviceStore store = new RingDeviceStore(context);
            String today = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
            if (!today.equals(store.dayTotalDate())) return -1;
            int steps = store.dayStepsTotal();
            return steps >= 0 ? steps : -1;
        } catch (Throwable ignored) {
            return -1;
        }
    }

    private static boolean inSedentaryWindow(long now) {
        java.util.Calendar cal = java.util.Calendar.getInstance();
        cal.setTimeInMillis(now);
        int minutes = cal.get(java.util.Calendar.HOUR_OF_DAY) * 60 + cal.get(java.util.Calendar.MINUTE);
        return minutes >= 8 * 60 && minutes <= 21 * 60 + 30;
    }

    private static boolean inDailyTipWindow(long now) {
        java.util.Calendar cal = java.util.Calendar.getInstance();
        cal.setTimeInMillis(now);
        int minutes = cal.get(java.util.Calendar.HOUR_OF_DAY) * 60 + cal.get(java.util.Calendar.MINUTE);
        return minutes >= 9 * 60 && minutes <= 10 * 60 + 30;
    }

    private static void fetchAndNotifySedentary(Context context, long inactiveMs) {
        long inactiveMinutes = Math.max(1, inactiveMs / 60000L);
        fetchReminders(context, inactiveMinutes, new Callback() {
            @Override public void onResult(JSONObject data) {
                JSONObject sedentary = data == null ? null : data.optJSONObject("sedentary");
                // 用户要求"久坐超过1小时必须提醒"：本地阈值已满足时，不再被后端 should_remind=false 静默掉。
                String title = sedentary == null ? "" : sedentary.optString("title", "");
                String message = sedentary == null ? "" : sedentary.optString("message", "");
                String suggestion = sedentary == null ? "" : sedentary.optString("suggestion", "");
                if (title.isEmpty()) title = context.getString(R.string.sedentary_title);
                if (message.isEmpty()) {
                    message = context.getString(R.string.sedentary_message_fallback,
                            inactiveMinutes);
                }
                if (!suggestion.isEmpty()) message = message + " " + suggestion;
                notifySedentary(context, title, message);
                prefs(context).edit().putLong("last_notify", System.currentTimeMillis()).apply();
            }

            @Override public void onError(String message) {
                // 后端不可用：使用本地兜底文案，仍提醒用户起身（要求：检测长时间不动必须提醒）。
                long inactiveMinutes = Math.max(1, inactiveMs / 60000L);
                notifySedentary(context, context.getString(R.string.sedentary_title),
                        context.getString(R.string.sedentary_message_fallback, inactiveMinutes)
                                + " " + context.getString(R.string.sedentary_suggestion_fallback));
                prefs(context).edit().putLong("last_notify", System.currentTimeMillis()).apply();
                Log.w(TAG, "reminders fetch failed: " + message);
            }
        });
    }

    private static void maybeDailyTip(Context context, long now) {
        if (!inDailyTipWindow(now)) return;
        String today = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date(now));
        if (today.equals(prefs(context).getString("daily_tip_date", ""))) return;
        fetchReminders(context, 0, new Callback() {
            @Override public void onResult(JSONObject data) {
                JSONArray tips = data == null ? null : data.optJSONArray("tips");
                if (tips == null || tips.length() == 0) {
                    prefs(context).edit().putString("daily_tip_date", today).apply();
                    return;
                }
                StringBuilder builder = new StringBuilder();
                String target = NotificationRouter.TARGET_REMINDERS;
                int shown = 0;
                for (int i = 0; i < Math.min(2, tips.length()); i++) {
                    Object raw = tips.opt(i);
                    JSONObject tip = raw instanceof JSONObject ? (JSONObject) raw : null;
                    String line = tip != null ? NotificationText.fromJson(tip)
                            : NotificationText.clean(String.valueOf(raw), "");
                    if (line == null || line.trim().isEmpty()) continue;
                    if (shown == 0) target = targetForTip(tip);
                    if (builder.length() > 0) builder.append("；");
                    builder.append("· ").append(line);
                    shown++;
                }
                if (shown == 0) {
                    prefs(context).edit().putString("daily_tip_date", today).apply();
                    Log.w(TAG, "daily tip skipped: no readable tips");
                    return;
                }
                notifyDailyTip(context, context.getString(R.string.daily_tip_title),
                        builder.toString(), target);
                prefs(context).edit().putString("daily_tip_date", today).apply();
                Log.i(TAG, "daily tip sent");
            }

            @Override public void onError(String message) {
                Log.w(TAG, "daily tip fetch failed: " + message);
            }
        });
    }

    // ------------------------------------------------------------------
    // 后端 reminders 拉取（4h 缓存）
    // ------------------------------------------------------------------

    private interface Callback {
        void onResult(JSONObject data);

        void onError(String message);
    }

    private static void fetchReminders(Context context, long inactiveMinutes, Callback callback) {
        JSONObject cached = cachedReminders(context);
        if (cached != null) {
            callback.onResult(cached);
            return;
        }
        SessionStore session = new SessionStore(context);
        String memberId = session.memberId();
        if (memberId == null) memberId = "";
        final String lang = session.language() == null || session.language().isEmpty()
                ? "zh-CN" : session.language();
        long lastMovement = lastMovementAt(context);
        String url = "/api/v1/reminders/today?lang=" + android.net.Uri.encode(lang)
                + "&member_id=" + android.net.Uri.encode(memberId)
                + "&last_active_at=" + android.net.Uri.encode(isoUtc(lastMovement))
                + "&inactive_minutes=" + inactiveMinutes;
        new ApiClient(context).get(url, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                if (data == null) {
                    callback.onError("empty");
                    return;
                }
                rememberReminders(context, data);
                callback.onResult(data);
            }

            @Override public void onError(String message) {
                callback.onError(message);
            }
        });
    }

    private static JSONObject cachedReminders(Context context) {
        try {
            long at = prefs(context).getLong("reminders_cache_at", 0L);
            if (at <= 0 || System.currentTimeMillis() - at > REMINDERS_CACHE_MS) return null;
            String raw = prefs(context).getString("reminders_cache", null);
            return raw == null ? null : new JSONObject(raw);
        } catch (Exception ignored) {
            return null;
        }
    }

    private static void rememberReminders(Context context, JSONObject data) {
        prefs(context).edit()
                .putString("reminders_cache", data.toString())
                .putLong("reminders_cache_at", System.currentTimeMillis())
                .apply();
    }

    /** 调试钩子使用：清缓存。 */
    public static void invalidateRemindersCache(Context context) {
        prefs(context).edit().remove("reminders_cache").remove("reminders_cache_at").apply();
    }

    // ------------------------------------------------------------------
    // 通知
    // ------------------------------------------------------------------

    public static void ensureChannel(Context context) {
        if (context == null || Build.VERSION.SDK_INT < 26) return;
        try {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL,
                    context.getString(R.string.reminder_channel_name),
                    NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription(context.getString(R.string.reminder_channel_desc));
            channel.enableVibration(true);
            manager.createNotificationChannel(channel);
        } catch (Throwable ignored) {
        }
    }

    private static void notifySedentary(Context context, String title, String message) {
        ensureChannel(context);
        title = NotificationText.clean(title, context.getString(R.string.sedentary_title));
        message = NotificationText.clean(message,
                context.getString(R.string.sedentary_message_fallback, 60));
        Intent open = new Intent(context, DailyGuidanceActivity.class);
        PendingIntent reportPi = PendingIntent.getActivity(context, 7301, open,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        PendingIntent movedPi = PendingIntent.getBroadcast(context, 7302,
                new Intent(context, ReminderActionReceiver.class).setAction(ACTION_MOVED)
                        .setPackage(context.getPackageName()),
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        PendingIntent snoozePi = PendingIntent.getBroadcast(context, 7303,
                new Intent(context, ReminderActionReceiver.class).setAction(ACTION_SNOOZE)
                        .setPackage(context.getPackageName()),
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification notification = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle(title)
                .setContentText(message)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(message))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setContentIntent(reportPi)
                .addAction(0, context.getString(R.string.action_moved), movedPi)
                .addAction(0, context.getString(R.string.action_report), reportPi)
                .addAction(0, context.getString(R.string.action_snooze), snoozePi)
                .build();
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        if (manager != null) manager.notify(SEDENTARY_NOTIFY_ID, notification);
        speakReminder(context, message);
        Log.i(TAG, "sedentary notification sent: " + title);
    }

    private static void notifyDailyTip(Context context, String title, String message, String target) {
        ensureChannel(context);
        title = NotificationText.clean(title, context.getString(R.string.daily_tip_title));
        message = NotificationText.clean(message, "");
        if (message.isEmpty()) {
            Log.w(TAG, "daily tip skipped: empty after notification sanitize");
            return;
        }
        Intent open = NotificationRouter.forTarget(context,
                target == null || target.isEmpty() ? NotificationRouter.TARGET_REMINDERS : target);
        PendingIntent pi = NotificationRouter.pending(context, open, 7311);
        Notification notification = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle(title)
                .setContentText(message)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(message))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(pi)
                .build();
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        if (manager != null) manager.notify(DAILY_TIP_NOTIFY_ID, notification);
    }

    /** 把 tips 对象映射到内容页：血压/心率/睡眠 → 指标详情，其余 → 提醒/今日方案。 */
    private static String targetForTip(JSONObject tip) {
        if (tip == null) return NotificationRouter.TARGET_REMINDERS;
        String kind = tip.optString("kind", "").toLowerCase(Locale.CHINA);
        String title = tip.optString("title", "").toLowerCase(Locale.CHINA);
        String key = kind + " " + title;
        if (key.contains("blood") || key.contains("bp") || key.contains("血压")) {
            return NotificationRouter.TARGET_METRIC_PREFIX + "blood_pressure";
        }
        if (key.contains("heart") || key.contains("hr") || key.contains("心率")) {
            return NotificationRouter.TARGET_METRIC_PREFIX + "heart_rate";
        }
        if (key.contains("spo2") || key.contains("血氧")) {
            return NotificationRouter.TARGET_METRIC_PREFIX + "spo2";
        }
        if (key.contains("sleep") || key.contains("睡眠")) {
            return NotificationRouter.TARGET_METRIC_PREFIX + "sleep";
        }
        if (key.contains("step") || key.contains("步数")) {
            return NotificationRouter.TARGET_METRIC_PREFIX + "steps";
        }
        return NotificationRouter.TARGET_REMINDERS;
    }

    private static void cancelSedentary(Context context) {
        try {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager != null) manager.cancel(SEDENTARY_NOTIFY_ID);
        } catch (Throwable ignored) {
        }
    }

    /** 语音提醒：后台服务常驻，首次使用时初始化本地 TTS；通知与语音同时触达。 */
    private static synchronized void speakReminder(Context context, String message) {
        if (context == null || message == null || message.trim().isEmpty()) return;
        if (!voiceEnabled(context)) return;
        try {
            if (voiceTts == null) {
                voiceTts = new LocalTts();
                voiceTts.init(context.getApplicationContext(), () -> {
                    speakNowVoice(context, message);
                }, error -> Log.w(TAG, "voice init: " + error));
            } else {
                speakNowVoice(context, message);
            }
        } catch (Throwable e) {
            Log.w(TAG, "voice speak failed: " + e.getMessage());
        }
    }

    private static void speakNowVoice(Context context, String message) {
        try {
            if (voiceTts != null) {
                if (!VoicePlaybackStore.isEnabled(context)) {
                    voiceTts.stop();
                } else {
                    voiceTts.speak(message);
                    Log.i(TAG, "voice reminder spoken");
                }
            }
        } catch (Throwable ignored) {
        }
    }

    private static void stopVoice() {
        try {
            if (voiceTts != null) voiceTts.stop();
        } catch (Throwable ignored) {
        }
    }

    // ------------------------------------------------------------------
    // debug 钩子（仅 debug receiver 调用）
    // ------------------------------------------------------------------

    public static void debugSetLastMovement(Context context, long millis) {
        if (context == null) return;
        prefs(context).edit().putLong("last_movement", millis > 0 ? millis : System.currentTimeMillis())
                .putLong("last_notify", 0L).putLong("snooze_until", 0L)
                .remove(KEY_PRE_REFRESH_AT)
                .remove(KEY_PRE_REFRESH_MOVEMENT)
                .remove(KEY_PRE_REFRESH_WEARABLE)
                .remove(KEY_PRE_REFRESH_PHONE).apply();
        Log.i(TAG, "debug last_movement=" + millis);
    }

    public static void debugTrigger(Context context) {
        if (context == null) return;
        invalidateRemindersCache(context);
        fetchAndNotifySedentary(context, INACTIVE_THRESHOLD_MS + 5 * 60 * 1000L);
        Log.i(TAG, "debug trigger reminder");
    }

    private static String isoUtc(long millis) {
        SimpleDateFormat format = new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US);
        format.setTimeZone(TimeZone.getTimeZone("UTC"));
        return format.format(new Date(millis));
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }
}
