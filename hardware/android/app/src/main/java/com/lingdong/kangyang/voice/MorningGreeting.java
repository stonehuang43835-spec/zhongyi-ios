package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;
import android.view.ViewGroup;
import android.widget.CheckBox;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.core.content.ContextCompat;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 晨起 AI 问候：每天首次进入自动弹出，展示睡眠/状态/建议，默认语音播报且可关闭。 */
public final class MorningGreeting {
    private static final String PREF = "morning_greeting";
    private static final String KEY_VOICE = "voice_enabled";
    private static final String KEY_LAST_DATE = "last_date";
    private static boolean showing;
    private static boolean fetched;

    private MorningGreeting() {
    }

    public static boolean voiceEnabled(Context context) {
        return prefs(context).getBoolean(KEY_VOICE, true);
    }

    public static void setVoiceEnabled(Context context, boolean enabled) {
        prefs(context).edit().putBoolean(KEY_VOICE, enabled).apply();
    }

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    private static String today() {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).format(new Date());
    }

    /** 今天是否已经自动问候过（用于首页今日陪伴状态）。 */
    public static boolean hasGreetedToday(Context context) {
        return today().equals(prefs(context).getString(KEY_LAST_DATE, ""));
    }

    /** 每天一次、05:00–11:00 自动弹；force=true 用于「我的 → 每日问候语」预览。 */
    public static void maybeShow(Activity activity, boolean force) {
        if (activity == null || activity.isFinishing() || showing || fetched) return;
        int hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY);
        if (!force && (hour < 5 || hour > 11)) return;
        SharedPreferences sp = prefs(activity);
        if (!force && today().equals(sp.getString(KEY_LAST_DATE, ""))) return;
        fetched = true;
        // 强制规则：晨起播报内容必须基于“刚更新过”的可穿戴数据。
        // 已绑定戒指/手环时先触发一次强制同步，等同步成功广播或超时后再拉 morning 内容。
        syncWearablesThen(activity, () -> new ApiClient(activity).get("/api/v1/daily-care/morning?local_hour=" + hour + "&local_date=" + today(), new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                fetched = false;
                if (activity.isFinishing() || data == null) return;
                sp.edit().putString(KEY_LAST_DATE, today()).apply();
                show(activity, data, false);
            }

            @Override public void onError(String message) {
                fetched = false;
            }
        }));
    }

    /**
     * 已绑定可穿戴设备时，先强制同步一次再执行 action。
     * 未绑定直接执行；同步成功广播或 20s 超时后执行，保证不无限等待。
     */
    private static void syncWearablesThen(final Activity activity, final Runnable action) {
        boolean bound = false;
        try {
            bound = new RingDeviceStore(activity).isBound();
        } catch (Throwable ignored) {
        }
        if (!bound) {
            action.run();
            return;
        }
        final boolean[] finished = new boolean[]{false};
        final BroadcastReceiver[] receiverRef = new BroadcastReceiver[1];
        final Handler handler = new Handler(Looper.getMainLooper());
        final Runnable finish = () -> {
            if (finished[0]) return;
            finished[0] = true;
            try {
                if (receiverRef[0] != null) activity.unregisterReceiver(receiverRef[0]);
            } catch (Throwable ignored) {
            }
            handler.post(action);
        };
        receiverRef[0] = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                finish.run();
            }
        };
        try {
            ContextCompat.registerReceiver(activity, receiverRef[0],
                    new IntentFilter(RingAutoSync.ACTION_RING_SYNCED),
                    ContextCompat.RECEIVER_NOT_EXPORTED);
        } catch (Throwable ignored) {
            action.run();
            return;
        }
        handler.postDelayed(finish, 20000L);
        try {
            RingAutoSync.syncNow(activity);
        } catch (Throwable ignored) {
            finish.run();
        }
    }

    private static void show(final Activity activity, final JSONObject data, boolean preview) {
        if (showing) return;
        showing = true;
        LinearLayout root = NativeUi.column(activity);
        root.setPadding(dp(activity, 20), dp(activity, 14), dp(activity, 20), dp(activity, 8));
        TextView eyebrow = NativeUi.eyebrow(activity, "AI MORNING CARE");
        root.addView(eyebrow);
        TextView title = NativeUi.title(activity,
                data.optString("greeting", "早上好") + "，" + data.optString("member_name", "你"));
        root.addView(title);
        TextView subtitle = NativeUi.body(activity,
                data.optString("date", "") + " · 今日康养问候");
        subtitle.setPadding(0, dp(activity, 4), 0, dp(activity, 10));
        root.addView(subtitle);

        JSONArray status = data.optJSONArray("status_lines");
        if (status != null && status.length() > 0) {
            root.addView(NativeUi.sectionTitle(activity, "最近睡眠与今日状态"));
            for (int i = 0; i < status.length(); i++) {
                String line = SleepInsight.sanitize(status.optString(i, "").trim());
                if (!line.isEmpty()) root.addView(bullet(activity, "· " + line));
            }
        }
        JSONArray advice = data.optJSONArray("advice");
        if (advice != null && advice.length() > 0) {
            TextView label = NativeUi.sectionTitle(activity, "今日康养建议");
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(activity, 10);
            root.addView(label, lp);
            for (int i = 0; i < advice.length(); i++) {
                String line = advice.optString(i, "").trim();
                if (!line.isEmpty()) root.addView(bullet(activity, (i + 1) + ". " + line));
            }
        }
        TextView voiceHint = NativeUi.text(activity,
                "默认会语音播报今日问候；如不想听，可取消下方勾选，设置会被记住。",
                9, NativeUi.color(activity, R.color.care_muted), false);
        voiceHint.setPadding(0, dp(activity, 10), 0, 0);
        root.addView(voiceHint);
        final CheckBox voice = new CheckBox(activity);
        voice.setText("语音播报今日问候");
        voice.setTextSize(13);
        voice.setChecked(voiceEnabled(activity));
        root.addView(voice);
        SessionStore morningStore = new SessionStore(activity);
        final ServerTts firstTts = new ServerTts(activity, morningStore.server(), morningStore.token(), new LocalTts());
        final ServerTts[] currentTts = new ServerTts[]{firstTts};
        if (voiceEnabled(activity)) {
            firstTts.speakPassive(SleepInsight.sanitize(data.optString("voice_text", "")));
        }
        voice.setOnCheckedChangeListener((buttonView, isChecked) -> {
            setVoiceEnabled(activity, isChecked);
            if (isChecked) {
                currentTts[0].shutdown();
                SessionStore freshStore = new SessionStore(activity);
                ServerTts fresh = new ServerTts(activity, freshStore.server(), freshStore.token(), new LocalTts());
                currentTts[0] = fresh;
                fresh.speakPassive(SleepInsight.sanitize(data.optString("voice_text", "")));
            } else {
                currentTts[0].stop();
            }
        });
        LinearLayout buttons = NativeUi.row(activity);
        LinearLayout.LayoutParams buttonsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        buttonsLp.topMargin = dp(activity, 10);
        com.google.android.material.button.MaterialButton guidance = NativeUi.ghostButton(activity, "查看完整准则");
        guidance.setOnClickListener(v -> {
            activity.startActivity(new Intent(activity, DailyGuidanceActivity.class));
        });
        com.google.android.material.button.MaterialButton close = NativeUi.primaryButton(activity, "知道了");
        LinearLayout.LayoutParams lp1 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp1.rightMargin = dp(activity, 6);
        buttons.addView(guidance, lp1);
        buttons.addView(close, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(buttons, buttonsLp);
        final AlertDialog dialog = new AlertDialog.Builder(activity)
                .setView(NativeUi.scroll(activity, root))
                .create();
        close.setOnClickListener(v -> dialog.dismiss());
        dialog.setOnDismissListener(d -> {
            showing = false;
            currentTts[0].stop();
            currentTts[0].shutdown();
        });
        try {
            dialog.show();
        } catch (Throwable e) {
            showing = false;
            currentTts[0].shutdown();
        }
    }

    private static TextView bullet(Activity activity, String text) {
        TextView view = NativeUi.body(activity, text);
        view.setPadding(0, dp(activity, 2), 0, dp(activity, 2));
        return view;
    }

    private static int dp(Activity activity, int value) {
        return Math.round(value * activity.getResources().getDisplayMetrics().density);
    }
}
