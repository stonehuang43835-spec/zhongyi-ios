package com.lingdong.kangyang.voice;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import com.veepoo.protocol.VPOperateManager;
import com.veepoo.protocol.listener.base.IBleWriteResponse;
import com.veepoo.protocol.listener.data.IBatteryDataListener;
import com.veepoo.protocol.listener.data.IHeartDataListener;
import com.veepoo.protocol.listener.data.IOriginData3Listener;
import com.veepoo.protocol.listener.data.ISleepDataListener;
import com.veepoo.protocol.listener.data.ISpo2hDataListener;
import com.veepoo.protocol.listener.data.ISportDataListener;
import com.veepoo.protocol.listener.data.ITemptureDataListener;
import com.veepoo.protocol.listener.data.ITemptureDetectDataListener;
import com.veepoo.protocol.model.datas.BatteryData;
import com.veepoo.protocol.model.datas.HRVOriginData;
import com.veepoo.protocol.model.datas.HalfHourBpData;
import com.veepoo.protocol.model.datas.HalfHourRateData;
import com.veepoo.protocol.model.datas.HeartData;
import com.veepoo.protocol.model.datas.OriginData;
import com.veepoo.protocol.model.datas.OriginData3;
import com.veepoo.protocol.model.datas.OriginHalfHourData;
import com.veepoo.protocol.model.datas.SleepData;
import com.veepoo.protocol.model.datas.SleepPrecisionData;
import com.veepoo.protocol.model.datas.Spo2hData;
import com.veepoo.protocol.model.datas.Spo2hOriginData;
import com.veepoo.protocol.model.datas.SportData;
import com.veepoo.protocol.model.datas.TemptureData;
import com.veepoo.protocol.model.datas.TemptureDetectData;
import com.veepoo.protocol.model.datas.TimeData;
import com.veepoo.protocol.model.settings.ReadOriginSetting;
import com.veepoo.protocol.shareprence.VpSpGetUtil;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * 密码校验成功后读取 IZ18 的真实数据：电量、步数/能量/距离、睡眠、心率、血压、体温、血氧、HRV。
 *
 * <p>严格串行（厂商要求避免并发指令），顺序：
 * readBattery → readSportStep → readSleepData(今天) → readOriginDataSingleDay(今天)。
 * OriginData 是官方 v2 Demo（HealthDataReadOptActivity）用的读取方式，通过
 * {@link IOriginData3Listener} 拿 5 分钟原始数据 + 半小时聚合 + 血氧 + HRV。</p>
 *
 * <p>SDK 回调在 BLE 线程；本类统一切主线程通知 UI。读不到的部分跳过，不阻塞其它指标。</p>
 */
public final class RingReader {
    private static final String TAG = "RingReader";
    /** 关键生命周期同时打到 YuchengRing，便于与连接/密码流程对照（历史 tag "RingRead" 抓日志时一并过滤）。 */
    private static final String TAG_FLOW = "YuchengRing";
    private static final DateTimeFormatter ISO = DateTimeFormatter.ISO_OFFSET_DATE_TIME;
    /** 设备支持存储的天数参数（Demo 用设备能力值；这里取常见的 3 天，只读今天）。 */
    private static final int WATCH_DATA_DAY = 3;
    /** task-74：当前读数上下文，用于按 profile 能力位置展开读取。 */
    private static android.content.Context APP_CTX;

    /**
     * 同一时刻只允许一个读数会话。
     *
     * <p>原因：厂商 SDK 把睡眠读操作的状态放在单例里（listener、已收包列表、日偏移共用一份），
     * 两个会话并发发指令会互相覆盖 listener/清空包列表，典型表现是"有读进度、没有 onSleepDataChange"。
     * 页面手动读数（未置 RingAutoSync.running）与自动同步、密码回调重复触发都可能造成并发。</p>
     */
    private static final AtomicBoolean SESSION_ACTIVE = new AtomicBoolean(false);
    private static volatile long sessionActiveSince;
    /** 会话异常未释放标记时的兜底超时（读数整体超时是 150s，这里留余量）。 */
    private static final long SESSION_STALE_MS = 200_000L;
    private static final java.util.concurrent.atomic.AtomicInteger SESSION_SEQ =
            new java.util.concurrent.atomic.AtomicInteger();

    public interface Listener {
        /** 电量百分比（主线程）；-1 表示未读到。 */
        void onBattery(int percent);

        /** 读数完成，metrics 为后端 ingest 可直接使用的数组（主线程）。 */
        void onReady(JSONArray metrics, String summary);

        /** 全部失败（主线程）。 */
        void onError(String message);
    }

    private RingReader() {
    }

    public static void read(Context context, VPOperateManager veepoo, Listener listener) {
        read(context, veepoo, listener, false);
    }

    /**
     * @param manual true = 用户在智能穿戴设备页点「立即读取并同步」（允许做实时点测，耗时换取准确）；
     *               false = 后台/启动自动同步（实时点测按 10 分钟新鲜度门控，避免频繁点测耗电）。
     */
    public static void read(Context context, VPOperateManager veepoo, Listener listener, boolean manual) {
        APP_CTX = context == null ? null : context.getApplicationContext();
        if (veepoo == null) {
            listener.onError("Veepoo SDK 未初始化");
            return;
        }
        final long now = System.currentTimeMillis();
        if (SESSION_ACTIVE.get() && now - sessionActiveSince < SESSION_STALE_MS) {
            // 并发会话会踩坏 SDK 单例里的睡眠读状态，直接拒绝（复用既有提示文案，不新增 UI 文案）。
            Log.w(TAG, "session rejected: previous session active ageMs=" + (now - sessionActiveSince)
                    + " caller=" + callerTag());
            listener.onError("上一次同步尚未完成…");
            return;
        }
        if (SESSION_ACTIVE.get()) {
            Log.w(TAG, "session stale reset ageMs=" + (now - sessionActiveSince) + " caller=" + callerTag());
        }
        SESSION_ACTIVE.set(true);
        sessionActiveSince = now;
        new Session(context, veepoo, listener, manual).start();
    }

    /** 只用于日志：区分是智能穿戴设备页手动读数还是启动/后台自动同步发起的会话。 */
    private static String callerTag() {
        StackTraceElement[] stack = Thread.currentThread().getStackTrace();
        final String self = RingReader.class.getName();
        for (StackTraceElement element : stack) {
            String cls = element.getClassName();
            if (cls == null) continue;
            // task-11：过滤 JDK/Android 框架帧（Thread.getStackTrace 的 VMStack 等）与 RingReader 自身/内部类，
            // 只保留真正的业务调用方。
            if (cls.startsWith("java.") || cls.startsWith("jdk.") || cls.startsWith("android.")
                    || cls.startsWith("com.android.") || cls.startsWith("dalvik.")
                    || cls.startsWith(self)) {
                continue;
            }
            int dot = cls.lastIndexOf('.');
            return (dot >= 0 ? cls.substring(dot + 1) : cls) + "#" + element.getMethodName();
        }
        return "unknown";
    }

    /**
     * 睡眠相关能力位快照（只含设备能力，不含个人信息）。
     *
     * <p>SDK 用 {@code VpSpGetUtil.isSupportPreciseSleep()}（SP key {@code is_have_function_precise_sleep}）
     * 决定用普通睡眠解析器还是精准睡眠解析器；标志与设备实际包格式不一致时会出现
     * "有读进度、只有 onReadSleepComplete、没有 onSleepDataChange"。日志主要用于区分这种情况。</p>
     */
    private static String sleepCapsText(Context context) {
        String precise;
        try {
            precise = VpSpGetUtil.getVpSpVariInstance(context).isSupportPreciseSleep() ? "1" : "0";
        } catch (Throwable e) {
            precise = "-1(" + e.getClass().getSimpleName() + ")";
        }
        return "preciseSleep=" + precise + " watchDataDay=" + WATCH_DATA_DAY
                + " caps=" + (RingCapabilities.dump == null || RingCapabilities.dump.isEmpty()
                ? "none" : RingCapabilities.dump);
    }

    private static final class Session {
        private final int sessionId = SESSION_SEQ.incrementAndGet();
        private final long sessionStartMs = System.currentTimeMillis();
        private final Context context;
        private final VPOperateManager veepoo;
        private final Listener listener;
        private final Handler main = new Handler(Looper.getMainLooper());
        /** true=用户手动「立即读取并同步」；false=后台/启动自动同步。 */
        private final boolean manual;
        /** 手环（C16/Smart band）：走点测链路，不读 origin 的血压/HRV/压力等估算包。 */
        private final boolean bandMode;

        private int batteryPercent = -1;
        /** 厂商报的电量档位 0–4 与是否百分比/充电中；用于电量可信度判定。 */
        private int batteryLevel = -1;
        private boolean batteryPercentMode = true;
        private boolean batteryCharging;
        private int steps = -1;
        private double kcal = -1;
        private double distance = -1;
        private int sleepMinutes = -1;
        private String sleepDate;
        /** 睡眠上报时间：睡眠日期+醒来时间（可解析时用），解析失败为 null → 回退今天 00:00。 */
        private String sleepMeasuredAt;
        private int deepSleepMinutes = -1;
        private int lightSleepMinutes = -1;
        private int wakeCount = -1;
        /** 快速眼动分钟数：仅精准睡眠曲线可得；普通睡眠或无法判断时为 -1（不展示）。 */
        private int remSleepMinutes = -1;
        private int sleepQuality = -1;
        private String sleepDown;
        private String sleepUp;
        private int heartRate = -1;
        private String heartRateTime;
        private int bpHigh = -1;
        private int bpLow = -1;
        private String bpTime;
        private double temperature = -1;
        private String temperatureTime;
        private int spo2 = -1;
        private String spo2Time;
        private int hrv = -1;
        private String hrvTime;
        private int stress = -1;
        private String stressTime;
        private double met = -1;
        private String metTime;
        /** 手环（C16）步数改用 origin 5 分钟包的 stepValue 累加：readSportStep 在该固件只返回"部分计数"。 */
        private int originSteps = -1;
        private double originKcal = -1;
        private double originDistance = -1;
        private int originSlotCount;
        /** 绑定日口径：只统计"绑定之后"的 origin 区间累计，忽略绑定前设备里遗留的历史步数。 */
        private int originStepsAfterBound;
        private double originKcalAfterBound;
        private double originDistanceAfterBound;
        /** 本机/账号开始拥有该设备的时间；bindToday=true 时当日累计用"绑定后增量"口径。 */
        private long boundAtMs;
        private boolean bindToday;
        /** 是否本次为实时点测值（true 时时间=测量时刻，可视为"此刻"而非历史槽）。 */
        private boolean heartRateMeasured;
        private boolean spo2Measured;
        private boolean temperatureMeasured;
        /** 点测步骤超时（不 abort 会话，失败即跳过该指标）。 */
        private static final int MEASURE_TIMEOUT_MS = 18000;
        /** 血氧点测在 C16 上偶发"raw=0/state=OPEN"需要更长时间出值（实测 20-45s）。 */
        private static final int MEASURE_SPO2_TIMEOUT_MS = 40000;
        private static final long MEASURE_FRESH_MS = 10 * 60 * 1000L;
        private Runnable measureTimeout;
        private int spo2Retries;

