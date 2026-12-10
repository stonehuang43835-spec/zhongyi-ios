package com.lingdong.kangyang.voice;

import android.app.DownloadManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.util.Log;

import androidx.core.app.NotificationCompat;

import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.security.MessageDigest;

/**
 * 系统 DownloadManager 更新包下载（task-51）。
 *
 * <p>由系统托管下载，锁屏/黑屏/退后台/进程被杀仍继续；完成后 receiver 校验
 * SHA256/PK/大小 → InstallPromptActivity 弹出安装提示；无法弹 Activity 时发高优先级通知，
 * 并在下次回到 App 时补弹。</p>
 */
public final class UpdateDownloads {
    private static final String TAG = "AppUpdate";
    private static final String PREFS = "app_update_download";
    private static final String CHANNEL = "app_update";
    private static final int NOTIFY_ID = 6101;

    private UpdateDownloads() {
    }

    /** 开始系统下载；返回 downloadId（失败返回 -1）。 */
    public static long enqueue(Context context, String urlText, String expectedSha, String version) {
        if (context == null || urlText == null || urlText.trim().isEmpty()) return -1L;
        try {
            String safeVersion = (version == null ? "latest" : version).replaceAll("[^0-9A-Za-z._-]", "_");
            String fileName = "lingdong-kangyang-" + safeVersion + ".apk";
            String cacheBust = urlText + (urlText.contains("?") ? "&" : "?") + "v=" + System.currentTimeMillis();
            DownloadManager.Request request = new DownloadManager.Request(Uri.parse(cacheBust));
            request.setTitle(context.getString(R.string.update_download_title));
            request.setDescription(context.getString(R.string.update_downloading_started));
            request.setMimeType("application/vnd.android.package-archive");
            request.setAllowedOverMetered(true);
            request.setAllowedOverRoaming(true);
            request.setNotificationVisibility(
                    DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
            request.setDestinationInExternalFilesDir(context, Environment.DIRECTORY_DOWNLOADS, fileName);
            request.addRequestHeader("User-Agent", "LingDongKangYang/" + safeVersion);
            DownloadManager manager = (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
            if (manager == null) throw new IllegalStateException("DownloadManager unavailable");
            long id = manager.enqueue(request);
            prefs(context).edit()
                    .putLong("download_id", id)
                    .putString("version", safeVersion)
                    .putString("sha256", expectedSha == null ? "" : expectedSha)
                    .putString("file", fileName)
                    .putString("url", urlText)
                    .putLong("started_at", System.currentTimeMillis())
                    .putBoolean("pending_prompt", false)
                    .putBoolean("prompt_handled", false)
                    .putBoolean("install_started", false)
                    .apply();
            Log.i(TAG, "enqueue download id=" + id + " file=" + fileName);
            return id;
        } catch (Throwable e) {
            Log.e(TAG, "enqueue failed: " + e.getMessage());
            return -1L;
        }
    }

    /** DownloadManager 完成广播入口：校验并弹安装提示（或发通知兜底）。 */
    public static void onDownloadComplete(Context context, long downloadId) {
        if (context == null) return;
        if (reconcileInstalled(context)) return;
        if (prefs(context).getBoolean("prompt_handled", false)
                || prefs(context).getBoolean("install_started", false)) {
            Log.i(TAG, "onDownloadComplete: prompt already handled, skip");
            return;
        }
        long expectedId = prefs(context).getLong("download_id", -1L);
        if (downloadId <= 0 || downloadId != expectedId) return;
        String version = prefs(context).getString("version", "");
        String expectedSha = prefs(context).getString("sha256", "");
        try {
            DownloadManager manager = (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
            if (manager == null) return;
            DownloadManager.Query query = new DownloadManager.Query().setFilterById(downloadId);
            try (Cursor cursor = manager.query(query)) {
                if (cursor == null || !cursor.moveToFirst()) return;
                int status = cursor.getInt(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS));
                if (status != DownloadManager.STATUS_SUCCESSFUL) {
                    Log.w(TAG, "download status=" + status);
                    notifyFailed(context);
                    return;
                }
            }
            File file = downloadFile(context);
            if (file == null || !file.exists() || file.length() < 1024 * 1024) {
                notifyFailed(context);
                return;
            }
            try (InputStream in = new FileInputStream(file)) {
                byte[] magic = new byte[2];
                if (in.read(magic) != 2 || magic[0] != 'P' || magic[1] != 'K') {
                    notifyFailed(context);
                    return;
                }
            }
            String actual = sha256(file);
            if (!expectedSha.isEmpty() && !expectedSha.equalsIgnoreCase(actual)) {
                Log.e(TAG, "sha mismatch expected=" + expectedSha + " actual=" + actual);
                notifyFailed(context);
                return;
            }
            Log.i(TAG, "download verified size=" + file.length() + " sha=" + actual);
            prefs(context).edit()
                    .putBoolean("pending_prompt", true)
                    .putBoolean("prompt_handled", true)
                    .apply();
            showPrompt(context, version);
        } catch (Throwable e) {
            Log.e(TAG, "verify failed: " + e.getMessage());
            notifyFailed(context);
        }
    }

    /** 回到前台时查询当前下载是否已完成（广播未送达时的兜底）。 */
    public static void checkCompletion(Context context) {
        if (context == null) return;
        if (reconcileInstalled(context)) return;
        if (prefs(context).getBoolean("prompt_handled", false)
                || prefs(context).getBoolean("install_started", false)) {
            return;
        }
        long expectedId = prefs(context).getLong("download_id", -1L);
        if (expectedId <= 0) return;
        if (prefs(context).getBoolean("pending_prompt", false)) return;
        try {
            DownloadManager manager = (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
            if (manager == null) return;
            DownloadManager.Query query = new DownloadManager.Query().setFilterById(expectedId);
            try (Cursor cursor = manager.query(query)) {
                if (cursor == null || !cursor.moveToFirst()) return;
                int status = cursor.getInt(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS));
                if (status == DownloadManager.STATUS_SUCCESSFUL) {
                    Log.i(TAG, "checkCompletion: download success id=" + expectedId);
                    onDownloadComplete(context, expectedId);
                }
            }
        } catch (Throwable e) {
            Log.w(TAG, "checkCompletion failed: " + e.getMessage());
        }
    }

    /** 弹安装提示 Activity；锁屏/后台限制时改发高优先级通知，回到 App 再补弹。 */
    public static void showPrompt(Context context, String version) {
        prefs(context).edit()
                .putBoolean("prompt_handled", true)
                .apply();
        if (!isForeground(context) || !isScreenOn(context)) {
            Log.i(TAG, "background/locked -> notification fallback");
            notifyReady(context, version);
            return;
        }
        Intent intent = InstallPromptActivity.intent(context, version);
        try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            context.startActivity(intent);
        } catch (Throwable e) {
            Log.w(TAG, "start InstallPrompt failed: " + e.getMessage());
            notifyReady(context, version);
        }
    }

    private static boolean isForeground(Context context) {
        try {
            android.app.ActivityManager manager =
                    (android.app.ActivityManager) context.getSystemService(Context.ACTIVITY_SERVICE);
            if (manager == null) return false;
            java.util.List<android.app.ActivityManager.RunningAppProcessInfo> processes =
                    manager.getRunningAppProcesses();
            if (processes == null) return false;
            String packageName = context.getPackageName();
            for (android.app.ActivityManager.RunningAppProcessInfo info : processes) {
                if (info.processName != null && info.processName.equals(packageName)) {
                    return info.importance <= android.app.ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE;
                }
            }
        } catch (Throwable ignored) {
        }
        return false;
    }

    private static boolean isScreenOn(Context context) {
        try {
            android.os.PowerManager power =
                    (android.os.PowerManager) context.getSystemService(Context.POWER_SERVICE);
            return power == null || power.isInteractive();
        } catch (Throwable ignored) {
            return true;
        }
    }

    /** 下载完成后的高优先级通知（锁屏/后台无法直接弹界面时）。 */
    public static void notifyReady(Context context, String version) {
        ensureChannel(context);
        Intent prompt = InstallPromptActivity.intent(context, version);
        prompt.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        PendingIntent pi = PendingIntent.getActivity(context, 6111, prompt,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification notification = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle(context.getString(R.string.update_notification_title))
                .setContentText(context.getString(R.string.update_done_title))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(pi)
                .build();
        NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager != null) manager.notify(NOTIFY_ID, notification);
    }

    private static void notifyFailed(Context context) {
        ensureChannel(context);
        Intent open = new Intent(context, MainActivity.class)
                .putExtra("tab", 0)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent pi = PendingIntent.getActivity(context, 6112, open,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification notification = new NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_bell)
                .setContentTitle(context.getString(R.string.update_download_failed_title))
                .setContentText(context.getString(R.string.update_download_failed_msg))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(pi)
                .build();
        NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager != null) manager.notify(NOTIFY_ID, notification);
    }

