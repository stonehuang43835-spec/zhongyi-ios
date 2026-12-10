package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * 小智语音设备绑定：为当前家庭/成员生成 6 位配对码。
 *
 * <p>入口：我的 → 灵动机器人 → 灵动语音设备 → 生成配对码。
 * 用户在设备屏幕的设备绑定页输入这里的配对码即可把设备绑定到
 * 当前家庭；family 模式可以在设备上按说话人切换成员，single 模式固定当前成员。</p>
 *
 * <p>接口：GET /api/v1/records/families、GET /api/v1/records/families/{id}/members、
 * POST /api/v1/xiaozhi/device-bind-code（登录态，5 分钟有效）。</p>
 */
public class XiaozhiBindActivity extends BaseActivity {
    private static final int CODE_TTL_SECONDS = 300;

    private static class MemberRow {
        String id;
        String name;
        String relation;
    }

    private ApiClient api;
    private LinearLayout content;

    private String familyId = "";
    private String familyName = "";
    private String presetMemberId = "";
    private final List<MemberRow> members = new ArrayList<>();
    private String selectedMemberId = "";
    private String mode = "family";

    private MaterialButton generateButton;
    private MaterialCardView resultCard;
    private TextView countdownView;
    private int remainingSeconds = 0;
    private final Handler countdownHandler = new Handler(Looper.getMainLooper());
    private final Runnable countdownTick = new Runnable() {
        @Override
        public void run() {
            if (remainingSeconds <= 0) {
                if (resultCard != null) resultCard.setVisibility(android.view.View.GONE);
                return;
            }
            if (countdownView != null) {
                countdownView.setText(UiTranslator.tr(XiaozhiBindActivity.this, "有效期")
                        + " " + formatSeconds(remainingSeconds));
            }
            remainingSeconds--;
            countdownHandler.postDelayed(this, 1000);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);
        presetMemberId = getIntent().getStringExtra("member_id");
        if (presetMemberId == null) presetMemberId = "";

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(color(R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(buildHeader());

        content = NativeUi.column(this);
        content.setPadding(0, dp(12), 0, dp(24));
        root.addView(NativeUi.scroll(this, content));
        setContentView(root);
        loadFamilies();
    }

    @Override
    protected void onDestroy() {
        countdownHandler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }

    // ------------------------------------------------------------------
    // 外壳
    // ------------------------------------------------------------------

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "XIAOZHI VOICE"));
        titles.addView(NativeUi.title(this, "语音设备绑定"));
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return header;
    }

    private LinearLayout cardBody(int paddingDp) {
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(paddingDp), dp(paddingDp), dp(paddingDp), dp(paddingDp));
        return body;
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(12);
        return lp;
    }

    private void renderLoading(String label) {
        content.removeAllViews();
        TextView view = NativeUi.body(this, label);
        view.setPadding(0, dp(40), 0, 0);
        content.addView(view);
    }

    private void renderError(String message) {
        content.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        TextView title = NativeUi.text(this, "加载失败", 16, color(R.color.care_ink), true);
        body.addView(title);
        TextView detail = NativeUi.body(this, NativeUi.prettyError(message));
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);
        MaterialButton retry = NativeUi.primaryButton(this, "重新加载");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        retry.setLayoutParams(lp);
        retry.setOnClickListener(v -> loadFamilies());
        body.addView(retry);
        card.addView(body);
        content.addView(card);
    }

    // ------------------------------------------------------------------
    // 数据
    // ------------------------------------------------------------------

    private void loadFamilies() {
        renderLoading("正在读取家庭信息…");
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                String defaultFamilyId = str(data, "default_family_id");
                String storeFamilyId = new SessionStore(XiaozhiBindActivity.this).familyId();
                String chosenId = "";
                String chosenName = "";
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject family = items.optJSONObject(i);
                        if (family == null) continue;
                        String id = str(family, "id");
                        if (id.isEmpty()) continue;
                        String defaultMember = str(family, "default_member_id");
                        boolean matchPreset = !presetMemberId.isEmpty()
                                && presetMemberId.equals(defaultMember);
                        if (matchPreset) {
                            chosenId = id;
                            chosenName = str(family, "name");
                        } else if (chosenId.isEmpty() && !storeFamilyId.isEmpty()
                                && storeFamilyId.equals(id)) {
                            chosenId = id;
                            chosenName = str(family, "name");
                        } else if (chosenId.isEmpty() && !defaultFamilyId.isEmpty()
                                && defaultFamilyId.equals(id)) {
                            chosenId = id;
                            chosenName = str(family, "name");
                        }
                    }
                    if (chosenId.isEmpty() && items.length() > 0) {
                        JSONObject first = items.optJSONObject(0);
                        if (first != null) {
                            chosenId = str(first, "id");
                            chosenName = str(first, "name");
                        }
                    }
                }
                if (chosenId.isEmpty()) {
                    renderError("请先创建家庭");
                    return;
                }
                familyId = chosenId;
                familyName = chosenName;
                loadMembers();
            }

            @Override
            public void onError(String message) {
                renderError(message);
            }
        });
    }

    private void loadMembers() {
        renderLoading("正在读取家庭成员…");
        api.get("/api/v1/records/families/" + familyId + "/members", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                members.clear();
                JSONArray items = data.optJSONArray("items");
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject item = items.optJSONObject(i);
                        if (item == null) continue;
                        String status = str(item, "status");
                        if (!status.isEmpty() && !"active".equals(status)) continue;
                        String name = str(item, "name");
                        if (name.trim().isEmpty()) continue;
                        MemberRow row = new MemberRow();
                        row.id = str(item, "id");
                        row.name = name;
                        row.relation = str(item, "relation");
                        if (!row.id.isEmpty()) members.add(row);
                    }
                }
                if (members.isEmpty()) {
                    renderError("当前家庭还没有成员，请先在档案里添加成员");
                    return;
                }
                mode = members.size() > 1 ? "family" : "single";
                selectedMemberId = pickInitialMember();
                renderMain();
            }

            @Override
            public void onError(String message) {
                renderError(message);
            }
        });
    }

    private String pickInitialMember() {
        for (MemberRow row : members) {
            if (!presetMemberId.isEmpty() && presetMemberId.equals(row.id)) return row.id;
        }
        for (MemberRow row : members) {
            if ("self".equals(row.relation)) return row.id;
        }
        return members.get(0).id;
    }

    // ------------------------------------------------------------------
    // 主界面
    // ------------------------------------------------------------------

    private void renderMain() {
        // 重新渲染（切换成员/模式）时，旧配对码已经不再对应当前选择，停止倒计时并隐藏。
        countdownHandler.removeCallbacksAndMessages(null);
        remainingSeconds = 0;
        content.removeAllViews();
        content.addView(buildIntroCard(), cardLp());
        content.addView(buildMemberCard(), cardLp());
        content.addView(buildModeCard(), cardLp());
        content.addView(buildGenerateCard(), cardLp());
        resultCard = buildResultCard();
        resultCard.setVisibility(android.view.View.GONE);
        content.addView(resultCard, cardLp());
    }

    private MaterialCardView buildIntroCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "只需一步", 13, color(R.color.care_purple), true));
        TextView desc = NativeUi.body(this,
                "生成 6 位配对码，在设备屏幕的绑定页输入即可把设备绑定到当前家庭。");
        desc.setPadding(0, dp(8), 0, 0);
        body.addView(desc);
        TextView family = NativeUi.body(this,
                UiTranslator.tr(this, "当前家庭：")
                        + (familyName.isEmpty() ? UiTranslator.tr(this, "默认家庭") : familyName));
        family.setPadding(0, dp(8), 0, 0);
        body.addView(family);
        card.addView(body);
        return card;
    }

    private MaterialCardView buildMemberCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "选择家庭成员", 15, color(R.color.care_ink), true));

        LinearLayout chips = NativeUi.column(this);
        chips.setPadding(0, dp(10), 0, 0);
        for (MemberRow row : members) {
            boolean selected = row.id.equals(selectedMemberId);
            MaterialButton button = selected
                    ? NativeUi.primaryButton(this, row.name)
                    : NativeUi.softButton(this, row.name);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = dp(8);
            button.setLayoutParams(lp);
            button.setOnClickListener(v -> {
                selectedMemberId = row.id;
                renderMain();
            });
            chips.addView(button);
        }
        body.addView(chips);
        card.addView(body);
        return card;
    }

    private MaterialCardView buildModeCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "绑定模式", 15, color(R.color.care_ink), true));

        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(10), 0, 0);
        MaterialButton single = "single".equals(mode)
                ? NativeUi.primaryButton(this, "单人模式")
                : NativeUi.softButton(this, "单人模式");
        MaterialButton family = "family".equals(mode)
                ? NativeUi.primaryButton(this, "家庭模式")
                : NativeUi.softButton(this, "家庭模式");
        LinearLayout.LayoutParams lp1 = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp1.rightMargin = dp(8);
        single.setLayoutParams(lp1);
        single.setOnClickListener(v -> {
            mode = "single";
            renderMain();
        });
        family.setLayoutParams(new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        family.setOnClickListener(v -> {
            mode = "family";
            renderMain();
        });
        row.addView(single);
        row.addView(family);
        body.addView(row);

        TextView hint = NativeUi.body(this,
                "家庭模式：设备按说话人切换成员；单人模式：固定使用当前成员。");
        hint.setPadding(0, dp(8), 0, 0);
        body.addView(hint);
        card.addView(body);
        return card;
    }

    private MaterialCardView buildGenerateCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        generateButton = NativeUi.primaryButton(this, "生成配对码");
        generateButton.setOnClickListener(v -> generateCode());
        body.addView(generateButton);
        card.addView(body);
        return card;
    }

    private MaterialCardView buildResultCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.setGravity(Gravity.CENTER_HORIZONTAL);
        body.addView(NativeUi.text(this, "配对码已生成", 15, color(R.color.care_ink), true));

        TextView codeView = NativeUi.text(this, "", 34, color(R.color.care_purple), true);
        codeView.setGravity(Gravity.CENTER);
        codeView.setPadding(0, dp(10), 0, 0);
        codeView.setLetterSpacing(0.18f);
        codeView.setId(android.R.id.text1);
        body.addView(codeView);

        countdownView = NativeUi.body(this, "");
        countdownView.setGravity(Gravity.CENTER);
        countdownView.setPadding(0, dp(6), 0, 0);
        body.addView(countdownView);

        TextView hint = NativeUi.body(this,
                "在设备的绑定页输入这 6 位配对码。");
        hint.setGravity(Gravity.CENTER);
        hint.setPadding(0, dp(10), 0, 0);
        body.addView(hint);
        card.addView(body);
        return card;
    }

    // ------------------------------------------------------------------
    // 生成
    // ------------------------------------------------------------------

    private void generateCode() {
        if (selectedMemberId.isEmpty()) {
            NativeUi.toast(this, "请选择家庭成员");
            return;
        }
        generateButton.setEnabled(false);
        generateButton.setText(UiTranslator.tr(this, "正在生成…"));
        JSONObject payload = new JSONObject();
        try {
            payload.put("family_id", familyId);
            payload.put("member_id", selectedMemberId);
            payload.put("mode", mode);
        } catch (Exception ignored) {
        }
        api.post("/api/v1/xiaozhi/device-bind-code", payload, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                generateButton.setEnabled(true);
                generateButton.setText(UiTranslator.tr(XiaozhiBindActivity.this, "重新生成"));
                String code = str(data, "code");
                if (code.isEmpty()) {
                    NativeUi.toast(XiaozhiBindActivity.this, "生成失败，请稍后重试");
                    return;
                }
                showCode(code, intValue(data, "expires_in", CODE_TTL_SECONDS));
            }

            @Override
            public void onError(String message) {
                generateButton.setEnabled(true);
                generateButton.setText(UiTranslator.tr(XiaozhiBindActivity.this, "生成配对码"));
                NativeUi.toast(XiaozhiBindActivity.this,
                        "生成失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void showCode(String code, int ttlSeconds) {
        if (resultCard == null) return;
        TextView codeView = resultCard.findViewById(android.R.id.text1);
        if (codeView != null) {
            codeView.setText(code);
        }
        countdownHandler.removeCallbacksAndMessages(null);
        remainingSeconds = Math.max(0, ttlSeconds);
        resultCard.setVisibility(android.view.View.VISIBLE);
        countdownTick.run();
    }

    // ------------------------------------------------------------------
    // 工具
    // ------------------------------------------------------------------

    private static String formatSeconds(int seconds) {
        int safe = Math.max(0, seconds);
        return String.format(java.util.Locale.US, "%02d:%02d", safe / 60, safe % 60);
    }

    private static String str(JSONObject object, String key) {
        if (object == null) return "";
        return object.optString(key, "").trim();
    }

    private static int intValue(JSONObject object, String key, int fallback) {
        if (object == null) return fallback;
        int value = object.optInt(key, fallback);
        return value > 0 ? value : fallback;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private int color(int res) {
        return getColor(res);
    }
}
