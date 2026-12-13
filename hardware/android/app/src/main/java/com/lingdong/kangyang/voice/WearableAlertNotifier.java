package com.lingdong.kangyang.voice;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;

/**
 * 穿戴设备低电量 / 同步长时间失败提醒（2026-12-12）。
 *
 * <p>用户反馈的真实事故：Claw4/戒指从 16:43 之后就没再上报，App 一直显示 6 小时前的
 * 「电量 81%」「同步 更新于 19:06」，用户以为设备有电只是没刷新，实际是设备失联/没电。
 *
 * <p>所以这里补两道兜底：
 * <ol>
 *   <li>电量 ≤10% → 主动通知「请充电」（App 页面也会标红）；</li>
 *   <li>超过 2 小时没有新数据 → 通知「设备可能已断开或没电」，让用户去检查，</li>
 *       而不是让首页安静地挂着旧值。</li>
 * </ol>
 * 两者都做去重，避免反复打扰。
 */
public final class WearableAlertNotifier {

    private static final String CHANNEL = "wearable_alert";
    private static final String PREF = "wearable_alert_prefs";
    private static final int ID_LOW_BATTERY = 9101;
    private static final int ID_SYNC_LOST = 9102;
    /** 电量读数不可靠（档位误读 / 长期不掉电）提醒 id。 */
    private static final int ID_BATTERY_SUSPECT = 9103;
    /** 设备疑似休眠/死机（code=-1）提醒 id。 */
    private static final int ID_DEVICE_ASLEEP = 9104;

    /** 电量低于等于该值必须提醒充电。 */
    public static final int LOW_BATTERY_THRESHOLD = 10;

    /** 超过该时长没有新数据，视为设备失联。 */
    private static final long SYNC_LOST_MS = 2 * 60 * 60 * 1000L;

    /** 低电量提醒去重窗口（6 小时），避免每次都弹。 */
    private static final long LOW_BATTERY_REMIND_MS = 6 * 60 * 60 * 1000L;

    private WearableAlertNotifier() {
    }

