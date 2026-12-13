package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.provider.Settings;
import android.util.Log;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.core.content.FileProvider;

import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

/** 原生在线更新：检查 version.json、下载 APK、校验 SHA256、调用系统安装器。 */
public final class UpdateManager {
    private static final String META_PATH = "/downloads/app-version.json";
    private static final String SKIP_KEY = "skipped_update_version";
    /** 更新提示正在显示 / 正在检查。其它启动期强提示（如设备密码补设）必须让路。 */
    private static volatile boolean promptActive;
    private UpdateManager() {}

    /** 更新提示是否正占用前台（给 DevicePwdGuard 之类让路用）。 */
    public static boolean isPromptActive() {
        return promptActive;
    }

    public static void check(Activity activity, boolean manual) {
        new Thread(() -> {
            try {
                SessionStore store = new SessionStore(activity);
                String base = store.server().replaceAll("/+$", "");
                URL url = new URL(base + META_PATH + "?t=" + System.currentTimeMillis());
                HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                conn.setConnectTimeout(8000);
                conn.setReadTimeout(15000);
                conn.setRequestProperty("Accept", "application/json");
                int code = conn.getResponseCode();
                if (code != 200) throw new Exception("HTTP " + code);
                String text = readAll(conn.getInputStream());
                conn.disconnect();
                JSONObject meta = new JSONObject(text);
                int latestCode = meta.optInt("versionCode", meta.optInt("version_code", 0));
                String latestName = meta.optString("versionName", meta.optString("version_name", ""));
                int current = currentVersionCode(activity);
                if (latestCode <= current) {
                    if (manual) activity.runOnUiThread(() ->
                            NativeUi.toast(activity, "已是最新版本 v" + currentVersionName(activity)));
                    return;
                }
                int skipped = new SessionStore(activity).prefs().getInt(SKIP_KEY, 0);
                if (!manual && skipped >= latestCode) return;
                String changelog = meta.optString("changelog", "修复问题，提升问询体验。");
                boolean force = meta.optBoolean("force", false);
                String apkUrl = resolveUrl(base, meta.optString("url", ""));
                String sha256 = meta.optString("sha256", "");
                activity.runOnUiThread(() -> showDialog(activity, latestName, changelog, apkUrl, sha256, force, latestCode));
            } catch (Exception e) {
                if (manual) activity.runOnUiThread(() ->
                        NativeUi.toast(activity, "检查更新失败：" + NativeUi.prettyError(e.getMessage())));
            }
        }).start();
    }

    private static void showDialog(Activity activity, String version, String changelog,
                                   String apkUrl, String sha256, boolean force, int versionCode) {
        if (activity.isFinishing() || activity.isDestroyed()) return;
        AlertDialog.Builder builder = new AlertDialog.Builder(activity)
                .setTitle(activity.getString(R.string.ujx_6b8f7d6d752f) + version)
                .setMessage(changelog)
                .setPositiveButton(R.string.ujx_c0417a25dd23, (d, w) -> {
                    promptActive = false;
                    download(activity, apkUrl, sha256, version);
                })
                .setCancelable(!force);
        if (!force) {
            builder.setNegativeButton(R.string.ujx_479fcc1cc066, (d, w) -> {
                promptActive = false;
                new SessionStore(activity).prefs().edit().putInt(SKIP_KEY, versionCode).apply();
            });
        }
        builder.setOnDismissListener(d -> promptActive = false);
        promptActive = true;
        builder.show();
    }

    /**
     * task-51：改用系统 DownloadManager 下载，锁屏/黑屏/退后台/进程被杀仍继续；
     * 完成后由 UpdateDownloadReceiver 校验 SHA256 并弹 InstallPromptActivity。
     */
    private static void download(Activity activity, String urlText, String expectedSha, String version) {
        long id = UpdateDownloads.enqueue(activity, urlText, expectedSha, version);
        if (id <= 0) {
            new AlertDialog.Builder(activity)
                    .setTitle(activity.getString(R.string.update_download_failed_title))
                    .setMessage(activity.getString(R.string.update_download_failed_msg))
                    .setPositiveButton(android.R.string.ok, null)
                    .show();
            return;
        }
        NativeUi.toast(activity, activity.getString(R.string.update_downloading_started));
        Log.i("AppUpdate", "system download enqueued id=" + id + " version=" + version);
    }

    private static void install(Activity activity, File apk) {
        if (!canInstall(activity)) {
            requestInstallPermission(activity);
            return;
        }
        try {
            Uri uri = FileProvider.getUriForFile(activity,
                    activity.getPackageName() + ".fileprovider", apk);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, "application/vnd.android.package-archive");
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            activity.startActivity(intent);
        } catch (Exception e) {
            NativeUi.toast(activity, "无法打开安装器，请允许安装未知来源应用");
        }
    }

    private static boolean canInstall(Activity activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true;
        return activity.getPackageManager().canRequestPackageInstalls();
    }

    private static void requestInstallPermission(Activity activity) {
        try {
            Intent intent = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:" + activity.getPackageName()));
            activity.startActivity(intent);
            NativeUi.toast(activity, "请允许安装未知来源应用，然后再次点击更新");
        } catch (Exception e) {
            NativeUi.toast(activity, "请在系统设置中允许安装未知来源应用");
        }
    }

    private static String shortHash(String hash) {
        if (hash == null || hash.isEmpty()) return "";
        return hash.length() > 12 ? hash.substring(0, 12) + "…" : hash;
    }

    private static String resolveUrl(String base, String value) {
        if (value == null || value.isEmpty()) return base + "/downloads/lingdong-kangyang-native.apk";
        if (value.startsWith("http://") || value.startsWith("https://")) return value;
        // 相对文件名必须落到 /downloads/ 下；裸文件名直接拼 base 会命中站点首页（HTTP 200 HTML），
        // 进而被 SHA256 校验判成"校验不一致"。
        if (!value.startsWith("/")) value = "/downloads/" + value;
        return base + value;
    }

    private static int currentVersionCode(Activity activity) {
        try {
            return activity.getPackageManager().getPackageInfo(activity.getPackageName(), 0).versionCode;
        } catch (PackageManager.NameNotFoundException e) {
            return 0;
        }
    }

    private static String currentVersionName(Activity activity) {
        try {
            return activity.getPackageManager().getPackageInfo(activity.getPackageName(), 0).versionName;
        } catch (PackageManager.NameNotFoundException e) {
            return "";
        }
    }

    private static String readAll(InputStream stream) throws Exception {
        java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
        byte[] buffer = new byte[8192];
        int n;
        while ((n = stream.read(buffer)) > 0) out.write(buffer, 0, n);
        return out.toString("UTF-8");
    }

    private static String sha256(File file) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        try (InputStream in = new java.io.FileInputStream(file)) {
            byte[] buffer = new byte[8192];
            int n;
            while ((n = in.read(buffer)) > 0) digest.update(buffer, 0, n);
        }
        StringBuilder builder = new StringBuilder();
        for (byte b : digest.digest()) builder.append(String.format("%02X", b));
        return builder.toString();
    }
}
