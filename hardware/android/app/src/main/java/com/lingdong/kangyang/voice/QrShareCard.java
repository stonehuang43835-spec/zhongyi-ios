package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.net.Uri;

import com.google.zxing.BarcodeFormat;
import com.google.zxing.common.BitMatrix;
import com.google.zxing.qrcode.QRCodeWriter;

import java.io.File;
import java.io.FileOutputStream;

/** 生成带二维码的家庭分享卡片，并通过系统分享（图片 + 文本链接）。 */
public final class QrShareCard {
    private QrShareCard() {
    }

    public static Bitmap createQr(String text, int size) {
        try {
            BitMatrix matrix = new QRCodeWriter().encode(
                    text == null ? "" : text, BarcodeFormat.QR_CODE, size, size);
            int[] pixels = new int[size * size];
            for (int y = 0; y < size; y++) {
                for (int x = 0; x < size; x++) {
                    pixels[y * size + x] = matrix.get(x, y) ? Color.BLACK : Color.WHITE;
                }
            }
            return Bitmap.createBitmap(pixels, size, size, Bitmap.Config.ARGB_8888);
        } catch (Throwable e) {
            return null;
        }
    }

    public static Bitmap create(Activity activity, String title, String subtitle,
                                String code, String url) {
        int width = 720;
        int height = 1040;
        Bitmap bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(bitmap);
        canvas.drawColor(Color.WHITE);

        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        paint.setColor(Color.parseColor("#F37021"));
        paint.setTextSize(26);
        paint.setTypeface(Typeface.DEFAULT_BOLD);
        paint.setLetterSpacing(0.08f);
        canvas.drawText("LINGDONG HEALTH CLOUD", 48, 72, paint);

        paint.setColor(Color.parseColor("#20212F"));
        paint.setTextSize(48);
        paint.setTypeface(Typeface.DEFAULT_BOLD);
        canvas.drawText(title == null ? "灵动康养云 · 家庭分享" : title, 48, 150, paint);

        if (subtitle != null && !subtitle.isEmpty()) {
            paint.setColor(Color.parseColor("#6B6880"));
            paint.setTextSize(24);
            paint.setTypeface(Typeface.DEFAULT);
            canvas.drawText(subtitle.length() > 26 ? subtitle.substring(0, 26) + "…" : subtitle,
                    48, 196, paint);
        }

        int qrSize = 480;
        int qrLeft = (width - qrSize) / 2;
        int qrTop = 236;
        try {
            BitMatrix matrix = new QRCodeWriter().encode(
                    url == null ? "" : url, BarcodeFormat.QR_CODE, qrSize, qrSize);
            int[] pixels = new int[qrSize * qrSize];
            for (int y = 0; y < qrSize; y++) {
                for (int x = 0; x < qrSize; x++) {
                    pixels[y * qrSize + x] = matrix.get(x, y) ? Color.BLACK : Color.WHITE;
                }
            }
            canvas.drawBitmap(Bitmap.createBitmap(pixels, qrSize, qrSize, Bitmap.Config.ARGB_8888),
                    qrLeft, qrTop, null);
        } catch (Throwable ignored) {
        }

        paint.setColor(Color.BLACK);
        paint.setTextAlign(Paint.Align.CENTER);
        paint.setTextSize(22);
        paint.setTypeface(Typeface.DEFAULT);
        canvas.drawText("微信扫一扫或系统相机扫码，加入家庭", width / 2f, qrTop + qrSize + 58, paint);

        if (code != null && !code.isEmpty()) {
            paint.setColor(Color.parseColor("#20212F"));
            paint.setTextSize(40);
            paint.setTypeface(Typeface.DEFAULT_BOLD);
            canvas.drawText("邀请码  " + code, width / 2f, qrTop + qrSize + 140, paint);
        }

        paint.setColor(Color.parseColor("#6B6880"));
        paint.setTextSize(18);
        paint.setTypeface(Typeface.DEFAULT);
        String line = url == null ? "" : url;
        if (line.length() > 58) line = line.substring(0, 58) + "…";
        canvas.drawText(line, width / 2f, qrTop + qrSize + 190, paint);
        canvas.drawText("灵动康养云 · 把日常照顾好", width / 2f, height - 46, paint);
        return bitmap;
    }

    public static void share(Activity activity, Bitmap bitmap, String text, String subject) {
        try {
            File dir = new File(activity.getCacheDir(), "share");
            if (!dir.exists()) dir.mkdirs();
            File file = new File(dir, "family_share.png");
            try (FileOutputStream out = new FileOutputStream(file)) {
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, out);
            }
            Uri uri = androidx.core.content.FileProvider.getUriForFile(activity,
                    activity.getPackageName() + ".fileprovider", file);
            Intent share = new Intent(Intent.ACTION_SEND);
            share.setType("image/png");
            share.putExtra(Intent.EXTRA_STREAM, uri);
            if (text != null && !text.isEmpty()) share.putExtra(Intent.EXTRA_TEXT, text);
            if (subject != null && !subject.isEmpty()) share.putExtra(Intent.EXTRA_SUBJECT, subject);
            share.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            activity.startActivity(Intent.createChooser(share, subject == null ? "分享家庭" : subject));
        } catch (Throwable e) {
            NativeUi.toast(activity, "分享失败：" + e.getMessage());
        }
    }
}
