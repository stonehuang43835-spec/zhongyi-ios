package com.lingdong.kangyang.voice;

import android.content.Context;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * summary 缺项时的"最近记录"兜底（task-14）。
 *
 * <p>后端 `/members/{id}/wearables/summary?days=1` 的时间窗可能不含某个指标（例如昨夜睡眠、
 * 更早一次血压），但数据库里其实有历史记录。这里对缺失指标回退
 * `GET /members/{id}/wearables/metrics?metric_type=X&days=7&limit=1` 取最近一条，
 * 由调用方以"最近记录 · 时间"展示，而不是显示 `--` / 待同步。</p>
 *
 * <p>内存缓存 5 分钟（含"确实没有记录"的负结果），避免首页 15 秒轮询反复打请求。</p>
 */
public final class WearableLatest {
    private static final long TTL_MS = 5 * 60 * 1000L; // 用户强制规则：前端 5 分钟刷新一次
    private static final Map<String, Cached> CACHE = new HashMap<>();

    private WearableLatest() {
    }

    /** 一条最近记录（字段与后端 serialize_metric 对齐）。 */
    public static final class Record {
        public final String type;
        public final double value;
        public final String valueText;
        public final String unit;
        public final long atMillis;

        Record(String type, double value, String valueText, String unit, long atMillis) {
            this.type = type;
            this.value = value;
            this.valueText = valueText == null ? "" : valueText;
            this.unit = unit == null ? "" : unit;
            this.atMillis = atMillis;
        }

        public boolean hasValue() {
            return !Double.isNaN(value) || !valueText.isEmpty();
        }

        /** 今天 HH:mm / 昨天 HH:mm / MM-dd HH:mm；无效返回 ""。 */
        public String timeLabel() {
            return atMillis > 0 ? WearableFreshness.format(atMillis) : "";
        }
    }

    public interface Listener {
        /** 回调在主线程；可能为空 map（说明数据库里确实没有该指标记录）。 */
        void onDone(Map<String, Record> records);
    }

    private static final class Cached {
        Record record;
        long fetchedAt;
    }

    /**
     * 拉取 types 中缺失指标的最近一条记录。
     *
     * @param context 任意 Context（内部取 applicationContext）
     * @param memberId 成员 id
     * @param types 缺失的 metric_type 列表
     * @param listener 主线程回调（不会为 null 时不回调）
     */
    public static void fetch(final Context context, final String memberId,
                             final List<String> types, final Listener listener) {
        if (listener == null) return;
        final Map<String, Record> result = new HashMap<>();
        if (context == null || memberId == null || memberId.isEmpty() || types == null || types.isEmpty()) {
            listener.onDone(result);
            return;
        }
        final Context app = context.getApplicationContext();
        final String activeSource = WearableProfiles.activeSource(app);
        final List<String> need = new ArrayList<>();
        long now = System.currentTimeMillis();
        synchronized (CACHE) {
            for (String type : types) {
                if (type == null || type.isEmpty()) continue;
                Cached cached = CACHE.get(cacheKey(memberId, activeSource, type));
                if (cached != null && now - cached.fetchedAt < TTL_MS) {
                    if (cached.record != null) result.put(type, cached.record);
                    continue;
                }
                need.add(type);
            }
        }
        if (need.isEmpty()) {
            listener.onDone(result);
            return;
        }
        Log.i("WearableLatest", "fetch member=" + memberId + " source=" + activeSource + " types=" + need);
        final AtomicInteger pending = new AtomicInteger(need.size());
        for (final String type : need) {
            String url = "/api/v1/members/" + memberId + "/wearables/metrics?metric_type="
                    + android.net.Uri.encode(type) + "&days=7&limit=10";
            new ApiClient(app).get(url, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    JSONArray items = data == null ? null : data.optJSONArray("items");
                    JSONObject item = null;
                    JSONObject fallback = null;
                    if (items != null) {
                        for (int i = 0; i < items.length(); i++) {
                            JSONObject candidate = items.optJSONObject(i);
                            if (candidate == null) continue;
                            if (fallback == null) fallback = candidate;
                            String source = candidate.optString("source", "");
                            if (activeSource.isEmpty() || source.isEmpty()
                                    || activeSource.equalsIgnoreCase(source)) {
                                item = candidate;
                                break;
                            }
                        }
                    }
                    if (item == null) item = fallback;
                    Record record = null;
                    if (item != null) {
                        double value = item.optDouble("value", Double.NaN);
                        String valueText = item.optString("value_text", "");
                        long at = WearableFreshness.toMillis(item.optString("start_at", ""));
                        if (!Double.isNaN(value) || !valueText.isEmpty()) {
                            record = new Record(type, value, valueText,
                                    item.optString("unit", ""), at);
                        }
                    }
                    remember(memberId, activeSource, type, record);
                    if (record != null) {
                        result.put(type, record);
                        Log.i("WearableLatest", "hit " + type + " source=" + activeSource
                                + " value=" + record.value
                                + " text=" + record.valueText + " at=" + record.atMillis);
                    } else {
                        Log.i("WearableLatest", "empty " + type);
                    }
                    if (pending.decrementAndGet() == 0) {
                        Log.i("WearableLatest", "done records=" + result.size());
                        listener.onDone(result);
                    }
                }

                @Override public void onError(String message) {
                    // 网络失败也缓存负结果（5 分钟内不重复打），下一次进入/轮询自动重试。
                    Log.i("WearableLatest", "fail " + type + " " + message);
                    remember(memberId, activeSource, type, null);
                    if (pending.decrementAndGet() == 0) listener.onDone(result);
                }
            });
        }
    }

    /** 设备数据同步成功后清空兜底缓存，避免继续展示同步前的旧记录（task-30）。 */
    public static void invalidate() {
        synchronized (CACHE) {
            int size = CACHE.size();
            CACHE.clear();
            if (size > 0) Log.i("WearableLatest", "invalidate cleared=" + size);
        }
    }

    private static void remember(String memberId, String source, String type, Record record) {
        synchronized (CACHE) {
            Cached cached = new Cached();
            cached.record = record;
            cached.fetchedAt = System.currentTimeMillis();
            CACHE.put(cacheKey(memberId, source, type), cached);
        }
    }

    private static String cacheKey(String memberId, String source, String type) {
        return memberId + "|" + (source == null ? "" : source) + "|" + type;
    }
}
