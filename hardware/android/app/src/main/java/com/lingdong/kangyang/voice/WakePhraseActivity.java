package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;

/** 我的 → 定义唤醒词：两列/两行，自定义唤醒词与结束语，默认“你好小安”/“本轮结束”。 */
public class WakePhraseActivity extends BaseActivity {
    private EditText wakeInput;
    private EditText endInput;
    private TextView status;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(12), dp(18), dp(24));

        LinearLayout header = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(40), dp(44)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(8), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "VOICE · WAKE WORD"));
        titles.addView(NativeUi.title(this, getString(R.string.ve_custom_wake_title)));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        status = NativeUi.body(this, "每个账号可单独设置；保存后立即生效。默认：“你好小安” / “本轮结束”。");
        status.setPadding(0, dp(6), 0, dp(8));
        root.addView(status);

        TextView guard = NativeUi.body(this, "唤醒守护：已锁定常驻后台；语音说“结束/退下”只结束本轮对话，不会关闭唤醒。");
        guard.setTextColor(NativeUi.color(this, R.color.care_purple));
        guard.setPadding(0, 0, 0, dp(6));
        root.addView(guard);

        MaterialButton lock = NativeUi.ghostButton(this, "重新锁定唤醒");
        lock.setOnClickListener(v -> {
            WakeWordService.applyWakeLockPolicy(this);
            WakeWordService.setEnabled(this, true);
            WakeWordService.ensureStarted(this);
            NativeUi.toast(this, "已锁定唤醒：后台常驻，语音“结束”不再关闭唤醒");
        });
        root.addView(lock, topLp(0));

        root.addView(fieldLabel("自定义唤醒词", "例如：你好小安、小玉、阿福"));
        wakeInput = new EditText(this);
        wakeInput.setText(WakePhraseStore.wake(this));
        wakeInput.setSingleLine(true);
        wakeInput.setHint("你好小安");
        wakeInput.setTextSize(16);
        wakeInput.setPadding(dp(14), dp(10), dp(14), dp(10));
        root.addView(wakeInput, inputLp());

        root.addView(fieldLabel("自定义结束语", "例如：本轮结束、小安退下、睡了"));
        endInput = new EditText(this);
        endInput.setText(WakePhraseStore.end(this));
        endInput.setSingleLine(true);
        endInput.setHint("本轮结束");
        endInput.setTextSize(16);
        endInput.setPadding(dp(14), dp(10), dp(14), dp(10));
        root.addView(endInput, inputLp());

        MaterialButton reset = NativeUi.ghostButton(this, "恢复默认");
        reset.setOnClickListener(v -> {
            wakeInput.setText(WakePhraseStore.DEFAULT_WAKE);
            endInput.setText(WakePhraseStore.DEFAULT_END);
        });
        root.addView(reset, topLp(10));

        MaterialButton save = NativeUi.primaryButton(this, "保存唤醒词");
        save.setOnClickListener(v -> {
            String wake = wakeInput.getText() == null ? "" : wakeInput.getText().toString().trim();
            String end = endInput.getText() == null ? "" : endInput.getText().toString().trim();
            if (wake.length() < 2) {
                NativeUi.toast(this, "唤醒词至少 2 个字");
                return;
            }
            if (end.length() < 2) {
                NativeUi.toast(this, "结束语至少 2 个字");
                return;
            }
            WakePhraseStore.save(this, wake, end);
            WakePhraseStore.saveToServer(this, wake, end);
            NativeUi.toast(this, "已保存：唤醒词“" + WakePhraseStore.wake(this) + "”，结束语“" + WakePhraseStore.end(this) + "”");
            finish();
        });
        root.addView(save, topLp(16));
        setContentView(NativeUi.scroll(this, root));
        WakePhraseStore.syncFromServer(this, () -> runOnUiThread(() -> {
            if (isFinishing()) return;
            wakeInput.setText(WakePhraseStore.wake(this));
            endInput.setText(WakePhraseStore.end(this));
        }));
        NativeUi.statusBar(this, true);
    }

    private TextView fieldLabel(String title, String hint) {
        TextView view = NativeUi.text(this, title + "\n" + hint, 13,
                NativeUi.color(this, R.color.care_ink), true);
        view.setLineSpacing(dp(3), 1f);
        view.setPadding(0, dp(14), 0, dp(6));
        return view;
    }

    private LinearLayout.LayoutParams inputLp() {
        return new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
    }

    private LinearLayout.LayoutParams topLp(int top) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(top);
        return lp;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
