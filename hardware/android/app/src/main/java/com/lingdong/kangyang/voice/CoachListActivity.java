package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.drawable.RoundedBitmapDrawable;
import androidx.core.graphics.drawable.RoundedBitmapDrawableFactory;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * 康养师列表（原生页）。
 *
 * 接口：
 * - GET  /api/v1/coaches                 康养师列表
 * - POST /api/v1/coach-consultations     发起咨询（coach_account_id/title/question/member_id）
 */
public class CoachListActivity extends BaseActivity {
    private static final String[] TYPES = {"体质调理", "睡眠改善", "饮食营养", "情志调节"};
    private static final ExecutorService AVATAR_POOL = Executors.newFixedThreadPool(2);

    private final Map<String, Bitmap> avatarCache = new HashMap<>();
    private final Handler mainHandler = new Handler(Looper.getMainLooper());

    private ApiClient api;
    private LinearLayout listBox;
    private LinearLayout formHost;
    private NestedScrollView scrollView;
    private JSONArray coaches = new JSONArray();
    private boolean loading = true;
    private String error;
    private boolean submitting;

    private String coachId = "";
    private String coachName = "";
    private int typeIndex = 0;
    private final TextView[] typeChips = new TextView[TYPES.length];
    private EditText titleInput;
    private EditText questionInput;
    private EditText memberInput;
    private MaterialButton submitButton;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(header());

        LinearLayout content = NativeUi.column(this);
        content.setPadding(0, dp(8), 0, dp(28));

