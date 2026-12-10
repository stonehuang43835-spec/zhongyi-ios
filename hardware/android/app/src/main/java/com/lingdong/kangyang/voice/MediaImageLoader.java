package com.lingdong.kangyang.voice;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;
import android.widget.ImageView;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/** 带登录态加载媒体图片（首检照片、舌象照片），统一转成内存缩略图。 */
public final class MediaImageLoader {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private MediaImageLoader() {
    }

    public static void load(Context context, ImageView view, String path) {
        load(context, view, path, 480);
    }

    public static void load(Context context, ImageView view, String path, int maxSize) {
        if (context == null || view == null || path == null || path.trim().isEmpty()) return;
        final Context app = context.getApplicationContext();
        final String value = path.trim();
        new Thread(() -> {
            try {
                byte[] raw = fetch(app, value);
                if (raw == null || raw.length == 0) return;
                Bitmap bitmap = BitmapFactory.decodeByteArray(raw, 0, raw.length);
                if (bitmap == null) return;
                Bitmap scaled = scaleDown(bitmap, maxSize);
                MAIN.post(() -> {
                    if (scaled != null) view.setImageBitmap(scaled);
                });
            } catch (Throwable ignored) {
            }
        }, "media-image").start();
    }

    /** 把 1x1 缩略图用于历史列表（可选）。 */
    public static void loadThumb(Context context, ImageView view, String path) {
        load(context, view, path, 160);
    }

    public static byte[] fetch(Context context, String path) {
        try {
            SessionStore store = new SessionStore(context);
            String token = store.token();
            if (token == null || token.trim().isEmpty()) return null;
            String base = store.server().replaceAll("/+$", "");
            String url = path.startsWith("http") ? path : base + path;
            HttpURLConnection conn = (HttpURLConnection) new URL(url).openConnection();
            conn.setConnectTimeout(6000);
            conn.setReadTimeout(8000);
            conn.setRequestProperty("Authorization", "Bearer " + token);
            if (conn.getResponseCode() != 200) return null;
            try (InputStream in = conn.getInputStream()) {
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buffer = new byte[8192];
                int read;
                while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
                return out.toByteArray();
            } finally {
                conn.disconnect();
            }
        } catch (Throwable ignored) {
            return null;
        }
    }

    private static Bitmap scaleDown(Bitmap source, int maxSize) {
        int width = source.getWidth();
        int height = source.getHeight();
        int larger = Math.max(width, height);
        if (larger <= maxSize) return source;
        float scale = maxSize / (float) larger;
        return Bitmap.createScaledBitmap(source,
                Math.max(1, Math.round(width * scale)),
                Math.max(1, Math.round(height * scale)), true);
    }
}