        /**
         * 睡眠读取的日偏移顺序：0=今天（昨夜睡眠通常记在今天）→1=昨天→2=前天。
         *
         * <p>真机证据（1.5.170，2026-11-28 06:46）：day=1 返回的是 2026-11-27 12:49–13:14 的 25 分钟午睡，
         * 不是 11-27 夜里→11-28 早上的整夜睡眠。旧逻辑"day=1 有数据就停"会永远只拿到午睡，
         * 因此现在**三天都读**，再在全部睡眠段里挑"醒来时间最新"的一段（见 {@link #pickSleep}），
         * 并在日志里打出每天的 allSleepTime/getDate/down/up，便于真机判定"设备没记昨夜"还是"day 选错"。</p>
         */
        private static final int[] SLEEP_DAYS = {0, 1, 2};
        private int sleepAttempt;
        /** 失败快速退出 / 单步看门狗的共享状态（task-8：不再空等 150s）。 */
        private static final int STEP_TIMEOUT_MS = 15000;
        private static final int SLEEP_DAY_TIMEOUT_MS = 20000;
        private static final int ORIGIN_STALL_TIMEOUT_MS = 30000;
        private static final int SESSION_TIMEOUT_MS = 120000;
        private Runnable stepWatchdog;
        private volatile String stepName = "none";
        private volatile long stepStartMs;
        private volatile String abortReason;
        private volatile boolean finished;
        /** 诊断计数：SDK 回调次数/包数/耗时，用于区分"设备无数据"和"解析器丢弃"。 */
        private int sleepDataCallbacks;
        private int sleepProgressPackets;
        private int sleepCompleteCallbacks;
        private int sleepSegmentsSeen;
        private long sleepBestUpMs = Long.MIN_VALUE;
        private long sleepAttemptStartMs;
        private int lastSleepProgressPct = -1;

        Session(Context context, VPOperateManager veepoo, Listener listener, boolean manual) {
            this.context = context.getApplicationContext();
            this.veepoo = veepoo;
            this.listener = listener;
            this.manual = manual;
            this.bandMode = WearableProfiles.isBandDevice(this.context);
        }

        void start() {
            try {
                RingDeviceStore store = new RingDeviceStore(context);
                boundAtMs = store.boundAt();
                bindToday = boundAtMs > 0 && isSameLocalDay(boundAtMs, System.currentTimeMillis());
            } catch (Throwable e) {
                boundAtMs = 0;
                bindToday = false;
            }
            Log.i(TAG, "session#" + sessionId + " start elapsedMs=0 bandMode=" + bandMode + " manual=" + manual
                    + " boundAt=" + boundAtMs + " bindToday=" + bindToday
                    + " " + sleepCapsText(context) + " caller=" + callerTag());
            Log.i(TAG_FLOW, "RingReader session#" + sessionId + " start bandMode=" + bandMode + " manual=" + manual
                    + " " + sleepCapsText(context));
            // 整会话看门狗：120s 未完成 → abort（fail-fast 路径，RingAutoSync 会断开+退避）。
            main.postDelayed(() -> {
                if (!finished) abort("session timeout " + SESSION_TIMEOUT_MS + "ms");
            }, SESSION_TIMEOUT_MS);
            readBattery();
        }

        /**
         * 开始一步并挂单步看门狗。任意一步超时都会 abort 整个会话，不再空等。
         * 必须在主线程调用（读链都在 main 上串行）。
         */
        private synchronized void beginStep(String name, int timeoutMs) {
            clearStepWatchdogLocked();
            stepName = name;
            stepStartMs = System.currentTimeMillis();
            stepWatchdog = () -> abort("step timeout: " + name + " >" + timeoutMs + "ms");
            main.postDelayed(stepWatchdog, timeoutMs);
            Log.d(TAG, "session#" + sessionId + " step=" + name + " start timeoutMs=" + timeoutMs
                    + " elapsedMs=" + elapsed());
        }

        /** 本步有进展（origin 分包/进度回调）时重置停滞看门狗。可从 SDK 回调线程调用。 */
        private synchronized void touchStep(int timeoutMs) {
            if (finished || stepWatchdog == null) return;
            main.removeCallbacks(stepWatchdog);
            stepWatchdog = () -> abort("step stalled: " + stepName + " >" + timeoutMs + "ms");
            main.postDelayed(stepWatchdog, timeoutMs);
        }

        private synchronized void endStep(String name) {
            clearStepWatchdogLocked();
            Log.d(TAG, "session#" + sessionId + " step=" + name + " done stepMs="
                    + (System.currentTimeMillis() - stepStartMs) + " elapsedMs=" + elapsed());
        }

        private synchronized void clearStepWatchdogLocked() {
            if (stepWatchdog != null) {
                main.removeCallbacks(stepWatchdog);
                stepWatchdog = null;
            }
        }

        /**
         * 失败快速退出：write 返回非 0 / 单步超时 / 整会话超时都走这里。
         * 立即以失败结束会话（不带上半截指标），RingAutoSync 收到 onError 后断开连接并进入退避。
         */
        private void abort(String reason) {
            synchronized (this) {
                if (finished) return;
                abortReason = reason;
            }
            Log.w(TAG, "session#" + sessionId + " ABORT reason=" + reason
                    + " elapsedMs=" + elapsed() + " lastStep=" + stepName
                    + " stepElapsedMs=" + (System.currentTimeMillis() - stepStartMs));
            finish("读数中断：" + reason);
        }

        private void readBattery() {
            if (finished) return;
            beginStep("battery", STEP_TIMEOUT_MS);
            Log.d(TAG, "session#" + sessionId + " readBattery send elapsedMs=" + elapsed());
            try {
                veepoo.readBattery(write("battery"), new IBatteryDataListener() {
                    @Override public void onDataChange(BatteryData data) {
                        if (finished) return;
                        endStep("battery");
                        if (data != null) {
                            boolean percentMode = data.isPercent()
                                    || (data.getBatteryPercent() > 0 && data.getBatteryPercent() <= 100);
                            int rawPercent = data.getBatteryPercent();
                            int rawLevel = data.getBatteryLevel();
                            // 2026-12-12 电量事故根因：旧代码在 percent 无效时回退 getBatteryLevel()，
                            // 而 level 是 0–4 的"格数"。于是"3 格"被当成"3%"或"80%"被当成当前值，
                            // 用户看到一周没充电仍显示 80% 以上，误判为"设备有电只是同步坏了"。
                            // 现在必须严格区分：level 只在明确无百分比时作为"档位"记录，绝不冒充百分比。
                            int percent = -1;
                            if (rawPercent > 0 && rawPercent <= 100) {
                                percent = rawPercent;
                            } else if (rawLevel > 4 && rawLevel <= 100) {
                                // 极少数固件把百分比塞进 level 字段：只有明显超过 4 才当成百分比。
                                percent = rawLevel;
                                percentMode = true;
                            }
                            if (percent > 0) {
                                batteryPercent = percent;
                                batteryPercentMode = percentMode;
                            }
                            if (rawLevel >= 0 && rawLevel <= 4) batteryLevel = rawLevel;
                            // powerModel/state：0=正常 1=充电中（不同固件语义略有差异，两者取并集）。
                            batteryCharging = data.getPowerModel() == 1 || data.getState() == 1;
                            Log.i(TAG, "battery raw percent=" + rawPercent + " level=" + rawLevel
                                    + " isPercent=" + data.isPercent() + " powerModel=" + data.getPowerModel()
                                    + " state=" + data.getState() + " low=" + data.isLowBattery()
                                    + " -> used=" + batteryPercent + " percentMode=" + batteryPercentMode
                                    + " charging=" + batteryCharging);
                        }
                        main.post(() -> listener.onBattery(batteryPercent));
                        main.postDelayed(() -> { if (!finished) readSport(); }, 300);
                    }
                });
            } catch (Throwable e) {
                Log.e(TAG, "readBattery failed", e);
                abort("readBattery exception: " + e.getClass().getSimpleName());
            }
        }

        private void readSport() {
            if (finished) return;
            beginStep("sport", STEP_TIMEOUT_MS);
            Log.d(TAG, "session#" + sessionId + " readSportStep send elapsedMs=" + elapsed());
            try {
                veepoo.readSportStep(write("sport"), new ISportDataListener() {
                    @Override public void onSportDataChange(SportData data) {
                        if (finished) return;
                        endStep("sport");
                        if (data != null) {
                            Log.d(TAG, "sport raw steps=" + data.getStep() + " kcal=" + data.getKcal()
                                    + " dis=" + data.getDis());
                            if (data.getStep() >= 0) steps = data.getStep();
                            if (data.getKcal() >= 0) kcal = data.getKcal();
                            if (data.getDis() >= 0) distance = data.getDis();
                            Log.i(TAG, "session#" + sessionId + " sport steps=" + steps + " kcal=" + kcal + " dis=" + distance);
                        }
                        main.postDelayed(() -> { if (!finished) readSleep(); }, 300);
                    }
                });
            } catch (Throwable e) {
                Log.e(TAG, "readSportStep failed", e);
                abort("readSportStep exception: " + e.getClass().getSimpleName());
            }
        }

        private void readSleep() {
            sleepAttempt = 0;
            sleepDataCallbacks = 0;
            sleepProgressPackets = 0;
            sleepCompleteCallbacks = 0;
            sleepSegmentsSeen = 0;
            sleepBestUpMs = Long.MIN_VALUE;
            Log.i(TAG, "session#" + sessionId + " sleep begin days=" + Arrays.toString(SLEEP_DAYS)
                    + " watchDataDay=" + WATCH_DATA_DAY + " elapsedMs=" + elapsed());
            trySleepRead();
        }

