package com.lingdong.kangyang.voice;

import android.app.Application;
import android.app.DownloadManager;
import android.content.IntentFilter;

import androidx.core.content.ContextCompat;

import com.yucheng.ycbtsdk.YCBTClient;
import com.veepoo.protocol.VPOperateManager;
import com.yucheng.ycbtsdk.gatt.Reconnect;
import ce.com.cenewbluesdk.proxy.sdkhelper.BluetoothHelper;

import androidx.appcompat.app.AppCompatDelegate;
import androidx.core.os.LocaleListCompat;

/** 全局语言：启动时应用账号/上次选择的语言。 */
public class LingdongApp extends Application {
    @Override
    public void onCreate() {
        super.onCreate();
        AppForeground.register(this);
        UpdateDownloads.reconcileInstalled(this);
        registerDownloadReceiver();
        try {
            // 账号语言必须在首帧前生效：低版本走 AppCompat，API33+ 直接写框架
            // per-app locale（AppCompat 在 Application.onCreate 转发会静默失败）。
            AppLanguage.apply(this, new SessionStore(this).language());
        } catch (Exception ignored) {
            // 首次启动无偏好，跟随系统
        }
        try {
            VPOperateManager.getInstance().init(this);
        } catch (Throwable ignored) {
            // Veepoo SDK 初始化失败不阻塞应用启动
        }
        try {
            // 与玉成官方 Android Demo 一致：showLog=false, autoReconnect=true。
            // 之前 true,false 会关闭自动重连，部分设备首次连接/重连会一直停在“正在连接…”。
            YCBTClient.initClient(this, false, true);
            YCBTClient.setReconnect(true);
            Reconnect.getInstance().init(getApplicationContext(), true);
        } catch (Throwable ignored) {
            // 灵动 SDK 初始化失败不应阻塞应用启动
        }
        try {
            // CoolWear K6 手环 SDK（2026-12-04，1.4.3）：与玉成戒指 SDK 并存，
            // 只在新手环页面使用；初始化失败不阻塞 App。
            BluetoothHelper.getInstance().init();
            BluetoothHelper.getInstance().initProxy(this);
        } catch (Throwable ignored) {
            // 手环 SDK 初始化失败不阻塞应用启动
        }
        WearableRegistry.ensureDrivers(this);
        WearableFrameworkSelfCheck.log(this);
    }

    /** DownloadManager 完成广播：manifest receiver 在 targetSdk 34 下可能收不到，动态注册确保送达。 */
    private void registerDownloadReceiver() {
        try {
            IntentFilter filter = new IntentFilter(DownloadManager.ACTION_DOWNLOAD_COMPLETE);
            ContextCompat.registerReceiver(this, new UpdateDownloadReceiver(), filter,
                    ContextCompat.RECEIVER_EXPORTED);
        } catch (Throwable ignored) {
            // 注册失败时由 MainActivity.onResume 查询完成状态兜底
        }
    }
}
