package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONObject;

/**
 * 穿戴设备电量：唯一可信度判定入口（2026-12-12 用户强制）。
 *
 * <p>用户现场证据：首页/详情页长期显示「电量 86%」之类的高值，但设备已一周没充电，
 * 也多次一整天没有再上报过；用户据此判断"设备有电，只是 App 没同步"，
 * 进而把问题误判成同步故障。真实原因有三类：</p>
 * <ol>
 *   <li><b>取错字段</b>：厂商 SDK 的 {@code BatteryData} 同时有
 *       {@code getBatteryPercent()}（百分比）与 {@code getBatteryLevel()}（0–4 格电量档）。
 *       旧代码在 percent 为 0 时回退 level，于是"1 格"会被当成"1%"，而某些固件返回
 *       percent 恒为 0、level 恒为 3/4，就永远显示成"充电中/满电"的样子；</li>
 *   <li><b>旧值冒充当前值</b>：只存数值不存时间，读取失败时继续显示上次成功值；</li>
 *   <li><b>长期不掉电 + 长期不同步</b>：设备其实已失联/没电，但两个信号都没被合成判断。</li>
 * </ol>
 *
 * <p>本类把电量收敛为「值 + 读到时间 + 是否充电 + 是否百分比 + 是否长期不掉电」，
 * 并给出唯一展示结论 {@link #describe}。所有页面（首页、设备页、详情页）只允许用这里的结果，
 * 不允许各自 {@code store.battery()} 直接往 UI 上写。</p>
 */
public final class WearableBattery {

    /** 电量在这个时间内视为当前值（与前端 5 分钟硬规则同源）。 */
    public static final long FRESH_MS = 5 * 60 * 1000L;

    /** 超过这个时间没读到新电量：不许再显示成"当前电量"，必须标旧值。 */
    public static final long STALE_ALERT_MS = 30 * 60 * 1000L;

    /** 低于等于该值必须提醒充电。 */
    public static final int LOW_THRESHOLD = 10;

    /** 观察窗口：这么久内电量始终没有下降，且设备也没同步成功，就判为不可信。 */
    private static final long STUCK_WINDOW_MS = 24 * 60 * 60 * 1000L;

    /** 电量下降至少这么多个百分点才算"确实在掉电"（读数抖动不算）。 */
    private static final int DROP_THRESHOLD = 2;

    /** 数据来源：厂商 SDK 直读。 */
    public static final String SOURCE_SDK = "sdk";
    /** 后端设备档案（{@code device_meta.battery_percent}）。 */
    public static final String SOURCE_CLOUD = "cloud";

    public enum Level {
        /** 有读数且在 5 分钟内。 */
        FRESH,
        /** 有读数但已超过 5 分钟（30 分钟内仍可展示，需标注"较旧"）。 */
        AGING,
        /** 超过 30 分钟：只能标"旧值"，不得当作当前电量。 */
        STALE,
        /** 从未读到过电量。 */
        UNKNOWN,
        /**
         * 有数值但不可信：设备长期没同步却一直显示高电量，或读到的其实是
         * 0–4 格档位被当成百分比。UI 必须显式说"电量读数不可靠"。
         */
        SUSPECT
    }

    /** 一次电量快照（不可变）。 */
    public static final class Snapshot {
        public final int percent;
        public final long atMillis;
        public final boolean charging;
        /** SDK 报的是否百分比电量；false 表示只给了 0–4 格档位。 */
        public final boolean percentMode;
        /** 0–4 格档位；无则为 -1。 */
        public final int level;
        /** true 表示这是后端档案里的电量（可能比本地更旧）。 */
        public final boolean fromCloud;

        Snapshot(int percent, long atMillis, boolean charging, boolean percentMode,
                 int level, boolean fromCloud) {
            this.percent = percent;
            this.atMillis = atMillis;
            this.charging = charging;
            this.percentMode = percentMode;
            this.level = level;
            this.fromCloud = fromCloud;
        }

        public boolean hasValue() {
            return percent > 0 && percent <= 100;
        }

        public long ageMs() {
            return atMillis <= 0 ? Long.MAX_VALUE : Math.max(0L, System.currentTimeMillis() - atMillis);
        }
    }