    public static void ensureChannel(Context context) {
        if (context == null || Build.VERSION.SDK_INT < 26) return;
        try {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if (manager == null) return;
            NotificationChannel channel = new NotificationChannel(CHANNEL,
                    context.getString(R.string.update_channel_name),
                    NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription(context.getString(R.string.update_channel_desc));
            manager.createNotificationChannel(channel);
        } catch (Throwable ignored) {
        }
    }

    public static File downloadFile(Context context) {
        String name = prefs(context).getString("file", "");
        if (name == null || name.isEmpty()) return null;
        File dir = context.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS);
        return dir == null ? null : new File(dir, name);
    }

    public static String version(Context context) {
        return prefs(context).getString("version", "");
    }

    public static boolean hasPendingPrompt(Context context) {
        return context != null && prefs(context).getBoolean("pending_prompt", false);
    }

    public static void clearPendingPrompt(Context context) {
        if (context == null) return;
        prefs(context).edit()
                .putBoolean("pending_prompt", false)
                .putBoolean("prompt_handled", true)
                .apply();
    }

    /** 用户已点击安装/稍后：不再自动弹提示，避免安装后旧包提示反复出现。 */
    public static void markInstallStarted(Context context) {
        if (context == null) return;
        prefs(context).edit()
                .putBoolean("pending_prompt", false)
                .putBoolean("prompt_handled", true)
                .putBoolean("install_started", true)
                .apply();
    }