        /**
         * 睡眠读取链：day=0（今天）→1（昨天）→2（前天），每天单天读取并带 20s 单天看门狗；
         * **三天都读完**后从所有睡眠段里挑醒来时间最新的一段（{@link #pickSleep}）。
         *
         * <p>为什么不再"拿到就停"：真机 1.5.170 在 day=1 只拿到 25 分钟午睡（2026-11-27 12:49–13:14），
         * 若昨夜整夜睡眠记在 day=0，旧逻辑会永远取到午睡。</p>
         *
         * <p>SDK 语义（vpprotocol-2.3.97.15 反编译确认）：单天读取结束时一定会回调
         * {@code onReadSleepComplete}，即使该天没有任何睡眠记录；所以"complete"不能当作"有数据"，
         * 有数据必须看 {@code onSleepDataChange} 的 allSleepTime。</p>
         *
         * <p>task-8：单天 20s 没读完 → abort 整个会话（不再"看门狗到点读下一天"，
         * 因为那会在假连接上反复发指令）。</p>
         */
        private void trySleepRead() {
            if (finished) return;
            if (sleepAttempt >= SLEEP_DAYS.length) {
                endStep("sleep all days");
                if (sleepMinutes <= 0) {
                    Log.w(TAG, "session#" + sessionId + " sleep all day offsets empty (dataCallbacks=" + sleepDataCallbacks
                            + " progressPackets=" + sleepProgressPackets
                            + " completes=" + sleepCompleteCallbacks + " elapsedMs=" + elapsed() + ")");
                } else {
                    Log.i(TAG, "session#" + sessionId + " sleep resolved segments=" + sleepSegmentsSeen
                            + " date=" + sleepDate + " minutes=" + sleepMinutes
                            + " deep=" + deepSleepMinutes + " light=" + lightSleepMinutes
                            + " wake=" + wakeCount + " quality=" + sleepQuality
                            + " down=" + sleepDown + " up=" + sleepUp
                            + " measuredAt=" + sleepMeasuredAt
                            + " days=" + Arrays.toString(SLEEP_DAYS) + " elapsedMs=" + elapsed());
                }
                main.postDelayed(() -> { if (!finished) readAfterSleep(); }, 300);
                return;
            }
            final int day = SLEEP_DAYS[sleepAttempt++];
            sleepAttemptStartMs = System.currentTimeMillis();
            beginStep("sleep day=" + day, SLEEP_DAY_TIMEOUT_MS);
            Log.i(TAG, "session#" + sessionId + " sleep attempt " + sleepAttempt + "/" + SLEEP_DAYS.length
                    + " day=" + day + " watchDataDay=" + WATCH_DATA_DAY
                    + " preciseSleep=" + preciseSleepFlag() + " elapsedMs=" + elapsed());
            try {
                veepoo.readSleepDataSingleDay(write("sleep day=" + day), new ISleepDataListener() {
                    @Override public void onSleepDataChange(String date, SleepData data) {
                        if (finished) return;
                        sleepDataCallbacks++;
                        touchStep(SLEEP_DAY_TIMEOUT_MS);
                        if (data == null) {
                            Log.w(TAG, "session#" + sessionId + " sleep data #" + sleepDataCallbacks + " dayParam=" + date + " data=null");
                            return;
                        }
                        int minutes = data.getAllSleepTime();
                        String line = data.getSleepLine();
                        Log.i(TAG, "session#" + sessionId + " sleep data #" + sleepDataCallbacks + " dayParam=" + date
                                + " date=" + data.getDate()
                                + " type=" + data.getClass().getSimpleName()
                                + " allSleepTime=" + minutes
                                + " deep=" + data.getDeepSleepTime()
                                + " light=" + data.getLowSleepTime()
                                + " wakeCount=" + data.getWakeCount()
                                + " quality=" + data.getSleepQulity()
                                + " down=" + timeHm(data.getSleepDown())
                                + " up=" + timeHm(data.getSleepUp())
                                + " upEpochMs=" + upEpochMs(data.getSleepUp())
                                + " lineLen=" + (line == null ? -1 : line.length()));
                        // -1/0 一律视为该天无数据，不当作 0 小时上报。
                        if (minutes <= 0) {
                            Log.w(TAG, "session#" + sessionId + " sleep data #" + sleepDataCallbacks
                                    + " dropped: allSleepTime<=0 (deep=" + data.getDeepSleepTime()
                                    + " light=" + data.getLowSleepTime()
                                    + " quality=" + data.getSleepQulity() + ")");
                            return;
                        }
                        pickSleep(date, data, minutes, parseRemMinutes(data, line, minutes));
                    }

                    @Override public void onSleepProgress(float progress) {
                        if (finished) return;
                        touchStep(SLEEP_DAY_TIMEOUT_MS);
                        int pct = Math.round(progress * 100);
                        if (pct != lastSleepProgressPct) {
                            lastSleepProgressPct = pct;
                            Log.d(TAG, "session#" + sessionId + " sleep progress day=" + day + " " + pct + "%");
                        }
                    }

                    @Override public void onSleepProgressDetail(String date, int position) {
                        if (finished) return;
                        touchStep(SLEEP_DAY_TIMEOUT_MS);
                        sleepProgressPackets++;
                        if (sleepProgressPackets <= 5 || sleepProgressPackets % 50 == 0) {
                            Log.d(TAG, "session#" + sessionId + " sleep packet #" + sleepProgressPackets + " day=" + day
                                    + " arg0=" + date + " arg1=" + position);
                        }
                    }

                    @Override public void onReadSleepComplete() {
                        if (finished) return;
                        sleepCompleteCallbacks++;
                        Log.i(TAG, "session#" + sessionId + " sleep day=" + day + " complete elapsedMs="
                                + (System.currentTimeMillis() - sleepAttemptStartMs)
                                + " dataCallbacks=" + sleepDataCallbacks
                                + " progressPackets=" + sleepProgressPackets
                                + " keptMinutes=" + sleepMinutes + " keptDate=" + sleepDate
                                + " keptUp=" + sleepUp + " segments=" + sleepSegmentsSeen);
                        endStep("sleep day=" + day);
                        // 不再"有数据就停"：继续读下一天，最后按醒来时间挑最新的一段。
                        trySleepRead();
                    }
                }, day, WATCH_DATA_DAY);
            } catch (Throwable e) {
                Log.e(TAG, "readSleepDataSingleDay day=" + day + " failed", e);
                abort("readSleepDataSingleDay exception day=" + day + ": " + e.getClass().getSimpleName());
            }
        }

        /**
         * 在全部睡眠段里挑"醒来时间最新"的一段（同一时间则取时长更长的一段）。
         *
         * <p>昨天午睡 vs 昨夜整夜睡眠：午睡醒来时间在昨天下午，整夜睡眠醒来时间在今天早上 →
         * 取醒来时间最新的即可拿到整夜睡眠。设备时间不可信（up<2020 或与手机差 >36h）时
         * {@link #upEpochMs(TimeData)} 返回 Long.MIN_VALUE，此时退化为"保留第一条有效记录"。</p>
         */
        private void pickSleep(String dayParam, SleepData data, int minutes, int remMinutes) {
            sleepSegmentsSeen++;
            long upMs = upEpochMs(data.getSleepUp());
            String d = sleepDateFor(dayParam, data);
            boolean first = sleepMinutes <= 0;
            // 先按睡眠日期判断新旧，再按醒来时间挑同一天的最新段。
            // 只看 upEpochMs 时，设备日期/时间不可信的“今天”段会被昨天可解析的段覆盖。
            boolean newerDate = sleepDate == null || d.compareTo(sleepDate) > 0;
            boolean sameDate = sleepDate != null && d.equals(sleepDate);
            boolean replace = first || newerDate
                    || (sameDate && (upMs > sleepBestUpMs
                    || (upMs == sleepBestUpMs && minutes > sleepMinutes)));
            if (!replace) {
                Log.i(TAG, "session#" + sessionId + " sleep segment skipped (older) dayParam=" + dayParam
                        + " date=" + d + " minutes=" + minutes
                        + " up=" + timeHm(data.getSleepUp()) + " upEpochMs=" + upMs
                        + " keptDate=" + sleepDate + " keptMinutes=" + sleepMinutes + " keptUp=" + sleepUp);
                return;
            }
            sleepDate = d;
            sleepMinutes = minutes;
            deepSleepMinutes = data.getDeepSleepTime();
            lightSleepMinutes = data.getLowSleepTime();
            wakeCount = data.getWakeCount();
            remSleepMinutes = remMinutes;
            sleepQuality = data.getSleepQulity();
            sleepDown = timeHm(data.getSleepDown());
            sleepUp = timeHm(data.getSleepUp());
            sleepBestUpMs = upMs;
            sleepMeasuredAt = sleepMeasuredAt(data, d);
            Log.i(TAG, "session#" + sessionId + " sleep segment picked dayParam=" + dayParam
                    + " date=" + sleepDate + " minutes=" + minutes
                    + " deep=" + deepSleepMinutes + " light=" + lightSleepMinutes
                    + " rem=" + remSleepMinutes
                    + " down=" + sleepDown + " up=" + sleepUp + " upEpochMs=" + upMs
                    + " measuredAt=" + sleepMeasuredAt
                    + " newerDate=" + newerDate + " replace=" + (!first));
        }

        /**
         * 解析精准睡眠曲线中的快速眼动（REM）分钟数。
         *
         * <p>精准睡眠（{@link SleepPrecisionData} / {@code preciseSleep=1}）曲线每个字符 1 分钟：
         * 0 深睡、1 浅睡、2 快速眼动、3 失眠、4 苏醒；普通睡眠每个字符 5 分钟，2 表示苏醒，
         * 因此普通睡眠不能把 2 当 REM。返回 -1 表示"没有 REM 数据/不适用"，UI 不展示。</p>
         */
        private int parseRemMinutes(SleepData data, String line, int totalMinutes) {
            if (line == null || line.isEmpty()) return -1;
            boolean precision;
            if (data instanceof SleepPrecisionData) {
                precision = true;
            } else if (totalMinutes > 0 && line.length() > 0) {
                // 数据是父类时用曲线长度反推：1 分钟/点(精准) vs 5 分钟/点(普通)，
                // 取更接近 allSleepTime 的刻度，避免把普通曲线的“2=苏醒”误当 REM。
                long precisionDiff = Math.abs((long) line.length() - totalMinutes);
                long normalDiff = Math.abs((long) line.length() * 5 - totalMinutes);
                precision = precisionDiff <= normalDiff;
            } else {
                precision = preciseSleepFlag() == 1;
            }
            if (!precision) return -1;
            int rem = 0;
            for (int i = 0; i < line.length(); i++) {
                if (line.charAt(i) == '2') rem++;
            }
            Log.i(TAG, "session#" + sessionId + " sleep REM parsed=" + rem
                    + " min (line=" + line.length() + " total=" + totalMinutes
                    + " precision=" + precision + ")");
            return rem;
        }

