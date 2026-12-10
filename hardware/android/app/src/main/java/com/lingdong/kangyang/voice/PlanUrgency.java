package com.lingdong.kangyang.voice;

import android.content.Context;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;

/**
 * 复查计划日期的颜色与待办可见规则。
 *
 * <p>提前 7 天起变爱马仕橙；超期 7 天以上变红；计划日前一天 12:00 起进入首页待办。</p>
 */
public final class PlanUrgency {
    public static final int NONE = 0;
    public static final int WINDOW = 1;
    public static final int OVERDUE = 2;
    public static final int CRITICAL = 3;

    private PlanUrgency() {
    }

    public static LocalDate dueDate(CareTrendPlanner.Plan plan) {
        if (plan == null) return null;
        try {
            return LocalDate.parse(plan.nextDateIso);
        } catch (Throwable ignored) {
            return null;
        }
    }

    public static int state(CareTrendPlanner.Plan plan) {
        LocalDate due = dueDate(plan);
        if (due == null) return NONE;
        LocalDate today = LocalDate.now();
        long days = ChronoUnit.DAYS.between(today, due);
        if (days < -7) return CRITICAL;
        if (days <= 7) return WINDOW;
        return NONE;
    }

    /** 是否已到“待办”出现时间：计划日前一天 12:00（12月30日 → 12月29日下午）。 */
    public static boolean todoVisible(CareTrendPlanner.Plan plan, LocalDateTime now) {
        LocalDate due = dueDate(plan);
        if (due == null) return false;
        LocalDateTime start = due.minusDays(1).atTime(LocalTime.NOON);
        return !now.isBefore(start);
    }

    public static int colorRes(CareTrendPlanner.Plan plan) {
        switch (state(plan)) {
            case CRITICAL:
                return R.color.care_sos;
            case WINDOW:
            case OVERDUE:
                return R.color.care_hermes_orange;
            default:
                return R.color.care_purple_deep;
        }
    }

    public static String label(CareTrendPlanner.Plan plan) {
        LocalDate due = dueDate(plan);
        if (due == null) return "";
        long days = ChronoUnit.DAYS.between(LocalDate.now(), due);
        if (days > 0) return "还有 " + days + " 天";
        if (days == 0) return "今天";
        return "已超期 " + Math.abs(days) + " 天";
    }

    public static String stateLabel(CareTrendPlanner.Plan plan) {
        switch (state(plan)) {
            case CRITICAL:
                return "已超期，优先处理";
            case WINDOW:
                return dueDate(plan) != null && dueDate(plan).isBefore(LocalDate.now())
                        ? "已超期，尽快安排" : "临近复查";
            default:
                return "计划复查";
        }
    }
}