    /** 当前已安装版本达到/超过下载目标版本时清理下载状态；返回 true 表示已清理。 */
    public static boolean reconcileInstalled(Context context) {
        if (context == null) return false;
        String target = prefs(context).getString("version", "");
        if (target == null || target.isEmpty()) return false;
        String current;
        try {
            current = context.getPackageManager()
                    .getPackageInfo(context.getPackageName(), 0).versionName;
        } catch (Throwable e) {
            return false;
        }
        int cmp = compareVersion(current, target);
        if (cmp >= 0) {
            Log.i(TAG, "installed current=" + current + " target=" + target + " -> clear prompt state");
            clearTask(context);
            NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (manager != null) manager.cancel(NOTIFY_ID);
            return true;
        }
        return false;
    }

    /** 版本比较：按数字段比较；非纯数字版本（如 test）返回 -1，避免误清。 */
    private static int compareVersion(String current, String target) {
        String[] a = (current == null ? "" : current.trim()).split("\\.", -1);
        String[] b = (target == null ? "" : target.trim()).split("\\.", -1);
        for (int i = 0; i < Math.max(a.length, b.length); i++) {
            String x = i < a.length ? a[i].replaceAll("[^0-9]", "") : "0";
            String y = i < b.length ? b[i].replaceAll("[^0-9]", "") : "0";
            if (x.isEmpty() || y.isEmpty()) return -1;
            try {
                int nx = Integer.parseInt(x);
                int ny = Integer.parseInt(y);
                if (nx != ny) return nx < ny ? -1 : 1;
            } catch (NumberFormatException e) {
                return -1;
            }
        }
        return 0;
    }

    /** 锁定来源校验：debug 钩子/下载都会写入。 */
    public static void clearTask(Context context) {
        if (context == null) return;
        prefs(context).edit()
                .remove("download_id")
                .remove("pending_prompt")
                .remove("prompt_handled")
                .remove("install_started")
                .remove("version")
                .remove("file")
                .apply();
    }

    private static android.content.SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    private static String sha256(File file) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        try (InputStream in = new FileInputStream(file)) {
            byte[] buffer = new byte[16384];
            int n;
            while ((n = in.read(buffer)) > 0) digest.update(buffer, 0, n);
        }
        StringBuilder builder = new StringBuilder();
        for (byte b : digest.digest()) builder.append(String.format("%02x", b));
        return builder.toString();
    }
}