        /** 设备回调的 day 参数可能是 0/1/2，也可能是日期；统一成本地 yyyy-MM-dd。 */
        private static String sleepDateFor(String dayParam, SleepData data) {
            String raw = data == null ? null : data.getDate();
            if (isYmd(raw)) return raw;
            try {
                int offset = Integer.parseInt(dayParam);
                if (offset >= 0 && offset <= 7) {
                    return java.time.LocalDate.now().minusDays(offset).toString();
                }
            } catch (Throwable ignored) {
            }
            return raw == null ? "" : raw;
        }

        private static boolean isYmd(String value) {
            return value != null && value.matches("\\d{4}-\\d{2}-\\d{2}");
        }


        /** 体温回退：读设备体温历史（IZ18 origin 包体温恒为 0，用这个补）。 */
        private void readTemperatureHistory() {
            // IZ18 能力不支持体温；厂商 SDK 的 readTemptureDataBySetting 在门控不通过时会直接弹
            // 英文 Toast「This feature is not supported」。能力已知且不支持时直接跳过，避免打扰用户。
            if (RingCapabilities.known && !RingCapabilities.temperatureSupported) {
                Log.i(TAG, "temperature unsupported by device, skip history read");
                finish(null);
                return;
            }
            final boolean[] done = {false};
            Runnable timeout = () -> {
                if (done[0]) return;
                done[0] = true;
                Log.w(TAG, "temperature history timeout");
                finish(null);
            };
            main.postDelayed(timeout, 20000);
            try {
                veepoo.readTemptureDataBySetting(write("temperatureHistory", false), new ITemptureDataListener() {
                    @Override public void onTemptureDataListDataChange(List<TemptureData> list) {
                        if (list == null) return;
                        for (int i = list.size() - 1; i >= 0; i--) {
                            TemptureData t = list.get(i);
                            if (t == null) continue;
                            double value = t.getTempture();
                            if (!validTemperature(value)) continue;
                            temperature = Math.round(value * 10) / 10.0;
                            temperatureTime = timeIsoSafe(t.getmTime());
                            break;
                        }
                        Log.i(TAG, "session#" + sessionId + " temperature history list=" + list.size() + " temp=" + temperature);
                    }

                    @Override public void onReadOriginProgressDetail(int day, String date, int allPackage, int currentPackage) {
                    }

                    @Override public void onReadOriginProgress(float progress) {
                    }

                    @Override public void onReadOriginComplete() {
                        if (done[0]) return;
                        done[0] = true;
                        main.removeCallbacks(timeout);
                        finish(null);
                    }

                    @Override public void onReadTimeout(int day) {
                        if (done[0]) return;
                        done[0] = true;
                        main.removeCallbacks(timeout);
                        Log.w(TAG, "temperature history read timeout day=" + day);
                        finish(null);
                    }
                }, new ReadOriginSetting(0, 1, true, WATCH_DATA_DAY));
            } catch (Throwable e) {
                Log.e(TAG, "readTemptureDataBySetting failed", e);
                done[0] = true;
                main.removeCallbacks(timeout);
                finish(null);
            }
        }

        private void readAfterSleep() {
            if (finished) return;
            if (bandMode) {
                // 手环：origin 包里的血压/HRV/压力是周期估算（不可信），但 stepValue/calValue/disValue 是
                // 每 5 分钟的步数/热量/距离增量，累加即为当日真实累计 → 仍读 origin，只取累计指标。
                readOriginToday();
                return;
            }
            readOriginToday();
        }

        /** 点测启动：只挂"到点进入下一步"的定时器，失败不 abort 整个会话（步数/睡眠仍要上报）。 */
        private void beginMeasure(String name, Runnable onTimeout) {
            beginMeasure(name, MEASURE_TIMEOUT_MS, onTimeout);
        }

        private void beginMeasure(String name, int timeoutMs, Runnable onTimeout) {
            cancelMeasureTimeout();
            Log.d(TAG, "session#" + sessionId + " " + name + " start timeoutMs=" + timeoutMs
                    + " elapsedMs=" + elapsed());
            measureTimeout = () -> {
                if (finished) return;
                Log.w(TAG, "session#" + sessionId + " " + name + " timeout");
                if (onTimeout != null) onTimeout.run();
            };
            main.postDelayed(measureTimeout, timeoutMs);
        }

        private void endMeasure(String name) {
            cancelMeasureTimeout();
            Log.i(TAG, "session#" + sessionId + " " + name + " done elapsedMs=" + elapsed());
        }

        private void cancelMeasureTimeout() {
            if (measureTimeout != null) {
                main.removeCallbacks(measureTimeout);
                measureTimeout = null;
            }
        }

        private void startMeasureHeart() {
            if (finished) return;
            if (RingCapabilities.known && !RingCapabilities.heartDetectSupported) {
                Log.i(TAG, "session#" + sessionId + " heart detect unsupported, skip");
                startMeasureSpo2();
                return;
            }
            beginMeasure("measureHeart", this::startMeasureSpo2);
            final IHeartDataListener l = data -> {
                if (finished || data == null) return;
                int value = data.getData();
                Log.d(TAG, "session#" + sessionId + " measureHeart raw=" + value + " status=" + data.getHeartStatus());
                if (!validHeartRate(value)) return;
                heartRate = value;
                heartRateMeasured = true;
                heartRateTime = OffsetDateTime.now().format(ISO);
                try {
                    veepoo.stopDetectHeart(write("stopHeart", false));
                } catch (Throwable ignored) {
                }
                endMeasure("measureHeart");
                main.postDelayed(() -> { if (!finished) startMeasureSpo2(); }, 300);
            };
            try {
                veepoo.startDetectHeart(write("measureHeart", false), l);
            } catch (Throwable e) {
                Log.w(TAG, "startDetectHeart failed", e);
                endMeasure("measureHeart");
                startMeasureSpo2();
            }
        }

        private void startMeasureSpo2() {
            startMeasureSpo2(MEASURE_SPO2_TIMEOUT_MS);
        }

        private void startMeasureSpo2(int timeoutMs) {
            if (finished) return;
            if (RingCapabilities.known && !RingCapabilities.spo2DetectSupported) {
                Log.i(TAG, "session#" + sessionId + " spo2 detect unsupported, skip");
                startMeasureTemperature();
                return;
            }
            beginMeasure("measureSpo2", timeoutMs,
                    () -> { if (manual && spo2Retries < 1) startMeasureSpo2Retry(); else startMeasureTemperature(); });
            final ISpo2hDataListener[] holder = new ISpo2hDataListener[1];
            holder[0] = data -> {
                if (finished || data == null) return;
                Log.d(TAG, "session#" + sessionId + " measureSpo2 raw=" + data.getValue()
                        + " checking=" + data.isChecking() + " state=" + data.getSpState());
                if (data.isChecking()) return;
                int value = data.getValue();
                if (value < 70 || value > 100) return;
                spo2 = value;
                spo2Measured = true;
                spo2Time = OffsetDateTime.now().format(ISO);
                try {
                    veepoo.stopDetectSPO2H(write("stopSpo2", false), holder[0]);
                } catch (Throwable ignored) {
                }
                endMeasure("measureSpo2");
                main.postDelayed(() -> { if (!finished) startMeasureTemperature(); }, 300);
            };
            try {
                veepoo.startDetectSPO2H(write("measureSpo2", false), holder[0]);
            } catch (Throwable e) {
                Log.w(TAG, "startDetectSPO2H failed", e);
                endMeasure("measureSpo2");
                startMeasureTemperature();
            }
        }

        /** 血氧点测在 C16 上偶发无回调：手动同步时重试一次（先停旧检测），仍失败则进入下一步。 */
        private void startMeasureSpo2Retry() {
            if (finished) return;
            spo2Retries++;
            Log.i(TAG, "session#" + sessionId + " measureSpo2 retry #" + spo2Retries);
            cancelMeasureTimeout();
            try {
                veepoo.stopDetectSPO2H(write("stopSpo2Retry", false), null);
            } catch (Throwable ignored) {
            }
            main.postDelayed(() -> startMeasureSpo2(20000), 800);
        }

        private void startMeasureTemperature() {
            if (finished) return;
            // 厂商 SDK 对不支持的功能会自己弹英文 Toast，必须先看能力位；实测该 C16 固件
            // getTemperatureFunction=UNSUPPORT 且 startDetectTempture 无任何回调 → 直接跳过，不再白等 18s。
            if (RingCapabilities.known && !RingCapabilities.temperatureSupported) {
                Log.i(TAG, "session#" + sessionId + " temperature unsupported by caps, skip measure");
                settleBandFallback(null);
                return;
            }
            beginMeasure("measureTemp", () -> settleBandFallback(null));
            final ITemptureDetectDataListener[] holder = new ITemptureDetectDataListener[1];
            holder[0] = data -> {
                if (finished || data == null) return;
                Log.d(TAG, "session#" + sessionId + " measureTemp raw=" + data.getTempture()
                        + " base=" + data.getTemptureBase() + " progress=" + data.getProgress());
                double value = data.getTempture();
                if (!validTemperature(value)) return;
                temperature = Math.round(value * 10) / 10.0;
                temperatureMeasured = true;
                temperatureTime = OffsetDateTime.now().format(ISO);
                try {
                    veepoo.stopDetectTempture(write("stopTemp", false), holder[0]);
                } catch (Throwable ignored) {
                }
                endMeasure("measureTemp");
                settleBandFallback(null);
            };
            try {
                veepoo.startDetectTempture(write("measureTemp", false), holder[0]);
            } catch (Throwable e) {
                Log.w(TAG, "startDetectTempture failed", e);
                endMeasure("measureTemp");
                settleBandFallback(null);
            }
        }

