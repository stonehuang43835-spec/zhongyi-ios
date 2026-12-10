package com.lingdong.kangyang.voice;

import android.content.Context;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.Switch;

/** 语音播放页右上角的全局开关；状态统一存 VoicePlaybackStore。 */
public final class VoicePlaybackToggle {
    private VoicePlaybackToggle() {
    }

    public static Switch attach(ViewGroup header, Context context, Runnable onDisabled) {
        return attach(header, context, null, onDisabled);
    }

    public static Switch attach(ViewGroup header, Context context, Integer textColor,
                                Runnable onDisabled) {
        return attachChanged(header, context, textColor, enabled -> {
            if (!enabled && onDisabled != null) onDisabled.run();
        });
    }

    public static Switch attachChanged(ViewGroup header, Context context, Integer textColor,
                                       java.util.function.Consumer<Boolean> onChanged) {
        if (header == null || context == null) return null;
        final Context app = context.getApplicationContext();
        LinearLayout box = new LinearLayout(app);
        box.setOrientation(LinearLayout.HORIZONTAL);
        box.setGravity(android.view.Gravity.CENTER_VERTICAL);
        android.widget.TextView label = new android.widget.TextView(app);
        label.setText(UiTranslator.tr(app, "语音播报"));
        label.setTextSize(11);
        if (textColor != null) label.setTextColor(textColor);
        box.addView(label, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        final Switch toggle = new Switch(app);
        toggle.setMinWidth(0);
        toggle.setMinimumWidth(0);
        toggle.setPadding(0, 0, 0, 0);
        toggle.setChecked(VoicePlaybackStore.isEnabled(app));
        toggle.setContentDescription(UiTranslator.tr(app, "语音播报开关"));
        box.addView(toggle, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        toggle.setOnCheckedChangeListener((button, checked) -> {
            VoicePlaybackStore.setEnabled(app, checked);
            if (onChanged != null) onChanged.accept(checked);
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.leftMargin = NativeUi.dp(app, 8);
        header.addView(box, lp);
        VoicePlaybackStore.ensureDefaultFromProfile(app, enabled -> {
            if (toggle.isAttachedToWindow()) toggle.setChecked(enabled);
        });
        return toggle;
    }
}
