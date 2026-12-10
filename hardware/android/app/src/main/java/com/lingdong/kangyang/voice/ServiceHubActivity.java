package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

/** 全部服务：用户端 / 康养师端统一原生入口。 */
public class ServiceHubActivity extends BaseActivity {
    private LinearLayout content;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        SessionStore store = new SessionStore(this);
        boolean coach = store.isCoach();

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14), NativeUi.dp(this, 18), NativeUi.dp(this, 24));

        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 20), NativeUi.dp(this, 20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(NativeUi.dp(this, 42), NativeUi.dp(this, 42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, coach ? "COACH SERVICES" : "ALL SERVICES"));
        titles.addView(NativeUi.title(this, "全部服务"));
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        root.addView(header);

        content = NativeUi.column(this);
        content.setPadding(0, NativeUi.dp(this, 12), 0, NativeUi.dp(this, 80));
        if (coach) buildCoach(); else buildUser();

        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.addView(content);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
    }

    private void buildUser() {
        section("我的康养");
        add(R.drawable.ic_folder_heart, R.color.care_purple, "健康档案", "家庭成员、体检、报告与档案完善", RecordsCenterActivity.class, "records");
        add(R.drawable.ic_check, R.color.care_green, "完善资料", "向导式补齐个人 / 家庭 / 健康信息", OnboardingActivity.class, "onboarding");
        add(R.drawable.ic_heart, R.color.care_orange, "会员中心", "查看套餐、权益与升级", MembershipActivity.class, "membership");
        feature(R.drawable.ic_phone, R.color.care_sos, "需要支持与转接", "递交转人工 / 安全求助申请", "escalation");
        feature(R.drawable.ic_family, R.color.care_green, "邀请家人", "分享家庭邀请，按人数核定名额", "invites");
        section("问询与康养");
        feature(R.drawable.ic_leaf_small, R.color.care_green, "舌象观察", "拍一张舌面照片，生成日常调养参考", "tongue");
        section("健康管理");
        add(R.drawable.ic_check, R.color.care_purple, "计划与任务", "健康目标、每日任务与完成情况", GoalsTasksActivity.class, "goals");
        feature(R.drawable.ic_watch, R.color.care_green, "设备与数据", "手环连接、同步与数据", "devices");
        feature(R.drawable.ic_chat, R.color.care_purple, "灵动机器人", "扫码绑定、家庭语音设备", "robot");
        feature(R.drawable.ic_chat, R.color.care_purple, "历史问询", "查看和清理过往问询", "history");
        section("安全与隐私");
        feature(R.drawable.ic_shield, R.color.care_purple, "知情同意", "查看、接受或撤回同意", "consent");
        feature(R.drawable.ic_lock, R.color.care_sos, "隐私与数据", "导出或删除我的数据", "privacy");
    }

    private void buildCoach() {
        section("康养师工作台");
        add(R.drawable.ic_folder_heart, R.color.care_purple, "工作台与咨询", "待接咨询、会话与用户档案", CoachMainActivity.class, "dashboard");
        add(R.drawable.ic_folder_heart, R.color.care_purple, "咨询列表", "进入咨询会话并结束咨询", CoachConsultationsActivity.class, "consultations");
        add(R.drawable.ic_sparkle, R.color.care_orange, "升级工单", "处理紧急 / 危机转人工工单", CoachEscalationsActivity.class, "escalations");
        add(R.drawable.ic_user, R.color.care_green, "康养师资料", "擅长方向、简介、认证状态", CoachProfileActivity.class, "profile");
    }

    private void section(String text) {
        TextView label = NativeUi.text(this, text, 9, NativeUi.color(this, R.color.care_muted), true);
        label.setLetterSpacing(0.12f);
        label.setPadding(0, NativeUi.dp(this, 18), 0, NativeUi.dp(this, 8));
        content.addView(label);
    }

    private void feature(int icon, int tint, String title, String subtitle, String feature) {
        Class<?> target;
        switch (feature) {
            case "tongue": target = TongueActivity.class; break;
            case "escalation": target = UserEscalationActivity.class; break;
            case "devices": target = DevicesActivity.class; break;
            case "robot": target = RobotBindActivity.class; break;
            case "invites": target = InviteFamilyActivity.class; break;
            case "clinical": target = ClinicalToolsActivity.class; break;
            case "history": target = HistoryActivity.class; break;
            case "consent":
            case "privacy": target = ConsentPrivacyActivity.class; break;
            default: target = UnifiedUserActivity.class;
        }
        add(icon, tint, title, subtitle, target, feature);
    }

    private void coachFeature(int icon, int tint, String title, String subtitle, String feature) {
        add(icon, tint, title, subtitle, UnifiedCoachActivity.class, feature);
    }

    private void add(int icon, int tint, String title, String subtitle, Class<?> target, String feature) {
        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12), NativeUi.dp(this, 12), NativeUi.dp(this, 12));
        row.addView(NativeUi.iconCircle(this, icon, tint, R.color.care_lavender));
        LinearLayout text = NativeUi.column(this);
        text.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        text.addView(NativeUi.text(this, title, 13, NativeUi.color(this, R.color.care_ink), true));
        TextView sub = NativeUi.text(this, subtitle, 10, NativeUi.color(this, R.color.care_sub), false);
        sub.setPadding(0, NativeUi.dp(this, 2), 0, 0);
        text.addView(sub);
        row.addView(text, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(NativeUi.dp(this, 15), NativeUi.dp(this, 15)));
        card.addView(row);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = NativeUi.dp(this, 8);
        card.setLayoutParams(lp);
        card.setOnClickListener(v -> {
            if (target == LoginActivity.class) {
                RingSessionGuard.onLogout(this);
                        new SessionStore(this).clear();
                Intent intent = new Intent(this, LoginActivity.class);
                intent.putExtra("role", feature);
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                startActivity(intent);
                finish();
                return;
            }
            Intent intent = new Intent(this, target);
            if (target == UnifiedUserActivity.class || target == UnifiedCoachActivity.class) {
                intent.putExtra("feature", feature);
            }
            startActivity(intent);
        });
        content.addView(card);
    }

    private void switchRole(String current) {
        boolean coach = "coach".equals(current);
        add(R.drawable.ic_user, coach ? R.color.care_purple : R.color.care_green,
                coach ? "用户端登录入口" : "康养师登录入口",
                coach ? "切换到用户康养空间" : "切换到康养师工作台",
                LoginActivity.class, coach ? "user" : "coach");
    }
}
