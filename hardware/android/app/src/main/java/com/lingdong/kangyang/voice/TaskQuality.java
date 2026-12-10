package com.lingdong.kangyang.voice;

import org.json.JSONObject;

/** 健康任务展示质量过滤：隐藏体检元数据被误当成指标后生成的"复查采样时间"等垃圾提醒。 */
public final class TaskQuality {
    private static final String[] METADATA = {
            "采样时间", "接收时间", "报告时间", "采集时间", "终审时间", "初审时间",
            "检验时间", "审核时间", "标本条码", "检验医学科", "体检号", "登记流水",
            "门诊号", "床号", "年龄", "电话", "编号", "日期", "科室", "申请医生",
            "审核者", "检验者", "标本状态", "报告单", "共24页",
    };

    private TaskQuality() {
    }

    public static boolean isValid(JSONObject task) {
        if (task == null) return false;
        return isValidTitle(task.optString("title", ""));
    }

    public static boolean isValidTitle(String rawTitle) {
        String title = NativePersonalData.clean(rawTitle);
        if (title.isEmpty() || title.length() > 120) return false;
        if (title.contains("（上次 2026") || title.contains("（上次 1，参考 21")) return false;
        if (!title.startsWith("复查")) return true;
        for (String word : METADATA) {
            if (title.contains(word)) return false;
        }
        return true;
    }

    public static String dedupeKey(JSONObject task) {
        if (task == null) return "";
        String title = NativePersonalData.clean(task.optString("title", ""));
        String type = NativePersonalData.clean(task.optString("task_type", ""));
        return title + "|" + type;
    }
}
