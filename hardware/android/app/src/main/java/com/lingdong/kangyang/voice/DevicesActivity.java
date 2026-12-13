package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.content.res.ColorStateList;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.widget.NestedScrollView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.Locale;

/**
 * 设备与数据：设备列表、创建待配对设备、配对码绑定、解绑与 7 天可穿戴汇总。
 * 接口：/api/v1/devices、/devices/pair、/devices/{id}（PATCH）、
 * /api/v1/members/{id}/wearables/summary。
 */
public class DevicesActivity extends BaseActivity {
    private static final String[] PLATFORM_VALUES = {
            "generic", "apple_health", "health_connect", "huawei", "xiaomi", "other"
    };
    private static final String[] PLATFORM_LABELS = {
            "通用设备", "Apple 健康", "Health Connect", "华为", "小米", "其他"
    };

    private ApiClient api;
    private LinearLayout contentHost;
    private NestedScrollView scrollView;
    private TextView headerTitle;

    private String memberId = "";
    private String memberName = "";
    private JSONArray devices = new JSONArray();
    private JSONObject wearable;
    private String platform = "generic";

    private String latestPairingCode = "";
    private String latestPairingExpires = "";
    private String latestPairingDeviceName = "";

    private boolean creating = false;
    private boolean pairing = false;
    private boolean revoking = false;

    private EditText deviceNameInput;
    private EditText pairingInput;
    private MaterialButton createButton;
    private MaterialButton pairButton;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        api = new ApiClient(this);

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(color(R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), 0);
        root.addView(buildHeader());

        contentHost = NativeUi.column(this);
        contentHost.setPadding(0, dp(12), 0, dp(24));
        scrollView = NativeUi.scroll(this, contentHost);
        root.addView(scrollView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
        resolveMember();
    }

    // ------------------------------------------------------------------
    // 外壳
    // ------------------------------------------------------------------

