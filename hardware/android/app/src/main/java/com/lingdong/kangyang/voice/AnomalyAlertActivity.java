package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;

/** 强提醒全屏页：异常时亮屏/锁屏也弹出，用户需点「知道了」或「查看详情」。 */
public class AnomalyAlertActivity extends Activity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        if (android.os.Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true);
            setTurnScreenOn(true);
        }
        String metric = getIntent() == null ? "" : getIntent().getStringExtra("metric");
        String label = getIntent() == null ? "健康指标" : getIntent().getStringExtra("label");
        String value = getIntent() == null ? "" : getIntent().getStringExtra("value");
        String message = getIntent() == null ? "" : getIntent().getStringExtra("message");
        String level = getIntent() == null ? "" : getIntent().getStringExtra("level");
        String grade = RiskStyle.fromLevelText(level);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setBackgroundColor(android.graphics.Color.WHITE);
        int pad = (int) (getResources().getDisplayMetrics().density * 24);
        root.setPadding(pad, pad, pad, pad);

        TextView eyebrow = new TextView(this);
        eyebrow.setText("HEALTH ALERT");
        eyebrow.setTextSize(12);
        eyebrow.setTextColor(RiskStyle.textColor(this, grade));
        eyebrow.setLetterSpacing(0.2f);
        root.addView(eyebrow);

        TextView title = new TextView(this);
        title.setText("健康异常提醒 · " + (label == null ? "" : label));
        title.setTextSize(24);
        title.setTextColor(RiskStyle.textColor(this, grade));
        title.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        LinearLayout.LayoutParams titleLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        titleLp.topMargin = pad / 2;
        root.addView(title, titleLp);

        if (level != null && !level.trim().isEmpty()) {
            LinearLayout.LayoutParams badgeLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            badgeLp.topMargin = pad / 4;
            root.addView(RiskStyle.badge(this, level, grade), badgeLp);
        }

        TextView valueView = new TextView(this);
        valueView.setText(value == null ? "" : value);
        valueView.setTextSize(44);
        valueView.setTextColor(RiskStyle.textColor(this, grade));
        valueView.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        LinearLayout.LayoutParams valueLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        valueLp.topMargin = pad / 2;
        root.addView(valueView, valueLp);

        TextView msg = new TextView(this);
        msg.setText(message == null ? "" : message);
        msg.setTextSize(16);
        msg.setTextColor(0xFF4A4A5A);
        msg.setLineSpacing(pad / 4f, 1f);
        LinearLayout.LayoutParams msgLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        msgLp.topMargin = pad / 2;
        root.addView(msg, msgLp);

        TextView note = new TextView(this);
        note.setText("本提醒来自穿戴设备数据，仅作健康参考，不构成医疗诊断；如有明显不适请及时就医。");
        note.setTextSize(12);
        note.setTextColor(0xFF8A87A0);
        LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        noteLp.topMargin = pad;
        root.addView(note, noteLp);

        MaterialButton dismiss = new MaterialButton(this);
        dismiss.setText("知道了");
        dismiss.setAllCaps(false);
        dismiss.setOnClickListener(v -> {
            AnomalyNotifier.dismissActive(this, metric);
            finish();
        });
        LinearLayout.LayoutParams btnLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        btnLp.topMargin = pad;
        root.addView(dismiss, btnLp);

        MaterialButton detail = new MaterialButton(this);
        detail.setText("查看指标详情");
        detail.setAllCaps(false);
        detail.setOnClickListener(v -> {
            AnomalyNotifier.dismissActive(this, metric);
            Intent intent = new Intent(this, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, metric == null ? "" : metric);
            startActivity(intent);
            finish();
        });
        LinearLayout.LayoutParams detailLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        detailLp.topMargin = pad / 2;
        root.addView(detail, detailLp);

        setContentView(root);
    }
}
