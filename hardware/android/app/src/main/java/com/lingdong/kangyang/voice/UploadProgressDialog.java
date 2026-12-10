package com.lingdong.kangyang.voice;

import android.app.AlertDialog;
import android.content.Context;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

/** 文件上传/后台解析的滚动进度提示。 */
public final class UploadProgressDialog {
    private final AlertDialog dialog;
    private final TextView text;

    public UploadProgressDialog(Context context) {
        LinearLayout box = new LinearLayout(context);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(dp(context, 22), dp(context, 20), dp(context, 22), dp(context, 18));
        text = new TextView(context);
        text.setTextSize(13);
        text.setText("正在上传…");
        box.addView(text);
        ProgressBar bar = new ProgressBar(context, null, android.R.attr.progressBarStyleHorizontal);
        bar.setIndeterminate(true);
        AnalysisProgress.tint(bar);
        LinearLayout.LayoutParams barLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(context, 6));
        barLp.topMargin = dp(context, 14);
        box.addView(bar, barLp);
        dialog = new AlertDialog.Builder(context)
                .setView(box)
                .setCancelable(false)
                .create();
        if (dialog.getWindow() != null) {
            dialog.getWindow().setGravity(Gravity.CENTER);
        }
    }

    public void show(String label) {
        if (dialog.isShowing()) return;
        text.setText(label);
        dialog.show();
        if (dialog.getWindow() != null) {
            dialog.getWindow().setLayout(dp(dialog.getContext(), 280), ViewGroup.LayoutParams.WRAP_CONTENT);
        }
    }

    public void update(String label) {
        text.setText(label);
    }

    /** 供「正在解析」类提示绑定动态百分比文案。 */
    public TextView labelView() {
        return text;
    }

    public void dismiss() {
        if (dialog.isShowing()) dialog.dismiss();
    }

    private static int dp(Context context, int value) {
        return Math.round(value * context.getResources().getDisplayMetrics().density);
    }
}
