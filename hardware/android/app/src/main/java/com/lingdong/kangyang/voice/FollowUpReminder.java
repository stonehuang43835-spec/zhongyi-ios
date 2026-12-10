package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * 把 {@link CareTrendPlanner} 的复查计划写成"提前一天提醒"任务。
 *
 * <p>幂等：先拉取 pending 任务按 source_id 去重，再写本地已创建 key；
 * 同一份最新报告只创建一次，避免每次打开档案页重复提醒。</p>
 */
public final class FollowUpReminder {
    private FollowUpReminder() {
    }

    public interface Callback {
        void onDone(int created, int existing, int failed);
    }

    public static void sync(Context context, String memberId, List<CareTrendPlanner.Plan> plans,
                            Callback callback) {
        if (context == null || memberId == null || memberId.isEmpty() || plans == null || plans.isEmpty()) {
            if (callback != null) callback.onDone(0, 0, 0);
            return;
        }
        List<CareTrendPlanner.Plan> targets = new ArrayList<>();
        for (CareTrendPlanner.Plan plan : plans) {
            if (plan != null && plan.sourceId != null && !plan.sourceId.isEmpty()) targets.add(plan);
            if (targets.size() >= 4) break;
        }
        if (targets.isEmpty()) {
            if (callback != null) callback.onDone(0, 0, 0);
            return;
        }
        new ApiClient(context).get("/api/v1/records/members/" + memberId + "/tasks?status=pending",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        Set<String> existing = new HashSet<>();
                        JSONArray items = data == null ? null : data.optJSONArray("items");
                        if (items != null) {
                            for (int i = 0; i < items.length(); i++) {
                                JSONObject item = items.optJSONObject(i);
                                if (item == null) continue;
                                String sourceId = item.optString("source_id", "");
                                if (!sourceId.isEmpty()) existing.add(sourceId);
                            }
                        }
                        createNext(context, memberId, targets, 0, existing, 0, 0, 0, callback);
                    }

                    @Override public void onError(String message) {
                        // 任务列表读不到时仍按本地标记补建，避免用户收不到提醒；失败只影响本次。
                        createNext(context, memberId, targets, 0, new HashSet<>(), 0, 0, 0, callback);
                    }
                });
    }

    private static void createNext(Context context, String memberId, List<CareTrendPlanner.Plan> plans,
                                   int index, Set<String> existing, int created, int skipped, int failed,
                                   Callback callback) {
        if (index >= plans.size()) {
            int c = created, e = skipped, f = failed;
            android.os.Handler handler = new android.os.Handler(android.os.Looper.getMainLooper());
            handler.post(() -> {
                if (callback != null) callback.onDone(c, e, f);
            });
            return;
        }
        CareTrendPlanner.Plan plan = plans.get(index);
        android.content.SharedPreferences prefs = context.getSharedPreferences(
                "followup_reminders_" + memberId, Context.MODE_PRIVATE);
        String prefKey = "created_" + plan.sourceId;
        if (existing.contains(plan.sourceId) || prefs.getBoolean(prefKey, false)) {
            createNext(context, memberId, plans, index + 1, existing, created, skipped + 1, failed, callback);
            return;
        }
        JSONObject body = new JSONObject();
        try {
            body.put("title", "明天记得复查" + plan.title);
            body.put("task_type", "followup");
            body.put("frequency", "once");
            body.put("due_at", plan.reminderDateIso);
            body.put("priority", "high".equals(plan.priority) ? "high" : "medium");
            body.put("notes", "计划复查日期：" + plan.nextDateIso + "。" + plan.notes
                    + "\\n这是提前一天的复查提醒；具体时间以医生安排为准。");
            body.put("source", "followup");
            body.put("source_id", plan.sourceId);
        } catch (Exception ignored) {
            createNext(context, memberId, plans, index + 1, existing, created, skipped, failed + 1, callback);
            return;
        }
        new ApiClient(context).post("/api/v1/records/members/" + memberId + "/tasks", body,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        prefs.edit().putBoolean(prefKey, true).apply();
                        createNext(context, memberId, plans, index + 1, existing, created + 1, skipped, failed, callback);
                    }

                    @Override public void onError(String message) {
                        createNext(context, memberId, plans, index + 1, existing, created, skipped, failed + 1, callback);
                    }
                });
    }
}
