package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONObject;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.Iterator;

/**
 * 可穿戴数据"更新时间"展示工具。
 *
 * <p>后端 `/members/{id}/wearables/summary` 的 `types[*].latest_at` 与
 * `blood_pressure_latest.at` 是 UTC 的 ISO 时间（无时区后缀，如 2026-11-26T08:30:00），
 * 这里统一解析成毫秒后按本地时区展示：今天显示 HH:mm，昨天显示"昨天 HH:mm"，更早显示 MM-dd HH:mm。</p>
 */
public final class WearableFreshness {
    private static final DateTimeFormatter HHMM = DateTimeFormatter.ofPattern("HH:mm");
    private static final DateTimeFormatter MMDD_HHMM = DateTimeFormatter.ofPattern("MM-dd HH:mm");

    /**
     * 硬规则：前端穿戴数据不得超过 5 分钟（见 AGENTS.md 头等强制规则）。
     * 超过这个阈值就必须判为「已过期」，不允许把它当成正常同步结果展示。
     */
    public static final long FRESH_MS = 5 * 60 * 1000L;

    /** 超过这个时长仍未拿到新数据，明确提示「设备可能已断开/没电」。 */
    public static final long STALE_ALERT_MS = 30 * 60 * 1000L;

    private WearableFreshness() {
    }

    /** 数据是否仍在 5 分钟硬规则内。 */
    public static boolean isFresh(long millis) {
        return millis > 0 && System.currentTimeMillis() - millis <= FRESH_MS;
    }

    /** 数据是否已明显过期（超过 30 分钟），用于提示设备断开或没电。 */
    public static boolean isStale(long millis) {
        return millis > 0 && System.currentTimeMillis() - millis > STALE_ALERT_MS;
    }

    /** 数据距今多少分钟（无数据返回 -1）。 */
    public static long ageMinutes(long millis) {
        if (millis <= 0) return -1;
        return Math.max(0, (System.currentTimeMillis() - millis) / 60000L);
    }

    /** 摘要里最新一条指标的时间（毫秒）；没有数据返回 0。 */
    public static long latestAtMillis(JSONObject summary) {
        if (summary == null) return 0L;
        long latest = 0L;
        JSONObject types = summary.optJSONObject("types");
        if (types != null) {
            Iterator<String> keys = types.keys();
            while (keys.hasNext()) {
                JSONObject item = types.optJSONObject(keys.next());
                if (item == null) continue;
                long ts = parseUtcMillis(item.optString("latest_at", ""));
                if (ts > latest) latest = ts;
            }
        }
        JSONObject bp = summary.optJSONObject("blood_pressure_latest");
        if (bp != null) {
            long ts = parseUtcMillis(bp.optString("at", ""));
            if (ts > latest) latest = ts;
        }
        return latest;
    }

    /** 供 UI 直接展示：更新于 16:30 / 更新于 昨天 16:30 / 更新于 11-25 16:30 / 等待同步。 */
    public static String updatedLabel(Context context, JSONObject summary) {
        long latest = latestAtMillis(summary);
        if (latest <= 0) return context == null ? "--" : context.getString(R.string.lk_no_record);
        return "更新于 " + format(latest);
    }

    public static String updatedLabel(long millis) {
        if (millis <= 0) return "--";
        return "更新于 " + format(millis);
    }

    /** 单个时间点（后端 UTC ISO）→ 本地 HH:mm / 昨天 HH:mm / MM-dd HH:mm；无效返回 ""。 */
    public static String formatIso(String iso) {
        long millis = parseUtcMillis(iso);
        return millis <= 0 ? "" : format(millis);
    }

    /** 后端 UTC ISO 时间 → 毫秒；无效返回 0。 */
    public static long toMillis(String iso) {
        return parseUtcMillis(iso);
    }

    public static String format(long millis) {
        ZoneId zone = ZoneId.systemDefault();
        LocalDateTime time = LocalDateTime.ofInstant(Instant.ofEpochMilli(millis), zone);
        LocalDate today = LocalDate.now(zone);
        if (time.toLocalDate().equals(today)) {
            return time.format(HHMM);
        }
        if (time.toLocalDate().equals(today.minus(1, ChronoUnit.DAYS))) {
            return "昨天 " + time.format(HHMM);
        }
        return time.format(MMDD_HHMM);
    }

    private static long parseUtcMillis(String iso) {
        if (iso == null || iso.trim().isEmpty()) return 0L;
        String value = iso.trim();
        try {
            // 带时区（Z 或 +08:00）
            if (value.endsWith("Z") || value.contains("+") || value.lastIndexOf('-') > 10) {
                return OffsetDateTime.parse(value).toInstant().toEpochMilli();
            }
            // 后端 _iso 输出的是 UTC 的裸时间
            return LocalDateTime.parse(value).toInstant(ZoneOffset.UTC).toEpochMilli();
        } catch (Throwable ignored) {
            try {
                return LocalDateTime.parse(value.replace(' ', 'T')).toInstant(ZoneOffset.UTC).toEpochMilli();
            } catch (Throwable ignored2) {
                return 0L;
            }
        }
    }
}
