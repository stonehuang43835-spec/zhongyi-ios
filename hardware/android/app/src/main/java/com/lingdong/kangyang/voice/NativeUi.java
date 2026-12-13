package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.core.content.ContextCompat;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

/** 原生组件构建助手：所有界面直接用 Android View/XML，不包含 WebView。 */
public final class NativeUi {
    private NativeUi() {}

    /** 让键盘弹出时页面底部让出 IME 高度，避免输入框/发送栏被遮挡。 */
    public static void applyImePadding(View root) {
        if (root == null) return;
        final int initialBottom = root.getPaddingBottom();
        ViewCompat.setOnApplyWindowInsetsListener(root, (view, insets) -> {
            Insets ime = insets.getInsets(WindowInsetsCompat.Type.ime());
            Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
            int extra = Math.max(0, ime.bottom - bars.bottom);
            view.setPadding(view.getPaddingLeft(), view.getPaddingTop(),
                    view.getPaddingRight(), initialBottom + extra);
            return insets;
        });
        ViewCompat.requestApplyInsets(root);
    }

    public static int dp(Context context, float value) {
        return Math.round(value * context.getResources().getDisplayMetrics().density);
    }

    public static int color(Context context, int id) {
        return ContextCompat.getColor(context, id);
    }

    public static void statusBar(Activity activity, boolean light) {
        Window window = activity.getWindow();
        window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS);
        window.setStatusBarColor(color(activity, R.color.care_bg));
        window.setNavigationBarColor(color(activity, R.color.care_white));
        int flags = View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
        if (light) flags |= View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
        window.getDecorView().setSystemUiVisibility(flags);
    }

    public static GradientDrawable rounded(Context context, int color, float radiusDp) {
        GradientDrawable drawable = new GradientDrawable();
        drawable.setColor(color);
        drawable.setCornerRadius(dp(context, radiusDp));
        return drawable;
    }

    public static View divider(Context context) {
        View view = new View(context);
        view.setBackgroundColor(color(context, R.color.care_border));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(context, 1));
        lp.topMargin = dp(context, 12);
        lp.bottomMargin = dp(context, 12);
        view.setLayoutParams(lp);
        return view;
    }

    public static TextView text(Context context, String value, float sizeSp, int color, boolean bold) {
        // 2026-12-11：长文本统一按「空一行」分段，避免康养建议/解读挤成一坨。
        value = DisplayText.paragraphs(DisplayText.clean(UiTranslator.tr(context, value)));
        TextView view = new TextView(context);
        view.setText(value);
        view.setTextSize(sizeSp);
        view.setTextColor(color);
        view.setLineSpacing(dp(context, 4), 1f);
        view.setTypeface(Typeface.create("sans-serif", bold ? Typeface.BOLD : Typeface.NORMAL));
        return view;
    }

    public static TextView eyebrow(Context context, String value) {
        TextView view = text(context, value, 9, color(context, R.color.care_purple), true);
        view.setLetterSpacing(0.16f);
        return view;
    }

    public static TextView title(Context context, String value) {
        value = UiTranslator.tr(context, value);
        return text(context, value, 24, color(context, R.color.care_ink), true);
    }

    public static TextView body(Context context, String value) {
        return text(context, value, 12, color(context, R.color.care_sub), false);
    }

    public static MaterialButton primaryButton(Context context, String label) {
        label = DisplayText.clean(UiTranslator.tr(context, label));
        MaterialButton button = new MaterialButton(context);
        button.setText(label);
        button.setTextSize(13);
        button.setAllCaps(false);
        button.setTextColor(color(context, R.color.care_white));
        button.setBackgroundTintList(android.content.res.ColorStateList.valueOf(color(context, R.color.care_purple)));
        button.setCornerRadius(dp(context, 24));
        button.setMinHeight(dp(context, 46));
        button.setPadding(dp(context, 16), 0, dp(context, 16), 0);
        return button;
    }

    public static MaterialButton ghostButton(Context context, String label) {
        label = DisplayText.clean(UiTranslator.tr(context, label));
        MaterialButton button = new MaterialButton(context);
        button.setText(label);
        button.setTextSize(12);
        button.setAllCaps(false);
        button.setTextColor(color(context, R.color.care_purple_deep));
        button.setBackgroundTintList(android.content.res.ColorStateList.valueOf(color(context, R.color.care_lavender)));
        button.setCornerRadius(dp(context, 22));
        button.setMinHeight(dp(context, 42));
        return button;
    }

    public static MaterialButton softButton(Context context, String label) {
        label = UiTranslator.tr(context, label);
        return ghostButton(context, label);
    }

    public static MaterialCardView card(Context context) {
        MaterialCardView card = new MaterialCardView(context);
        card.setRadius(dp(context, 22));
        card.setCardElevation(0);
        card.setCardBackgroundColor(color(context, R.color.care_surface));
        card.setStrokeColor(color(context, R.color.care_border));
        card.setStrokeWidth(dp(context, 1));
        return card;
    }

    public static LinearLayout column(Context context) {
        LinearLayout layout = new LinearLayout(context);
        layout.setOrientation(LinearLayout.VERTICAL);
        return layout;
    }

    public static LinearLayout row(Context context) {
        LinearLayout layout = new LinearLayout(context);
        layout.setOrientation(LinearLayout.HORIZONTAL);
        layout.setGravity(Gravity.CENTER_VERTICAL);
        return layout;
    }

    public static LinearLayout padded(Context context, View child, int paddingDp) {
        LinearLayout wrapper = column(context);
        wrapper.setPadding(dp(context, paddingDp), dp(context, paddingDp), dp(context, paddingDp), dp(context, paddingDp));
        wrapper.addView(child, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        return wrapper;
    }

    public static TextView sectionTitle(Context context, String value) {
        value = UiTranslator.tr(context, value);
        TextView view = text(context, value, 15, color(context, R.color.care_ink), true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(context, 16);
        lp.bottomMargin = dp(context, 8);
        view.setLayoutParams(lp);
        return view;
    }

    public static EditText input(Context context, String hint, boolean multiline) {
        EditText edit = new EditText(context);
        edit.setHint(DisplayText.clean(hint));
        edit.setTextSize(13);
        edit.setTextColor(color(context, R.color.care_ink));
        edit.setHintTextColor(color(context, R.color.care_muted));
        edit.setBackground(rounded(context, color(context, R.color.care_soft), 16));
        edit.setPadding(dp(context, 14), dp(context, 12), dp(context, 14), dp(context, 12));
        edit.setSingleLine(!multiline);
        if (multiline) {
            edit.setMinLines(3);
            edit.setGravity(Gravity.TOP);
        }
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(context, 8);
        edit.setLayoutParams(lp);
        return edit;
    }

    public static ImageView icon(Context context, int drawable, int tint) {
        ImageView image = new ImageView(context);
        image.setImageResource(drawable);
        image.setColorFilter(color(context, tint));
        return image;
    }

    public static FrameLayout iconCircle(Context context, int drawable, int tint, int bg) {
        FrameLayout frame = new FrameLayout(context);
        GradientDrawable circle = new GradientDrawable();
        circle.setShape(GradientDrawable.OVAL);
        circle.setColor(color(context, bg));
        frame.setBackground(circle);
        int size = dp(context, 40);
        frame.setLayoutParams(new LinearLayout.LayoutParams(size, size));
        ImageView image = icon(context, drawable, tint);
        int iconSize = dp(context, 19);
        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(iconSize, iconSize, Gravity.CENTER);
        frame.addView(image, lp);
        return frame;
    }

    public static View space(Context context, int heightDp) {
        View view = new View(context);
        view.setLayoutParams(new LinearLayout.LayoutParams(1, dp(context, heightDp)));
        return view;
    }

    public static NestedScrollView scroll(Context context, View child) {
        NestedScrollView scroll = new NestedScrollView(context);
        scroll.setFillViewport(true);
        scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
        scroll.addView(child, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        return scroll;
    }

    public static void toast(Context context, String message) {
        message = UiTranslator.tr(context, message);
        Toast.makeText(context, message, Toast.LENGTH_SHORT).show();
    }

    public static String prettyError(String message) {
        if (message == null) return "网络请求失败";
        if (message.contains("HTTP 401")) return "登录已失效，请重新登录";
        if (message.contains("HTTP 403")) return "没有权限访问这项服务";
        if (message.contains("HTTP 404")) return "服务暂未开放";
        if (message.contains("HTTP 500")) return "服务暂时不可用，请稍后重试";
        return message.length() > 120 ? "网络请求失败，请稍后重试" : message;
    }
}
