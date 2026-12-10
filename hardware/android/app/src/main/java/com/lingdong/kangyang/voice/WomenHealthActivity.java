package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.veepoo.protocol.VPOperateManager;
import com.veepoo.protocol.listener.base.IBleWriteResponse;
import com.veepoo.protocol.listener.data.IWomenDataListener;
import com.veepoo.protocol.model.datas.WomenData;
import com.veepoo.protocol.model.settings.WomenSetting;

/** 生理期/排卵期：读取厂商 SDK WomenData（能力不支持时如实提示）。 */
public class WomenHealthActivity extends BaseActivity {

    private TextView status;
    private TextView detail;
    private MaterialButton readButton;
    private VPOperateManager veepoo;
    private boolean reading;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 28), NativeUi.dp(this, 20), NativeUi.dp(this, 32));
        root.addView(NativeUi.eyebrow(this, "CYCLE CARE"));
        root.addView(NativeUi.title(this, "生理期 / 排卵期"));
        root.addView(NativeUi.body(this, "数据来自设备厂商 SDK 的生理期设置，仅作记录与提醒参考；不能替代医学判断。"));

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 16));
        card.addView(body);
        boolean womenSupported = RingCapabilities.hasFunction("women");
        status = NativeUi.body(this, RingConnectionState.isConnected()
                ? (womenSupported ? "设备已连接，点击下方读取。" : "该设备能力不支持生理期功能（SDK 未上报支持位）。")
                : "设备未连接，请先在智能穿戴设备页连接设备。");
        body.addView(status);
        detail = NativeUi.body(this, "");
        LinearLayout.LayoutParams detailLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        detailLp.topMargin = NativeUi.dp(this, 8);
        body.addView(detail, detailLp);
        readButton = NativeUi.primaryButton(this, "读取生理期数据");
        readButton.setOnClickListener(v -> readWomen());
        if (!RingCapabilities.hasFunction("women")) readButton.setEnabled(false);
        body.addView(readButton, topLp(14));

        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = NativeUi.dp(this, 16);
        root.addView(card, cardLp);
        setContentView(NativeUi.scroll(this, root));

        try {
            veepoo = VPOperateManager.getInstance();
            veepoo.init(getApplicationContext());
        } catch (Throwable ignored) {
            veepoo = null;
        }
    }

    private LinearLayout.LayoutParams topLp(int dp) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, dp);
        return lp;
    }

    private void readWomen() {
        if (reading) return;
        if (!RingConnectionState.isConnected() || veepoo == null) {
            status.setText(UiTranslator.tr(this, "设备未连接或 SDK 未初始化，无法读取。"));
            return;
        }
        reading = true;
        readButton.setEnabled(false);
        readButton.setText("正在读取…");
        status.setText("正在向设备读取生理期数据…");
        try {
            veepoo.readWomenState(new IBleWriteResponse() {
                @Override public void onResponse(int code) {
                }
            }, new IWomenDataListener() {
                @Override public void onWomenDataChange(WomenData data) {
                    runOnUiThread(() -> render(data));
                }
            });
        } catch (Throwable e) {
            finishRead("读取失败：" + e.getMessage());
        }
        status.postDelayed(() -> {
            if (reading) finishRead("设备未返回生理期数据（可能该设备不支持此功能）。");
        }, 12000);
    }

    private void render(WomenData data) {
        if (!reading) return;
        if (data == null) {
            finishRead("设备返回空数据。");
            return;
        }
        WomenSetting setting = data.getWomenSetting();
        StringBuilder sb = new StringBuilder();
        sb.append("操作状态：").append(data.getOprateStatus() == null ? "未知" : data.getOprateStatus().name()).append("\n");
        if (setting != null) {
            sb.append("生理期状态：").append(setting.getWomenStatus() == null ? "未知" : setting.getWomenStatus().name()).append("\n");
            sb.append("经期长度：").append(setting.getMenseLength()).append(" 天\n");
            sb.append("周期间隔：").append(setting.getMenesInterval()).append(" 天\n");
            if (setting.getMenesLasterday() != null) {
                sb.append("上次经期：").append(setting.getMenesLasterday().toString()).append("\n");
            }
            if (setting.getBabySex() != null) {
                sb.append("宝宝性别：").append(setting.getBabySex().name()).append("\n");
            }
            if (setting.getBabyBirthday() != null) {
                sb.append("宝宝生日：").append(setting.getBabyBirthday().toString()).append("\n");
            }
            if (setting.getConfinementDay() != null) {
                sb.append("坐月子日期：").append(setting.getConfinementDay().toString()).append("\n");
            }
        }
        reading = false;
        readButton.setEnabled(true);
        readButton.setText("重新读取");
        status.setText("读取成功");
        detail.setText(sb.toString().trim());
    }

    private void finishRead(String message) {
        reading = false;
        readButton.setEnabled(true);
        readButton.setText("重新读取");
        status.setText(message);
    }
}
