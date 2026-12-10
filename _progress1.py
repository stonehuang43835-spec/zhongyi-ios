import io

# 1. DocumentUploader callback with document id
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\DocumentUploader.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    '    public interface Callback {\n        void onDone(boolean ok, String message);\n    }',
    '    public interface Callback {\n        void onDone(boolean ok, String message, String documentId);\n    }',
    1,
)
s = s.replace(
    '                JSONObject envelope = new JSONObject(text);\n                JSONObject data = envelope.optJSONObject("Data");\n                String title = data == null ? displayName : data.optString("title", displayName);\n                MAIN.post(() -> callback.onDone(true, title));',
    '                JSONObject envelope = new JSONObject(text);\n                JSONObject data = envelope.optJSONObject("Data");\n                String title = data == null ? displayName : data.optString("title", displayName);\n                String documentId = data == null ? "" : data.optString("id", "");\n                MAIN.post(() -> callback.onDone(true, title, documentId));',
    1,
)
s = s.replace(
    '                MAIN.post(() -> callback.onDone(false, msg));',
    '                MAIN.post(() -> callback.onDone(false, msg, ""));',
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 2. Progress dialog class
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\UploadProgressDialog.java'
io.open(p, 'w', encoding='utf-8', newline='').write('''package com.lingdong.kangyang.voice;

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

    public void dismiss() {
        if (dialog.isShowing()) dialog.dismiss();
    }

    private static int dp(Context context, int value) {
        return Math.round(value * context.getResources().getDisplayMetrics().density);
    }
}
''')

print('uploader/progress dialog')
