package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

/**
 * 「外出定位」入口页：设置与记录分开。
 *
 * 2026-12-06 用户要求：我的 → 外出定位 → 两个菜单（外出设置 / 外出记录），
 * 记录要能按日期看轨迹，而不是只有“离家多少米”。
 */
public class ElderLocationHomeActivity extends BaseActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "ELDER LOCATION"));
        titles.addView(NativeUi.title(this, "外出定位"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "开启后按设置的间隔记录位置；离开家 100 米开始采集轨迹，离开提醒半径时通知家人。"),
                lp(12));

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(14), dp(4), dp(14), dp(4));
        body.addView(row(R.drawable.ic_location_pin, R.color.care_purple, "外出设置",
                "开启开关、家庭位置、提醒半径、记录间隔",
                v -> startActivity(new Intent(this, ElderLocationActivity.class))));
        body.addView(NativeUi.divider(this));
        body.addView(row(R.drawable.ic_route, R.color.care_green, "外出记录",
                "按日期查看移动轨迹与具体地点",
                v -> startActivity(new Intent(this, ElderLocationRecordsActivity.class))));
        card.addView(body);
        root.addView(card, lp(4));

        TextView note = NativeUi.text(this,
                "轨迹仅用于家庭看护；离家 100 米后才开始记录，按设置间隔最多一条。",
                9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, dp(12), 0, 0);
        root.addView(note);

        setContentView(NativeUi.scroll(this, root));
    }

    private LinearLayout row(int iconRes, int tintRes, String title, String desc,
                             View.OnClickListener onClick) {
        LinearLayout row = NativeUi.row(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(4), dp(14), dp(4), dp(14));
        row.setOnClickListener(onClick);

        FrameLayout icon = new FrameLayout(this);
        icon.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_lavender), 14));
        ImageView image = NativeUi.icon(this, iconRes, tintRes);
        icon.addView(image, new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        row.addView(icon, new LinearLayout.LayoutParams(dp(40), dp(40)));

        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, title, 13,
                NativeUi.color(this, R.color.care_ink), true));
        texts.addView(NativeUi.text(this, desc, 9,
                NativeUi.color(this, R.color.care_sub), false));
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        row.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(dp(16), dp(16)));
        return row;
    }

    private LinearLayout.LayoutParams lp(int topDp) {
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        params.topMargin = dp(topDp);
        return params;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
