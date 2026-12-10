package com.lingdong.kangyang.voice;

import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.net.Uri;
import android.provider.MediaStore;

import org.json.JSONObject;

import java.io.OutputStream;

/**
 * 分享卡/邀请卡（task-81）：生成图片、保存相册、系统分享。
 *
 * <p>后端 task-80 接口就绪前：优先用本地已有数据（AI 今日行动缓存/会员/邀请码）构造兜底卡，
 * 字段缺失自动隐藏；隐私默认脱敏。</p>
 */
public final class ShareCards {
    private static final String TAG = "ShareCards";

    private ShareCards() {
    }

    /** 无后端时用本地缓存构造每日卡；返回 null 表示完全没有可展示数据。 */
    public static JSONObject buildLocalDailyCard(Context context) {
        try {
            SessionStore session = new SessionStore(context);
            String memberId = session.memberId();
            JSONObject card = new JSONObject();
            card.put("card_type", "daily");
            card.put("date", InterventionTodayStore.today());
            JSONObject today = InterventionTodayStore.get(context, memberId);
            JSONObject adherence = today == null ? null : today.optJSONObject("adherence");
            if (adherence != null) {
                JSONObject behaviors = adherence.optJSONObject("behaviors");
                JSONObject medication = adherence.optJSONObject("medication");
                JSONObject rates = new JSONObject();
                if (behaviors != null) rates.put("behaviors_rate", behaviors.optDouble("rate", 0));
                if (medication != null) rates.put("medication_rate", medication.optDouble("rate", 0));
                card.put("adherence", rates);
            }
            int streak = InterventionTodayStore.streak(context, memberId);
            card.put("streak_days", streak);
            if (today != null) {
                String summary = today.optString("summary", "").trim();
                if (!summary.isEmpty()) card.put("ai_summary", summary);
                int alertCount = today.optJSONArray("alerts") == null ? 0 : today.optJSONArray("alerts").length();
                if (alertCount > 0) card.put("risk_level", alertCount >= 2 ? "high" : "medium");
                org.json.JSONArray protocols = today.optJSONArray("protocols");
                if (protocols != null && protocols.length() > 0) {
                    JSONObject first = protocols.optJSONObject(0);
                    if (first != null) {
                        String why = first.optString("why", "").trim();
                        if (!why.isEmpty()) card.put("basis", why);
                    }
                }
            }
            card.put("disclaimer", context.getString(R.string.iv_disclaimer));
            String inviteCode = session.getClass() == null ? "" : "";
            if (!inviteCode.isEmpty()) card.put("invite_code", inviteCode);
            card.put("privacy", privacy(context));
            return card;
        } catch (Exception e) {
            return null;
        }
    }

    public static JSONObject privacy(Context context) {
        JSONObject privacy = new JSONObject();
        try {
            android.content.SharedPreferences prefs = context.getSharedPreferences(
                    "share_privacy", Context.MODE_PRIVATE);
            // 默认脱敏：姓名/手机号隐藏；具体指标默认仅展示聚合数字
            privacy.put("mask_name", prefs.getBoolean("mask_name", true));
            privacy.put("mask_metrics", prefs.getBoolean("mask_metrics", false));
        } catch (Exception ignored) {
        }
        return privacy;
    }

    public static void savePrivacy(Context context, boolean maskName, boolean maskMetrics) {
        context.getSharedPreferences("share_privacy", Context.MODE_PRIVATE).edit()
                .putBoolean("mask_name", maskName)
                .putBoolean("mask_metrics", maskMetrics)
                .apply();
    }

    /** 把 View 渲染成 PNG 并保存到相册；返回 content Uri（失败 null）。 */
    public static Uri saveViewToPictures(Context context, android.view.View view, String fileName) {
        if (context == null || view == null || view.getWidth() <= 0 || view.getHeight() <= 0) return null;
        try {
            Bitmap bitmap = Bitmap.createBitmap(view.getWidth(), view.getHeight(), Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(bitmap);
            view.draw(canvas);
            ContentValues values = new ContentValues();
            values.put(MediaStore.Images.Media.DISPLAY_NAME, fileName);
            values.put(MediaStore.Images.Media.MIME_TYPE, "image/png");
            values.put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/LingdongKangyang");
            Uri uri = context.getContentResolver().insert(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
            if (uri == null) return null;
            try (OutputStream out = context.getContentResolver().openOutputStream(uri)) {
                if (out == null) return null;
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, out);
            }
            return uri;
        } catch (Exception e) {
            android.util.Log.w(TAG, "saveViewToPictures failed: " + e.getMessage());
            return null;
        }
    }

    /** 系统分享图片；返回是否成功拉起。 */
    public static boolean shareImage(Context context, Uri uri, String text) {
        if (context == null || uri == null) return false;
        try {
            Intent send = new Intent(Intent.ACTION_SEND);
            send.setType("image/png");
            send.putExtra(Intent.EXTRA_STREAM, uri);
            if (text != null && !text.isEmpty()) send.putExtra(Intent.EXTRA_TEXT, text);
            send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            context.startActivity(Intent.createChooser(send,
                    context.getString(R.string.share_system_chooser)));
            return true;
        } catch (Exception e) {
            return false;
        }
    }
}
