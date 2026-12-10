package com.lingdong.kangyang.voice;

import android.annotation.SuppressLint;
import android.location.Address;
import android.location.Geocoder;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * 外出记录：按日期查看移动轨迹。
 *
 * 2026-12-06 用户要求：不要只显示“离家多少米”，要能看到离家后的具体地点；
 * 最好用地图轨迹展示（30 分钟采集一次，离开家 100 米才开始采集）。
 */
public class ElderLocationRecordsActivity extends BaseActivity {
    private static final String TAG = "ElderLocationRecords";
    private static final DateTimeFormatter TIME = DateTimeFormatter.ofPattern("HH:mm");
    private static final DateTimeFormatter DAY = DateTimeFormatter.ofPattern("M月d日");

    private LinearLayout chipsRow;
    private LinearLayout listBox;
    private TextView status;
    private WebView mapView;
    private View mapCard;

    private final Map<String, List<JSONObject>> byDate = new LinkedHashMap<>();
    private final Map<String, TextView> addressViews = new LinkedHashMap<>();
    private JSONObject home = new JSONObject();
    private String selectedDate = "";
    private boolean mapReady = false;
    private String memberId = "";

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
        titles.addView(NativeUi.eyebrow(this, "OUTDOOR RECORDS"));
        titles.addView(NativeUi.title(this, "外出记录"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        // 实时位置查询：急事找老人时，请求手机立刻上报一次精确位置。
        MaterialButton live = NativeUi.ghostButton(this, "当前位置查询");
        live.setOnClickListener(v -> startActivity(
                new android.content.Intent(this, LiveLocationActivity.class)));
        header.addView(live);
        root.addView(header);

        status = NativeUi.body(this, "正在读取外出记录…");
        status.setPadding(0, dp(10), 0, dp(6));
        root.addView(status);

        HorizontalScrollView chipsScroll = new HorizontalScrollView(this);
        chipsScroll.setHorizontalScrollBarEnabled(false);
        chipsRow = NativeUi.row(this);
        chipsScroll.addView(chipsRow);
        root.addView(chipsScroll);

        mapCard = buildMapCard();
        root.addView(mapCard, lp(10));

        MaterialCardView listCard = NativeUi.card(this);
        LinearLayout listBody = NativeUi.column(this);
        listBody.setPadding(dp(16), dp(12), dp(16), dp(12));
        listBody.addView(NativeUi.sectionTitle(this, "当天地点"));
        listBox = NativeUi.column(this);
        listBox.setPadding(0, dp(4), 0, 0);
        listBody.addView(listBox);
        listCard.addView(listBody);
        root.addView(listCard, lp(10));

        TextView note = NativeUi.text(this,
                "按设置的间隔采集轨迹，离开家 100 米才开始记录；地图来自高德，无网络时只显示轨迹。",
                9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, dp(10), 0, 0);
        root.addView(note);

        setContentView(NativeUi.scroll(this, root));

        memberId = new SessionStore(this).memberId();
        if (memberId == null || memberId.isEmpty()) {
            status.setText("请先登录并选择家庭成员。");
            return;
        }
        loadHomeThenRecords();
    }

    @SuppressLint("SetJavaScriptEnabled")
    private View buildMapCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(10), dp(10), dp(10), dp(10));
        mapView = new WebView(this);
        mapView.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(220)));
        mapView.setBackgroundColor(0xFFE8ECF2);
        WebSettings settings = mapView.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setAllowFileAccess(true);
        settings.setDomStorageEnabled(false);
        mapView.setWebViewClient(new WebViewClient() {
            @Override public void onPageFinished(WebView view, String url) {
                mapReady = true;
                renderMap();
            }
        });
        mapView.loadUrl("file:///android_asset/elder_location_map.html");
        body.addView(mapView);
        card.addView(body);
        return card;
    }

    private void loadHomeThenRecords() {
        new ApiClient(this).get("/api/v1/locations/members/" + memberId + "/setting",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject setting = unwrap(data);
                        if (setting != null) {
                            home = new JSONObject();
                            try {
                                if (!setting.isNull("home_lat")) {
                                    home.put("lat", setting.optDouble("home_lat"));
                                    home.put("lng", setting.optDouble("home_lng"));
                                }
                            } catch (Exception ignored) {
                            }
                        }
                        loadRecords();
                    }

                    @Override public void onError(String message) {
                        loadRecords();
                    }
                });
    }

    private void loadRecords() {
        new ApiClient(this).get("/api/v1/locations/members/" + memberId
                        + "/records?hours=168&limit=500",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject page = unwrap(data);
                        JSONArray items = page == null ? null : page.optJSONArray("items");
                        buildGroups(items);
                        renderChips();
                        if (byDate.isEmpty()) {
                            status.setText("最近 7 天没有外出记录。离开家 100 米后会开始记录。");
                            listBox.removeAllViews();
                            mapCard.setVisibility(View.GONE);
                            return;
                        }
                        status.setText(UiTranslator.tr(ElderLocationRecordsActivity.this,
                                "最近 7 天共 {n} 条记录；点日期切换轨迹。")
                                .replace("{n}", String.valueOf(totalPoints())));
                        mapCard.setVisibility(View.VISIBLE);
                        selectedDate = byDate.keySet().iterator().next();
                        renderSelected();
                    }

                    @Override public void onError(String message) {
                        status.setText(UiTranslator.tr(ElderLocationRecordsActivity.this,
                                "读取外出记录失败：{e}").replace("{e}", NativeUi.prettyError(message)));
                    }
                });
    }

    private void buildGroups(JSONArray items) {
        byDate.clear();
        if (items == null) return;
        List<JSONObject> rows = new ArrayList<>();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String raw = item.optString("recorded_at", "");
            LocalDateTime local = parseUtc(raw);
            if (local == null) continue;
            try {
                item.put("_local_day", local.toLocalDate().toString());
                item.put("_local_time", local.format(TIME));
            } catch (Exception ignored) {
            }
            rows.add(item);
        }
        rows.sort((a, b) -> a.optString("recorded_at").compareTo(b.optString("recorded_at")));
        for (JSONObject item : rows) {
            String day = item.optString("_local_day");
            byDate.computeIfAbsent(day, k -> new ArrayList<>()).add(item);
        }
        List<String> days = new ArrayList<>(byDate.keySet());
        Collections.sort(days, Collections.reverseOrder());
        Map<String, List<JSONObject>> sorted = new LinkedHashMap<>();
        for (String day : days) sorted.put(day, byDate.get(day));
        byDate.clear();
        byDate.putAll(sorted);
    }

    private void renderChips() {
        chipsRow.removeAllViews();
        for (String day : byDate.keySet()) {
            MaterialButton chip = NativeUi.softButton(this, dayLabel(day));
            boolean selected = day.equals(selectedDate);
            chip.setBackgroundTintList(android.content.res.ColorStateList.valueOf(
                    NativeUi.color(this, selected ? R.color.care_purple : R.color.care_lavender)));
            chip.setTextColor(NativeUi.color(this,
                    selected ? R.color.care_white : R.color.care_purple_deep));
            chip.setOnClickListener(v -> {
                selectedDate = day;
                renderChips();
                renderSelected();
            });
            LinearLayout.LayoutParams chipLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, dp(36));
            chipLp.rightMargin = dp(8);
            chipsRow.addView(chip, chipLp);
        }
    }

    private void renderSelected() {
        List<JSONObject> points = byDate.get(selectedDate);
        if (points == null) return;
        renderList(points);
        renderMap();
    }

    private void renderList(List<JSONObject> points) {
        listBox.removeAllViews();
        addressViews.clear();
        List<JSONObject> pending = new ArrayList<>();
        for (int i = points.size() - 1; i >= 0; i--) {
            JSONObject point = points.get(i);
            LinearLayout row = NativeUi.row(this);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(0, dp(7), 0, dp(7));
            TextView time = NativeUi.text(this, point.optString("_local_time", "--:--"),
                    12, NativeUi.color(this, R.color.care_purple_deep), true);
            row.addView(time, new LinearLayout.LayoutParams(dp(46),
                    ViewGroup.LayoutParams.WRAP_CONTENT));

            LinearLayout texts = NativeUi.column(this);
            String address = point.optString("address", "").trim();
            TextView addressView = NativeUi.text(this,
                    address.isEmpty() ? UiTranslator.tr(this, "定位中…") : address, 11,
                    NativeUi.color(this, R.color.care_ink), false);
            pending.add(point);
            addressViews.put(point.optString("id", ""), addressView);
            texts.addView(addressView);
            double distance = point.optDouble("distance_from_home_m", -1);
            String meta = distance >= 0
                    ? UiTranslator.tr(this, "距家约 {n} 米")
                        .replace("{n}", String.valueOf(Math.round(distance)))
                    : UiTranslator.tr(this, "位置已更新");
            texts.addView(NativeUi.text(this, meta, 9,
                    NativeUi.color(this, R.color.care_sub), false));
            row.addView(texts, new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            listBox.addView(row);
            if (i > 0) listBox.addView(NativeUi.divider(this));
        }
        enrichMissingAddresses(pending);
    }

    /**
     * 记录地址补全：旧记录只有道路名或没有地址，统一用后端 POI 反查覆盖显示。
     * 用户要求“按时间显示当时人所在地址名称”，所以后端能给出「红星美凯龙」这类
     * 地点名时优先用它；后端不可用再回退系统 Geocoder；都没有才保留原值。
     */
    private void enrichMissingAddresses(List<JSONObject> points) {
        if (points == null || points.isEmpty()) return;
        final List<JSONObject> todo = new ArrayList<>(points.size() > 30 ? points.subList(0, 30) : points);
        new Thread(() -> {
            Geocoder geocoder = null;
            try {
                if (Geocoder.isPresent()) geocoder = new Geocoder(this, Locale.getDefault());
            } catch (Throwable ignored) {
            }
            for (JSONObject point : todo) {
                double lat = point.optDouble("lat");
                double lng = point.optDouble("lng");
                String current = point.optString("address", "").trim();
                // 优先后端 POI（红星美凯龙 / 万民汇MO CITY），拿不到再回退系统 Geocoder。
                String name = LocationReverseClient.label(this, lat, lng);
                if (!name.isEmpty()) {
                    android.util.Log.i(TAG, "backend label=" + name);
                }
                if (name.isEmpty() && geocoder != null) {
                    try {
                        java.util.List<Address> list = geocoder.getFromLocation(lat, lng, 5);
                        if (list != null && !list.isEmpty()) {
                            Address best = list.get(0);
                            for (Address candidate : list) {
                                String poi = candidate.getPremises();
                                if (poi == null || poi.trim().isEmpty()) poi = candidate.getFeatureName();
                                if (poi != null && !poi.trim().isEmpty()) {
                                    best = candidate;
                                    break;
                                }
                            }
                            name = ElderLocationService.addressLabel(best);
                            android.util.Log.i(TAG, "fallback line=" + best.getAddressLine(0));
                        }
                    } catch (Throwable ignored) {
                    }
                }
                final String resolved = name.isEmpty() ? current : name;
                final String key = point.optString("id", "");
                if (!resolved.isEmpty()) {
                    try {
                        point.put("address", resolved);
                    } catch (Exception ignored) {
                    }
                }
                runOnUiThread(() -> {
                    TextView view = addressViews.get(key);
                    if (view == null) return;
                    view.setText(resolved.isEmpty()
                            ? UiTranslator.tr(this, "地图定位") : resolved);
                });
            }
        }, "elder-loc-geocode").start();
    }

    private void renderMap() {
        if (!mapReady || mapView == null || selectedDate.isEmpty()) return;
        List<JSONObject> points = byDate.get(selectedDate);
        if (points == null) return;
        try {
            JSONObject payload = new JSONObject();
            JSONArray array = new JSONArray();
            for (JSONObject point : points) {
                JSONObject p = new JSONObject();
                p.put("lat", point.optDouble("lat"));
                p.put("lng", point.optDouble("lng"));
                array.put(p);
            }
            payload.put("points", array);
            if (home.length() > 0) payload.put("home", home);
            mapView.evaluateJavascript(
                    "window.renderTrack && window.renderTrack(" + payload + ")", null);
        } catch (Exception ignored) {
        }
    }

    private int totalPoints() {
        int total = 0;
        for (List<JSONObject> rows : byDate.values()) total += rows.size();
        return total;
    }

    private String dayLabel(String isoDay) {
        try {
            LocalDate date = LocalDate.parse(isoDay);
            LocalDate today = LocalDate.now();
            if (date.equals(today)) return "今天";
            if (date.equals(today.minusDays(1))) return "昨天";
            return date.format(DAY);
        } catch (Exception exc) {
            return isoDay;
        }
    }

    /** 后端 recorded_at 是 UTC 裸时间；展示与分日必须换成本地时区。 */
    private static LocalDateTime parseUtc(String raw) {
        if (raw == null || raw.isEmpty()) return null;
        String value = raw.replace(" ", "T");
        try {
            return LocalDateTime.parse(value).toInstant(ZoneOffset.UTC)
                    .atZone(ZoneId.systemDefault()).toLocalDateTime();
        } catch (Exception ignored) {
        }
        try {
            return OffsetDateTime.parse(value).atZoneSameInstant(ZoneId.systemDefault())
                    .toLocalDateTime();
        } catch (Exception ignored) {
        }
        return null;
    }

    private static JSONObject unwrap(JSONObject data) {
        if (data == null) return null;
        JSONObject inner = data.optJSONObject("Data");
        return inner != null ? inner : data;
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

    @Override
    protected void onDestroy() {
        if (mapView != null) {
            mapView.loadUrl("about:blank");
            mapView.destroy();
            mapView = null;
        }
        super.onDestroy();
    }
}
