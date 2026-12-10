package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.Intent;
import android.net.Uri;

import androidx.appcompat.app.AlertDialog;

/** 紧急求助统一入口：通知家人（SOS 页）或拨打 120；不自动拨号，避免误触急救资源。 */
public final class EmergencyActions {
    private EmergencyActions() {
    }

    public static void show(Context context) {
        if (context == null) return;
        new AlertDialog.Builder(context)
                .setTitle(UiTranslator.tr(context, "紧急求助"))
                .setItems(new CharSequence[]{
                        UiTranslator.tr(context, "通知家人（SOS）"),
                        UiTranslator.tr(context, "拨打 120")}, (dialog, which) -> {
                    if (which == 0) {
                        context.startActivity(new Intent(context, SosActivity.class)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                    } else {
                        context.startActivity(new Intent(Intent.ACTION_DIAL, Uri.parse("tel:120"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                    }
                })
                .setNegativeButton(UiTranslator.tr(context, "取消"), null)
                .show();
    }
}
