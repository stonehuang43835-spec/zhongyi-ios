package com.lingdong.kangyang.voice;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;
import com.yucheng.ycbtsdk.response.BleDataResponse;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * 玉成（YC）SDK 智能戒指数据读取。
 *
 * <p>与 Veepoo 的 RingReader 分开：YC 设备走 {@link YCBTClient#healthHistoryData(int, BleDataResponse)}，
 * 读取运动/睡眠/心率/血压/组合数据后转成后端统一的 metrics JSON。当前是首版，
 * 待真机确认字段单位/返回结构后再补实时测量和异常值过滤。</p>
 */
public final class YuchengRingReader {
    private static final String TAG = "YuchengRingRead";
    private static final AtomicBoolean ACTIVE = new AtomicBoolean(false);
    private static final int STEP_TIMEOUT_MS = 12000;
    /** 只在真机校准期打开；正式包不能每轮都插 4 个探测指令。 */
    private static final boolean DEBUG_RAW_PROBE = false;

    private static final int[] HISTORY_TYPES = {
            Constants.DATATYPE.Health_HistorySport,
            Constants.DATATYPE.Health_HistorySleep,
            Constants.DATATYPE.Health_HistoryHeart,
            Constants.DATATYPE.Health_HistoryBlood,
            Constants.DATATYPE.Health_HistoryAll,
            Constants.DATATYPE.Health_History_Body_Data
    };

    public interface Listener {
        void onStatus(String message);

        void onMetrics(JSONArray metrics, String summary);

        void onError(String message);

        default void onBattery(int percent) {
        }
    }

    private YuchengRingReader() {
    }

    public static boolean isRunning() {
        return ACTIVE.get();
    }

    public static void read(Context context, Listener listener) {
        if (context == null || listener == null) return;
        if (!ACTIVE.compareAndSet(false, true)) {
            listener.onError("上一次读取尚未结束");
            return;
        }
        new Session(context.getApplicationContext(), listener).start();
    }

    private static final class Session {
        private final Context context;
        private final Listener listener;
        private final Handler main = new Handler(Looper.getMainLooper());
        private final JSONArray metrics = new JSONArray();
        private final Set<String> seen = new HashSet<>();
        private int index = -1;
        private long stepSeq;
        private int received;
        private String lastError = "";
        private long generation = System.nanoTime();

        Session(Context context, Listener listener) {
            this.context = context;
            this.listener = listener;
        }

        void start() {
            Log.i(TAG, "YC read start types=" + HISTORY_TYPES.length);
            if (DEBUG_RAW_PROBE) {
                probeNext(0);
                return;
            }
            try {
                int battery = YCBTClient.getDeviceBatteryValue();
                if (battery > 0 && battery <= 100) {
                    listener.onBattery(battery);
                    Log.i(TAG, "YC battery=" + battery);
                }
            } catch (Throwable ignored) {
            }
            status("正在读取玉成戒指历史数据…");
            next();
        }

        private static final String[] PROBES = {"nowStep", "historyOutline", "sleepStatus", "deviceInfo"};
        private int probeIndex = -1;
        private long probeToken;

        /** 调试包：先把各“当前值/概要”接口的原始 map 打出来，用于真机校准字段，不参与上报。 */
        private void probeNext(int index) {
            if (index >= PROBES.length) {
                next();
                return;
            }
            probeIndex = index;
            final long token = ++probeToken;
            main.postDelayed(() -> {
                if (token != probeToken) return;
                probeToken++;
                Log.w(TAG, "YC probe timeout " + PROBES[index]);
                probeNext(index + 1);
            }, 6000);
            try {
                android.util.Log.i(TAG, "YC probe start " + PROBES[index]);
                switch (PROBES[index]) {
                    case "nowStep":
                        YCBTClient.getNowStep((code, p1, map) -> onProbe(index, token, code, map));
                        break;
                    case "historyOutline":
                        YCBTClient.getHistoryOutline((code, p1, map) -> onProbe(index, token, code, map));
                        break;
                    case "sleepStatus":
                        YCBTClient.getSleepStatus((code, p1, map) -> onProbe(index, token, code, map));
                        break;
                    default:
                        YCBTClient.getDeviceInfo((code, p1, map) -> onProbe(index, token, code, map));
                        break;
                }
            } catch (Throwable e) {
                Log.w(TAG, "YC probe call failed " + PROBES[index], e);
                main.post(() -> {
                    if (token == probeToken) {
                        probeToken++;
                        probeNext(index + 1);
                    }
                });
            }
        }

        private void onProbe(int index, long token, int code, HashMap map) {
            main.post(() -> {
                if (token != probeToken) return;
                probeToken++;
                String raw = String.valueOf(map);
                if (raw.length() > 4000) raw = raw.substring(0, 4000) + "...";
                Log.i(TAG, "YC probe " + PROBES[index] + " code=" + code + " map=" + raw);
                probeNext(index + 1);
            });
        }

        private void next() {
            index++;
            if (index >= HISTORY_TYPES.length) {
                finish();
                return;
            }
            int type = HISTORY_TYPES[index];
            final long token = ++stepSeq;
            main.postDelayed(() -> {
                if (token != stepSeq) return;
                stepSeq++;
                Log.w(TAG, "YC read timeout type=" + type);
                lastError = "读取超时";
                next();
            }, STEP_TIMEOUT_MS);
            try {
                YCBTClient.healthHistoryData(type, (code, p1, resultMap) -> {
                    main.post(() -> {
                        if (token != stepSeq) return;
                        stepSeq++;
                        String raw = String.valueOf(resultMap);
                        if (raw.length() > 4000) raw = raw.substring(0, 4000) + "...";
                        Log.i(TAG, "YC raw type=" + type + " code=" + code + " map=" + raw);
                        if (code == Constants.CODE.Code_OK) {
                            received++;
                            parse(type, resultMap);
                        } else {
                            lastError = "code=" + code;
                            Log.w(TAG, "YC read fail type=" + type + " code=" + code);
                        }
                        next();
                    });
                });
            } catch (Throwable e) {
                lastError = e.getClass().getSimpleName() + ":" + e.getMessage();
                Log.e(TAG, "YC read call failed type=" + type, e);
                next();
            }
        }

        private void finish() {
            stepSeq++;
            generation++;
            ACTIVE.set(false);
            try {
                if (metrics.length() == 0) {
                    // 新设备/未产生历史记录时 SDK 可能返回 code=-4，这不是连接失败。
                    String message = lastError.isEmpty()
                            ? "设备暂无历史数据，请佩戴并记录后再读"
                            : "设备暂无历史数据（" + lastError + "），请佩戴并记录后再读";
                    Log.w(TAG, "YC read no metrics " + message);
                    main.post(() -> listener.onError(message));
                    return;
                }
                String summary = "已读取 " + metrics.length() + " 项玉成戒指数据";
                Log.i(TAG, "YC read done metrics=" + metrics.length());
                main.post(() -> listener.onMetrics(metrics, summary));
            } catch (Throwable e) {
                main.post(() -> listener.onError("整理数据失败：" + e.getMessage()));
            }
        }

        private void status(String message) {
            main.post(() -> listener.onStatus(message));
        }

        private void parse(int type, HashMap resultMap) {
            if (resultMap == null || resultMap.isEmpty()) return;
            try {
                if (type == Constants.DATATYPE.Health_HistorySport) {
                    parseSport(resultMap);
                } else if (type == Constants.DATATYPE.Health_HistorySleep) {
                    parseSleep(resultMap);
                } else if (type == Constants.DATATYPE.Health_HistoryHeart) {
                    parseHeart(resultMap);
                } else if (type == Constants.DATATYPE.Health_HistoryBlood) {
                    parseBlood(resultMap);
                } else if (type == Constants.DATATYPE.Health_HistoryAll) {
                    parseAll(resultMap);
                } else if (type == Constants.DATATYPE.Health_History_Body_Data) {
                    parseBody(resultMap);
                }
            } catch (Throwable e) {
                lastError = e.getClass().getSimpleName();
                Log.w(TAG, "parse type=" + type + " failed", e);
            }
        }

        private void parseSport(HashMap map) {
            String todayKey = java.time.LocalDate.now().toString();
            int daySteps = 0;
            double dayKcal = 0;
            for (Map item : list(map.get("data"))) {
                long start = seconds(item.get("sportStartTime"));
                long end = seconds(item.get("sportEndTime"));
                long at = end > 0 ? end : start;
                int steps = integer(item.get("sportStep"));
                double kcal = number(item.get("sportCalorie"));
                double distance = number(item.get("sportDistance"));
                if (steps > 0) {
                    metric("steps", steps, "count", at);
                    if (isToday(at, todayKey)) daySteps += steps;
                }
                if (kcal > 0) {
                    metric("active_energy", round1(kcal), "kcal", at);
                    if (isToday(at, todayKey)) dayKcal += kcal;
                }
                if (distance > 0) {
                    // YC 文档未写距离单位；通常为米，统一转 km。真机确认后再校正。
                    metric("distance", round2(distance / 1000.0), "km", at);
                }
            }
            // 1.5.382：把今日累计步数写入本地 day totals，供久坐监测识别"用户中途已经走动"。
            // 只用于活动信号与本地展示，不改变后端上报链路（历史段仍按原逻辑上报）。
            if (daySteps > 0) {
                try {
                    new RingDeviceStore(context).saveDayTotals(todayKey, daySteps,
                            dayKcal > 0 ? round1(dayKcal) : -1, -1);
                    Log.i(TAG, "YC day totals today=" + todayKey + " steps=" + daySteps
                            + " kcal=" + round1(dayKcal));
                } catch (Throwable e) {
                    Log.w(TAG, "YC save day totals failed: " + e.getMessage());
                }
            }
        }

        private static boolean isToday(long epochMs, String todayKey) {
            try {
                return OffsetDateTime.ofInstant(Instant.ofEpochMilli(epochMs), ZoneId.systemDefault())
                        .toLocalDate().toString().equals(todayKey);
            } catch (Throwable ignored) {
                return false;
            }
        }

        private void parseSleep(HashMap map) {
            // YC 新协议 data 是 List<YCHealthDataSleep>（一项一晚），旧协议是单个 Map。
            // 新协议字段单位是秒（deepSleepSeconds/lightSleepSeconds/remSleepSeconds），
            // 旧协议字段单位是分钟（*Minutes）或历史 *Total；必须两种都兼容。
            List<Map> items = list(map.get("data"));
            if (items.isEmpty()) {
                Map single = map(map.get("data"));
                if (!single.isEmpty()) items = java.util.Collections.singletonList(single);
            }
            if (items.isEmpty()) return;

            Map best = null;
            long bestEnd = Long.MIN_VALUE;
            long bestStart = 0;
            double bestTotalMinutes = 0;
            double bestDeep = 0;
            double bestLight = 0;
            double bestRem = 0;
            int bestWake = 0;

            for (Map item : items) {
                long end = seconds(first(item, "endTimeStamp", "endTime", "sleepEndTime", "stopTime"));
                long start = seconds(first(item, "startTimeStamp", "startTime", "sleepStartTime"));
                if (end <= 0) end = start;
                if (end <= 0) continue;
                double deepSec = number(first(item, "deepSleepSeconds"));
                double lightSec = number(first(item, "lightSleepSeconds"));
                double remSec = number(first(item, "remSleepSeconds"));
                double deepMin = number(first(item, "deepSleepMinutes"));
                double lightMin = number(first(item, "lightSleepMinutes"));
                double remMin = number(first(item, "remSleepMinutes"));
                double deep = deepSec > 0 ? deepSec / 60.0 : deepMin;
                double light = lightSec > 0 ? lightSec / 60.0 : lightMin;
                double rem = remSec > 0 ? remSec / 60.0 : remMin;
                if (deep <= 0 && light <= 0 && rem <= 0) {
                    // 兼容旧审计里出现过的 *Total（当时按秒处理）。
                    double deepTotal = number(first(item, "deepSleepTotal", "deepSleep"));
                    double lightTotal = number(first(item, "lightSleepTotal", "lightSleep"));
                    double remTotal = number(first(item, "rapidEyeMovementTotal", "remSleep"));
                    deep = deepTotal > 0 ? deepTotal / 60.0 : 0;
                    light = lightTotal > 0 ? lightTotal / 60.0 : 0;
                    rem = remTotal > 0 ? remTotal / 60.0 : 0;
                }
                double total = deep + light + rem;
                if (total <= 0) {
                    double totalSeconds = number(first(item, "totalSleepSeconds", "sleepTotalSeconds"));
                    double totalMinutes = number(first(item, "totalSleepMinutes", "sleepTotalMinutes", "allSleepTime"));
                    if (totalSeconds > 0) total = totalSeconds / 60.0;
                    else if (totalMinutes > 0) total = totalMinutes;
                }
                if (total <= 0 || total > 24 * 60) continue;
                if (end >= bestEnd) {
                    best = item;
                    bestEnd = end;
                    bestStart = start;
                    bestTotalMinutes = total;
                    bestDeep = deep;
                    bestLight = light;
                    bestRem = rem;
                    bestWake = (int) number(first(item, "wakeCount", "weakupNum", "awakeCount"));
                }
            }
            if (best == null || bestTotalMinutes <= 0) {
                Log.i(TAG, "YC sleep no usable segment items=" + items.size()
                        + " raw=" + String.valueOf(map.get("data")).substring(0,
                        Math.min(600, String.valueOf(map.get("data")).length())));
                return;
            }
            long at = bestEnd > 0 ? bestEnd : bestStart;
            metric("sleep", round2(bestTotalMinutes / 60.0), "h", at);
            try {
                RingDeviceStore store = new RingDeviceStore(context);
                store.saveSleepStructure((int) Math.round(bestTotalMinutes),
                        (int) Math.round(bestDeep), (int) Math.round(bestLight), bestWake,
                        hm(bestStart), hm(bestEnd));
                store.saveSleepSnapshot(new java.text.SimpleDateFormat("yyyy-MM-dd",
                        java.util.Locale.US).format(new java.util.Date(at)),
                        (int) Math.round(bestTotalMinutes));
            } catch (Throwable e) {
                Log.w(TAG, "YC save sleep structure failed: " + e.getMessage());
            }
            Log.i(TAG, "YC sleep resolved totalMin=" + Math.round(bestTotalMinutes)
                    + " deepMin=" + Math.round(bestDeep) + " lightMin=" + Math.round(bestLight)
                    + " remMin=" + Math.round(bestRem) + " wake=" + bestWake
                    + " start=" + bestStart + " end=" + bestEnd + " segments=" + items.size());
        }

        private void parseHeart(HashMap map) {
            Map latest = null;
            long latestAt = 0;
            for (Map item : list(map.get("data"))) {
                long at = seconds(item.get("heartStartTime"));
                int hr = integer(item.get("heartValue"));
                if (hr > 0 && at >= latestAt) {
                    latest = item;
                    latestAt = at;
                }
            }
            if (latest != null) {
                int hr = integer(latest.get("heartValue"));
                if (hr >= 30 && hr <= 210) metric("heart_rate", hr, "bpm", latestAt);
            }
        }

        private void parseBlood(HashMap map) {
            Map latest = null;
            long latestAt = 0;
            for (Map item : list(map.get("data"))) {
                long at = seconds(item.get("bloodStartTime"));
                if (at >= latestAt) {
                    latest = item;
                    latestAt = at;
                }
            }
            if (latest == null) return;
            int sys = integer(latest.get("bloodSBP"));
            int dia = integer(latest.get("bloodDBP"));
            if (sys >= 60 && sys <= 260 && dia >= 30 && dia <= 160 && sys > dia) {
                try {
                    JSONObject m = new JSONObject();
                    m.put("metric_type", "blood_pressure");
                    m.put("value_text", sys + "/" + dia);
                    m.put("unit", "mmHg");
                    m.put("start_at", iso(latestAt));
                    m.put("source", "yucheng");
                    addUnique(m);
                } catch (Throwable ignored) {
                }
            }
        }

        private void parseAll(HashMap map) {
            // 组合数据可能是 Map，也可能是 List<Map>；优先取最新时间。
            Map latest = null;
            long latestAt = 0;
            Map single = map(map.get("data"));
            if (!single.isEmpty()) {
                latest = single;
                latestAt = seconds(single.get("startTime"));
            }
            for (Map item : list(map.get("data"))) {
                long at = seconds(item.get("startTime"));
                if (at >= latestAt) {
                    latest = item;
                    latestAt = at;
                }
            }
            if (latest == null) return;
            int hr = integer(first(latest, "heartValue", "heartRate"));
            if (hr >= 30 && hr <= 210) metric("heart_rate", hr, "bpm", latestAt);
            int sys = integer(first(latest, "SBPValue", "SBP"));
            int dia = integer(first(latest, "DBPValue", "DBP"));
            if (sys >= 60 && sys <= 260 && dia >= 30 && dia <= 160 && sys > dia) {
                try {
                    JSONObject m = new JSONObject();
                    m.put("metric_type", "blood_pressure");
                    m.put("value_text", sys + "/" + dia);
                    m.put("unit", "mmHg");
                    m.put("start_at", iso(latestAt));
                    m.put("source", "yucheng");
                    addUnique(m);
                } catch (Throwable ignored) {
                }
            }
            int spo2 = integer(first(latest, "OOValue", "bloodOxygen"));
            if (spo2 >= 1 && spo2 <= 100) metric("spo2", spo2, "%", latestAt);
            int hrv = integer(first(latest, "hrvValue", "hrv"));
            if (hrv > 0 && hrv <= 300) metric("hrv", hrv, "ms", latestAt);
            double temp = integer(first(latest, "tempIntValue", "tempInteger"))
                    + integer(first(latest, "tempFloatValue", "tempFloat")) / 10.0;
            if (temp >= 30 && temp <= 45) metric("temperature", round1(temp), "°C", latestAt);
        }

        private void parseBody(HashMap map) {
            Map latest = null;
            long latestAt = 0;
            for (Map item : list(map.get("data"))) {
                long at = seconds(item.get("time"));
                if (at >= latestAt) {
                    latest = item;
                    latestAt = at;
                }
            }
            if (latest == null) return;
            int pressure = integer(first(latest, "pressureInteger", "pressure"));
            if (pressure > 0 && pressure <= 100) metric("stress", pressure, "", latestAt);
            int hrv = integer(first(latest, "hrvInteger", "hrv"));
            if (hrv > 0 && hrv <= 300) metric("hrv", hrv, "ms", latestAt);
        }

        private void metric(String type, Object value, String unit, long at) {
            try {
                JSONObject m = new JSONObject();
                m.put("metric_type", type);
                m.put("value", value);
                m.put("unit", unit);
                m.put("start_at", iso(at));
                m.put("source", "yucheng");
                addUnique(m);
            } catch (Throwable ignored) {
            }
        }

        private void addUnique(JSONObject m) {
            String key = m.optString("metric_type") + "|" + m.optString("start_at")
                    + "|" + m.optString("value") + "|" + m.optString("value_text");
            if (!seen.add(key)) return;
            metrics.put(m);
        }
    }

    private static List<Map> list(Object value) {
        List<Map> result = new ArrayList<>();
        if (value instanceof List) {
            for (Object item : (List) value) {
                if (item instanceof Map) result.add((Map) item);
            }
        }
        return result;
    }

    private static Map map(Object value) {
        if (value instanceof Map) return (Map) value;
        return new HashMap();
    }

    private static Object first(Map map, String... keys) {
        if (map == null) return null;
        for (String key : keys) {
            if (map.containsKey(key)) return map.get(key);
        }
        return null;
    }

    private static int integer(Object value) {
        if (value instanceof Number) return ((Number) value).intValue();
        try {
            return Integer.parseInt(String.valueOf(value));
        } catch (Throwable ignored) {
            return 0;
        }
    }

    private static double number(Object value) {
        if (value instanceof Number) return ((Number) value).doubleValue();
        try {
            return Double.parseDouble(String.valueOf(value));
        } catch (Throwable ignored) {
            return 0;
        }
    }

    private static long seconds(Object value) {
        long raw = (long) number(value);
        if (raw <= 0) return System.currentTimeMillis();
        // 文档为秒；部分固件返回毫秒，做一次容错。
        if (raw < 100000000000L) raw *= 1000L;
        return raw;
    }

    private static String iso(long epochMs) {
        try {
            return OffsetDateTime.ofInstant(Instant.ofEpochMilli(epochMs), ZoneId.systemDefault())
                    .format(DateTimeFormatter.ISO_OFFSET_DATE_TIME);
        } catch (Throwable ignored) {
            return OffsetDateTime.now().format(DateTimeFormatter.ISO_OFFSET_DATE_TIME);
        }
    }

    private static String hm(long epochMs) {
        if (epochMs <= 0) return "";
        try {
            return OffsetDateTime.ofInstant(Instant.ofEpochMilli(epochMs), ZoneId.systemDefault())
                    .format(DateTimeFormatter.ofPattern("HH:mm"));
        } catch (Throwable ignored) {
            return "";
        }
    }

    private static double round1(double value) {
        return Math.round(value * 10.0) / 10.0;
    }

    private static double round2(double value) {
        return Math.round(value * 100.0) / 100.0;
    }
}
