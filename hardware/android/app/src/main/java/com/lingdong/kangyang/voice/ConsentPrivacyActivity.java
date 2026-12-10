package com.lingdong.kangyang.voice;

import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.Iterator;

/**
 * 知情同意与隐私（原生页）。
 *
 * 接口：
 * - GET  /api/v1/clinical/consent/status
 * - POST /api/v1/clinical/consent
 * - POST /api/v1/clinical/consent/revoke
 * - GET  /api/v1/clinical/privacy/export
 * - POST /api/v1/clinical/privacy/delete   （confirm_text 必须为「确认删除」）
 */
public class ConsentPrivacyActivity extends BaseActivity {
    private static final String CONSENT_TYPE = "health_consultation";
    private static final String FALLBACK_VERSION = "2026-11-v1";
    private static final String DELETE_CONFIRM_TEXT = "确认删除";

    private ApiClient api;
    private LinearLayout content;
    private JSONObject statusInfo;
    private boolean loading = true;
    private String error;
    private boolean working;

    private boolean operationLoading;
    private String operationMessage = "";
    private String operationTitle = "";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(header());

        content = NativeUi.column(this);
        content.setPadding(0, dp(6), 0, dp(28));
        NestedScrollView scroll = NativeUi.scroll(this, content);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        render();
        loadStatus();
    }

    private View header() {
        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "CONSENT & PRIVACY"));
        TextView title = NativeUi.title(this, "同意与隐私");
        title.setPadding(0, dp(3), 0, 0);
        titles.addView(title);
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return header;
    }

    private void render() {
        if (content == null) return;
        content.removeAllViews();
        content.addView(NativeUi.sectionTitle(this, "知情同意"));
        content.addView(consentBlock());
        content.addView(NativeUi.sectionTitle(this, "隐私与数据"));
        content.addView(privacyBlock());
        content.addView(noteCard());
    }

    // ------------------------------------------------------------------
    // 知情同意
    // ------------------------------------------------------------------
    private void loadStatus() {
        loading = true;
        error = null;
        render();
        api.get("/api/v1/clinical/consent/status?consent_type=" + CONSENT_TYPE,
                new ApiClient.JsonCallback() {
                    @Override
                    public void onSuccess(JSONObject data) {
                        if (isFinishing() || isDestroyed()) return;
                        loading = false;
                        statusInfo = data;
                        render();
                    }

                    @Override
                    public void onError(String message) {
                        if (isFinishing() || isDestroyed()) return;
                        loading = false;
                        error = NativeUi.prettyError(message);
                        render();
                    }
                });
    }

    private View consentBlock() {
        if (loading && statusInfo == null) {
            return stateCard("正在读取同意状态…", null, null);
        }
        if (error != null && statusInfo == null) {
            return stateCard(error, "重新加载", this::loadStatus);
        }
        if (statusInfo == null) {
            return stateCard("暂时无法读取同意状态", "刷新", this::loadStatus);
        }

        final boolean accepted = statusInfo.optBoolean("accepted", false);
        final boolean upToDate = !statusInfo.has("up_to_date")
                || statusInfo.optBoolean("up_to_date", false);
        final boolean effective = accepted && upToDate;
        final String version = str(statusInfo, "version");
        final String acceptedAt = prettyTime(str(statusInfo, "accepted_at"));
        final String revokedAt = prettyTime(str(statusInfo, "revoked_at"));
        final JSONObject terms = statusInfo.optJSONObject("terms");
        final String summary = terms == null ? "" : str(terms, "summary");
        final String consentType = str(statusInfo, "consent_type");

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));

        LinearLayout head = NativeUi.row(this);
        TextView name = NativeUi.text(this, "健康咨询知情同意", 16,
                NativeUi.color(this, R.color.care_ink), true);
        head.addView(name, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        LinearLayout.LayoutParams badgeLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        badgeLp.leftMargin = dp(8);
        if (effective) {
            head.addView(badge("已同意", R.color.care_green, R.color.care_mint), badgeLp);
        } else if (accepted) {
            head.addView(badge("需重新同意", R.color.care_warning, R.color.care_peach), badgeLp);
        } else {
            head.addView(badge("未同意", R.color.care_sos, R.color.care_peach), badgeLp);
        }
        box.addView(head);

        box.addView(infoRow("当前版本", currentVersion()));
        if (!version.isEmpty()) box.addView(infoRow("已同意版本", version));
        if (!acceptedAt.isEmpty()) box.addView(infoRow("同意时间", acceptedAt));
        if (!revokedAt.isEmpty()) box.addView(infoRow("撤回时间", revokedAt));
        if (!consentType.isEmpty()) box.addView(infoRow("同意类型", consentTypeLabel(consentType)));

        if (!summary.isEmpty()) {
            TextView summaryView = NativeUi.text(this, summary, 11,
                    NativeUi.color(this, R.color.care_sub), false);
            summaryView.setPadding(0, dp(10), 0, 0);
            box.addView(summaryView);
        }

        JSONArray keyPoints = terms == null ? null : terms.optJSONArray("key_points");
        if (keyPoints != null && keyPoints.length() > 0) {
            for (int i = 0; i < keyPoints.length(); i++) {
                String point = keyPoints.optString(i, "");
                if (point == null || point.trim().isEmpty()) continue;
                TextView pointView = NativeUi.text(this, "· " + point.trim(), 11,
                        NativeUi.color(this, R.color.care_purple_deep), false);
                pointView.setPadding(0, dp(4), 0, 0);
                box.addView(pointView);
            }
        }

        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, dp(14), 0, 0);
        MaterialButton accept = NativeUi.primaryButton(this,
                working ? "正在提交…" : (effective ? "重新同意" : "阅读并同意"));
        accept.setEnabled(!working);
        accept.setOnClickListener(v -> acceptConsent());
        actions.addView(accept, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        if (accepted) {
            MaterialButton revoke = NativeUi.ghostButton(this, "撤回同意");
            revoke.setEnabled(!working);
            revoke.setOnClickListener(v -> confirmRevoke());
            LinearLayout.LayoutParams revokeLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            revokeLp.leftMargin = dp(8);
            actions.addView(revoke, revokeLp);
        }
        box.addView(actions);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    private void acceptConsent() {
        if (working) return;
        working = true;
        final JSONObject body = new JSONObject();
        try {
            body.put("consent_type", CONSENT_TYPE);
            body.put("version", currentVersion());
            JSONObject detail = new JSONObject();
            detail.put("source", "android_app");
            detail.put("client", "native");
            body.put("detail", detail);
        } catch (JSONException e) {
            working = false;
            NativeUi.toast(this, "请求参数有误，请重试");
            return;
        }
        render();
        api.post("/api/v1/clinical/consent", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                working = false;
                NativeUi.toast(ConsentPrivacyActivity.this, "已记录知情同意");
                operationTitle = "同意记录";
                operationMessage = "同意版本：" + currentVersion()
                        + (data != null && !str(data, "accepted_at").isEmpty()
                        ? "\n记录时间：" + prettyTime(str(data, "accepted_at")) : "");
                loadStatus();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                working = false;
                NativeUi.toast(ConsentPrivacyActivity.this, NativeUi.prettyError(message));
                render();
            }
        });
    }

    private void confirmRevoke() {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_fd99384600ee)
                .setMessage(R.string.ujx_0f1bd3beaed4)
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_71d7a28f03dd, (dialog, which) -> revokeConsent())
                .show();
    }

    private void revokeConsent() {
        if (working) return;
        working = true;
        JSONObject body = new JSONObject();
        try {
            body.put("consent_type", CONSENT_TYPE);
        } catch (JSONException e) {
            working = false;
            NativeUi.toast(this, "请求参数有误，请重试");
            return;
        }
        render();
        api.post("/api/v1/clinical/consent/revoke", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                working = false;
                NativeUi.toast(ConsentPrivacyActivity.this, "同意已撤回");
                operationTitle = "撤回结果";
                operationMessage = "同意状态已更新为未同意。";
                loadStatus();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                working = false;
                NativeUi.toast(ConsentPrivacyActivity.this, NativeUi.prettyError(message));
                render();
            }
        });
    }

    // ------------------------------------------------------------------
    // 隐私与数据
    // ------------------------------------------------------------------
    private View privacyBlock() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));
        box.addView(NativeUi.text(this, "数据导出与删除", 16,
                NativeUi.color(this, R.color.care_ink), true));
        box.addView(NativeUi.body(this,
                "可以导出已脱敏的个人健康数据，或申请删除健康档案、自评记录与同意记录。"
                        + "删除后不可恢复，合规审计记录会保留。"));
        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, dp(14), 0, 0);
        MaterialButton export = NativeUi.primaryButton(this,
                operationLoading ? "处理中…" : "导出我的数据");
        export.setEnabled(!operationLoading);
        export.setOnClickListener(v -> exportData());
        actions.addView(export, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        MaterialButton delete = NativeUi.ghostButton(this, "删除我的数据");
        delete.setEnabled(!operationLoading);
        delete.setOnClickListener(v -> confirmDeleteData());
        LinearLayout.LayoutParams deleteLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        deleteLp.leftMargin = dp(8);
        actions.addView(delete, deleteLp);
        box.addView(actions);

        if (operationLoading) {
            box.addView(stateCard("正在处理，请稍候…", null, null));
        } else if (!operationMessage.isEmpty()) {
            if (!operationTitle.isEmpty()) {
                TextView title = NativeUi.text(this, operationTitle, 12,
                        NativeUi.color(this, R.color.care_purple_deep), true);
                title.setPadding(0, dp(14), 0, 0);
                box.addView(title);
            }
            TextView result = NativeUi.text(this, operationMessage, 10,
                    NativeUi.color(this, R.color.care_sub), false);
            result.setLineSpacing(dp(2), 1f);
            result.setTextIsSelectable(true);
            result.setPadding(dp(12), dp(10), dp(12), dp(10));
            result.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, R.color.care_soft), 12));
            LinearLayout.LayoutParams resultLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            resultLp.topMargin = dp(10);
            result.setLayoutParams(resultLp);
            box.addView(result);
        }

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    private void exportData() {
        if (operationLoading) return;
        operationLoading = true;
        operationMessage = "";
        operationTitle = "导出结果";
        render();
        api.get("/api/v1/clinical/privacy/export", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                operationLoading = false;
                StringBuilder builder = new StringBuilder();
                JSONObject counts = data == null ? null : data.optJSONObject("counts");
                if (counts != null) {
                    builder.append("导出内容：\n");
                    appendCounts(builder, counts);
                    builder.append("\n");
                }
                String pretty = prettyJson(data);
                if (!pretty.isEmpty()) {
                    builder.append(pretty);
                }
                if (builder.length() == 0) builder.append("已提交导出，暂无返回内容。");
                operationMessage = builder.toString();
                NativeUi.toast(ConsentPrivacyActivity.this, "导出已完成");
                render();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                operationLoading = false;
                operationMessage = NativeUi.prettyError(message);
                render();
            }
        });
    }

    private void confirmDeleteData() {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_1f6b14f3a862)
                .setMessage(R.string.ujx_4d05d3b4a796
                        + "合规审计记录会保留。确认继续？")
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(DELETE_CONFIRM_TEXT, (dialog, which) -> deleteData())
                .show();
    }

    private void deleteData() {
        if (operationLoading) return;
        operationLoading = true;
        operationMessage = "";
        operationTitle = "删除结果";
        final JSONObject body = new JSONObject();
        try {
            body.put("confirm_text", DELETE_CONFIRM_TEXT);
        } catch (JSONException e) {
            operationLoading = false;
            operationMessage = "请求参数有误，请重试";
            render();
            return;
        }
        render();
        api.post("/api/v1/clinical/privacy/delete", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                operationLoading = false;
                StringBuilder builder = new StringBuilder();
                JSONObject deleted = data == null ? null : data.optJSONObject("deleted");
                JSONObject counts = data == null ? null : data.optJSONObject("counts");
                if (deleted != null) {
                    builder.append("已删除：\n");
                    appendCounts(builder, deleted);
                } else if (counts != null) {
                    builder.append("涉及记录：\n");
                    appendCounts(builder, counts);
                }
                int audit = data == null ? -1 : data.optInt("audit_retained", -1);
                if (audit >= 0) {
                    if (builder.length() > 0) builder.append("\n");
                    builder.append("合规审计记录保留 ").append(audit).append(" 条。");
                }
                if (builder.length() == 0) builder.append("删除请求已完成。");
                operationMessage = builder.toString();
                NativeUi.toast(ConsentPrivacyActivity.this, "删除请求已完成");
                loadStatus();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                operationLoading = false;
                operationMessage = NativeUi.prettyError(message);
                render();
            }
        });
    }

    private void appendCounts(StringBuilder builder, JSONObject counts) {
        Iterator<String> keys = counts.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            Object value = counts.opt(key);
            if (!(value instanceof Number)) continue;
            builder.append("· ").append(countLabel(key)).append("：")
                    .append(((Number) value).intValue()).append(" 条\n");
        }
    }

    private String prettyJson(JSONObject data) {
        if (data == null) return "";
        String text;
        try {
            text = data.toString(2);
        } catch (Exception e) {
            return "";
        }
        if (text.length() > 4000) {
            return text.substring(0, 4000) + "\n…（内容较多，仅展示前 4000 字）";
        }
        return text;
    }

    private View noteCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(14), dp(16), dp(14));
        box.addView(NativeUi.text(this,
                "同意可随时撤回；撤回不影响此前已完成的健康咨询记录。"
                        + "如出现胸痛、呼吸困难、意识不清等急症表现，请立即拨打 120。",
                11, NativeUi.color(this, R.color.care_sub), false));
        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        card.setLayoutParams(cardLp());
        return card;
    }

    // ------------------------------------------------------------------
    // 小部件与文案
    // ------------------------------------------------------------------
    private View stateCard(String message, String actionLabel, Runnable action) {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));
        box.addView(NativeUi.body(this, message));
        if (actionLabel != null && action != null) {
            MaterialButton button = NativeUi.ghostButton(this, actionLabel);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(12);
            box.addView(button, lp);
            button.setOnClickListener(v -> action.run());
        }
        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = dp(10);
        card.setLayoutParams(cardLp);
        return card;
    }

    private View infoRow(String label, String value) {
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, dp(6), 0, 0);
        TextView labelView = NativeUi.text(this, label, 11,
                NativeUi.color(this, R.color.care_sub), false);
        row.addView(labelView, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        TextView valueView = NativeUi.text(this, value, 11,
                NativeUi.color(this, R.color.care_ink), true);
        valueView.setGravity(Gravity.END);
        row.addView(valueView);
        return row;
    }

    private View badge(String text, int textColor, int bgColor) {
        TextView view = NativeUi.text(this, text, 10, NativeUi.color(this, textColor), true);
        view.setPadding(dp(10), dp(4), dp(10), dp(4));
        view.setBackground(NativeUi.rounded(this, NativeUi.color(this, bgColor), 12));
        return view;
    }

    private LinearLayout.LayoutParams cardLp() {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        return lp;
    }

    private String currentVersion() {
        if (statusInfo != null) {
            String version = str(statusInfo, "current_version");
            if (!version.isEmpty()) return version;
            JSONObject terms = statusInfo.optJSONObject("terms");
            if (terms != null) {
                version = str(terms, "version");
                if (!version.isEmpty()) return version;
            }
        }
        return FALLBACK_VERSION;
    }

    private String consentTypeLabel(String type) {
        if ("health_consultation".equals(type)) return "健康咨询";
        if ("ai_diagnosis".equals(type)) return "AI 辅助";
        if ("data_sharing".equals(type)) return "数据共享";
        return type;
    }

    private String countLabel(String key) {
        if ("consents".equals(key)) return "同意记录";
        if ("consultations".equals(key)) return "咨询记录";
        if ("questionnaires".equals(key)) return "自评记录";
        if ("escalations".equals(key)) return "紧急工单";
        if ("audit_events".equals(key)) return "审计事件";
        if ("health_families".equals(key)) return "家庭";
        if ("family_members".equals(key)) return "家庭成员";
        if ("health_events".equals(key)) return "健康事件";
        if ("health_checkups".equals(key)) return "体检记录";
        if ("health_documents".equals(key)) return "档案文件";
        return key;
    }

    private String prettyTime(String iso) {
        if (iso == null) return "";
        String text = iso.trim();
        if (text.isEmpty() || "null".equals(text)) return "";
        text = text.replace('T', ' ');
        if (text.length() > 16) return text.substring(0, 16);
        return text;
    }

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    private String str(JSONObject object, String key) {
        if (object == null || object.isNull(key)) return "";
        String value = object.optString(key, "");
        return "null".equals(value) ? "" : value;
    }
}
