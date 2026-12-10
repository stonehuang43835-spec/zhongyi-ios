package com.lingdong.kangyang.voice;

import android.content.Context;

/** 设备能力视图：页面/管线只问“支不支持”，不再按型号写 if/else。 */
public final class WearableCapabilities {
    private final Context context;
    private final WearableProfile profile;

    private WearableCapabilities(Context context, WearableProfile profile) {
        this.context = context;
        this.profile = profile;
    }

    public static WearableCapabilities current(Context context) {
        try {
            WearableProfiles.ensureLoaded(context);
            return new WearableCapabilities(context, WearableProfiles.current(context));
        } catch (Throwable ignored) {
            return new WearableCapabilities(context, null);
        }
    }

    public String profileId() {
        return profile == null ? "" : profile.id;
    }

    public String displayName() {
        return profile == null ? "" : profile.displayName;
    }

    public String protocol() {
        return profile == null ? "" : profile.protocol;
    }

    public boolean supports(String metric) {
        if (context == null || metric == null || metric.isEmpty()) return false;
        try {
            return WearableProfiles.supports(context, metric);
        } catch (Throwable ignored) {
            return false;
        }
    }
}
