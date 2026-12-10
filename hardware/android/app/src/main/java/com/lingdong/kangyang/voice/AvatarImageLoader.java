package com.lingdong.kangyang.voice;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.BitmapShader;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Shader;
import android.os.Handler;
import android.os.Looper;
import android.widget.ImageView;
import android.widget.TextView;

/** 统一加载成员头像（圆形），失败时保留字母占位。 */
public final class AvatarImageLoader {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private AvatarImageLoader() {
    }

    public static void load(Context context, ImageView image, TextView fallback, String avatarUrl) {
        if (context == null || image == null || avatarUrl == null || avatarUrl.trim().isEmpty()) return;
        String base = new SessionStore(context).server().replaceAll("/+$", "");
        String url = avatarUrl.startsWith("http") ? avatarUrl : base + avatarUrl;
        new Thread(() -> {
            try {
                java.io.InputStream in = new java.net.URL(url).openStream();
                Bitmap source = BitmapFactory.decodeStream(in);
                in.close();
                final Bitmap bitmap = source == null ? null : circleCrop(source);
                MAIN.post(() -> {
                    if (bitmap == null) return;
                    image.setImageBitmap(bitmap);
                    image.setVisibility(android.view.View.VISIBLE);
                    if (fallback != null) fallback.setVisibility(android.view.View.GONE);
                });
            } catch (Throwable ignored) {
            }
        }).start();
    }

    private static Bitmap circleCrop(Bitmap source) {
        int size = Math.min(source.getWidth(), source.getHeight());
        Bitmap output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(output);
        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        paint.setShader(new BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP));
        float radius = size / 2f;
        canvas.drawCircle(radius, radius, radius, paint);
        return output;
    }
}