        /**
         * 手环点测收尾：点测失败的指标用"最近一次成功读数快照（≤15 分钟）"兜底，
         * 避免因为一次测量失败让页面上的心率/血氧直接消失；超出时效则不上报（宁缺毋滥）。
         */
        private void settleBandFallback(String ignored) {
            if (finished) return;
            long nowMs = System.currentTimeMillis();
            // 逐指标兜底：某个点测失败（如运动伪影导致 SpO2 无值）不应把其它成功指标一起丢掉，
            // 也不应让失败的指标变空——用 ≤15 分钟的最近成功快照补齐。
            try {
                JSONObject last = new RingDeviceStore(context).lastRead();
                long at = last.optLong("atMs", 0);
                if (at <= 0) {
                    try {
                        at = OffsetDateTime.parse(last.optString("at", "")).toInstant().toEpochMilli();
                    } catch (Throwable parseError) {
                        at = 0;
                    }
                }
                boolean fresh = at > 0 && nowMs - at <= 15 * 60 * 1000L;
                if (!fresh) {
                    Log.i(TAG, "session#" + sessionId + " band fallback skipped (lastRead stale/absent)");
                } else {
                    String atIso = timeIsoSafeFromMs(at);
                    if (heartRate <= 0) {
                        int hr = last.optInt("heartRate", -1);
                        if (validHeartRate(hr)) {
                            heartRate = hr;
                            heartRateTime = last.optString("heartRateTime", atIso);
                            Log.i(TAG, "session#" + sessionId + " band HR fallback lastRead=" + hr);
                        }
                    }
                    if (spo2 <= 0) {
                        int value = last.optInt("spo2", -1);
                        if (value >= 70 && value <= 100) {
                            spo2 = value;
                            // 沿用上次成功点测的时间，不能冒充"刚刚测的"。
                            spo2Time = last.optString("spo2Time", atIso);
                            Log.i(TAG, "session#" + sessionId + " band SpO2 fallback lastRead=" + value
                                    + " at=" + spo2Time);
                        }
                    }
                    if (temperature <= 0) {
                        double value = last.optDouble("temperature", -1);
                        if (validTemperature(value)) {
                            temperature = Math.round(value * 10) / 10.0;
                            temperatureTime = last.optString("temperatureTime", atIso);
                            Log.i(TAG, "session#" + sessionId + " band temperature fallback lastRead=" + value);
                        }
                    }
                }
            } catch (Throwable e) {
                Log.w(TAG, "band fallback read failed", e);
            }
            if (heartRateMeasured || spo2Measured || temperatureMeasured) {
                new RingDeviceStore(context).saveMeasurementAt(nowMs);
            }
            Log.i(TAG, "session#" + sessionId + " band measure done hr=" + heartRate
                    + " spo2=" + spo2 + " temp=" + temperature
                    + " measuredFlags=" + heartRateMeasured + "/" + spo2Measured + "/" + temperatureMeasured);
            finish(null);
        }

        private void readOriginToday() {
            if (finished) return;
            beginStep("origin day=0", ORIGIN_STALL_TIMEOUT_MS);
            final IOriginData3Listener originListener = new IOriginData3Listener() {
                @Override public void onOriginFiveMinuteListDataChange(List<OriginData3> list) {
                    if (finished) return;
                    touchStep(ORIGIN_STALL_TIMEOUT_MS);
                    if (list == null) return;
                    Log.i(TAG, "session#" + sessionId + " origin five-minute list size=" + list.size());
                    // 从后往前取最新一条"佩戴中且数值在合理范围内"的数据。
                    int slotLogs = 0;
                    for (int i = list.size() - 1; i >= 0; i--) {
                        OriginData3 d = list.get(i);
                        if (d == null) continue;
                        boolean worn = d.getWear() > 0;
                        // 注意：IZ18 的 getWear() 实测恒为 0（即使戴着），不能作为过滤条件；
                        // 只用数值范围过滤，佩戴状态仅记录到日志。
                        if (slotLogs < 40 && (worn || d.getRateValue() > 0 || d.getHighValue() > 0)) {
                            Log.i(TAG, "slot i=" + i + " time=" + timeText(d.getmTime()) + " wear=" + d.getWear()
                                    + " hr=" + d.getRateValue() + " bp=" + d.getHighValue() + "/" + d.getLowValue()
                                    + " step=" + d.getStepValue() + " sport=" + d.getSportValue()
                                    + " cal=" + d.getCalValue() + " dis=" + d.getDisValue()
                                    + " pressure=" + d.getPressure() + " met=" + d.getMet()
                                    + " temp=" + d.getTemperature() + "/" + d.getBaseTemperature());
                            slotLogs++;
                        }
                        // 手环累计指标：origin 每个 5 分钟包 stepValue/calValue/disValue 是区间增量，累加=当日累计。
                        if (bandMode) {
                            if (originSteps < 0) originSteps = 0;
                            originSteps += Math.max(0, d.getStepValue());
                            if (originKcal < 0) originKcal = 0;
                            originKcal += Math.max(0, d.getCalValue());
                            if (originDistance < 0) originDistance = 0;
                            originDistance += Math.max(0, d.getDisValue());
                            originSlotCount++;
                            // 绑定日：绑定前设备里的历史/搬运步数不算用户今天走的，只累计绑定后的区间。
                            if (!bindToday || boundAtMs <= 0 || slotEpochMs(d.getmTime()) >= boundAtMs) {
                                originStepsAfterBound += Math.max(0, d.getStepValue());
                                originKcalAfterBound += Math.max(0, d.getCalValue());
                                originDistanceAfterBound += Math.max(0, d.getDisValue());
                            }
                        }
                        if (!bandMode) {
                            int rate = d.getRateValue();
                            if (validHeartRate(rate) && heartRate < 0) {
                                heartRate = rate;
                                heartRateTime = timeIsoSafe(d.getmTime());
                            }
                            int high = d.getHighValue();
                            int low = d.getLowValue();
                            if (validBloodPressure(high, low) && bpHigh < 0) {
                                bpHigh = high;
                                bpLow = low;
                                bpTime = timeIsoSafe(d.getmTime());
                            }
                            double temp = d.getTemperature() > 0 ? d.getTemperature() : d.getBaseTemperature();
                            if (validTemperature(temp) && temperature < 0) {
                                temperature = Math.round(temp * 10) / 10.0;
                                temperatureTime = timeIsoSafe(d.getmTime());
                            }
                            int pressure = d.getPressure();
                            if (validStress(pressure) && stress < 0) {
                                stress = pressure;
                                stressTime = timeIsoSafe(d.getmTime());
                            }
                            double metValue = d.getMet();
                            if (validMet(metValue) && met < 0) {
                                met = Math.round(metValue * 10) / 10.0;
                                metTime = timeIsoSafe(d.getmTime());
                            }
                        }
                    }
                }

                @Override public void onOriginHalfHourDataChange(OriginHalfHourData data) {
                    if (finished) return;
                    touchStep(ORIGIN_STALL_TIMEOUT_MS);
                    if (data == null || bandMode) return;
                    List<HalfHourRateData> rates = data.getHalfHourRateDatas();
                    if (rates != null) {
                        for (int i = rates.size() - 1; i >= 0; i--) {
                            HalfHourRateData rate = rates.get(i);
                            if (rate != null && validHeartRate(rate.getRateValue()) && heartRate < 0) {
                                heartRate = rate.getRateValue();
                                heartRateTime = timeIsoSafe(rate.getTime());
                                break;
                            }
                        }
                    }
                    List<HalfHourBpData> bps = data.getHalfHourBps();
                    if (bps != null) {
                        for (int i = bps.size() - 1; i >= 0; i--) {
                            HalfHourBpData bp = bps.get(i);
                            if (bp != null && validBloodPressure(bp.getHighValue(), bp.getLowValue()) && bpHigh < 0) {
                                bpHigh = bp.getHighValue();
                                bpLow = bp.getLowValue();
                                bpTime = timeIsoSafe(bp.getTime());
                                break;
                            }
                        }
                    }
                    Log.i(TAG, "session#" + sessionId + " origin half-hour hr=" + heartRate + " bp=" + bpHigh + "/" + bpLow);
                }

                @Override public void onOriginHRVOriginListDataChange(List<HRVOriginData> list) {
                    if (finished) return;
                    touchStep(ORIGIN_STALL_TIMEOUT_MS);
                    if (list == null || bandMode) return;
                    for (int i = list.size() - 1; i >= 0; i--) {
                        HRVOriginData d = list.get(i);
                        if (d != null && validHrv(d.getHrvValue())) {
                            hrv = d.getHrvValue();
                            hrvTime = timeIsoSafe(d.getmTime());
                            break;
                        }
                    }
                }

                @Override public void onOriginSpo2OriginListDataChange(List<Spo2hOriginData> list) {
                    if (finished) return;
                    touchStep(ORIGIN_STALL_TIMEOUT_MS);
                    if (list == null || bandMode) return;
                    for (int i = list.size() - 1; i >= 0; i--) {
                        Spo2hOriginData d = list.get(i);
                        if (d != null && validSpo2(d.getOxygenValue())) {
                            spo2 = d.getOxygenValue();
                            spo2Time = timeIsoSafe(d.getmTime());
                            break;
                        }
                    }
                }

                @Override public void onReadOriginProgressDetail(int day, String date, int allPackage, int currentPackage) {
                    if (finished) return;
                    touchStep(ORIGIN_STALL_TIMEOUT_MS);
                    Log.d(TAG, "session#" + sessionId + " origin progress day=" + day + " date=" + date + " " + currentPackage + "/" + allPackage);
                }

                @Override public void onReadOriginProgress(float progress) {
                    if (finished) return;
                    touchStep(ORIGIN_STALL_TIMEOUT_MS);
                }

                @Override public void onReadOriginComplete() {
                    if (finished) return;
                    endStep("origin day=0");
                    Log.i(TAG, "session#" + sessionId + " origin complete hr=" + heartRate + " bp=" + bpHigh + "/" + bpLow
                            + " temp=" + temperature + " spo2=" + spo2 + " hrv=" + hrv
                            + " stress=" + stress + " met=" + met
                            + " bandMode=" + bandMode + " originSteps=" + originSteps
                            + " originKcal=" + originKcal + " originDistance=" + originDistance
                            + " originSlots=" + originSlotCount
                            + " sportTotal=" + steps + "/" + kcal + "/" + distance);
                    if (bandMode) {
                        // 手环：origin 只用来取步数/热量/距离累计；心率/血氧/体温等改点测，准确优先。
                        if (!manual && System.currentTimeMillis()
                                - new RingDeviceStore(context).measurementAt() < MEASURE_FRESH_MS) {
                            Log.i(TAG, "session#" + sessionId + " band measure skipped (fresh <" + MEASURE_FRESH_MS + "ms)");
                            settleBandFallback(null);
                        } else {
                            startMeasureHeart();
                        }
                        return;
                    }
                    // IZ18 的 origin 包体温实测恒为 0，回退读设备体温历史；仍无数据就跳过。
                    if (temperature <= 0) {
                        readTemperatureHistory();
                    } else {
                        finish(null);
                    }
                }

                @Override public void onReadTimeout(int day) {
                    if (finished) return;
                    Log.w(TAG, "session#" + sessionId + " origin read timeout day=" + day);
                    abort("origin read timeout day=" + day);
                }
            };
            Log.d(TAG, "session#" + sessionId + " readOriginDataSingleDay send day=0 elapsedMs=" + elapsed());
            try {
                // whichDay=0 今天；position=1 从当天第 1 个 5 分钟包开始；只读今天。
                veepoo.readOriginDataSingleDay(write("origin day=0"), originListener, 0, 1, WATCH_DATA_DAY);
            } catch (Throwable e) {
                Log.e(TAG, "readOriginDataSingleDay failed", e);
                abort("readOriginDataSingleDay exception: " + e.getClass().getSimpleName());
            }
        }