    /** 展示结论：文案 key + 颜色语义 + 是否允许显示为当前值。 */
    public static final class Verdict {
        public final Level level;
        public final int percent;
        public final long atMillis;
        public final boolean charging;
        /** 是否能作为"当前电量"展示（false 时必须带旧值/不可靠提示）。 */
        public final boolean current;

        Verdict(Level level, int percent, long atMillis, boolean charging, boolean current) {
            this.level = level;
            this.percent = percent;
            this.atMillis = atMillis;
            this.charging = charging;
            this.current = current;
        }

        public boolean isLow() {
            return percent > 0 && percent <= LOW_THRESHOLD;
        }
    }

    private WearableBattery() {
    }

    /**
     * 读当前设备的电量快照：本地 SDK 值优先，本地没有时才用后端档案值。
     *
     * <p>注意：不允许把后端旧值当成"当前电量"——{@code fromCloud=true} 的快照
     * 只有在本地完全没有读数时才会被采用，且必然带 {@link Level#STALE}。</p>
     */
    public static Snapshot snapshot(Context context) {
        if (context == null) return new Snapshot(-1, 0L, false, false, -1, false);
        RingDeviceStore store = new RingDeviceStore(context);
        int percent = store.battery();
        long at = store.batteryAt();
        if (percent > 0 && percent <= 100 && at > 0) {
            return new Snapshot(percent, at, store.batteryCharging(), store.batteryPercentMode(),
                    store.batteryLevel(), false);
        }
        return new Snapshot(-1, 0L, false, false, -1, false);
    }

    /** 合并后端档案电量（只在本地完全无读数时采用）。 */
    public static Snapshot mergeCloud(Context context, Snapshot local, JSONObject cloudDevice) {
        if (local != null && local.hasValue()) return local;
        if (cloudDevice == null) return local;
        JSONObject meta = cloudDevice.optJSONObject("device_meta");
        if (meta == null) meta = cloudDevice;
        int percent = meta.optInt("battery_percent", -1);
        long at = WearableFreshness.toMillis(meta.optString("battery_at", ""));
        if (percent <= 0 || percent > 100) return local;
        return new Snapshot(percent, at, meta.optBoolean("battery_charging", false),
                meta.optBoolean("battery_percent_mode", true),
                meta.optInt("battery_level", -1), true);
    }

    /** 直接用给定值构造快照（供本地数据表兜底使用；调用方必须自己确认它仍是可信值）。 */
    public static Snapshot of(int percent, long atMillis, boolean charging) {
        return new Snapshot(percent, atMillis, charging, true, -1, false);
    }

    /**
     * 判定电量是否可信。
     *
     * @param snapshot        电量快照
     * @param lastSyncAtMillis 设备最近一次成功同步时间（0 = 从未）
     * @param batteryDropAtMillis 最近一次电量确实下降的时间（0 = 从未观察到下降）
     */
    public static Verdict evaluate(Snapshot snapshot, long lastSyncAtMillis,
                                   long batteryDropAtMillis) {
        return evaluate(snapshot, lastSyncAtMillis, batteryDropAtMillis, 0L);
    }