        LinearLayout toolbar = NativeUi.row(this);
        TextView hint = NativeUi.body(this, "选择一位康养师，写下你想了解的情况。");
        toolbar.addView(hint, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        MaterialButton refresh = NativeUi.ghostButton(this, "刷新");
        refresh.setOnClickListener(v -> load());
        toolbar.addView(refresh);
        content.addView(toolbar);

        formHost = NativeUi.column(this);
        formHost.setPadding(0, dp(10), 0, 0);
        content.addView(formHost);

        listBox = NativeUi.column(this);
        listBox.setPadding(0, dp(8), 0, 0);
        content.addView(listBox);

        scrollView = NativeUi.scroll(this, content);
        root.addView(scrollView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        load();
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
        titles.addView(NativeUi.eyebrow(this, "CONSULTATION"));
        TextView title = NativeUi.title(this, "康养师咨询");
        title.setPadding(0, dp(3), 0, 0);
        titles.addView(title);
        header.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return header;
    }

    // ------------------------------------------------------------------
    // 数据
    // ------------------------------------------------------------------
    private void load() {
        loading = true;
        error = null;
        renderList();
        api.getArray("/api/v1/coaches", new ApiClient.ArrayCallback() {
            @Override
            public void onSuccess(JSONArray data) {
                if (isFinishing() || isDestroyed()) return;
                coaches = data == null ? new JSONArray() : data;
                loading = false;
                renderList();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                loading = false;
                error = NativeUi.prettyError(message);
                renderList();
            }
        });
    }

    private void renderList() {
        if (listBox == null) return;
        listBox.removeAllViews();
        if (loading && coaches.length() == 0) {
            listBox.addView(stateCard("正在加载康养师…", null, null));
            return;
        }
        if (error != null && coaches.length() == 0) {
            listBox.addView(stateCard(error, "重新加载", this::load));
            return;
        }
        if (coaches.length() == 0) {
            listBox.addView(stateCard("暂时没有可咨询的康养师，稍后刷新看看。", "刷新", this::load));
            return;
        }
        for (int i = 0; i < coaches.length(); i++) {
            JSONObject coach = coaches.optJSONObject(i);
            if (coach != null) listBox.addView(coachCard(coach));
        }
    }

    private View coachCard(JSONObject coach) {
        final String accountId = str(coach, "account_id");
        String realName = str(coach, "real_name");
        final String name = realName.isEmpty() ? "康养师" : realName;
        final double rating = coach.optDouble("rating", 5);
        final int years = coach.optInt("years_experience", 0);
        final boolean online = coach.optBoolean("is_online", false);
        final String city = str(coach, "city");
        final String intro = str(coach, "introduction");
        final int count = coach.optInt("consultation_count", 0);

        StringBuilder meta = new StringBuilder();
        meta.append("★ ").append(String.format(Locale.CHINA, "%.1f", rating));
        meta.append(online ? " · 在线" : " · 暂离线");
        if (years > 0) meta.append(" · ").append(years).append(" 年经验");
        if (!city.isEmpty()) meta.append(" · ").append(city);

        String specialties = joinSpecialties(coach.optJSONArray("specialties"));

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(14), dp(14), dp(14), dp(12));

        LinearLayout head = NativeUi.row(this);
        FrameLayout avatar = buildAvatar(str(coach, "avatar_url"));
        head.addView(avatar, new LinearLayout.LayoutParams(dp(46), dp(46)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.text(this, name, 14, NativeUi.color(this, R.color.care_ink), true));
        TextView metaView = NativeUi.text(this, meta.toString(), 10,
                NativeUi.color(this, R.color.care_sub), false);
        metaView.setPadding(0, dp(3), 0, 0);
        titles.addView(metaView);
        head.addView(titles, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        head.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(dp(15), dp(15)));
        box.addView(head);

        if (!specialties.isEmpty()) {
            TextView specialtyView = NativeUi.text(this, "擅长：" + specialties, 11,
                    NativeUi.color(this, R.color.care_purple_deep), false);
            specialtyView.setPadding(0, dp(8), 0, 0);
            box.addView(specialtyView);
        }
        if (!intro.isEmpty()) {
            TextView introView = NativeUi.text(this, intro, 11,
                    NativeUi.color(this, R.color.care_sub), false);
            introView.setMaxLines(2);
            introView.setEllipsize(TextUtils.TruncateAt.END);
            introView.setPadding(0, dp(6), 0, 0);
            box.addView(introView);
        }

        LinearLayout footer = NativeUi.row(this);
        footer.setPadding(0, dp(10), 0, 0);
        MaterialButton action = NativeUi.ghostButton(this, "发起咨询");
        action.setOnClickListener(v -> selectCoach(accountId, name));
        footer.addView(action);
        if (count > 0) {
            TextView stat = NativeUi.text(this, "已完成 " + count + " 次咨询", 10,
                    NativeUi.color(this, R.color.care_muted), false);
            stat.setGravity(Gravity.END);
            footer.addView(stat, new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        }
        box.addView(footer);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = dp(10);
        card.setLayoutParams(cardLp);
        card.setOnClickListener(v -> selectCoach(accountId, name));
        return card;
    }

    // ------------------------------------------------------------------
    // 头像（原生下载 + 圆形裁切，失败回退占位图标）
    // ------------------------------------------------------------------
    private FrameLayout buildAvatar(String url) {
        FrameLayout frame = new FrameLayout(this);
        GradientDrawable circle = new GradientDrawable();
        circle.setShape(GradientDrawable.OVAL);
        circle.setColor(NativeUi.color(this, R.color.care_lavender));
        frame.setBackground(circle);

        ImageView avatar = new ImageView(this);
        avatar.setScaleType(ImageView.ScaleType.CENTER_CROP);
        frame.addView(avatar, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

        ImageView placeholder = NativeUi.icon(this, R.drawable.ic_user, R.color.care_purple);
        frame.addView(placeholder, new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        loadAvatar(avatar, placeholder, url);
        return frame;
    }

    private void loadAvatar(final ImageView avatar, final ImageView placeholder, final String url) {
        String key = url == null ? "" : url.trim();
        if (key.startsWith("/")) {
            key = new SessionStore(this).server().replaceAll("/+$", "") + key;
        }
        if (key.isEmpty()) return;
        final String imageUrl = key;
        final Bitmap cached = avatarCache.get(imageUrl);
        if (cached != null) {
            applyAvatar(avatar, placeholder, cached);
            return;
        }
        AVATAR_POOL.execute(() -> {
            Bitmap bitmap = null;
            HttpURLConnection conn = null;
            try {
                URL target = new URL(imageUrl);
                conn = (HttpURLConnection) target.openConnection();
                conn.setConnectTimeout(10000);
                conn.setReadTimeout(15000);
                conn.setInstanceFollowRedirects(true);
                conn.setRequestProperty("User-Agent", "LingdongKangyang/1.0");
                int code = conn.getResponseCode();
                if (code >= 200 && code < 300) {
                    byte[] bytes;
                    try (InputStream stream = conn.getInputStream()) {
                        bytes = readBytes(stream);
                    }
                    bitmap = decodeAvatar(bytes);
                }
            } catch (Exception ignored) {
                // 头像下载失败时保留占位图标
            } finally {
                if (conn != null) conn.disconnect();
            }
            final Bitmap result = bitmap;
            if (result == null) return;
            mainHandler.post(() -> {
                if (isFinishing() || isDestroyed()) return;
                avatarCache.put(imageUrl, result);
                applyAvatar(avatar, placeholder, result);
            });
        });
    }

    private byte[] readBytes(InputStream stream) throws Exception {
        java.io.ByteArrayOutputStream buffer = new java.io.ByteArrayOutputStream();
        byte[] chunk = new byte[8192];
        int total = 0;
        int read;
        while ((read = stream.read(chunk)) != -1) {
            total += read;
            if (total > 8 * 1024 * 1024) throw new Exception("avatar too large");
            buffer.write(chunk, 0, read);
        }
        return buffer.toByteArray();
    }

    private Bitmap decodeAvatar(byte[] bytes) {
        BitmapFactory.Options bounds = new BitmapFactory.Options();
        bounds.inJustDecodeBounds = true;
        BitmapFactory.decodeByteArray(bytes, 0, bytes.length, bounds);
        int target = dp(96);
        int sample = 1;
        if (bounds.outWidth > 0 && bounds.outHeight > 0) {
            while (bounds.outWidth / sample > target || bounds.outHeight / sample > target) {
                sample *= 2;
            }
        }
        BitmapFactory.Options options = new BitmapFactory.Options();
        options.inSampleSize = sample;
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.length, options);
    }

    private void applyAvatar(ImageView avatar, ImageView placeholder, Bitmap bitmap) {
        RoundedBitmapDrawable drawable = RoundedBitmapDrawableFactory.create(getResources(), bitmap);
        drawable.setCircular(true);
        avatar.setImageDrawable(drawable);
        placeholder.setVisibility(View.GONE);
    }

    // ------------------------------------------------------------------
    // 发起咨询表单
    // ------------------------------------------------------------------
    private void selectCoach(String accountId, String name) {
        if (accountId == null || accountId.isEmpty()) {
            NativeUi.toast(this, "这位康养师暂不可选，请刷新后再试");
            return;
        }
        coachId = accountId;
        coachName = name;
        renderForm();
        if (scrollView != null) {
            scrollView.post(() -> scrollView.smoothScrollTo(0, Math.max(0, formHost.getTop())));
        }
    }

    private void renderForm() {
        if (formHost == null) return;
        formHost.removeAllViews();
        for (int i = 0; i < typeChips.length; i++) typeChips[i] = null;
        if (coachId.isEmpty()) return;

        MaterialCardView card = NativeUi.card(this);
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(16), dp(16), dp(16), dp(16));

        box.addView(NativeUi.eyebrow(this, "NEW CONSULTATION"));
        TextView titleView = NativeUi.text(this, "向 " + coachName + " 发起咨询", 15,
                NativeUi.color(this, R.color.care_ink), true);
        titleView.setPadding(0, dp(3), 0, 0);
        box.addView(titleView);

        box.addView(formLabel("咨询方向"));
        LinearLayout typeRow = NativeUi.row(this);
        for (int i = 0; i < TYPES.length; i++) {
            final int index = i;
            TextView chip = chip(TYPES[i], index == typeIndex, () -> onTypeSelected(index));
            typeChips[i] = chip;
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
            if (i > 0) lp.leftMargin = dp(6);
            typeRow.addView(chip, lp);
        }
        box.addView(typeRow);

        box.addView(formLabel("标题"));
        titleInput = NativeUi.input(this, "例如：最近睡眠浅、容易醒", false);
        titleInput.setText(TYPES[typeIndex]);
        box.addView(titleInput);

        box.addView(formLabel("想了解的情况"));
        questionInput = NativeUi.input(this, "可以写下最近的状态、作息和希望得到的建议", true);
        box.addView(questionInput);

        box.addView(formLabel("关联成员（选填）"));
        memberInput = NativeUi.input(this, "留空表示记录到本人档案", false);
        box.addView(memberInput);

        LinearLayout actions = NativeUi.row(this);
        actions.setPadding(0, dp(14), 0, 0);
        MaterialButton cancel = NativeUi.ghostButton(this, "取消");
        cancel.setOnClickListener(v -> {
            coachId = "";
            coachName = "";
            renderForm();
        });
        actions.addView(cancel);
        submitButton = NativeUi.primaryButton(this, submitting ? "正在提交…" : "提交并开始沟通");
        submitButton.setEnabled(!submitting);
        submitButton.setOnClickListener(v -> submitConsultation());
        LinearLayout.LayoutParams submitLp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1);
        submitLp.leftMargin = dp(8);
        actions.addView(submitButton, submitLp);
        box.addView(actions);

        card.addView(box, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = dp(12);
        card.setLayoutParams(cardLp);
        formHost.addView(card);
    }

    private void onTypeSelected(int index) {
        typeIndex = index;
        if (titleInput != null) {
            String current = textOf(titleInput);
            if (current.isEmpty() || isTypeLabel(current)) {
                titleInput.setText(TYPES[index]);
            }
        }
        for (int i = 0; i < typeChips.length; i++) {
            TextView chip = typeChips[i];
            if (chip == null) continue;
            boolean selected = i == index;
            chip.setTextColor(NativeUi.color(this,
                    selected ? R.color.care_white : R.color.care_purple_deep));
            chip.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, selected ? R.color.care_purple : R.color.care_lavender), 14));
        }
    }

    private void submitConsultation() {
        if (submitting) return;
        if (coachId.isEmpty()) {
            NativeUi.toast(this, "请先选择一位康养师");
            return;
        }
        String question = textOf(questionInput);
        if (question.isEmpty()) {
            NativeUi.toast(this, "请先写下想了解的情况");
            return;
        }
        String title = textOf(titleInput);
        if (title.isEmpty()) title = TYPES[typeIndex];
        final String finalTitle = title;

        final JSONObject body = new JSONObject();
        try {
            body.put("coach_account_id", coachId);
            body.put("title", title);
            body.put("question", question);
            String member = textOf(memberInput);
            if (!member.isEmpty()) body.put("member_id", member);
        } catch (JSONException e) {
            NativeUi.toast(this, "请求参数有误，请重试");
            return;
        }

        submitting = true;
        if (submitButton != null) {
            submitButton.setEnabled(false);
            submitButton.setText(R.string.ujx_10b2dbd578ae);
        }
        api.post("/api/v1/coach-consultations", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (isFinishing() || isDestroyed()) return;
                submitting = false;
                String id = data == null ? "" : data.optString("id", "");
                NativeUi.toast(CoachListActivity.this, "已发起咨询，可继续留言");
                coachId = "";
                coachName = "";
                renderForm();
                if (!id.isEmpty()) {
                    Intent intent = new Intent(CoachListActivity.this, ConsultationChatActivity.class);
                    intent.putExtra("mode", "user");
                    intent.putExtra("consultation_id", id);
                    intent.putExtra("title", finalTitle);
                    startActivity(intent);
                }
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                submitting = false;
                if (submitButton != null) {
                    submitButton.setEnabled(true);
                    submitButton.setText(R.string.ujx_09b48b1a5d05);
                }
                String friendly = NativeUi.prettyError(message);
                if (message != null && (message.contains("HTTP 422") || message.contains("HTTP 400"))) {
                    friendly = "提交内容未通过校验，请检查成员 ID 是否有效后重试";
                }
                NativeUi.toast(CoachListActivity.this, friendly);
            }
        });
    }

    // ------------------------------------------------------------------
    // 小部件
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

    private TextView formLabel(String label) {
        TextView view = NativeUi.text(this, label, 11,
                NativeUi.color(this, R.color.care_purple_deep), true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        lp.bottomMargin = dp(2);
        view.setLayoutParams(lp);
        return view;
    }

    private TextView chip(String label, boolean selected, Runnable onClick) {
        TextView view = NativeUi.text(this, label, 11,
                NativeUi.color(this, selected ? R.color.care_white : R.color.care_purple_deep), selected);
        view.setGravity(Gravity.CENTER);
        view.setPadding(dp(8), dp(8), dp(8), dp(8));
        view.setBackground(NativeUi.rounded(this,
                NativeUi.color(this, selected ? R.color.care_purple : R.color.care_lavender), 14));
        view.setOnClickListener(v -> onClick.run());
        return view;
    }

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    // ------------------------------------------------------------------
    // 工具
    // ------------------------------------------------------------------
    private String joinSpecialties(JSONArray specialties) {
        if (specialties == null) return "";
        StringBuilder builder = new StringBuilder();
        for (int i = 0; i < specialties.length(); i++) {
            String item = specialties.optString(i, "");
            if (item == null || item.trim().isEmpty()) continue;
            if (builder.length() > 0) builder.append(" · ");
            builder.append(item.trim());
        }
        return builder.toString();
    }

    private boolean isTypeLabel(String value) {
        for (String type : TYPES) {
            if (type.equals(value)) return true;
        }
        return false;
    }

    private String textOf(EditText edit) {
        if (edit == null || edit.getText() == null) return "";
        return edit.getText().toString().trim();
    }

    private String str(JSONObject object, String key) {
        if (object == null || object.isNull(key)) return "";
        String value = object.optString(key, "");
        return "null".equals(value) ? "" : value;
    }
}