    private LinearLayout buildHeader() {
        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, color(R.color.care_surface), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_ink),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));

        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "DEVICES & DATA"));
        headerTitle = NativeUi.title(this, "设备与数据");
        headerTitle.setPadding(0, dp(3), 0, 0);
        titles.addView(headerTitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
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

    // ------------------------------------------------------------------
    // 成员与数据加载
    // ------------------------------------------------------------------

    private void resolveMember() {
        String extraId = getIntent().getStringExtra("member_id");
        String extraName = getIntent().getStringExtra("member_name");
        if (extraId != null && !extraId.trim().isEmpty()) {
            memberId = extraId.trim();
            memberName = extraName == null ? "" : extraName.trim();
            loadData();
            return;
        }
        renderLoading("正在读取家庭信息…");
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                String id = str(data, "default_member_id");
                String name = "";
                JSONArray items = data.optJSONArray("items");
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject family = items.optJSONObject(i);
                        if (family == null) continue;
                        if (!id.isEmpty() && id.equals(str(family, "default_member_id"))) {
                            name = str(family, "default_member_name");
                        }
                    }
                }
                memberId = id;
                memberName = name;
                if (memberId.isEmpty()) {
                    resolveFromOnboarding();
                    return;
                }
                loadData();
            }

            @Override
            public void onError(String message) {
                renderError(NativeUi.prettyError(message));
            }
        });
    }

    /** 受邀加入家庭的账号可能没有自己名下的家庭，用 onboarding 状态补一次成员信息。 */
    private void resolveFromOnboarding() {
        api.get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                String id = str(data, "member_id");
                if (id.isEmpty()) {
                    renderNoMember();
                    return;
                }
                memberId = id;
                String name = str(data, "family_name");
                if (memberName.isEmpty()) memberName = name;
                loadData();
            }

            @Override
            public void onError(String message) {
                renderNoMember();
            }
        });
    }

    private void loadData() {
        renderLoading("正在读取设备与数据…");
        devices = new JSONArray();
        wearable = null;
        final int[] pending = {2};
        final String[] deviceError = {""};

        // 2026-12-12（REC-014）：不带 status，由服务端返回「已绑定 + 待配对」。
        // 服务端已改为 status 缺省时**排除 revoked**，所以解绑后设备会立即从「我的设备」消失。
        // （注意：不能在这里写死 status=active，否则「待配对」设备会看不到、配对码卡片失效。）
        api.get("/api/v1/devices", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                if (items != null) devices = items;
                partDone(pending, deviceError);
            }

            @Override
            public void onError(String message) {
                if (deviceError[0].isEmpty()) deviceError[0] = message;
                partDone(pending, deviceError);
            }
        });

        if (!memberId.isEmpty()) {
            api.get("/api/v1/members/" + memberId + "/wearables/summary?days=7",
                    new ApiClient.JsonCallback() {
                        @Override
                        public void onSuccess(JSONObject data) {
                            wearable = data;
                            partDone(pending, deviceError);
                        }

                        @Override
                        public void onError(String message) {
                            wearable = null;
                            partDone(pending, deviceError);
                        }
                    });
        } else {
            pending[0]--;
        }
    }

    private void partDone(int[] pending, String[] deviceError) {
        pending[0]--;
        if (pending[0] > 0) return;
        if (!deviceError[0].isEmpty()) {
            renderError(NativeUi.prettyError(deviceError[0]));
            return;
        }
        renderData();
    }

    private void renderLoading(String label) {
        contentHost.removeAllViews();
        LinearLayout box = NativeUi.column(this);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(0, dp(60), 0, 0);
        box.addView(new ProgressBar(this));
        TextView text = NativeUi.body(this, label);
        text.setPadding(0, dp(12), 0, 0);
        box.addView(text);
        contentHost.addView(box);
    }

    private void renderError(String message) {
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(18);
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_watch, R.color.care_purple, R.color.care_lavender));
        TextView title = NativeUi.text(this, "设备读取失败", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, message);
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);
        MaterialButton retry = NativeUi.primaryButton(this, "重新加载");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        retry.setLayoutParams(lp);
        retry.setOnClickListener(v -> {
            if (memberId.isEmpty()) {
                resolveMember();
            } else {
                loadData();
            }
        });
        body.addView(retry);
        card.addView(body);
        contentHost.addView(card);
    }

    private void renderNoMember() {
        contentHost.removeAllViews();
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(20);
        body.addView(NativeUi.iconCircle(this, R.drawable.ic_user, R.color.care_purple, R.color.care_lavender));
        TextView title = NativeUi.text(this, "还没有成员档案", 16, color(R.color.care_ink), true);
        title.setPadding(0, dp(12), 0, 0);
        body.addView(title);
        TextView detail = NativeUi.body(this, "完成资料后会自动建立本人档案，之后即可接入手环等设备。");
        detail.setPadding(0, dp(6), 0, 0);
        body.addView(detail);
        MaterialButton onboarding = NativeUi.primaryButton(this, "去完善资料");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(14);
        onboarding.setLayoutParams(lp);
        onboarding.setOnClickListener(v -> startActivity(new Intent(this, OnboardingActivity.class)));
        body.addView(onboarding);
        MaterialButton retry = NativeUi.ghostButton(this, "重新加载");
        LinearLayout.LayoutParams rlp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        rlp.topMargin = dp(10);
        retry.setLayoutParams(rlp);
        retry.setOnClickListener(v -> resolveMember());
        body.addView(retry);
        card.addView(body);
        contentHost.addView(card);
    }

    // ------------------------------------------------------------------
    // 主界面
    // ------------------------------------------------------------------

    private void renderData() {
        contentHost.removeAllViews();
        contentHost.addView(buildSummaryCard(), cardLp());
        contentHost.addView(buildBleCard(), cardLp());
        contentHost.addView(buildHealthConnectCard(), cardLp());
        // 语音设备配网码入口已移到「我的 → 灵动机器人 → 灵动语音设备」，
        // 这里不再重复展示（避免两处入口文案不一致）。
        if (!latestPairingCode.isEmpty()) contentHost.addView(buildPairingCodeCard(), cardLp());
        contentHost.addView(buildDevicesCard(), cardLp());
        contentHost.addView(buildPairCard(), cardLp());
        contentHost.addView(buildAddDeviceCard(), cardLp());

        MaterialButton reload = NativeUi.ghostButton(this, "刷新设备");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(4);
        reload.setLayoutParams(lp);
        reload.setOnClickListener(v -> loadData());
        contentHost.addView(reload);
    }

    private MaterialCardView buildBleCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "连接标准蓝牙设备", 15, color(R.color.care_ink), true));
        TextView desc = NativeUi.body(this,
                "扫描附近标准 BLE 心率带、血压计、体重秤、血氧仪、体温计或血糖仪，直接连接并同步到当前成员档案。");
        desc.setPadding(0, dp(8), 0, 0);
        body.addView(desc);
        MaterialButton button = NativeUi.primaryButton(this, "扫描附近蓝牙设备");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        button.setLayoutParams(lp);
        button.setOnClickListener(v -> {
            Intent intent = new Intent(this, BleDevicesActivity.class);
            intent.putExtra("member_id", memberId);
            intent.putExtra("member_name", memberName);
            startActivity(intent);
        });
        body.addView(button);
        card.addView(body);
        return card;
    }

    // 语音设备配对码卡片已迁到「我的 → 灵动机器人」，此方法不再使用。
    // 保留方法体仅为兼容旧调用点排查，实际渲染走 RobotBindActivity。
    @SuppressWarnings("unused")
    private MaterialCardView buildVoiceDeviceCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "灵动语音设备", 15, color(R.color.care_ink), true));
        TextView desc = NativeUi.body(this,
                "为小智语音设备生成 6 位配对码，输入到设备后即可绑定到当前家庭。");
        desc.setPadding(0, dp(8), 0, 0);
        body.addView(desc);
        MaterialButton button = NativeUi.primaryButton(this, "生成配对码");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        button.setLayoutParams(lp);
        button.setOnClickListener(v -> {
            Intent intent = new Intent(this, XiaozhiBindActivity.class);
            intent.putExtra("member_id", memberId);
            intent.putExtra("member_name", memberName);
            startActivity(intent);
        });
        body.addView(button);
        card.addView(body);
        return card;
    }

    private MaterialCardView buildHealthConnectCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "自动发现手机健康数据", 15, color(R.color.care_ink), true));
        TextView desc = NativeUi.body(this,
                "不用导出文件：授权 Health Connect 后，自动读取步数、睡眠、心率、血氧、血压、体重等，按日期存入当前成员档案。");
        desc.setPadding(0, dp(8), 0, 0);
        body.addView(desc);
        MaterialButton button = NativeUi.primaryButton(this, "自动检测并添加");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        button.setLayoutParams(lp);
        button.setOnClickListener(v -> startActivity(new Intent(this, HealthConnectActivity.class)));
        body.addView(button);
        card.addView(body);
        return card;
    }

    private MaterialCardView buildSummaryCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.iconCircle(this, R.drawable.ic_heart, R.color.care_orange, R.color.care_peach));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, "近 7 天数据", 14, color(R.color.care_ink), true));
        TextView sub = NativeUi.body(this, (memberName.isEmpty() ? "当前成员" : memberName)
                + " · 来自已绑定/同步设备");
        sub.setPadding(0, dp(3), 0, 0);
        texts.addView(sub);
        head.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(head);

        body.addView(NativeUi.divider(this));

        int metricCount = wearable == null ? 0 : wearable.optInt("metric_count", 0);
        boolean band = WearableProfiles.isBandDevice(this);
        if (wearable == null || metricCount == 0) {
            TextView empty = NativeUi.body(this, wearable == null
                    ? "暂时无法读取汇总数据，设备同步后会自动出现。"
                    : "近 7 天还没有同步数据。连接设备并完成一次同步后，这里会显示步数、睡眠与指标。");
            body.addView(empty);
            card.addView(body);
            return card;
        }

        RingDeviceStore ringStore = new RingDeviceStore(this);
        boolean dayToday = java.time.LocalDate.now().toString().equals(ringStore.dayTotalDate());
        double deviceSteps = band && dayToday && ringStore.dayStepsTotal() >= 0
                ? ringStore.dayStepsTotal() : -1;
        double deviceKcal = band && dayToday ? ringStore.dayKcalTotal() : -1;
        double deviceDistance = band && dayToday ? ringStore.dayDistanceTotal() : -1;
        double stepsTotal = band && deviceSteps >= 0 ? deviceSteps : wearable.optDouble("steps_total", 0);
        double stepsDaily = band ? -1 : wearable.optDouble("steps_daily_avg", Double.NaN);
        double sleepHours = band ? Double.NaN : wearable.optDouble("sleep_avg_hours", Double.NaN);
        JSONObject bloodPressure = band ? null : wearable.optJSONObject("blood_pressure_latest");

        LinearLayout rowOne = NativeUi.row(this);
        rowOne.addView(metricColumn(formatInt(stepsTotal), band ? "今日步数" : "步数合计"),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        if (band) {
            rowOne.addView(metricColumn(deviceKcal >= 0
                            ? String.format(Locale.CHINA, "%.0f kcal", deviceKcal) : "—", "今日热量"),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        } else {
            rowOne.addView(metricColumn(Double.isNaN(stepsDaily) ? "—" : formatInt(stepsDaily), "日均步数"),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        }
        body.addView(rowOne);

        LinearLayout rowTwo = NativeUi.row(this);
        rowTwo.setPadding(0, dp(12), 0, 0);
        if (band) {
            rowTwo.addView(metricColumn(deviceDistance >= 0
                            ? String.format(Locale.CHINA, "%.2f km", deviceDistance) : "—", "今日距离"),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            rowTwo.addView(metricColumn("—", "最新血压"),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        } else {
            rowTwo.addView(metricColumn(Double.isNaN(sleepHours) ? "—" : String.format(Locale.CHINA, "%.1f h", sleepHours), "睡眠均值"),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            rowTwo.addView(metricColumn(bloodPressureText(bloodPressure), "最新血压"),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        }
        body.addView(rowTwo);

        TextView note = NativeUi.text(this, "共 " + metricCount + " 条记录",
                10, color(R.color.care_muted), false);
        note.setPadding(0, dp(10), 0, 0);
        body.addView(note);

        card.addView(body);
        return card;
    }

    private String bloodPressureText(JSONObject bloodPressure) {
        if (bloodPressure == null) return "—";
        String text = str(bloodPressure, "value_text");
        if (!text.isEmpty()) return BpDisplay.calibrated(this, text);
        double value = bloodPressure.optDouble("value", Double.NaN);
        if (Double.isNaN(value)) return "—";
        String unit = str(bloodPressure, "unit");
        return String.format(Locale.CHINA, "%.0f%s", value, unit.isEmpty() ? "" : " " + unit);
    }

    private LinearLayout metricColumn(String value, String label) {
        LinearLayout column = NativeUi.column(this);
        column.setGravity(Gravity.CENTER_HORIZONTAL);
        column.addView(NativeUi.text(this, value, 18, color(R.color.care_purple_deep), true));
        TextView caption = NativeUi.text(this, label, 9, color(R.color.care_sub), false);
        caption.setPadding(0, dp(2), 0, 0);
        column.addView(caption);
        return column;
    }

    private MaterialCardView buildPairingCodeCard() {
        MaterialCardView card = NativeUi.card(this);
        card.setStrokeColor(color(R.color.care_orange));
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.iconCircle(this, R.drawable.ic_watch, R.color.care_orange, R.color.care_peach));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, 0, 0);
        texts.addView(NativeUi.text(this, "设备配对码", 14, color(R.color.care_ink), true));
        TextView sub = NativeUi.body(this, (latestPairingDeviceName.isEmpty() ? "新设备" : latestPairingDeviceName)
                + " · 请在下方输入配对码完成绑定");
        sub.setPadding(0, dp(3), 0, 0);
        texts.addView(sub);
        head.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(head);

        TextView code = NativeUi.text(this, latestPairingCode, 30, color(R.color.care_purple_deep), true);
        code.setLetterSpacing(0.28f);
        code.setPadding(0, dp(14), 0, dp(4));
        body.addView(code);

        String expires = formatDateTime(latestPairingExpires);
        TextView note = NativeUi.body(this, "配对码仅用于本次绑定，"
                + (expires.isEmpty() ? "10 分钟内有效。" : "有效期至 " + expires + "。"));
        body.addView(note);

        card.addView(body);
        return card;
    }

    private MaterialCardView buildDevicesCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.text(this, "我的设备", 15, color(R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(chip(devices.length() + " 台", R.color.care_purple_deep, R.color.care_lavender));
        body.addView(head);

        if (devices.length() == 0) {
            TextView empty = NativeUi.body(this, "还没有设备记录。可在下方创建一台待配对设备，或用设备上的配对码完成绑定。");
            empty.setPadding(0, dp(10), 0, 0);
            body.addView(empty);
            card.addView(body);
            return card;
        }

        for (int i = 0; i < devices.length(); i++) {
            JSONObject device = devices.optJSONObject(i);
            if (device == null) continue;
            body.addView(NativeUi.divider(this));
            body.addView(buildDeviceRow(device));
        }
        card.addView(body);
        return card;
    }

    private LinearLayout buildDeviceRow(JSONObject device) {
        final String deviceId = str(device, "id");
        String status = str(device, "status");
        String name = str(device, "name");
        LinearLayout box = NativeUi.column(this);

        LinearLayout head = NativeUi.row(this);
        head.addView(NativeUi.iconCircle(this, R.drawable.ic_watch,
                "active".equals(status) ? R.color.care_green : R.color.care_purple,
                "active".equals(status) ? R.color.care_mint : R.color.care_lavender));
        LinearLayout texts = NativeUi.column(this);
        texts.setPadding(dp(12), 0, dp(6), 0);
        LinearLayout nameRow = NativeUi.row(this);
        nameRow.addView(NativeUi.text(this, name.isEmpty() ? "未命名设备" : name,
                13, color(R.color.care_ink), true));
        texts.addView(nameRow);

        String lastSync = formatDateTime(str(device, "last_sync_at"));
        String meta = platformLabel(str(device, "platform"))
                + (lastSync.isEmpty() ? " · 尚未同步" : " · 最近同步 " + lastSync);
        TextView metaView = NativeUi.text(this, meta, 10, color(R.color.care_sub), false);
        metaView.setPadding(0, dp(3), 0, 0);
        texts.addView(metaView);

        String model = str(device, "device_model");
        if (!model.isEmpty()) {
            TextView modelView = NativeUi.text(this, "型号 " + model, 10, color(R.color.care_muted), false);
            modelView.setPadding(0, dp(2), 0, 0);
            texts.addView(modelView);
        }
        head.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        head.addView(deviceStatusChip(status));
        box.addView(head);

        if ("pending".equals(status) && !latestPairingCode.isEmpty()) {
            TextView codeLine = NativeUi.text(this, "配对码 · " + latestPairingCode,
                    12, color(R.color.care_purple_deep), true);
            codeLine.setPadding(dp(52), dp(6), 0, 0);
            box.addView(codeLine);
        }

        if (!"revoked".equals(status) && !deviceId.isEmpty()) {
            LinearLayout actions = NativeUi.row(this);
            actions.setGravity(Gravity.END);
            MaterialButton unbind = NativeUi.ghostButton(this, "解绑设备");
            unbind.setTextSize(10);
            unbind.setCornerRadius(dp(18));
            unbind.setPadding(dp(14), 0, dp(14), 0);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(8);
            unbind.setLayoutParams(lp);
            unbind.setEnabled(!revoking);
            unbind.setOnClickListener(v -> confirmUnbind(deviceId, name));
            actions.addView(unbind);

            // 2026-12-12 新功能 2：解绑并清除设备端数据（恢复出厂，不是 APP 记录）
            MaterialButton clear = NativeUi.ghostButton(this, "解绑并清除历史数据");
            clear.setTextSize(10);
            clear.setCornerRadius(dp(18));
            clear.setPadding(dp(14), 0, dp(14), 0);
            LinearLayout.LayoutParams lp2 = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp2.topMargin = dp(8);
            lp2.leftMargin = dp(8);
            clear.setLayoutParams(lp2);
            clear.setEnabled(!revoking);
            clear.setOnClickListener(v -> confirmUnbindAndClear(deviceId, name));
            actions.addView(clear);

            box.addView(actions);
        }
        return box;
    }

    private TextView deviceStatusChip(String status) {
        if ("active".equals(status)) return chip("已绑定", R.color.care_green, R.color.care_mint);
        if ("revoked".equals(status)) return chip("已解绑", R.color.care_sub, R.color.care_soft);
        return chip("待配对", R.color.care_warning, R.color.care_peach);
    }

    private MaterialCardView buildPairCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "输入配对码完成绑定", 15, color(R.color.care_ink), true));
        TextView hint = NativeUi.body(this, "在设备端生成 6 位配对码后，填在这里即可与当前成员绑定。");
        hint.setPadding(0, dp(4), 0, 0);
        body.addView(hint);

        pairingInput = NativeUi.input(this, "配对码（例如 123456）", false);
        pairingInput.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
        body.addView(pairingInput);

        pairButton = NativeUi.primaryButton(this, pairing ? "正在配对…" : "完成配对");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(10);
        pairButton.setLayoutParams(lp);
        pairButton.setEnabled(!pairing);
        pairButton.setOnClickListener(v -> pairDevice());
        body.addView(pairButton);

        card.addView(body);
        return card;
    }

    private MaterialCardView buildAddDeviceCard() {
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = cardBody(16);
        body.addView(NativeUi.text(this, "添加新设备", 15, color(R.color.care_ink), true));
        TextView hint = NativeUi.body(this, "创建后会生成配对码；配对成功后设备状态变为「已绑定」，并不代表当前蓝牙在线。");
        hint.setPadding(0, dp(4), 0, 0);
        body.addView(hint);

        deviceNameInput = NativeUi.input(this, "设备名称（如 小米手环 8）", false);
        body.addView(deviceNameInput);

        body.addView(NativeUi.sectionTitle(this, "设备平台"));
        addPlatformChips(body);

        createButton = NativeUi.primaryButton(this, creating ? "正在创建…" : "创建待配对设备");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(12);
        createButton.setLayoutParams(lp);
        createButton.setEnabled(!creating);
        createButton.setOnClickListener(v -> createDevice());
        body.addView(createButton);

        card.addView(body);
        return card;
    }

    private void addPlatformChips(LinearLayout parent) {
        MaterialButton[] buttons = new MaterialButton[PLATFORM_LABELS.length];
        for (int i = 0; i < PLATFORM_LABELS.length; i++) {
            final int index = i;
            buttons[i] = NativeUi.ghostButton(this, PLATFORM_LABELS[i]);
            buttons[i].setTextSize(10);
            buttons[i].setCornerRadius(dp(18));
            styleChip(buttons[i], PLATFORM_VALUES[i].equals(platform));
            buttons[i].setOnClickListener(v -> {
                platform = PLATFORM_VALUES[index];
                for (int j = 0; j < buttons.length; j++) {
                    styleChip(buttons[j], PLATFORM_VALUES[j].equals(platform));
                }
            });
        }
        for (int rowStart = 0; rowStart < buttons.length; rowStart += 3) {
            LinearLayout row = NativeUi.row(this);
            row.setPadding(0, dp(8), 0, 0);
            for (int i = rowStart; i < Math.min(rowStart + 3, buttons.length); i++) {
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
                if (i > rowStart) lp.leftMargin = dp(6);
                row.addView(buttons[i], lp);
            }
            parent.addView(row);
        }
    }

    // ------------------------------------------------------------------
    // 写操作
    // ------------------------------------------------------------------

    private void createDevice() {
        if (creating) return;
        String name = text(deviceNameInput);
        if (name.isEmpty()) {
            NativeUi.toast(this, "请填写设备名称");
            deviceNameInput.requestFocus();
            return;
        }
        JSONObject body = new JSONObject();
        put(body, "member_id", memberId);
        put(body, "name", name);
        put(body, "platform", platform);

        creating = true;
        if (createButton != null) {
            createButton.setEnabled(false);
            createButton.setText(R.string.ujx_f5fd2680d8c4);
        }
        api.post("/api/v1/devices", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                creating = false;
                latestPairingCode = str(data, "pairing_code");
                latestPairingExpires = str(data, "pairing_expires_at");
                JSONObject device = data.optJSONObject("device");
                latestPairingDeviceName = device == null ? "" : str(device, "name");
                NativeUi.toast(DevicesActivity.this, latestPairingCode.isEmpty()
                        ? "设备已创建" : "设备已创建，配对码 " + latestPairingCode);
                loadData();
            }

            @Override
            public void onError(String message) {
                creating = false;
                NativeUi.toast(DevicesActivity.this, NativeUi.prettyError(message));
                loadData();
            }
        });
    }

    private void pairDevice() {
        if (pairing) return;
        String code = text(pairingInput).toUpperCase(Locale.US);
        if (code.isEmpty()) {
            NativeUi.toast(this, "请输入配对码");
            pairingInput.requestFocus();
            return;
        }
        JSONObject body = new JSONObject();
        put(body, "pairing_code", code);

        pairing = true;
        if (pairButton != null) {
            pairButton.setEnabled(false);
            pairButton.setText(R.string.ujx_4a3bd776c4e7);
        }
        api.post("/api/v1/devices/pair", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                pairing = false;
                latestPairingCode = "";
                latestPairingExpires = "";
                latestPairingDeviceName = "";
                NativeUi.toast(DevicesActivity.this, "配对成功，设备已激活");
                loadData();
            }

            @Override
            public void onError(String message) {
                pairing = false;
                NativeUi.toast(DevicesActivity.this, NativeUi.prettyError(message));
                loadData();
            }
        });
    }

    private void confirmUnbind(String deviceId, String deviceName) {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ujx_921226d71f62)
                .setMessage("解绑后这台设备将不再向「" + (memberName.isEmpty() ? "该成员" : memberName)
                        + "」同步数据，App 里的历史记录会保留；可稍后重新配对。")
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton(R.string.ujx_80d59b5959b1, (dialog, which) -> revoke(deviceId))
                .show();
    }

    /**
     * 2026-12-12 新功能 2：解绑并清除设备端历史数据（恢复出厂）。
     *
     * 语义（必须与后端一致）：清的是**设备里的数据**，不是 App 记录；设备随后会自动关机/断连。
     * 这是不可恢复操作，所以二次确认里把“会关机、无法撤销”写清楚。
     */
    private void confirmUnbindAndClear(final String deviceId, final String deviceName) {
        new AlertDialog.Builder(this)
                .setTitle("解绑并清除设备数据？")
                .setMessage("将清空「" + (deviceName.isEmpty() ? "这台设备" : deviceName) + "」里保存的健康历史（恢复出厂），"
                        + "设备会自动关机并断开，属正常现象。\n\n"
                        + "注意：清除的是设备里的数据，不是 App 记录；此操作不可撤销。")
                .setNegativeButton(R.string.ujx_4d0b4688c787, null)
                .setPositiveButton("确认清除", (dialog, which) -> startUnbind(deviceId, true))
                .show();
    }

    /** 解绑（第 1 步）：向服务端申请，拿到 clear_token（要求清除时）与能力判定。 */
    private void revoke(final String deviceId) {
        startUnbind(deviceId, false);
    }

    private void startUnbind(final String deviceId, final boolean clearDeviceData) {
        if (revoking) return;
        revoking = true;
        JSONObject body = new JSONObject();
        put(body, "device_id", deviceId);
        put(body, "clear_device_data", clearDeviceData);
        put(body, "ios", false);
        api.post("/api/v1/devices/unbind/prepare", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                if (!data.optBoolean("ok", false)) {
                    revoking = false;
                    NativeUi.toast(DevicesActivity.this,
                            data.optString("message", "解绑失败，请稍后再试"));
                    return;
                }
                if (!clearDeviceData) {
                    finishUnbind(deviceId, "", "not_attempted", "用户只解绑");
                    return;
                }
                boolean supported = data.optBoolean("clear_supported", false);
                String token = data.optString("clear_token", "");
                JSONObject device = data.optJSONObject("device");
                String platform = device == null ? "unknown" : device.optString("platform", "unknown");
                if (!supported || token.isEmpty()) {
                    // 该型号/该端不支持从 App 清除：只解绑，并如实告知原因
                    finishUnbind(deviceId, "", "unsupported",
                            data.optString("message", "该型号不支持从 App 清除"));
                    NativeUi.toast(DevicesActivity.this,
                            "这个型号无法从 App 清除设备数据，已为你解绑；可在设备菜单里恢复出厂");
                    return;
                }
                // 真正下发“清设备数据”指令，用 SDK 回执决定 clear_result
                RingFactoryReset.run(DevicesActivity.this, platform, new RingFactoryReset.Callback() {
                    @Override
                    public void onResult(String result, String detail) {
                        finishUnbind(deviceId, token, result, detail);
                    }
                });
            }

            @Override
            public void onError(String message) {
                revoking = false;
                NativeUi.toast(DevicesActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    /** 解绑（第 2 步）：落审计并置设备为已解绑；成功后清本地绑定。 */
    private void finishUnbind(final String deviceId, final String token,
                              final String clearResult, final String detail) {
        JSONObject body = new JSONObject();
        put(body, "device_id", deviceId);
        put(body, "clear_token", token);
        put(body, "clear_result", clearResult);
        put(body, "clear_detail", detail == null ? "" : detail);
        api.post("/api/v1/devices/unbind/confirm", body, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                revoking = false;
                try {
                    new RingDeviceStore(DevicesActivity.this).clearBinding();
                } catch (Exception ignored) {
                    // 本地缓存清理失败不影响服务端解绑结果
                }
                // 2026-12-13（REC-014）：同时把这台设备从本地设备列表移除。
                // clear() 会连其他已绑定设备一起清掉（过度删除），改为按 MAC 精确移除。
                try {
                    String boundMac = "";
                    JSONObject removed = null;
                    for (int i = 0; i < devices.length(); i++) {
                        JSONObject d = devices.optJSONObject(i);
                        if (d != null && deviceId.equals(d.optString("id", ""))) {
                            removed = d;
                            break;
                        }
                    }
                    if (removed != null) boundMac = removed.optString("external_id", "");
                    if (!boundMac.isEmpty()) {
                        WearableDeviceList.remove(DevicesActivity.this, boundMac);
                    }
                } catch (Throwable ignored) {
                }
                try {
                    RingConnectionState.clear(DevicesActivity.this);
                } catch (Throwable ignored) {
                }
                String msg = "cleared".equals(clearResult) ? "已解绑，设备数据已清除并关机"
                        : "no_response".equals(clearResult) ? "已解绑；设备数据清除指令已下发（系统无法确认结果）"
                        : "write_failed".equals(clearResult) ? "已解绑；设备数据未能清除，请重试或在设备菜单恢复出厂"
                        : "已解绑";
                NativeUi.toast(DevicesActivity.this, msg);
                loadData();
            }

            @Override
            public void onError(String message) {
                revoking = false;
                NativeUi.toast(DevicesActivity.this, NativeUi.prettyError(message));
            }
        });
    }

    // ------------------------------------------------------------------
    // 标签与小工具
    // ------------------------------------------------------------------

    private static String platformLabel(String value) {
        for (int i = 0; i < PLATFORM_VALUES.length; i++) {
            if (PLATFORM_VALUES[i].equals(value)) return PLATFORM_LABELS[i];
        }
        return value == null || value.isEmpty() ? "通用设备" : value;
    }

    private TextView chip(String label, int fg, int bg) {
        TextView view = NativeUi.text(this, label, 9, color(fg), true);
        view.setBackground(NativeUi.rounded(this, color(bg), 10));
        view.setPadding(dp(8), dp(3), dp(8), dp(3));
        return view;
    }

    private void styleChip(MaterialButton button, boolean selected) {
        if (button == null) return;
        button.setBackgroundTintList(ColorStateList.valueOf(
                color(selected ? R.color.care_purple : R.color.care_lavender)));
        button.setTextColor(color(selected ? R.color.care_white : R.color.care_purple_deep));
    }

    private static String formatInt(double value) {
        if (Double.isNaN(value) || Double.isInfinite(value)) return "—";
        return String.format(Locale.CHINA, "%.0f", value);
    }

    private static String formatDateTime(String iso) {
        if (iso == null) return "";
        String value = iso.trim().replace('T', ' ');
        if (value.length() >= 16) return value.substring(0, 16);
        return value;
    }

    private int dp(float value) {
        return NativeUi.dp(this, value);
    }

    private int color(int id) {
        return NativeUi.color(this, id);
    }

    private String text(EditText input) {
        if (input == null || input.getText() == null) return "";
        return input.getText().toString().trim();
    }

    private static String str(JSONObject data, String key) {
        if (data == null || data.isNull(key)) return "";
        String value = data.optString(key, "");
        return "null".equals(value) ? "" : value.trim();
    }

    private static void put(JSONObject target, String key, Object value) {
        if (value == null) return;
        try {
            target.put(key, value);
        } catch (Exception ignored) {
        }
    }
}
