package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;

/**
 * 「我的康养」聚合页：AI 康养师 + 场景入口 + AI 今日行动 + 待办 + 三餐。
 *
 * <p>复用 {@link HomeFragment} 的卡片与数据逻辑（careOnly=true），首页只保留今日仪表盘
 * 与进入本页的入口。这样 AI 栏目仍走同一套 2 小时时段缓存、5 分钟刷新与同步广播，
 * 不会出现两套实现口径不一致。</p>
 */
public class MyCareActivity extends BaseActivity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.addView(buildHeader());

        FrameLayout host = new FrameLayout(this);
        host.setId(View.generateViewId());
        root.addView(host, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        setContentView(root);

        if (savedInstanceState == null) {
            getSupportFragmentManager().beginTransaction()
                    .replace(host.getId(), HomeFragment.newCareInstance())
                    .commit();
        }
    }

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), 0);

        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(NativeUi.dp(this, 20),
                        NativeUi.dp(this, 20), Gravity.CENTER));
        back.setContentDescription(UiTranslator.tr(this, "返回"));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(
                NativeUi.dp(this, 42), NativeUi.dp(this, 42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "MY CARE"));
        titles.addView(NativeUi.title(this, "我的康养"));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }
}
