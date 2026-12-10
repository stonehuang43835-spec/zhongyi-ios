package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import org.json.JSONObject;

import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 设备能力 / 更多查看：直接展示厂商 SDK 返回的能力位（FunctionDeviceSupportData 反射），
 * 不在页面写死"哪些设备支持哪些栏目"。不同产品/型号接进来后，这里自动跟着 SDK 变化。
 */
public class DeviceCapabilitiesActivity extends BaseActivity {

    private LinearLayout listBox;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 28), NativeUi.dp(this, 20), NativeUi.dp(this, 32));
        root.addView(NativeUi.eyebrow(this, "DEVICE CAPABILITIES"));
        root.addView(NativeUi.title(this, "设备能力 / 更多查看"));
        root.addView(NativeUi.body(this,
                "本页内容来自所连设备厂商 SDK 上报的能力位，随设备型号自动变化；"
                        + "支持的功能才会显示对应入口，避免把不支持的功能写死在页面里。"));

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        listBox = NativeUi.column(this);
        listBox.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 16));
        card.addView(listBox);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 16);
        root.addView(card, lp);
        setContentView(NativeUi.scroll(this, root));

        render();
    }

    private String label(String method) {
        String key = method.replaceFirst("^(get|is)", "").toLowerCase();
        if (key.contains("temperature") || key.contains("temp")) return "体温";
        if (key.contains("bp") || key.contains("bloodpressure")) return "血压";
        if (key.contains("spo2") || key.contains("oxygen")) return "血氧";
        if (key.contains("hrv")) return "HRV / 洛伦兹散点";
        if (key.contains("ecg") || key.contains("heartrate") || key.contains("hr")) return "心率 / 心电";
        if (key.contains("eda") || key.contains("gsr")) return "皮电 EDA";
        if (key.contains("sleep") || key.contains("apnea")) return "睡眠 / 呼吸暂停";
        if (key.contains("step") || key.contains("sport")) return "计步 / 运动";
        if (key.contains("stress") || key.contains("pressure")) return "压力";
        if (key.contains("met")) return "梅脱 MET";
        if (key.contains("glucose")) return "血糖";
        if (key.contains("body") || key.contains("composition")) return "身体成分";
        if (key.contains("blood")) return "血液成分";
        if (key.contains("watchday") || key.contains("wathcday")) return "手表天数/存储";
        return method;
    }

    private void addSpec(String label, String status, boolean ok) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, NativeUi.dp(this, 7), 0, NativeUi.dp(this, 7));
        TextView name = NativeUi.text(this, label, 12, NativeUi.color(this, R.color.care_ink), false);
        TextView state = NativeUi.text(this, status, 11,
                NativeUi.color(this, ok ? R.color.care_green : R.color.care_muted), true);
        row.addView(name, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(state);
        listBox.addView(row);
    }

    private void render() {
        listBox.removeAllViews();
        Map<String, Boolean> items = new LinkedHashMap<>();
        String raw = new RingDeviceStore(this).capabilities();
        boolean known = false;
        try {
            if (raw != null && !raw.isEmpty()) {
                JSONObject json = new JSONObject(raw);
                known = json.optBoolean("known", false);
                JSONObject map = json.optJSONObject("items");
                if (map != null) {
                    Iterator<String> keys = map.keys();
                    while (keys.hasNext()) {
                        String key = keys.next();
                        items.put(key, map.optBoolean(key, false));
                    }
                }
            }
        } catch (Exception ignored) {
        }
        if (items.isEmpty()) {
            listBox.addView(NativeUi.body(this,
                    "尚未读取到设备能力，请先在智能穿戴设备页连接设备。"));
            return;
        }

        listBox.addView(NativeUi.sectionTitle(this, "当前连接设备"));
        RingConnectionState.load(this);
        listBox.addView(NativeUi.text(this, RingConnectionState.deviceName() + " · "
                + UiTranslator.tr(this, RingConnectionState.isConnected() ? "已连接" : "未连接"),
                12, NativeUi.color(this, R.color.care_purple_deep), true));

        listBox.addView(NativeUi.sectionTitle(this, "已连接设备的 SDK 能力"));
        TextView meta = NativeUi.text(this, "共 " + items.size() + " 项能力位" + (known ? "" : "（未确认）"),
                10, NativeUi.color(this, R.color.care_muted), false);
        listBox.addView(meta);

        int supported = 0;
        for (Map.Entry<String, Boolean> entry : items.entrySet()) {
            if (entry.getValue()) supported++;
        }
        TextView summary = NativeUi.text(this, supported + " / " + items.size(),
                11, NativeUi.color(this, R.color.care_purple_deep), true);
        LinearLayout.LayoutParams sumLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        sumLp.topMargin = NativeUi.dp(this, 6);
        listBox.addView(summary, sumLp);

        for (Map.Entry<String, Boolean> entry : items.entrySet()) {
            LinearLayout row = NativeUi.row(this);
            row.setPadding(0, NativeUi.dp(this, 7), 0, NativeUi.dp(this, 7));
            TextView name = NativeUi.text(this, label(entry.getKey()), 12,
                    NativeUi.color(this, R.color.care_ink), false);
            TextView state = NativeUi.text(this, entry.getValue() ? "支持" : "不支持", 11,
                    NativeUi.color(this, entry.getValue() ? R.color.care_green : R.color.care_muted), true);
            LinearLayout.LayoutParams nameLp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            row.addView(name, nameLp);
            row.addView(state);
            listBox.addView(row);
        }
        listBox.addView(NativeUi.sectionTitle(this, "支持的产品与接入通道"));
        addSpec("IZ18 智能智能穿戴设备（Veepoo / vpprotocol）", "已接入 · 数据同步", true);
        addSpec("C16 智能手环（REALTEK 8762 / 同 Veepoo SDK）", "同协议 · 可直接连接", true);
        addSpec("标准 BLE 健康设备（GATT 心率/血压/血氧/体温）", "已接入 · 通用通道", true);
        TextView c16 = NativeUi.body(this,
                "C16：REALTEK8762 / 心率血氧 / 睡眠 / APP 体温 / 生理期 / 闹钟；已登记，待真机联调。");
        LinearLayout.LayoutParams c16Lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        c16Lp.topMargin = NativeUi.dp(this, 8);
        listBox.addView(c16, c16Lp);

        listBox.addView(NativeUi.sectionTitle(this, "IZ18 规格功能矩阵（产品参数表）"));
        addSpec("心率 / 血氧 / HRV / 血压 / 体温 / 压力 / MET", "已接入", true);
        addSpec("睡眠（含结构）/ 步数 / 卡路里 / 距离", "已接入", true);
        addSpec("ECG 心电（32 种诊断风险评估）", "规格支持 · App 待接入", false);
        addSpec("EDA 皮电（皮肤含水量/情绪/皮质醇）", "规格支持 · App 待接入", false);
        addSpec("夜间睡眠呼吸暂停", "规格支持 · App 待接入", false);
        addSpec("0–7 点洛伦兹散点图", "规格支持 · App 待接入", false);
        addSpec("全天血糖", "规格支持 · 需厂商云/校准 · 待接入", false);
        addSpec("身体成分", "规格支持 · 需厂商云/校准 · 待接入", false);
        addSpec("血液成分", "规格支持 · 需厂商云 · 待接入", false);
        addSpec("运动模式（12 类 / 最多 147 种）", "规格支持 · App 待接入", false);
        TextView matrixNote = NativeUi.body(this,
                "状态：已接入=已读取并展示；待接入=规格/SDK 支持但 App 尚未实现数据读取。");
        LinearLayout.LayoutParams matrixLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        matrixLp.topMargin = NativeUi.dp(this, 8);
        listBox.addView(matrixNote, matrixLp);

        TextView note = NativeUi.body(this,
                "能力位以厂商 SDK 实际上报为准，可能低于产品规格书。");
        LinearLayout.LayoutParams noteLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        noteLp.topMargin = NativeUi.dp(this, 10);
        listBox.addView(note, noteLp);
    }
}
