package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.activity.OnBackPressedCallback;
import androidx.core.content.FileProvider;

import com.google.android.material.button.MaterialButton;

import java.io.File;

/**
 * 更新包下载完成后的安装提示（task-51）。
 *
 * <p>透明对话框风格 Activity：显示版本 + 「立即安装」/「稍后」；未知来源权限未授权时
 * 主按钮改为「去授权」跳系统设置。点击安装拉起系统安装器（FileProvider）。
 * 由下载完成通知/广播或 MainActivity.onResume 补弹。</p>
 */
public class InstallPromptActivity extends BaseActivity {
    private static final String EXTRA_VERSION = "update_version";

    public static Intent intent(Context context, String version) {
        Intent intent = new Intent(context, InstallPromptActivity.class);
        intent.putExtra(EXTRA_VERSION, version);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        return intent;
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        // 已安装版本达到目标版本时直接退出：消除“安装后仍弹旧更新包”的页面。
        if (UpdateDownloads.reconcileInstalled(this)) {
            finish();
            return;
        }
        String version = getIntent() == null ? "" : getIntent().getStringExtra(EXTRA_VERSION);
        if (version == null || version.isEmpty()) version = UpdateDownloads.version(this);
        // 标记已消费，避免 MainActivity.onResume 反复补弹。
        UpdateDownloads.clearPendingPrompt(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(20), dp(24), dp(20), dp(24));
        root.addView(NativeUi.eyebrow(this, "APP UPDATE"));
        root.addView(NativeUi.title(this, getString(R.string.update_done_title)));
        TextView versionView = NativeUi.body(this,
                getString(R.string.update_done_version, version));
        versionView.setPadding(0, dp(8), 0, 0);
        root.addView(versionView);

        // 安装包可能已被系统清理/是测试残留：文件不存在时不要给“立即安装”后弹错误 toast。
        File promptFile = UpdateDownloads.downloadFile(this);
        final boolean apkReady = promptFile != null && promptFile.exists() && promptFile.length() > 0;
        boolean canInstall = canInstall(this);
        MaterialButton primary = NativeUi.primaryButton(this,
                getString(!apkReady ? R.string.update_later
                        : (canInstall ? R.string.update_install_now : R.string.update_go_authorize)));
        primary.setOnClickListener(v -> {
            UpdateDownloads.markInstallStarted(this);
            if (!apkReady) {
                finish();
                return;
            }
            if (canInstall(this)) {
                install();
            } else {
                openInstallPermission();
            }
        });
        if (!apkReady) {
            TextView missing = NativeUi.text(this,
                    "安装包已被系统清理，请回到「关于」重新检查更新。", 9,
                    NativeUi.color(this, R.color.care_hermes_orange), false);
            missing.setGravity(Gravity.CENTER);
            missing.setPadding(0, dp(8), 0, 0);
            root.addView(missing);
        }
        LinearLayout.LayoutParams primaryLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        primaryLp.topMargin = dp(16);
        root.addView(primary, primaryLp);

        MaterialButton later = NativeUi.ghostButton(this, getString(R.string.update_later));
        later.setOnClickListener(v -> {
            UpdateDownloads.markInstallStarted(this);
            finish();
        });
        LinearLayout.LayoutParams laterLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        laterLp.topMargin = dp(8);
        root.addView(later, laterLp);

        TextView hint = NativeUi.text(this,
                getString(canInstall ? R.string.update_downloading_started : R.string.update_authorize_hint),
                9, NativeUi.color(this, R.color.care_muted), false);
        hint.setGravity(Gravity.CENTER);
        hint.setPadding(0, dp(12), 0, 0);
        root.addView(hint);
        setFinishOnTouchOutside(true);
        // 更新提示必须可关闭：覆盖 BaseActivity 的统一返回逻辑，返回键直接标记已处理并关闭，避免“消除不了”。
        getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) {
            @Override
            public void handleOnBackPressed() {
                UpdateDownloads.markInstallStarted(InstallPromptActivity.this);
                finish();
            }
        });
        setContentView(NativeUi.scroll(this, root));
    }

    private boolean canInstall(Context context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true;
        return context.getPackageManager().canRequestPackageInstalls();
    }

    private void openInstallPermission() {
        try {
            startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:" + getPackageName())));
            NativeUi.toast(this, getString(R.string.update_authorize_hint));
        } catch (Exception e) {
            NativeUi.toast(this, getString(R.string.update_install_unavailable));
        }
    }

    private void install() {
        File apk = UpdateDownloads.downloadFile(this);
        if (apk == null || !apk.exists() || apk.length() <= 0) {
            NativeUi.toast(this, getString(R.string.update_install_unavailable));
            finish();
            return;
        }
        try {
            Uri uri = FileProvider.getUriForFile(this,
                    getPackageName() + ".fileprovider", apk);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, "application/vnd.android.package-archive");
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(intent);
            finish();
        } catch (Exception e) {
            NativeUi.toast(this, getString(R.string.update_install_unavailable));
            UpdateDownloads.notifyReady(this, UpdateDownloads.version(this));
            finish();
        }
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
