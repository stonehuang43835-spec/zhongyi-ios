package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Locale;

/** 语音记录历史：查询后端 /voice/utterances，显示时间、意图、转写、存档状态。 */
public class VoiceHistoryActivity extends BaseActivity {
    private ApiClient api;
    private LinearLayout list;
    private TextView status;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(24));

        LinearLayout header = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(40), dp(44)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(8), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "VOICE · HISTORY"));
        titles.addView(NativeUi.title(this, "语音记录"));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        MaterialButton refresh = NativeUi.ghostButton(this, "刷新");
        refresh.setOnClickListener(v -> load());
        header.addView(refresh);
        root.addView(header);

        status = NativeUi.body(this, "");
        status.setPadding(0, dp(4), 0, dp(8));
        root.addView(status);
        list = NativeUi.column(this);
        root.addView(list);
        setContentView(NativeUi.scroll(this, root));

        NativeUi.statusBar(this, true);
        api = new ApiClient(this);
        load();
    }

    private void load() {
        if (list == null) return;
        list.removeAllViews();
        status.setText("正在读取语音记录…");
        String memberId = new SessionStore(this).memberId();
        String path = "/api/v1/voice/utterances?limit=50";
        if (memberId != null && !memberId.isEmpty()) path += "&member_id=" + android.net.Uri.encode(memberId);
        api.get(path, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                runOnUiThread(() -> {
                    if (isFinishing()) return;
                    JSONArray items = data == null ? null : data.optJSONArray("items");
                    status.setText(items == null || items.length() == 0 ? "暂无语音记录，唤醒小安说一句话就会出现在这里。" : "");
                    if (items == null) return;
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject item = items.optJSONObject(i);
                        if (item != null) list.addView(itemCard(item));
                    }
                });
            }

            @Override public void onError(String message) {
                runOnUiThread(() -> {
                    status.setText("语音记录读取失败，请检查网络后重试。");
                    MaterialButton retry = NativeUi.ghostButton(VoiceHistoryActivity.this, "重新加载");
                    retry.setOnClickListener(v -> load());
                    list.addView(retry);
                });
            }
        });
    }

    private MaterialCardView itemCard(JSONObject item) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(14), dp(12), dp(14), dp(12));
        LinearLayout top = NativeUi.row(this);
        TextView time = NativeUi.text(this, formatTime(item.optString("created_at", "")),
                10, NativeUi.color(this, R.color.care_sub), false);
        top.addView(time, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView state = NativeUi.text(this, statusLabel(item.optString("status", "")),
                10, NativeUi.color(this, R.color.care_purple), true);
        top.addView(state);
        body.addView(top);
        TextView intent = NativeUi.text(this, intentLabel(item.optString("intent", "")),
                11, NativeUi.color(this, R.color.care_purple_deep), true);
        intent.setPadding(0, dp(4), 0, dp(2));
        body.addView(intent);
        String transcript = item.optString("transcript", "");
        TextView text = NativeUi.text(this, transcript.isEmpty() ? "（无转写）" : transcript,
                13, NativeUi.color(this, R.color.care_ink), false);
        body.addView(text);
        com.google.android.material.button.MaterialButton remind =
                NativeUi.ghostButton(this, "设为提醒");
        remind.setOnClickListener(v -> createReminder(item));
        body.addView(remind);
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(8);
        card.setLayoutParams(lp);
        return card;
    }

    /** 把任意语音/记录/沟通转成提醒事件（默认明天 09:00，可再语音改成具体时间）。 */
    private void createReminder(JSONObject item) {
        try {
            String transcript = item == null ? "" : item.optString("transcript", "");
            String title = transcript.length() > 40 ? transcript.substring(0, 40) : transcript;
            if (title.trim().isEmpty()) title = "康养提醒";
            java.time.LocalDateTime due = java.time.LocalDate.now().plusDays(1).atTime(9, 0);
            JSONObject body = new JSONObject();
            body.put("title", title);
            body.put("due_at", due.format(java.time.format.DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss")));
            body.put("member_id", new SessionStore(this).memberId());
            body.put("body", transcript);
            body.put("frequency", "once");
            body.put("source_type", "voice_utterance");
            body.put("source_id", item == null ? "" : item.optString("id", ""));
            api.post("/api/v1/reminders/events", body, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    runOnUiThread(() -> {
                        ReminderScheduler.refresh(VoiceHistoryActivity.this);
                        NativeUi.toast(VoiceHistoryActivity.this, "已转为提醒：明天 09:00");
                    });
                }
                @Override public void onError(String message) {
                    runOnUiThread(() -> NativeUi.toast(VoiceHistoryActivity.this, "提醒创建失败，请重试"));
                }
            });
        } catch (Exception e) {
            NativeUi.toast(this, "提醒创建失败，请重试");
        }
    }

    private static String statusLabel(String status) {
        if ("processed".equals(status)) return "已存档";
        if ("pending".equals(status)) return "待确认";
        if ("undone".equals(status)) return "已撤销";
        return status == null || status.isEmpty() ? "—" : status;
    }

    private static String intentLabel(String intent) {
        switch (intent == null ? "" : intent) {
            case "record_diet": return "饮食记录";
            case "record_symptom": return "症状记录";
            case "record_activity": return "活动记录";
            case "record_medication": return "用药记录";
            case "record_mood": return "心情记录";
            case "record_sleep_feeling": return "睡眠记录";
            case "record_vitals": return "指标记录";
            case "query_status": return "今日状态";
            case "query_data": return "数据查询";
            case "emergency": return "紧急提醒";
            case "query_plan": return "今日计划";
            default: return "语音记录";
        }
    }

    private static String formatTime(String raw) {
        if (raw == null || raw.isEmpty()) return "";
        try {
            if (raw.endsWith("Z") || raw.contains("+")) {
                Instant instant = Instant.parse(raw.replace("+08:00", "Z"));
                return DateTimeFormatter.ofPattern("MM-dd HH:mm", Locale.CHINA)
                        .withZone(ZoneId.systemDefault()).format(instant);
            }
            LocalDateTime local = LocalDateTime.parse(raw);
            return DateTimeFormatter.ofPattern("MM-dd HH:mm", Locale.CHINA).format(local);
        } catch (Exception e) {
            return raw.length() >= 16 ? raw.substring(5, 16).replace('T', ' ') : raw;
        }
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