    /**
     * 判定电量是否可信（含"数值长期不变"识别）。
     *
     * <p>真机证据（IZ18，2026-12-12 16:49:07）：设备如实返回 {@code percent=84}、
     * {@code isPercent=true}、{@code powerModel=0}——字段没取错，但同一个 84 可以连续数天不变，
     * 而每次同步都会把 {@code battery_at} 刷成"刚刚"。所以只看"电量读到多久"永远判 fresh，
     * 这正是用户"一周没充电仍 80%+"的真实机制。这里额外用"同一数值已持续多久"来兜住。</p>
     *
     * @param sameSinceMillis 当前数值开始一直不变的时刻（0 = 未知，不参与判定）
     */
    public static Verdict evaluate(Snapshot snapshot, long lastSyncAtMillis,
                                   long batteryDropAtMillis, long sameSinceMillis) {
        if (snapshot == null || !snapshot.hasValue()) {
            return new Verdict(Level.UNKNOWN, -1, 0L, false, false);
        }
        long now = System.currentTimeMillis();
        long age = snapshot.atMillis <= 0 ? Long.MAX_VALUE : now - snapshot.atMillis;

        // 不可信第一类：只给了 0–4 格档位，数值一定是 1–4；这种"高电量"没有意义。
        if (!snapshot.percentMode && snapshot.level >= 0 && snapshot.level <= 4) {
            return new Verdict(Level.SUSPECT, snapshot.percent, snapshot.atMillis,
                    snapshot.charging, false);
        }
        // 不可信第二类：设备已经很久没成功同步，却仍显示高电量且从未观察到掉电。
        // 与后端 battery_status() 同一口径：`lastSyncAt <= 0`（从没同步过）与
        // `atMillis <= 0`（没有读到时间）**都不算**"失联证据"，否则刚配对/刚升级会误判。
        boolean deviceSilent = lastSyncAtMillis > 0 && now - lastSyncAtMillis > STUCK_WINDOW_MS;
        boolean neverDropped = batteryDropAtMillis <= 0;
        boolean dropAged = batteryDropAtMillis > 0 && now - batteryDropAtMillis > STUCK_WINDOW_MS;
        boolean agedOut = snapshot.atMillis > 0 && age > STUCK_WINDOW_MS;
        if (snapshot.percent >= 60 && (neverDropped || dropAged)
                && (deviceSilent || agedOut)) {
            return new Verdict(Level.SUSPECT, snapshot.percent, snapshot.atMillis,
                    snapshot.charging, false);
        }
        // 不可信第三类（真机新增）：数值连续长时间一模一样。
        // 充电中允许不变（会停在 100），所以只在非充电状态判定。
        boolean stuckValue = !snapshot.charging && sameSinceMillis > 0
                && now - sameSinceMillis > STUCK_WINDOW_MS;
        if (stuckValue && (neverDropped || dropAged)) {
            return new Verdict(Level.SUSPECT, snapshot.percent, snapshot.atMillis,
                    snapshot.charging, false);
        }
        if (age <= FRESH_MS) {
            return new Verdict(Level.FRESH, snapshot.percent, snapshot.atMillis,
                    snapshot.charging, true);
        }
        if (age <= STALE_ALERT_MS) {
            return new Verdict(Level.AGING, snapshot.percent, snapshot.atMillis,
                    snapshot.charging, false);
        }
        return new Verdict(Level.STALE, snapshot.percent, snapshot.atMillis,
                snapshot.charging, false);
    }

    /** 便捷入口：直接按本地存储判定（含"数值长期不变"）。 */
    public static Verdict evaluate(Context context) {
        if (context == null) return new Verdict(Level.UNKNOWN, -1, 0L, false, false);
        RingDeviceStore store = new RingDeviceStore(context);
        return evaluate(snapshot(context), store.lastSyncAt(), store.batteryDropAt(),
                store.batterySameSince());
    }

    /**
     * 统一展示文案（所有页面共用，不允许各自拼中文）。
     *
     * @param currentPrefix 正常值的标签（如"电量"）
     */
    public static String describe(Context context, Verdict verdict, String currentPrefix) {
        if (verdict == null) return unknownText(context);
        String prefix = currentPrefix == null || currentPrefix.isEmpty()
                ? context.getString(R.string.wearable_battery_label) : currentPrefix;
        switch (verdict.level) {
            case FRESH:
                return context.getString(R.string.wearable_battery_fmt, prefix, verdict.percent)
                        + (verdict.charging ? context.getString(R.string.wearable_battery_charging_suffix) : "");
            case AGING:
                return context.getString(R.string.wearable_battery_fmt, prefix, verdict.percent)
                        + context.getString(R.string.wearable_battery_aging_suffix);
            case STALE:
                return context.getString(R.string.wearable_battery_stale_fmt, prefix, verdict.percent,
                        WearableFreshness.format(verdict.atMillis));
            case SUSPECT:
                return context.getString(R.string.wearable_battery_suspect_fmt, prefix, verdict.percent);
            case UNKNOWN:
            default:
                return unknownText(context);
        }
    }

    public static String unknownText(Context context) {
        return context == null ? "--" : context.getString(R.string.wearable_battery_unknown);
    }

    /** 是否需要弹"请充电"提醒（只有可信的新鲜低电量才提醒，避免旧值误报）。 */
    public static boolean shouldWarnLow(Verdict verdict) {
        return verdict != null && verdict.isLow()
                && (verdict.level == Level.FRESH || verdict.level == Level.AGING);
    }
}