        private synchronized void finish(String error) {
            if (finished) return;
            finished = true;
            clearStepWatchdogLocked();
            cancelMeasureTimeout();
            // 无论成功失败都释放"单会话"标记，避免异常路径把后续读数永久挡住。
            SESSION_ACTIVE.set(false);
            Log.i(TAG, "session#" + sessionId + " finish enter reason=" + (error == null ? "completed" : error)
                    + " abortReason=" + abortReason
                    + " elapsedMs=" + elapsed() + " sleepMinutes=" + sleepMinutes);
            RingDeviceStore store = new RingDeviceStore(context);
            if (batteryPercent > 0) {
                store.saveBattery(batteryPercent, batteryPercentMode, batteryLevel, batteryCharging);
            }
            // task-8：abort（写失败/超时/异常）一律按失败返回，让 RingAutoSync 断开并退避，
            // 不再把上半截指标当成功上报（避免"已连接假象"下反复无效读）。
            if (abortReason != null) {
                String reason = error != null ? error : ("读数中断：" + abortReason);
                Log.w(TAG_FLOW, "RingReader session#" + sessionId + " abort: " + reason
                        + " lastStep=" + stepName + " elapsedMs=" + elapsed());
                listener.onError(reason);
                return;
            }
            if (error != null && steps < 0 && sleepMinutes < 0 && heartRate < 0) {
                Log.w(TAG_FLOW, "RingReader session#" + sessionId + " error: " + error);
                listener.onError(error);
                return;
            }
            JSONArray metrics = new JSONArray();
        Log.i(TAG, "profile=" + WearableProfiles.current(APP_CTX).id
                + " matrix=hr:" + WearableProfiles.supports(APP_CTX, "heart_rate")
                + " bp:" + WearableProfiles.supports(APP_CTX, "blood_pressure")
                + " spo2:" + WearableProfiles.supports(APP_CTX, "spo2")
                + " hrv:" + WearableProfiles.supports(APP_CTX, "hrv")
                + " stress:" + WearableProfiles.supports(APP_CTX, "stress")
                + " temp:" + WearableProfiles.supports(APP_CTX, "temperature"));
            String todayStart = todayStartIso();
            String todayKey = java.time.LocalDate.now().toString();
            String now = OffsetDateTime.now().format(ISO);
            // 手环（C16）：以 origin 5 分钟包累加值作为当日累计（实测 readSportStep 只返回部分计数）；
            // 绑定当天只算"绑定之后"的区间，避免把设备里前任使用者/搬运时留下的步数算成用户今天走的。
            if (bandMode) {
                int desiredSteps = bindToday ? originStepsAfterBound : originSteps;
                double desiredKcal = bindToday ? originKcalAfterBound : originKcal;
                double desiredDistance = bindToday ? originDistanceAfterBound : originDistance;
                if (originSteps > 0 || bindToday) {
                    Log.i(TAG, "band day totals: bindToday=" + bindToday
                            + " boundAt=" + boundAtMs
                            + " deviceTotal=" + originSteps + "/" + originKcal + "/" + originDistance
                            + " afterBound=" + originStepsAfterBound + "/" + originKcalAfterBound
                            + "/" + originDistanceAfterBound
                            + " -> display=" + desiredSteps + "/" + desiredKcal + "/" + desiredDistance
                            + " (sportStep fallback=" + steps + "/" + kcal + "/" + distance
                            + ", slots=" + originSlotCount + ")");
                    if (desiredSteps > 0) steps = Math.max(0, desiredSteps);
                    else if (bindToday) steps = 0;
                    if (desiredKcal > 0) kcal = Math.max(0, desiredKcal);
                    else if (bindToday) kcal = 0;
                    if (desiredDistance > 0) distance = Math.max(0, desiredDistance);
                    else if (bindToday) distance = 0;
                }
            }
            // 1.5.382：戒指（IZ18 等 Veepoo 戒指）也保存当日累计步数。
            // 之前只有手环保存，戒指用户中途走动了却因为 last_movement 没更新而被误报"久坐 120 分钟"。
            // saveDayTotals 会触发 SedentaryReminder.onWearableDaySteps，步数增加即重置久坐计时。
            if (steps >= 0) {
                if (bandMode) {
                    store.saveDayTotals(todayKey, Math.max(0, steps), Math.max(0, kcal),
                            Math.max(0, distance));
                } else {
                    // 戒指没有可靠的热量/距离数据时存 -1（页面显示 --），不要把未知值写成 0。
                    store.saveDayTotals(todayKey, Math.max(0, steps),
                            kcal > 0 ? kcal : -1, distance > 0 ? distance : -1);
                }
            }
            // 累计型指标只上传当日增量：后端对 steps/active_energy/distance 做 sum，
            // 直接上传当日累计值会在多次同步后重复累加。
            double stepsDelta = steps > 0 ? steps - store.uploadedCounter("steps") : 0;
            double kcalDelta = kcal > 0 ? kcal - store.uploadedCounter("kcal") : 0;
            double distanceDelta = distance > 0 ? distance - store.uploadedCounter("distance") : 0;
            final String deviceMac = store.mac();
            final String knownCounterMac = store.counterMac();
            // 只有"已记录过基线设备"且与当前设备不同才算换设备；老版本没有 counter_mac（空）时按同设备迁移处理，
            // 否则升级后第一次同步会把当前累计当增量重复上报（实测多算 563 步）。
            final boolean deviceChanged = knownCounterMac != null && !knownCounterMac.isEmpty()
                    && !deviceMac.isEmpty() && !deviceMac.equalsIgnoreCase(knownCounterMac);
            if (!todayKey.equals(store.counterDate())) {
                boolean legacyCounters = store.counterDate().isEmpty() && !store.lastSyncText().isEmpty();
                store.resetCounters(todayKey, deviceMac);
                if (legacyCounters) {
                    // 1.5.45 之前按"当日累计值"上报过：升级后首次把基线对齐到当前值，
                    // 避免同一批步数在升级当天被重复累加（会少算今天已同步过的部分，可接受）。
                    Log.i(TAG, "counter baseline migrated: steps=" + steps + " kcal=" + kcal + " dis=" + distance);
                    if (steps > 0) store.saveUploadedCounter("steps", steps);
                    if (kcal > 0) store.saveUploadedCounter("kcal", kcal);
                    if (distance > 0) store.saveUploadedCounter("distance", distance);
                    stepsDelta = 0;
                    kcalDelta = 0;
                    distanceDelta = 0;
                } else {
                    // 正常跨天：基线归零，今天已经累计的步数/热量/距离应作为当日增量上报，
                    // 否则每天第一次同步会把 0 点到现在的步数全部丢掉（实测 478 步丢失的根因）。
                    Log.i(TAG, "new day counters reset: steps=" + steps + " kcal=" + kcal + " dis=" + distance);
                    stepsDelta = Math.max(0, steps);
                    kcalDelta = Math.max(0, kcal);
                    distanceDelta = Math.max(0, distance);
                }
            } else if (deviceChanged) {
                // 换设备（IZ18↔C16）：旧设备的已上传基线（可能比新设备当日累计还大）会把新设备步数压成 0，
                // 表现为"换了手环后步数一直不动"。这里重设基线，把新设备当前累计作为增量上报一次。
                Log.w(TAG, "counter device changed: oldMac=" + store.counterMac() + " newMac=" + deviceMac
                        + " steps=" + steps + " oldBaseline=" + store.uploadedCounter("steps")
                        + " -> reset baseline for new device");
                store.resetCounters(todayKey, deviceMac);
                stepsDelta = Math.max(0, steps);
                kcalDelta = Math.max(0, kcal);
                distanceDelta = Math.max(0, distance);
            } else if (steps >= 0 && steps < store.uploadedCounter("steps")) {
                // 同一设备当日计数回落（设备重启/固件重置/放回充电座清零）：重设基线，不报负数、不让后续步数被压住。
                Log.w(TAG, "steps counter decreased: total=" + steps
                        + " baseline=" + store.uploadedCounter("steps") + " -> reset baseline");
                store.saveUploadedCounter("steps", steps);
                if (kcal > 0) store.saveUploadedCounter("kcal", kcal);
                if (distance > 0) store.saveUploadedCounter("distance", distance);
                stepsDelta = 0;
                kcalDelta = 0;
                distanceDelta = 0;
            }
            if (!deviceChanged && (store.counterMac() == null || store.counterMac().isEmpty())) {
                store.saveCounterMac(deviceMac);
            }
            Log.i(TAG, "steps delta=" + stepsDelta + " total=" + steps
                    + " baseline=" + store.uploadedCounter("steps") + " date=" + store.counterDate());
            try {
                if (stepsDelta > 0) {
                    JSONObject m = metric("steps", now);
                    m.put("value", (long) Math.round(stepsDelta));
                    m.put("unit", "count");
                    metrics.put(m);
                    store.saveUploadedCounter("steps", steps);
                }
                if (kcalDelta > 0) {
                    JSONObject m = metric("active_energy", now);
                    m.put("value", Math.round(kcalDelta * 10) / 10.0);
                    m.put("unit", "kcal");
                    metrics.put(m);
                    store.saveUploadedCounter("kcal", kcal);
                }
                if (distanceDelta > 0) {
                    JSONObject m = metric("distance", now);
                    m.put("value", Math.round(distanceDelta * 100) / 100.0);
                    m.put("unit", "km");
                    metrics.put(m);
                    store.saveUploadedCounter("distance", distance);
                }
                if (sleepMinutes > 0) {
                    String sleepKey = sleepDate != null && !sleepDate.isEmpty() ? sleepDate : todayKey;
                    // 绑定当天：绑定前夜（日期早于绑定日）的睡眠是设备里遗留的旧数据（可能是前任使用者/测试），
                    // 不能当作当前用户昨夜睡眠上报/展示。
                    boolean sleepBeforeBound = bandMode && bindToday && sleepDate != null
                            && !sleepDate.isEmpty() && sleepDate.compareTo(todayKey) < 0;
                    if (sleepBeforeBound) {
                        Log.i(TAG, "session#" + sessionId + " sleep skipped (before bind): date=" + sleepDate
                                + " bindToday=" + bindToday + " boundAt=" + boundAtMs);
                        // 不把绑定前夜旧睡眠带入 summary/本地快照（否则同步提示/首页会误显示）。
                        sleepMinutes = -1;
                        deepSleepMinutes = -1;
                        lightSleepMinutes = -1;
                        wakeCount = -1;
                        remSleepMinutes = -1;
                        sleepMeasuredAt = null;
                    } else {
                    int lastMinutes = store.lastSleepMinutes();
                    boolean duplicate = sleepKey.equals(store.lastSleepDate())
                            && lastMinutes > 0 && Math.abs(sleepMinutes - lastMinutes) <= 15;
                    // 上报时间口径：优先用"睡眠日期 + 醒来时间"（设备时间可信时），否则回退今天 00:00。
                    // 好处是同一段睡眠重复同步时 start_at 稳定，后端 dedupe_key 能去重；
                    // 代价是 start_at 不再是"今天 00:00"，后端 summary(days=1) 窗口 = now-24h 需真机确认。
                    String sleepStartAt = sleepMeasuredAt != null ? sleepMeasuredAt : todayStart;
                    Log.i(TAG, "session#" + sessionId + " sleep metric startAt=" + sleepStartAt
                            + " source=" + (sleepMeasuredAt != null ? "sleepUp" : "todayStart")
                            + " date=" + sleepKey + " minutes=" + sleepMinutes);
                    if (!duplicate) {
                        JSONObject m = metric("sleep", sleepStartAt);
                        m.put("value", Math.round(sleepMinutes / 6.0) / 10.0); // 分钟 → 小时(1 位小数)
                        m.put("unit", "h");
                        if (deepSleepMinutes > 0 || lightSleepMinutes > 0 || remSleepMinutes >= 0) {
                            StringBuilder stageText = new StringBuilder("深睡 " + formatMinutes(deepSleepMinutes)
                                    + " / 浅睡 " + formatMinutes(lightSleepMinutes));
                            if (remSleepMinutes >= 0) {
                                stageText.append(" / 快速眼动 ")
                                        .append(remSleepMinutes == 0 ? "0m" : formatMinutes(remSleepMinutes));
                            }
                            m.put("value_text", stageText.toString());
                        }
                        metrics.put(m);
                        store.saveSleepSnapshot(sleepKey, sleepMinutes);
                    } else {
                        Log.i(TAG, "session#" + sessionId + " sleep duplicate skipped date=" + sleepKey + " minutes=" + sleepMinutes);
                    }
                    store.saveSleepStructure(sleepMinutes, deepSleepMinutes, lightSleepMinutes, wakeCount,
                            sleepDown, sleepUp, remSleepMinutes);
                    }
                }
                if (heartRate > 0 && (bandMode || WearableProfiles.supports(APP_CTX, "heart_rate"))) {
                    JSONObject m = metric("heart_rate", heartRateTime != null ? heartRateTime : now);
                    m.put("value", heartRate);
                    m.put("unit", "bpm");
                    metrics.put(m);
                }
                if (!bandMode && bpHigh > 0 && bpLow > 0 && WearableProfiles.supports(APP_CTX, "blood_pressure")) {
                    JSONObject m = metric("blood_pressure", bpTime != null ? bpTime : now);
                    m.put("systolic", bpHigh);
                    m.put("diastolic", bpLow);
                    m.put("value_text", bpHigh + "/" + bpLow);
                    m.put("unit", "mmHg");
                    metrics.put(m);
                }
                if (temperature > 0 && (bandMode || WearableProfiles.supports(APP_CTX, "temperature"))) {
                    JSONObject m = metric("temperature", temperatureTime != null ? temperatureTime : now);
                    m.put("value", temperature);
                    m.put("unit", "°C");
                    metrics.put(m);
                }
                if (spo2 > 0 && (bandMode || WearableProfiles.supports(APP_CTX, "spo2"))) {
                    JSONObject m = metric("spo2", spo2Time != null ? spo2Time : now);
                    m.put("value", spo2);
                    m.put("unit", "%");
                    metrics.put(m);
                }
                if (!bandMode && hrv > 0 && WearableProfiles.supports(APP_CTX, "hrv")) {
                    JSONObject m = metric("hrv", hrvTime != null ? hrvTime : now);
                    m.put("value", hrv);
                    m.put("unit", "ms");
                    metrics.put(m);
                }
                if (!bandMode && stress > 0 && WearableProfiles.supports(APP_CTX, "stress")) {
                    JSONObject m = metric("stress", stressTime != null ? stressTime : now);
                    m.put("value", stress);
                    m.put("unit", "score");
                    metrics.put(m);
                }
                if (!bandMode && met > 0 && WearableProfiles.supports(APP_CTX, "met")) {
                    JSONObject m = metric("met", metTime != null ? metTime : now);
                    m.put("value", met);
                    m.put("unit", "MET");
                    metrics.put(m);
                }
            } catch (Exception e) {
                Log.e(TAG, "build metrics failed", e);
            }
            // 本地快照：用于智能穿戴设备页/主页数据一致性核对与"最近一次读数"展示。
            try {
                JSONObject snapshot = new JSONObject();
                snapshot.put("at", now);
                snapshot.put("atMs", System.currentTimeMillis());
                snapshot.put("battery", batteryPercent);
                snapshot.put("batteryLevel", batteryLevel);
                snapshot.put("batteryPercentMode", batteryPercentMode);
                snapshot.put("batteryCharging", batteryCharging);
                snapshot.put("steps", steps);
                snapshot.put("kcal", kcal);
                snapshot.put("distance", distance);
                snapshot.put("sleepMinutes", sleepMinutes);
                snapshot.put("deepSleepMinutes", deepSleepMinutes);
                snapshot.put("lightSleepMinutes", lightSleepMinutes);
                snapshot.put("remSleepMinutes", remSleepMinutes);
                snapshot.put("wakeCount", wakeCount);
                snapshot.put("sleepQuality", sleepQuality);
                snapshot.put("sleepDown", sleepDown == null ? "" : sleepDown);
                snapshot.put("sleepUp", sleepUp == null ? "" : sleepUp);
                snapshot.put("sleepMeasuredAt", sleepMeasuredAt == null ? "" : sleepMeasuredAt);
                snapshot.put("heartRate", heartRate);
                snapshot.put("heartRateTime", heartRateTime == null ? "" : heartRateTime);
                snapshot.put("bpHigh", bpHigh);
                snapshot.put("bpLow", bpLow);
                snapshot.put("bpTime", bpTime == null ? "" : bpTime);
                snapshot.put("temperature", temperature);
                snapshot.put("temperatureTime", temperatureTime == null ? "" : temperatureTime);
                snapshot.put("spo2", spo2);
                snapshot.put("spo2Time", spo2Time == null ? "" : spo2Time);
                snapshot.put("hrv", hrv);
                snapshot.put("stress", stress);
                snapshot.put("met", met);
                store.saveLastRead(snapshot);
            } catch (Exception ignored) {
            }
            String summary = buildSummary();
            Log.i(TAG, "session#" + sessionId + " ready metrics=" + metrics.length()
                    + " types=" + metricTypes(metrics) + " summary=" + summary
                    + " elapsedMs=" + elapsed());
            Log.i(TAG_FLOW, "RingReader session#" + sessionId + " ready metrics=" + metrics.length()
                    + " types=" + metricTypes(metrics) + " sleepMinutes=" + sleepMinutes);
            final JSONArray result = metrics;
            final String text = summary;
            main.post(() -> listener.onReady(result, text));
        }

