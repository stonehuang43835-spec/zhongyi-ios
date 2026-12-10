package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 首页复查待办的“已办/忽略”状态（按计划日期隔离，新日期会重新出现）。 */
public final class PlanTodoStore {
    private static final String PREFS = "plan_todo_state";
    private static final String PREFIX = "state_";

    private PlanTodoStore() {
    }

    public static boolean isHandled(Context context, CareTrendPlanner.Plan plan) {
        if (context == null || plan == null) return false;
        String value = prefs(context).getString(key(plan), "");
        return "done".equals(value) || "ignored".equals(value);
    }

    public static void markDone(Context context, CareTrendPlanner.Plan plan) {
        mark(context, plan, "done");
    }

    public static void markIgnored(Context context, CareTrendPlanner.Plan plan) {
        mark(context, plan, "ignored");
    }

    public static void clear(Context context, CareTrendPlanner.Plan plan) {
        if (context == null || plan == null) return;
        prefs(context).edit().remove(key(plan)).apply();
    }

    private static void mark(Context context, CareTrendPlanner.Plan plan, String state) {
        if (context == null || plan == null) return;
        prefs(context).edit().putString(key(plan), state).apply();
        prune(context);
    }

    private static String key(CareTrendPlanner.Plan plan) {
        String source = plan.sourceId == null ? "" : plan.sourceId;
        String date = plan.nextDateIso == null ? "" : plan.nextDateIso;
        return PREFIX + source + "|" + date;
    }

    private static void prune(Context context) {
        try {
            SharedPreferences p = prefs(context);
            long cutoff = System.currentTimeMillis() - 120L * 86400000L;
            SimpleDateFormat fmt = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA);
            for (String key : p.getAll().keySet()) {
                if (!key.startsWith(PREFIX)) continue;
                int index = key.lastIndexOf('|');
                if (index < 0 || index + 1 >= key.length()) continue;
                try {
                    long at = fmt.parse(key.substring(index + 1)).getTime();
                    if (at < cutoff) p.edit().remove(key).apply();
                } catch (Throwable ignored) {
                }
            }
        } catch (Throwable ignored) {
        }
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext()
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }
}
