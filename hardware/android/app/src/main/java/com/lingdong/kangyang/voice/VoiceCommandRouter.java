package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Intent;
import android.widget.Toast;

/** 语音指令路由：让所有主要功能都能用语音直达（不进入对话）。 */
public final class VoiceCommandRouter {
    private VoiceCommandRouter() {
    }

    /** 返回要朗读的回复；null 表示不是功能指令，继续走 AI 问询。 */
    public static String handle(Activity activity, String raw) {
        if (activity == null || raw == null) return null;
        String text = raw.replace(" ", "").replace("，", "").replace("。", "");
        if (text.isEmpty()) return null;

        if (containsAny(text, "语音指令", "能做什么", "帮助", "怎么用", "指令列表")) {
            return "可以直接说：打开健康状态、精简读要、更多指标、测心电图、测血压、测体温、"
                    + "连接智能穿戴设备、同步数据、健康档案、问询、我的、家庭、语音问询、检查更新、后台设置；"
                    + "也可以说：查看血压、查看心率、血压校准、异常提醒。";
        }
        if (containsAny(text, "精简读要", "读要", "三句话", "简短总结", "精简总结", "结论依据行动")) {
            Intent intent = new Intent(activity, HealthStatusActivity.class);
            intent.putExtra(HealthStatusActivity.EXTRA_OPEN_BRIEF, true);
            activity.startActivity(intent);
            return "已打开精简读要：结论、依据、行动。";
        }
        if (containsAny(text, "报平安", "我起床了", "我起来了", "我出门了", "我回来了", "到家了")) {
            activity.startActivity(new Intent(activity, CheckInActivity.class));
            return "已打开报平安：我起床了、我出门了、我回来了，点一下就行。";
        }
        if (containsAny(text, "救命", "紧急求助", "快叫人", "SOS", "sos", "报警")) {
            activity.startActivity(new Intent(activity, SosActivity.class));
            return "已打开紧急求助：五秒后通知全家，按取消可以停止。";
        }
        if (containsAny(text, "首检", "今日首检", "晨检", "做首检")) {
            activity.startActivity(new Intent(activity, FirstCheckActivity.class));
            return "好的，开始今日首检。请站好，正对镜头，我先给您拍一张正面照片。";
        }
        if (containsAny(text, "健康状态", "健康分", "综合健康", "健康评分", "我的健康情况")) {
            activity.startActivity(new Intent(activity, HealthStatusActivity.class));
            return "已打开健康状态，正在分析档案与指标。";
        }
        if (containsAny(text, "更多指标", "更多健康指标", "其他指标", "全部指标", "扩展指标")) {
            HomeFragment.pendingExpandExtra = true;
            Intent intent = new Intent(activity, MainActivity.class);
            intent.putExtra("tab", 0);
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            activity.startActivity(intent);
            return "已回到首页并展开更多健康指标。";
        }
        if (containsAny(text, "心电图", "测心电", "心电测量", "ECG", "ecg")) {
            EcgMeasureActivity.pendingAutoStart = true;
            activity.startActivity(new Intent(activity, EcgMeasureActivity.class));
            return "已打开心电图测量，请把另一只手指放在智能穿戴设备外侧，正在开始测量。";
        }
        if (containsAny(text, "血压校准", "校准血压", "血压校准卡")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "blood_pressure");
            activity.startActivity(intent);
            return "已打开血压详情，可以点血压校准卡进行校准。";
        }
        if (containsAny(text, "查看血压", "血压详情", "血压趋势")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "blood_pressure");
            activity.startActivity(intent);
            return "已打开血压详情。";
        }
        if (containsAny(text, "查看心率", "心率详情", "心率趋势")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "heart_rate");
            activity.startActivity(intent);
            return "已打开心率详情。";
        }
        if (containsAny(text, "查看血氧", "血氧详情", "血氧趋势")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "spo2");
            activity.startActivity(intent);
            return "已打开血氧详情。";
        }
        if (containsAny(text, "查看HRV", "HRV详情")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "hrv");
            activity.startActivity(intent);
            return "已打开 HRV 详情。";
        }
        if (containsAny(text, "查看睡眠", "睡眠详情", "睡眠趋势")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "sleep");
            activity.startActivity(intent);
            return "已打开睡眠详情。";
        }
        if (containsAny(text, "查看压力", "压力详情")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "stress");
            activity.startActivity(intent);
            return "已打开压力详情。";
        }
        if (containsAny(text, "查看步数", "步数详情", "步数趋势")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "steps");
            activity.startActivity(intent);
            return "已打开步数详情。";
        }
        if (containsAny(text, "查看体温", "体温详情", "体温趋势")) {
            Intent intent = new Intent(activity, MetricDetailActivity.class);
            intent.putExtra(MetricDetailActivity.EXTRA_METRIC, "temperature");
            activity.startActivity(intent);
            return "已打开体温详情。";
        }
        if (containsAny(text, "异常提醒", "通知权限", "通知设置", "强提醒")) {
            activity.startActivity(new Intent(activity, BackgroundSettingsActivity.class));
            return "已打开通知与后台设置。";
        }
        if (containsAny(text, "测量报告", "心电报告", "心电图报告")) {
            activity.startActivity(new Intent(activity, EcgMeasureActivity.class));
            return "已打开心电图，可在页面生成报告。";
        }
        if (containsAny(text, "测血压", "量血压", "血压测量", "血压")) {
            YuchengRingActivity.pendingAction = "bp";
            activity.startActivity(new Intent(activity, YuchengRingActivity.class));
            return "已打开智能穿戴设备页并准备测量血压。";
        }
        if (containsAny(text, "测体温", "量体温", "体温测量", "体温")) {
            YuchengRingActivity.pendingAction = "temp";
            activity.startActivity(new Intent(activity, YuchengRingActivity.class));
            return "已打开智能穿戴设备页。若设备不支持体温，会在页面提示。";
        }
        if (containsAny(text, "连接智能穿戴设备", "连智能穿戴设备", "同步数据", "同步智能穿戴设备", "智能穿戴设备同步", "连接设备", "绑定智能穿戴设备")) {
            activity.startActivity(new Intent(activity, YuchengRingActivity.class));
            return "已打开智能穿戴设备页，可以连接或同步数据。";
        }
        if (containsAny(text, "健康档案", "档案中心", "我的档案", "档案")) {
            Intent intent = new Intent(activity, MainActivity.class);
            intent.putExtra("tab", 2);
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            activity.startActivity(intent);
            return "已打开健康档案。";
        }
        if (containsAny(text, "问诊记录", "咨询记录", "我的问诊")) {
            activity.startActivity(new Intent(activity, UserConsultationsActivity.class));
            return "已打开问诊记录。";
        }
        if (containsAny(text, "问询", "问诊", "聊天", "咨询", "对话")) {
            activity.startActivity(new Intent(activity, VoiceActivity.class));
            return "";
        }
        if (containsAny(text, "审核加入申请", "加入申请审核", "家庭申请审核", "审核家庭申请")) {
            activity.startActivity(new Intent(activity, FamilyJoinRequestsActivity.class));
            return "已打开加入申请审核页。";
        }
        if (containsAny(text, "家庭空间", "家庭", "家人", "邀请家人")) {
            activity.startActivity(new Intent(activity, InviteFamilyActivity.class));
            return "已打开家庭空间。";
        }
        if (containsAny(text, "舌诊", "舌象", "拍舌头")) {
            activity.startActivity(new Intent(activity, TongueActivity.class));
            return "已打开舌诊。";
        }
        if (containsAny(text, "健康目标", "目标", "任务", "提醒")) {
            activity.startActivity(new Intent(activity, GoalsTasksActivity.class));
            return "已打开健康目标与任务。";
        }
        if (containsAny(text, "记录中心", "健康记录", "记录")) {
            activity.startActivity(new Intent(activity, RecordsCenterActivity.class));
            return "已打开记录中心。";
        }
        if (containsAny(text, "会员", "订阅")) {
            activity.startActivity(new Intent(activity, MembershipActivity.class));
            return "已打开会员充值。";
        }
        if (containsAny(text, "后台设置", "自启动", "通知设置", "电池优化", "后台运行")) {
            activity.startActivity(new Intent(activity, BackgroundSettingsActivity.class));
            return "已打开后台监测与自启动设置。";
        }
        if (containsAny(text, "设备能力", "支持哪些设备", "设备与数据", "设备")) {
            activity.startActivity(new Intent(activity, DeviceCapabilitiesActivity.class));
            return "已打开设备能力页。";
        }
        if (containsAny(text, "检查更新", "更新版本", "升级")) {
            UpdateManager.check(activity, true);
            return "正在检查更新。";
        }
        if (containsAny(text, "我的", "个人中心", "设置")) {
            Intent intent = new Intent(activity, MainActivity.class);
            intent.putExtra("tab", 3);
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            activity.startActivity(intent);
            return "已打开我的页面。";
        }
        if (containsAny(text, "首页", "今日", "回到首页")) {
            Intent intent = new Intent(activity, MainActivity.class);
            intent.putExtra("tab", 0);
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            activity.startActivity(intent);
            return "已回到首页。";
        }
        return null;
    }

    private static boolean containsAny(String text, String... needles) {
        for (String needle : needles) {
            if (text.contains(needle)) return true;
        }
        return false;
    }

    public static void toastUnsupported(Activity activity) {
        if (activity != null) {
            Toast.makeText(activity, "暂不支持该语音指令，可以说「语音指令」查看帮助", Toast.LENGTH_SHORT).show();
        }
    }
}
