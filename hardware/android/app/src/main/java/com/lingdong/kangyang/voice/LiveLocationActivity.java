package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.net.Uri;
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

/**
 * 亲属端「当前位置查询」：
 * 列出家庭里开启外出定位的成员 → 点「实时查询」→ 请求老人手机立刻上报一次位置 →
 * 显示精确位置并支持一键导航。
 */
public class LiveLocationActivity extends BaseActivity {
    private static final long POLL_MS = 3000L;
    private static final int MAX_POLLS = 40;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private LinearLayout listBox;
    private LinearLayout resultBox;
    private TextView status;
    private int polls;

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
        titles.addView(NativeUi.eyebrow(this, "LIVE LOCATION"));
        titles.addView(NativeUi.title(this, "当前位置查询"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "平时每 10–20 分钟定位一次；有急事点「实时查询」，老人手机会立即上报一次精确位置，可直接导航过去。"));
        status = NativeUi.body(this, "正在读取家庭成员…");
        status.setPadding(0, dp(8), 0, dp(6));
        root.addView(status);

        listBox = NativeUi.column(this);
        root.addView(listBox);

        MaterialCardView resultCard = NativeUi.card(this);
        LinearLayout resultBody = NativeUi.column(this);
        resultBody.setPadding(dp(16), dp(12), dp(16), dp(12));
        resultBody.addView(NativeUi.sectionTitle(this, "实时查询结果"));
        resultBox = NativeUi.column(this);
        resultBody.addView(resultBox);
        resultCard.addView(resultBody);
        LinearLayout.LayoutParams resultLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        resultLp.topMargin = dp(12);
        root.addView(resultCard, resultLp);

