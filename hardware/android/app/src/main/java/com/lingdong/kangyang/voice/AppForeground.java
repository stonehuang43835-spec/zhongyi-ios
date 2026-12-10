package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.app.Application;
import android.os.Bundle;

/** 记录 App 是否在前台：前台时不弹异常通知，避免打扰正在查看的用户。 */
public final class AppForeground {
    private static int started;
    private static volatile boolean foreground;

    private AppForeground() {
    }

    public static void register(Application app) {
        app.registerActivityLifecycleCallbacks(new Application.ActivityLifecycleCallbacks() {
            @Override public void onActivityStarted(Activity activity) {
                started++;
                foreground = true;
            }

            @Override public void onActivityStopped(Activity activity) {
                started = Math.max(0, started - 1);
                foreground = started > 0;
            }

            @Override public void onActivityCreated(Activity activity, Bundle savedInstanceState) { }
            @Override public void onActivityResumed(Activity activity) { }
            @Override public void onActivityPaused(Activity activity) { }
            @Override public void onActivitySaveInstanceState(Activity activity, Bundle outState) { }
            @Override public void onActivityDestroyed(Activity activity) { }
        });
    }

    public static boolean isForeground() {
        return foreground;
    }
}
