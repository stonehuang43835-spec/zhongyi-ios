package com.lingdong.kangyang.voice;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import java.io.BufferedInputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

/**
 * 可选离线语音包：主 APK 不再内置 121MB VITS 模型。
 * 用户明确下载后才启用“离线固定女声”，与云端自选音色互斥，绝不混用。
 */
public final class OfflineTtsPack {
    private static final String TAG = "OfflineTtsPack";
    public static final String PACK_URL = "https://tend.ldityun.com/downloads/offline/sherpa-tts.zip";
    private static final ExecutorService EXECUTOR = Executors.newSingleThreadExecutor();
    private static final Handler MAIN = new Handler(Looper.getMainLooper());
    private static volatile boolean downloading;

    public interface Callback {
        void onProgress(int percent, String message);
        void onDone();
        void onError(String message);
    }

    private OfflineTtsPack() {
    }

    public static boolean isReady(Context context) {
        File dir = new File(context.getFilesDir(), "sherpa-tts");
        for (String name : SherpaTts.PACK_FILES) {
            File file = new File(dir, name);
            if (!file.exists() || file.length() <= 0) return false;
        }
        return true;
    }

    public static boolean isDownloading() {
        return downloading;
    }

    public static void download(Context context, Callback callback) {
        if (downloading) return;
        if (isReady(context)) {
            if (callback != null) MAIN.post(callback::onDone);
            return;
        }
        downloading = true;
        final Context app = context.getApplicationContext();
        EXECUTOR.execute(() -> {
            File zip = new File(app.getCacheDir(), "sherpa-tts.zip");
            try {
                HttpURLConnection conn = (HttpURLConnection) new URL(PACK_URL).openConnection();
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(60000);
                conn.setInstanceFollowRedirects(true);
                int code = conn.getResponseCode();
                if (code < 200 || code >= 300) throw new IllegalStateException("HTTP " + code);
                int total = conn.getContentLength();
                long doneBytes = 0;
                try (InputStream raw = new BufferedInputStream(conn.getInputStream());
                     OutputStream out = new FileOutputStream(zip)) {
                    byte[] buffer = new byte[256 * 1024];
                    int read;
                    int lastPercent = -1;
                    while ((read = raw.read(buffer)) > 0) {
                        out.write(buffer, 0, read);
                        doneBytes += read;
                        int percent = total > 0 ? (int) Math.min(99, doneBytes * 100 / total) : 0;
                        if (percent != lastPercent && callback != null) {
                            lastPercent = percent;
                            final int value = percent;
                            MAIN.post(() -> callback.onProgress(value, "正在下载离线语音包 " + value + "%"));
                        }
                    }
                }
                if (callback != null) MAIN.post(() -> callback.onProgress(99, "正在安装离线语音包…"));
                unzip(app, zip);
                if (!isReady(app)) throw new IllegalStateException("离线语音包不完整");
                if (callback != null) MAIN.post(callback::onDone);
            } catch (Exception e) {
                Log.w(TAG, "download failed", e);
                if (callback != null) MAIN.post(() -> callback.onError(e.getMessage() == null ? e.toString() : e.getMessage()));
            } finally {
                downloading = false;
                try { zip.delete(); } catch (Exception ignored) { }
            }
        });
    }

    private static void unzip(Context context, File zip) throws Exception {
        File dir = new File(context.getFilesDir(), "sherpa-tts");
        if (!dir.exists() && !dir.mkdirs()) throw new IllegalStateException("无法创建目录");
        try (ZipInputStream in = new ZipInputStream(new BufferedInputStream(new java.io.FileInputStream(zip)))) {
            ZipEntry entry;
            byte[] buffer = new byte[256 * 1024];
            while ((entry = in.getNextEntry()) != null) {
                String name = entry.getName();
                if (entry.isDirectory()) continue;
                int slash = name.lastIndexOf('/');
                String base = slash >= 0 ? name.substring(slash + 1) : name;
                boolean wanted = false;
                for (String expected : SherpaTts.PACK_FILES) {
                    if (expected.equals(base)) { wanted = true; break; }
                }
                if (!wanted) continue;
                File target = new File(dir, base);
                File temp = new File(dir, base + ".tmp");
                try (OutputStream out = new FileOutputStream(temp)) {
                    int read;
                    while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
                }
                if (!temp.renameTo(target)) {
                    temp.delete();
                    throw new IllegalStateException("写入失败 " + base);
                }
            }
        }
    }
}