    public static void ensureChannel(Context context) {
        try {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL, "穿戴设备提醒",
                    NotificationManager.IMPORTANCE_DEFAULT);
            channel.setDescription("穿戴设备电量低、长时间未同步时的提醒");
            manager.createNotificationChannel(channel);
        } catch (Throwable ignored) {
        }
    }

    /** 每次巡检调用：按当前电量与最后同步时间决定是否提醒。 */
    public static void check(Context context) {
        try {
            RingDeviceStore store = new RingDeviceStore(context);
            if (!store.isBound()) return;
            ensureChannel(context);

            // 2026-12-12：低电量提醒必须建立在"可信读数"上。
            // 旧实现直接看 store.battery()，于是档位误读（3 格当 3%）或一周前的旧值
            // 都会反复触发"请充电"，用户既被误扰，也失去对电量的信任。
            WearableBattery.Verdict verdict = WearableBattery.evaluate(context);
            if (WearableBattery.shouldWarnLow(verdict)) {
                notifyLowBattery(context, verdict.percent);
            } else if (verdict.level == WearableBattery.Level.SUSPECT) {
                // 读数不可靠：不报低电，改提示"可能是失联/没电"，与首页文案一致。
                notifyBatterySuspect(context, verdict.percent);
            }

            long lastSync = store.lastSyncAt();
            if (lastSync > 0 && System.currentTimeMillis() - lastSync > SYNC_LOST_MS) {
                notifySyncLost(context, lastSync);
            }
        } catch (Throwable ignored) {
        }
    }

    /** 连接成功后清掉「失联」提醒。 */
    public static void clearSyncLost(Context context) {
        try {
            NotificationManagerCompat.from(context).cancel(ID_SYNC_LOST);
            prefs(context).edit().remove("sync_lost_at").apply();
        } catch (Throwable ignored) {
        }
    }

    private static void notifyLowBattery(Context context, int percent) {
        SharedPreferences sp = prefs(context);
        long last = sp.getLong("low_battery_at", 0L);
        long now = System.currentTimeMillis();
        if (now - last < LOW_BATTERY_REMIND_MS) return;
        sp.edit().putLong("low_battery_at", now).apply();

        String name = deviceName(context);
        post(context, ID_LOW_BATTERY,
                name + " 电量低",
                context.getString(R.string.wearable_low_battery_10, percent));
    }

    /** 电量读数不可靠（档位误读/长期不掉电）：提示去核对，而不是报低电。 */
    private static void notifyBatterySuspect(Context context, int percent) {
        SharedPreferences sp = prefs(context);
        long last = sp.getLong("battery_suspect_at", 0L);
        long now = System.currentTimeMillis();
        if (now - last < LOW_BATTERY_REMIND_MS) return;
        sp.edit().putLong("battery_suspect_at", now).apply();

        String name = deviceName(context);
        post(context, ID_BATTERY_SUSPECT,
                name + " 电量读数不可靠",
                context.getString(R.string.wearable_battery_suspect_fmt,
                        context.getString(R.string.wearable_battery_label), percent)
                        + "。" + context.getString(R.string.wearable_battery_verify));
    }

    /**
     * 设备疑似休眠/死机（2026-12-12，WEAR-008 真机证据）。
     *
     * <p>IZ18 失联时首条 BLE 指令 11–13ms 内返回 {@code code=-1}，但**放上充电器几秒即恢复**。
     * 旧文案只说"检查是否没电"，用户不知道该怎么办；这里直接给出已验证有效的动作。</p>
     */
    public static void notifyDeviceAsleep(Context context) {
        try {
            ensureChannel(context);
            SharedPreferences sp = prefs(context);
            long last = sp.getLong("device_asleep_at", 0L);
            long now = System.currentTimeMillis();
            // 同一轮失联只提醒一次（2 小时），避免每 8 秒快重试都弹。
            if (now - last < SYNC_LOST_MS) return;
            sp.edit().putLong("device_asleep_at", now).apply();

            String name = deviceName(context);
            post(context, ID_DEVICE_ASLEEP,
                    name + " 可能已休眠",
                    context.getString(R.string.wearable_device_asleep_body));
        } catch (Throwable ignored) {
        }
    }

    /** 设备恢复通信后清掉"休眠"提醒。 */
    public static void clearDeviceAsleep(Context context) {
        try {
            NotificationManagerCompat.from(context).cancel(ID_DEVICE_ASLEEP);
            prefs(context).edit().remove("device_asleep_at").apply();
        } catch (Throwable ignored) {
        }
    }

    private static void notifySyncLost(Context context, long lastSync) {        SharedPreferences sp = prefs(context);
        long last = sp.getLong("sync_lost_at", 0L);
        long now = System.currentTimeMillis();
        // 同一设备失联只提醒一次；恢复同步后会清掉标记。
        if (now - last < SYNC_LOST_MS) return;
        sp.edit().putLong("sync_lost_at", now).apply();

        String name = deviceName(context);
        long hours = Math.max(1, (now - lastSync) / 3600000L);
        post(context, ID_SYNC_LOST,
                name + " 长时间未同步",
                "已 " + hours + " 小时没有新数据，请检查设备是否没电/断开");
    }

    private static void post(Context context, int id, String title, String body) {
        try {
            PendingIntent pi = NotificationRouter.pendingFor(context,
                    NotificationRouter.TARGET_HEALTH_STATUS, id);
            Notification notification = new NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(R.drawable.ic_bell)
                    .setContentTitle(title)
                    .setContentText(body)
                    .setStyle(new NotificationCompat.BigTextStyle().bigText(body))
                    .setAutoCancel(true)
                    .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                    .setContentIntent(pi)
                    .build();
            NotificationManagerCompat.from(context).notify(id, notification);
        } catch (Throwable ignored) {
        }
    }

    private static String deviceName(Context context) {
        try {
            String name = WearableProfiles.currentDisplayName(context);
            return name == null || name.isEmpty() ? "智能穿戴设备" : name;
        } catch (Throwable ignored) {
            return "智能穿戴设备";
        }
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }
}