        /** 已上报指标类型列表（sleep 是否在内是"读到但没上报"的关键证据）。 */
        private static String metricTypes(JSONArray metrics) {
            if (metrics == null || metrics.length() == 0) return "none";
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < metrics.length(); i++) {
                JSONObject item = metrics.optJSONObject(i);
                if (item == null) continue;
                if (sb.length() > 0) sb.append(',');
                sb.append(item.optString("metric_type", "?"));
            }
            return sb.length() == 0 ? "none" : sb.toString();
        }

        private String buildSummary() {
            StringBuilder sb = new StringBuilder();
            if (batteryPercent > 0) sb.append("电量 ").append(batteryPercent).append("%")
                    .append(batteryCharging ? "（充电中）" : "");
            if (steps > 0) sb.append(sb.length() > 0 ? " · " : "").append("步数 ").append(steps);
            if (sleepMinutes > 0) {
                double hours = Math.round(sleepMinutes / 6.0) / 10.0;
                sb.append(sb.length() > 0 ? " · " : "").append("睡眠 ").append(hours).append("h");
                if (deepSleepMinutes > 0 || lightSleepMinutes > 0 || remSleepMinutes >= 0) {
                    sb.append("（深睡 ").append(formatMinutes(deepSleepMinutes))
                            .append(" / 浅睡 ").append(formatMinutes(lightSleepMinutes));
                    if (remSleepMinutes >= 0) {
                        sb.append(" / 快速眼动 ")
                                .append(remSleepMinutes == 0 ? "0m" : formatMinutes(remSleepMinutes));
                    }
                    sb.append("）");
                }
            }
            if (heartRate > 0) sb.append(sb.length() > 0 ? " · " : "").append("心率 ").append(heartRate)
                    .append(heartRateMeasured ? "（点测）" : "");
            if (!bandMode && bpHigh > 0) sb.append(sb.length() > 0 ? " · " : "").append("血压 ").append(bpHigh).append("/").append(bpLow);
            if (temperature > 0) sb.append(sb.length() > 0 ? " · " : "").append("体温 ").append(temperature).append("℃");
            if (spo2 > 0) sb.append(sb.length() > 0 ? " · " : "").append("血氧 ").append(spo2).append("%")
                    .append(spo2Measured ? "（点测）" : "");
            if (!bandMode && hrv > 0) sb.append(sb.length() > 0 ? " · " : "").append("HRV ").append(hrv).append("ms");
            if (!bandMode && stress > 0) sb.append(sb.length() > 0 ? " · " : "").append("压力 ").append(stress);
            if (!bandMode && met > 0) sb.append(sb.length() > 0 ? " · " : "").append("MET ").append(met);
            if (sb.length() == 0) sb.append("未读到数据");
            return sb.toString();
        }

        private JSONObject metric(String type, String startAt) {
            JSONObject m = new JSONObject();
            try {
                m.put("metric_type", type);
                m.put("start_at", startAt);
                // 数据来源标注实际设备系列（手环 C16 / 戒指 IZ18），便于后端/页面追溯口径。
                m.put("source", bandMode ? "c16" : "iz18");
            } catch (Exception ignored) {
            }
            return m;
        }