        setContentView(NativeUi.scroll(this, root));
        loadMembers();
    }

    private void loadMembers() {
        new ApiClient(this).get("/api/v1/locations/family/members", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject page = data == null ? null : data.optJSONObject("Data");
                if (page == null) page = data;
                JSONArray items = page == null ? null : page.optJSONArray("items");
                renderMembers(items);
            }

            @Override public void onError(String message) {
                status.setText("成员读取失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void renderMembers(JSONArray items) {
        listBox.removeAllViews();
        if (items == null || items.length() == 0) {
            status.setText(UiTranslator.tr(LiveLocationActivity.this, "家庭里还没有开启外出定位的成员。"));
            return;
        }
        status.setText("共 " + items.length() + " 位成员开启了外出定位");
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String memberId = item.optString("member_id", "");
            String name = item.optString("name", "家人");
            JSONObject last = item.optJSONObject("last");

            MaterialCardView card = NativeUi.card(this);
            LinearLayout body = NativeUi.column(this);
            body.setPadding(dp(16), dp(12), dp(16), dp(12));
            body.addView(NativeUi.text(this, name + (item.optBoolean("self", false) ? "（本人）" : ""),
                    13, NativeUi.color(this, R.color.care_ink), true));
            body.addView(NativeUi.text(this, summaryOf(last), 9,
                    NativeUi.color(this, R.color.care_sub), false));
            MaterialButton query = NativeUi.primaryButton(this, "实时查询");
            query.setOnClickListener(v -> requestLive(memberId, name));
            LinearLayout.LayoutParams queryLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            queryLp.topMargin = dp(8);
            body.addView(query, queryLp);
            card.addView(body);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(10);
            listBox.addView(card, lp);
        }
    }

    private String summaryOf(JSONObject last) {
        if (last == null) return "还没有定位记录";
        String time = parseLocal(last.optString("recorded_at", ""));
        StringBuilder sb = new StringBuilder("最近：").append(time);
        double distance = last.optDouble("distance_from_home_m", -1);
        if (distance >= 0) sb.append(" · 距家约 ").append(Math.round(distance)).append(" 米");
        String address = last.optString("address", "");
        if (!address.isEmpty()) sb.append(" · ").append(address);
        return sb.toString();
    }

    /** 后端 recorded_at 是 UTC 裸时间；展示统一换成本地时区。 */
    private static String parseLocal(String raw) {
        if (raw == null || raw.isEmpty()) return "";
        String value = raw.replace(" ", "T");
        try {
            java.time.LocalDateTime local = java.time.LocalDateTime.parse(value)
                    .toInstant(java.time.ZoneOffset.UTC)
                    .atZone(java.time.ZoneId.systemDefault())
                    .toLocalDateTime();
            return local.format(java.time.format.DateTimeFormatter.ofPattern("MM-dd HH:mm"));
        } catch (Throwable ignored) {
        }
        try {
            java.time.OffsetDateTime parsed = java.time.OffsetDateTime.parse(value);
            return parsed.atZoneSameInstant(java.time.ZoneId.systemDefault())
                    .toLocalDateTime()
                    .format(java.time.format.DateTimeFormatter.ofPattern("MM-dd HH:mm"));
        } catch (Throwable ignored) {
        }
        return raw.length() >= 16 ? raw.substring(5, 16).replace("T", " ") : raw;
    }

    private void requestLive(String memberId, String name) {
        handler.removeCallbacksAndMessages(null);
        status.setText("正在请求 " + name + " 的实时位置…");
        JSONObject body = new JSONObject();
        new ApiClient(this).post("/api/v1/locations/members/" + memberId + "/live-request",
                body, new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject page = data == null ? null : data.optJSONObject("Data");
                        if (page == null) page = data;
                        String requestId = page == null ? "" : page.optString("request_id", "");
                        if (requestId.isEmpty()) {
                            status.setText(UiTranslator.tr(LiveLocationActivity.this, "请求没有发出去，请稍后再试。"));
                            return;
                        }
                        status.setText("已请求 " + name + " 上报位置，最多等 2 分钟…");
                        polls = 0;
                        poll(memberId, name, requestId);
                    }

                    @Override public void onError(String message) {
                        status.setText("实时查询失败：" + NativeUi.prettyError(message));
                    }
                });
    }

    private void poll(String memberId, String name, String requestId) {
        if (polls++ >= MAX_POLLS) {
            status.setText(UiTranslator.tr(LiveLocationActivity.this, "没有等到位置上报，可能老人手机没网或没开定位；可以稍后再试。"));
            return;
        }
        handler.postDelayed(() -> new ApiClient(LiveLocationActivity.this)
                .get("/api/v1/locations/members/" + memberId + "/live-request/" + requestId,
                        new ApiClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject data) {
                                JSONObject page = data == null ? null : data.optJSONObject("Data");
                                if (page == null) page = data;
                                JSONObject record = page == null ? null : page.optJSONObject("record");
                                String state = page == null ? "" : page.optString("status", "");
                                if (record != null) {
                                    renderResult(name, record);
                                    status.setText("已拿到 " + name + " 的实时位置");
                                } else if ("expired".equals(state)) {
                                    status.setText(UiTranslator.tr(LiveLocationActivity.this, "请求已过期（2 分钟），可以再点一次「实时查询」。"));
                                } else {
                                    poll(memberId, name, requestId);
                                }
                            }

                            @Override public void onError(String message) {
                                if (polls < MAX_POLLS) poll(memberId, name, requestId);
                            }
                        }), POLL_MS);
    }

    private void renderResult(String name, JSONObject record) {
        resultBox.removeAllViews();
        double lat = record.optDouble("lat", 0);
        double lng = record.optDouble("lng", 0);
        String address = record.optString("address", "");
        String time = parseLocal(record.optString("recorded_at", ""));
        double accuracy = record.optDouble("accuracy_m", -1);
        double distance = record.optDouble("distance_from_home_m", -1);

        StringBuilder sb = new StringBuilder();
        sb.append(name).append(" · ").append(time);
        if (accuracy >= 0) sb.append(" · 精度约 ").append(Math.round(accuracy)).append(" 米");
        if (distance >= 0) sb.append(" · 距家约 ").append(Math.round(distance)).append(" 米");
        resultBox.addView(NativeUi.text(this, sb.toString(), 11,
                NativeUi.color(this, R.color.care_ink), true));
        if (!address.isEmpty()) {
            TextView addr = NativeUi.body(this, address);
            addr.setPadding(0, dp(4), 0, dp(4));
            resultBox.addView(addr);
        }
        resultBox.addView(NativeUi.text(this, String.format(java.util.Locale.CHINA,
                "坐标 %.5f, %.5f", lat, lng), 9, NativeUi.color(this, R.color.care_muted), false));
        MaterialButton nav = NativeUi.primaryButton(this, "导航到这个位置");
        nav.setOnClickListener(v -> navigate(lat, lng, name, address));
        LinearLayout.LayoutParams navLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        navLp.topMargin = dp(8);
        resultBox.addView(nav, navLp);
    }

    private void navigate(double lat, double lng, String name, String address) {
        try {
            String query = lat + "," + lng + "(" + Uri.encode(name + (address.isEmpty() ? "" : " " + address)) + ")";
            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse("geo:" + lat + "," + lng + "?q=" + query));
            intent.setPackage("com.google.android.apps.maps");
            try {
                startActivity(intent);
            } catch (Throwable noMaps) {
                startActivity(new Intent(Intent.ACTION_VIEW,
                        Uri.parse("geo:" + lat + "," + lng + "?q=" + query)));
            }
        } catch (Throwable exc) {
            NativeUi.toast(this, "没有可用的地图应用");
        }
    }

    @Override
    protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
