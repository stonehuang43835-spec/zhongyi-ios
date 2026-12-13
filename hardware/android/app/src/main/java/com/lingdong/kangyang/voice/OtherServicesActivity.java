package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;

import androidx.appcompat.app.AlertDialog;

/** 「我的 → 其他」二级菜单：不再把低频入口全部铺在首页。 */
public class OtherServicesActivity extends BaseActivity {
    private LinearLayout content;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        com.google.android.material.button.MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "MORE"));
        titles.addView(NativeUi.title(this, "其他"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);
        root.addView(NativeUi.body(this, "低频入口收在这里，常用功能仍保留在「我的」首屏。"));

        content = NativeUi.column(this);
        root.addView(content);

        section("照护与家人");
        row(R.drawable.ic_sparkle, R.color.care_orange, "分享健康成果卡",
                "生成每日 / 每周健康成果卡，保存或分享给家人",
                () -> startActivity(new Intent(this, ShareCardActivity.class)));
        row(R.drawable.ic_heart, R.color.care_hermes_orange, "照护话术卡",
                "不肯吃药 / 反复问 / 情绪激动 / 不肯就医，照着说",
                () -> startActivity(new Intent(this, CaregiverScriptsActivity.class)));
        row(R.drawable.ic_shield, R.color.care_purple, "照护者状态",
                "6 道题，看看自己累到什么程度",
                () -> startActivity(new Intent(this, BurnoutActivity.class)));
        row(R.drawable.ic_family, R.color.care_green, "家人留言与节日",
                "给家人留句话；提前知道生日和节日",
                () -> startActivity(new Intent(this, FamilyCareActivity.class)));
        row(R.drawable.ic_heart, R.color.care_hermes_orange, "紧急求助",
                "通知家人并共享位置，或一键拨打 120",
                () -> EmergencyActions.show(this));

        section("健康与记录");
        row(R.drawable.ic_heart, R.color.care_hermes_orange, "隐私与授权",
                "看哪些数据在采集，随时撤回",
                () -> startActivity(new Intent(this, PrivacyActivity.class)));
        row(R.drawable.ic_sparkle, R.color.care_purple, "本周小结",
                "一句话结论 + 这周过得怎么样",
                () -> startActivity(new Intent(this, WeeklyStoryActivity.class)));
        row(R.drawable.ic_check, R.color.care_green, "报个平安",
                "起床了 / 出门了 / 回来了，一点就告诉家人",
                () -> startActivity(new Intent(this, CheckInActivity.class)));

        section("语音与辅助");
        row(R.drawable.ic_chat, R.color.care_purple, "语音与方言",
                "普通话 / 粤语 / 四川话",
                () -> startActivity(new Intent(this, DialectActivity.class)));
        row(R.drawable.ic_user, R.color.care_hermes_orange, "儿童模式",
                ChildModeStore.isEnabled(this) ? "已开启 · 首页用小朋友的称呼" : "给家里小朋友用（轻量版）",
                () -> {
                    boolean next = !ChildModeStore.isEnabled(this);
                    ChildModeStore.setEnabled(this, next);
                    NativeUi.toast(this, next ? "儿童模式已开启，回首页生效" : "儿童模式已关闭");
                    recreate();
                });

        section("设置与授权");
        row(R.drawable.ic_shield, R.color.care_hermes_orange, "安全边界与能力说明",
                "AI 康养师能做什么、不做什么",
                this::showSafetyBoundary);
        row(R.drawable.ic_shield, R.color.care_purple, "知情同意与安全",
                "查看、接受或撤回同意",
                () -> startActivity(new Intent(this, ConsentPrivacyActivity.class)));
        row(R.drawable.ic_settings, R.color.care_purple, "后台监测设置",
                "保活 / 监测 / 同步",
                () -> startActivity(new Intent(this, BackgroundSettingsActivity.class)));

        setContentView(NativeUi.scroll(this, root));
    }

    private void section(String text) {
        android.widget.TextView label = NativeUi.text(this, text, 11,
                NativeUi.color(this, R.color.care_muted), true);
        label.setPadding(dp(4), dp(18), 0, dp(8));
        content.addView(label);
    }

    private void row(int icon, int tint, String title, String desc, Runnable action) {
        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.row(this);
        body.setGravity(Gravity.CENTER_VERTICAL);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        body.addView(NativeUi.iconCircle(this, icon, tint, R.color.care_lavender));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, title, 13, NativeUi.color(this, R.color.care_ink), true));
        texts.addView(NativeUi.text(this, desc, 10, NativeUi.color(this, R.color.care_sub), false));
        body.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(dp(14), dp(14)));
        body.setOnClickListener(v -> action.run());
        card.addView(body);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        content.addView(card, lp);
    }

    private void showSafetyBoundary() {
        new AlertDialog.Builder(this)
                .setTitle("安全边界与能力说明")
                .setMessage("AI 康养师能做什么\n看得懂检查报告、判断身体不适的轻重、给居家养护与体质调理建议、陪你说说话。\n\n"
                        + "AI 康养师不做什么\n不开药、不改医嘱、不下诊断结论、不推销保健品；出现急症请立即拨打 120。\n\n"
                        + "隐私与来源\n健康数据默认不共享，授权可随时撤回；关键建议标注参考来源与更新时间。")
                .setPositiveButton("知道了", null)
                .setNegativeButton("隐私设置", (d, w) ->
                        startActivity(new Intent(this, ConsentPrivacyActivity.class)))
                .show();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