        /**
         * 指令写入回调日志。SDK 写失败时 code 非 0，是"指令没真正发出/设备忙"的第一手证据；
         * 历史实现只打 Log.d 且不带操作名，无法区分是哪条指令失败。
         */
        private IBleWriteResponse write(String op) {
            return write(op, true);
        }

        /**
         * 指令写入回调。
         *
         * <p>task-8 fail-fast：关键指令（battery/sport/sleep/origin）write 返回非 0 时立即 abort 整个会话，
         * 不再空等整会话超时；可选步骤（如体温历史）失败只记日志、不影响会话。</p>
         */
        private IBleWriteResponse write(String op, boolean critical) {
            return code -> {
                if (code == 0) {
                    Log.d(TAG, "session#" + sessionId + " " + op + " write ok elapsedMs=" + elapsed());
                    return;
                }
                Log.w(TAG, "session#" + sessionId + " " + op + " write failed code=" + code
                        + " critical=" + critical + " elapsedMs=" + elapsed());
                if (critical) {
                    // write 回调可能在 BLE 线程：切主线程 abort，避免与读链竞争。
                    final int failureCode = code;
                    main.post(() -> abort("write failed: " + op + " code=" + failureCode));
                }
            };
        }

        /** 会话内耗时（ms）。 */
        private long elapsed() {
            return System.currentTimeMillis() - sessionStartMs;
        }

        /** SDK 当前用普通(0)/精准(1)睡眠解析器；-1 表示读不到（未连接/未初始化）。 */
        private int preciseSleepFlag() {
            try {
                return VpSpGetUtil.getVpSpVariInstance(context).isSupportPreciseSleep() ? 1 : 0;
            } catch (Throwable e) {
                return -1;
            }
        }

        /**
         * 睡眠上报时间：用"睡眠日期 + 醒来时间"（SleepData.getSleepUp 带完整年月日时分）。
         *
         * <p>防御式处理：时间不可信（空、<2020、与手机时间差 >36h）时返回 null，由调用方回退今天 00:00。
         * 注意设备日期取自 SDK 用手机 Calendar 推算的日偏移，若智能穿戴设备未校时可能整体偏移，靠上面阈值兜底。</p>
         */
        private String sleepMeasuredAt(SleepData data) {
            if (data == null) return null;
            try {
                TimeData up = data.getSleepUp();
                if (up == null) return null;
                OffsetDateTime value = OffsetDateTime.of(up.getYear(), up.getMonth(), up.getDay(),
                        clamp(up.getHour(), 0, 23), clamp(up.getMinute(), 0, 59), 0, 0,
                        ZoneId.systemDefault().getRules().getOffset(java.time.LocalDateTime.now()));
                long diffMinutes = Math.abs(java.time.Duration.between(value, OffsetDateTime.now()).toMinutes());
                if (value.getYear() < 2020 || diffMinutes > 36 * 60) {
                    Log.w(TAG, "session#" + sessionId + " sleep measuredAt suspicious: " + value + " diffMinutes=" + diffMinutes
                            + ", fallback todayStart");
                    return null;
                }
                return value.format(ISO);
            } catch (Throwable e) {
                Log.w(TAG, "session#" + sessionId + " sleep measuredAt parse failed: " + e);
                return null;
            }
        }

        /**
         * 设备醒来时间不可解析时，用“睡眠日期 + 醒来时分”兜底，避免退化成当天 00:00
         * 导致后端把午睡标成夜间睡眠。
         */
        private String sleepMeasuredAt(SleepData data, String dateKey) {
            String exact = sleepMeasuredAt(data);
            if (exact != null) return exact;
            if (data == null || !isYmd(dateKey)) return null;
            try {
                TimeData up = data.getSleepUp();
                if (up == null) return null;
                OffsetDateTime value = OffsetDateTime.of(
                        Integer.parseInt(dateKey.substring(0, 4)),
                        Integer.parseInt(dateKey.substring(5, 7)),
                        Integer.parseInt(dateKey.substring(8, 10)),
                        clamp(up.getHour(), 0, 23), clamp(up.getMinute(), 0, 59), 0, 0,
                        ZoneId.systemDefault().getRules().getOffset(java.time.LocalDateTime.now()));
                long diffMinutes = Math.abs(java.time.Duration.between(value, OffsetDateTime.now()).toMinutes());
                if (diffMinutes > 36 * 60) {
                    Log.w(TAG, "session#" + sessionId + " sleep measuredAt date fallback suspicious: " + value
                            + " diffMinutes=" + diffMinutes);
                    return dateKey + "T00:00:00+08:00";
                }
                Log.i(TAG, "session#" + sessionId + " sleep measuredAt date fallback=" + value);
                return value.format(ISO);
            } catch (Throwable e) {
                return dateKey + "T00:00:00+08:00";
            }
        }

        /**
         * 设备数据时间 → ISO。设备时间由智能穿戴设备自己维护，和手机差超过 2 天视为不可信
         * （未校时/时区漂移是"数据时间对不上"的常见来源），此时退回读取时刻。
         */
        private String timeIsoSafeFromMs(long ms) {
            try {
                return java.time.OffsetDateTime.ofInstant(
                        java.time.Instant.ofEpochMilli(ms), ZoneId.systemDefault()).format(ISO);
            } catch (Throwable e) {
                return OffsetDateTime.now().format(ISO);
            }
        }

        /** origin 槽位时间 → epoch ms（设备时间不可信/越界返回 -1，视为"绑定后"）。 */
        private long slotEpochMs(TimeData t) {
            if (t == null) return -1;
            try {
                long ms = java.time.LocalDateTime.of(t.getYear(), t.getMonth(), t.getDay(),
                        clamp(t.getHour(), 0, 23), clamp(t.getMinute(), 0, 59))
                        .atZone(ZoneId.systemDefault()).toInstant().toEpochMilli();
                long diffMinutes = Math.abs(System.currentTimeMillis() - ms) / 60_000L;
                if (t.getYear() < 2020 || diffMinutes > 2 * 24 * 60) return -1;
                return ms;
            } catch (Throwable ignored) {
                return -1;
            }
        }

        private static boolean isSameLocalDay(long aMs, long bMs) {
            try {
                ZoneId zone = ZoneId.systemDefault();
                return java.time.Instant.ofEpochMilli(aMs).atZone(zone).toLocalDate()
                        .equals(java.time.Instant.ofEpochMilli(bMs).atZone(zone).toLocalDate());
            } catch (Throwable ignored) {
                return false;
            }
        }

        private String timeIsoSafe(TimeData time) {            if (time == null) return null;
            try {
                OffsetDateTime value = OffsetDateTime.of(time.getYear(), time.getMonth(), time.getDay(),
                        clamp(time.getHour(), 0, 23), clamp(time.getMinute(), 0, 59), 0, 0,
                        ZoneId.systemDefault().getRules().getOffset(java.time.LocalDateTime.now()));
                long diffMinutes = Math.abs(java.time.Duration.between(value, OffsetDateTime.now()).toMinutes());
                if (value.getYear() < 2020 || diffMinutes > 2 * 24 * 60) {
                    Log.w(TAG, "device time suspicious: " + value + " diffMinutes=" + diffMinutes + ", use now");
                    return OffsetDateTime.now().format(ISO);
                }
                return value.format(ISO);
            } catch (Throwable ignored) {
                return null;
            }
        }

        private static int clamp(int value, int min, int max) {
            return Math.max(min, Math.min(max, value));
        }

        /** 设备时间 → "HH:mm"（入睡/醒来时间用）。 */
        private static String timeHm(TimeData time) {
            if (time == null) return "";
            return String.format(java.util.Locale.CHINA, "%02d:%02d",
                    Math.max(0, Math.min(23, time.getHour())),
                    Math.max(0, Math.min(59, time.getMinute())));
        }

        /**
         * 醒来时间 → epoch ms，用于"在全部睡眠段里挑醒来时间最新的一段"。
         * 不可信（null/年份<2020/与手机差 >36h）返回 {@link Long#MIN_VALUE}，让调用方退化为"保留第一条"。
         */
        private static long upEpochMs(TimeData time) {
            if (time == null) return Long.MIN_VALUE;
            try {
                OffsetDateTime value = OffsetDateTime.of(time.getYear(), time.getMonth(), time.getDay(),
                        clamp(time.getHour(), 0, 23), clamp(time.getMinute(), 0, 59), 0, 0,
                        ZoneId.systemDefault().getRules().getOffset(java.time.LocalDateTime.now()));
                if (value.getYear() < 2020) return Long.MIN_VALUE;
                long diffMinutes = Math.abs(java.time.Duration.between(value, OffsetDateTime.now()).toMinutes());
                if (diffMinutes > 36 * 60) return Long.MIN_VALUE;
                return value.toInstant().toEpochMilli();
            } catch (Throwable ignored) {
                return Long.MIN_VALUE;
            }
        }

        /** 分钟 → "Xh Ym"；无数据返回 "--"。 */
        private static String formatMinutes(int minutes) {
            if (minutes <= 0) return "--";
            return (minutes / 60) + "h " + (minutes % 60) + "m";
        }

        /** 设备时间 → "HH:mm:ss"（仅日志用）。 */
        private static String timeText(TimeData time) {
            if (time == null) return "null";
            return String.format(java.util.Locale.CHINA, "%02d:%02d:%02d",
                    time.getHour(), time.getMinute(), time.getSecond());
        }

        /** 心率有效范围：静息到运动上限，过滤 0/异常值。 */
        private static boolean validHeartRate(int rate) {
            return rate >= 30 && rate <= 210;
        }

        /** 血压有效范围：收缩压/舒张压合理且收缩压 > 舒张压。 */
        private static boolean validBloodPressure(int high, int low) {
            return high >= 60 && high <= 260 && low >= 30 && low <= 160 && high > low;
        }

        /** 血氧有效范围：SDK 文档要求 >1 且 <=100。 */
        private static boolean validSpo2(int value) {
            return value > 1 && value <= 100;
        }

        /** 体温有效范围：30–45℃（腕温/皮温）。 */
        private static boolean validTemperature(double value) {
            return value > 30 && value < 45;
        }

        /** HRV 有效范围：ms，过小/过大都是噪声。 */
        private static boolean validHrv(int value) {
            return value > 1 && value <= 300;
        }

        /** 压力指数有效范围：0–100。 */
        private static boolean validStress(int value) {
            return value > 0 && value <= 100;
        }

        /** MET 有效范围：0.5–25。 */
        private static boolean validMet(double value) {
            return value > 0 && value <= 25;
        }

        private String todayStartIso() {
            OffsetDateTime now = OffsetDateTime.now();
            return now.withHour(0).withMinute(0).withSecond(0).withNano(0).format(ISO);
        }
    }
}
