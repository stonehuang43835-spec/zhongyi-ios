package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.pm.PackageManager;
import android.location.Address;
import android.location.Geocoder;
import android.location.Location;
import android.location.LocationManager;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.Spinner;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;

import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/** 老人外出定位设置：家庭创建者可为老人设置；老人本人也可设置。 */
public class ElderLocationActivity extends BaseActivity {
    private static final int REQ_LOCATION = 7801;
    private ApiClient api;
    private SessionStore store;
    private final List<JSONObject> members = new ArrayList<>();
    private final List<String> labels = new ArrayList<>();
    private Spinner memberSpinner;
    private Switch enableSwitch;
    private EditText addressInput;
    private EditText radiusInput;
    private EditText minAgeInput;
    private EditText intervalInput;
    private TextView status;
    private double homeLat = 0;
    private double homeLng = 0;
    private String currentMemberId = "";
    private String currentMemberName = "";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        api = new ApiClient(this);
        store = new SessionStore(this);
        currentMemberId = store.memberId();
        LinearLayout root = NativeUi.column(this);
        root.setPadding(dp(18), dp(14), dp(18), dp(28));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "ELDER LOCATION"));
        titles.addView(NativeUi.title(this, "外出设置"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        // 外出设置页也提供实时查询：急事时不必再去记录页找入口。
        com.google.android.material.button.MaterialButton live =
                NativeUi.ghostButton(this, "实时查询");
        live.setOnClickListener(v -> startActivity(
                new android.content.Intent(this, LiveLocationActivity.class)));
        header.addView(live);
        root.addView(header);

        root.addView(NativeUi.body(this,
                "仅达到设置年龄门槛的成员可用。开启后按设置的间隔记录位置：离开家 100 米开始采集轨迹，离开提醒半径时通知家庭其他成员。位置仅用于家庭看护。"));
        root.addView(NativeUi.text(this, "选择老人", 12,
                NativeUi.color(this, R.color.care_ink), true), lp(12));
        memberSpinner = new Spinner(this);
        root.addView(memberSpinner, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        status = NativeUi.text(this, "正在读取家庭成员…", 10,
                NativeUi.color(this, R.color.care_sub), false);
        root.addView(status);

        MaterialCardView settingCard = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        LinearLayout toggleRow = NativeUi.row(this);
        toggleRow.setGravity(Gravity.CENTER_VERTICAL);
        toggleRow.addView(NativeUi.text(this, "记录并提醒家人", 13,
                NativeUi.color(this, R.color.care_ink), true),
                new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        enableSwitch = new Switch(this);
        enableSwitch.setText("关闭");
        enableSwitch.setOnCheckedChangeListener((buttonView, checked) ->
                enableSwitch.setText(checked ? "已开启" : "关闭"));
        toggleRow.addView(enableSwitch);
        body.addView(toggleRow);

        body.addView(NativeUi.text(this, "家庭位置（开启前必须设置）", 11,
                NativeUi.color(this, R.color.care_sub), false), lp(12));
        addressInput = NativeUi.input(this, "家庭地址/小区名称", false);
        body.addView(addressInput);
        MaterialButton locate = NativeUi.ghostButton(this, "使用当前位置作为家庭位置");
        locate.setOnClickListener(v -> useCurrentLocation());
        body.addView(locate, lp(8));
        TextView hint = NativeUi.text(this, "离开家 100 米开始记录轨迹；离开提醒半径时通知家人。按设置的采集间隔最多一条。", 9,
                NativeUi.color(this, R.color.care_muted), false);
        hint.setPadding(0, dp(6), 0, dp(6));
        body.addView(hint);
        body.addView(NativeUi.text(this, "提醒半径（米）", 11,
                NativeUi.color(this, R.color.care_sub), false));
        radiusInput = NativeUi.input(this, "300", false);
        radiusInput.setText("300");
        body.addView(radiusInput);
        body.addView(NativeUi.text(this, "年龄门槛（岁）", 11,
                NativeUi.color(this, R.color.care_sub), false));
        minAgeInput = NativeUi.input(this, "65", false);
        minAgeInput.setText("65");
        body.addView(minAgeInput);
        body.addView(NativeUi.text(this, "采集间隔（分钟，10–120）", 11,
                NativeUi.color(this, R.color.care_sub), false));
        intervalInput = NativeUi.input(this, "30", false);
        intervalInput.setText("30");
        body.addView(intervalInput);
        settingCard.addView(body);
        root.addView(settingCard, lp(12));

        MaterialButton save = NativeUi.primaryButton(this, "保存设置");
        save.setOnClickListener(v -> save());
        root.addView(save, lp(16));
        // S1 多区域围栏：家/子女家/医院/危险区分别提醒。
        MaterialButton fences = NativeUi.ghostButton(this, "多区域围栏（家 / 子女家 / 医院）");
        fences.setOnClickListener(v -> startActivity(
                new android.content.Intent(this, GeofenceActivity.class)));
        root.addView(fences, lp(10));
        TextView note = NativeUi.text(this,
                "关闭后停止本机记录，不再提醒家人；已保存的历史移动记录仍保留，可联系管理员删除。",
                9, NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, dp(10), 0, 0);
        root.addView(note);
        setContentView(NativeUi.scroll(this, root));
        loadMembers();
    }

    private void loadMembers() {
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONArray items = data == null ? null : data.optJSONArray("items");
                if (items == null || items.length() == 0) {
                    status.setText("还没有家庭，请先创建家庭");
                    return;
                }
                JSONObject family = items.optJSONObject(0);
                String familyId = family == null ? "" : family.optString("id", "");
                if (familyId.isEmpty()) {
                    status.setText("家庭信息为空");
                    return;
                }
                loadFamilyMembers(familyId);
            }
            @Override public void onError(String message) {
                status.setText("读取家庭失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void loadFamilyMembers(String familyId) {
        api.get("/api/v1/records/families/" + familyId + "/members", new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                members.clear();
                labels.clear();
                JSONArray items = data == null ? null : data.optJSONArray("items");
                int selectedIndex = 0;
                if (items != null) {
                    for (int i = 0; i < items.length(); i++) {
                        JSONObject member = items.optJSONObject(i);
                        if (member == null) continue;
                        if (!"active".equalsIgnoreCase(member.optString("status", "active"))) continue;
                        members.add(member);
                        int age = ageOf(member.optString("birth_date", ""));
                        int minAge = configuredMinAge();
                        String label = member.optString("name", "成员")
                                + (age > 0 ? " · " + age + " 岁" : " · 年龄未填")
                                + (age >= minAge ? " · 可开启" : "");
                        labels.add(label);
                        if (currentMemberId.equals(member.optString("id", ""))) {
                            selectedIndex = members.size() - 1;
                        }
                    }
                }
                if (members.isEmpty()) {
                    status.setText("家庭里还没有成员");
                    return;
                }
                ArrayAdapter<String> adapter = new ArrayAdapter<>(ElderLocationActivity.this,
                        android.R.layout.simple_spinner_item, labels);
                adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
                memberSpinner.setAdapter(adapter);
                memberSpinner.setSelection(selectedIndex, false);
                memberSpinner.setOnItemSelectedListener(new android.widget.AdapterView.OnItemSelectedListener() {
                    @Override public void onItemSelected(android.widget.AdapterView<?> parent, View view, int position, long id) {
                        loadSetting(position);
                    }
                    @Override public void onNothingSelected(android.widget.AdapterView<?> parent) {
                    }
                });
                loadSetting(selectedIndex);
            }
            @Override public void onError(String message) {
                status.setText("读取成员失败：" + NativeUi.prettyError(message));
            }
        });
    }

    private void loadSetting(int index) {
        if (index < 0 || index >= members.size()) return;
        JSONObject member = members.get(index);
        String memberId = member.optString("id", "");
        String name = member.optString("name", "老人");
        currentMemberId = memberId;
        currentMemberName = name;
        int age = ageOf(member.optString("birth_date", ""));
        api.get("/api/v1/locations/members/" + memberId + "/setting",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        boolean enabled = data != null && data.optBoolean("enabled", false);
                        int minAge = data == null ? 65 : data.optInt("min_age", 65);
                        boolean eligible = data != null && data.optBoolean("eligible", age >= minAge);
                        enableSwitch.setChecked(enabled);
                        enableSwitch.setText(enabled ? "已开启" : "关闭");
                        homeLat = data == null ? 0 : data.optDouble("home_lat", 0);
                        homeLng = data == null ? 0 : data.optDouble("home_lng", 0);
                        // 2026-12-13（REC-036）：org.json 的 JSON null 会被读成字符串 "null"，
                        // 直接显示就是字面量 null。这里统一清洗。
                        try {
                            String addr = data == null ? "" : data.optString("home_address", "");
                            if (addr == null || "null".equalsIgnoreCase(addr.trim())) addr = "";
                            if (addressInput != null && addressInput.getText().toString().trim().isEmpty()
                                    && !addr.isEmpty()) {
                                addressInput.setText(addr);
                            }
                        } catch (Throwable ignored) {
                        }
                        addressInput.setText(data == null ? "" : data.optString("home_address", ""));
                        radiusInput.setText(String.valueOf(data == null ? 300 : data.optInt("radius_m", 300)));
                        minAgeInput.setText(String.valueOf(data == null ? 65 : data.optInt("min_age", 65)));
                        intervalInput.setText(String.valueOf(data == null ? 30 : data.optInt("interval_minutes", 30)));
                        boolean canEdit = data == null || data.optBoolean("can_edit", true);
                        enableSwitch.setEnabled(eligible && canEdit);
                        status.setText(eligible
                                ? (canEdit ? "可为 " + name + " 设置；离开家 100 米开始记录轨迹，离开提醒半径时提醒全家"
                                : name + " 已达到年龄门槛，但只有创建者或本人可修改")
                                : name + " 未达到年龄门槛（" + minAge + " 岁）或年龄未填；请先在档案填写出生日期");
                    }
                    @Override public void onError(String message) {
                        status.setText("读取设置失败：" + NativeUi.prettyError(message));
                    }
                });
    }

    private void useCurrentLocation() {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this,
                    new String[]{Manifest.permission.ACCESS_FINE_LOCATION}, REQ_LOCATION);
            return;
        }
        LocationManager manager = (LocationManager) getSystemService(LOCATION_SERVICE);
        Location best = null;
        if (manager != null) {
            for (String provider : new String[]{LocationManager.GPS_PROVIDER,
                    LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER}) {
                try {
                    Location location = manager.getLastKnownLocation(provider);
                    if (location != null && (best == null || location.getTime() > best.getTime())) best = location;
                } catch (Throwable ignored) {
                }
            }
        }
        if (best == null) {
            // 2026-12-13（REC-036）：缓存位置经常为空（室内/刚开定位/刚重启），
            // 只读 getLastKnownLocation 会让按钮"点了没反应"。
            // 改为主动请求一次定位，10 秒未拿到再明确提示。
            Toast.makeText(this, "正在获取当前位置，请稍候…", Toast.LENGTH_SHORT).show();
            requestSingleLocation();
            return;
        }
        homeLat = best.getLatitude();
        homeLng = best.getLongitude();
        if (addressInput.getText().toString().trim().isEmpty()) {
            try {
                Geocoder geocoder = new Geocoder(this, Locale.getDefault());
                List<Address> addresses = geocoder.getFromLocation(homeLat, homeLng, 1);
                if (addresses != null && !addresses.isEmpty()) {
                    addressInput.setText(addresses.get(0).getAddressLine(0));
                }
            } catch (Throwable ignored) {
            }
        }
        Toast.makeText(this, "已使用当前位置作为家庭位置", Toast.LENGTH_SHORT).show();
    }

    private void save() {
        if (currentMemberId.isEmpty()) {
            Toast.makeText(this, "请选择老人", Toast.LENGTH_SHORT).show();
            return;
        }
        boolean enabled = enableSwitch.isChecked();
        if (enabled && (Math.abs(homeLat) < 0.0001 && Math.abs(homeLng) < 0.0001)) {
            Toast.makeText(this, "请先设置家庭位置", Toast.LENGTH_LONG).show();
            return;
        }
        int radius;
        try {
            radius = Integer.parseInt(radiusInput.getText().toString().trim());
        } catch (Exception e) {
            radius = 300;
        }
        int minAge;
        try {
            minAge = Integer.parseInt(minAgeInput.getText().toString().trim());
        } catch (Exception e) {
            minAge = 65;
        }
        int interval;
        try {
            interval = Integer.parseInt(intervalInput.getText().toString().trim());
        } catch (Exception e) {
            interval = 30;
        }
        JSONObject body = new JSONObject();
        try {
            body.put("enabled", enabled);
            body.put("notify_family", true);
            body.put("home_lat", homeLat);
            body.put("home_lng", homeLng);
            body.put("home_address", addressInput.getText().toString().trim());
            body.put("radius_m", Math.max(50, Math.min(5000, radius)));
            body.put("min_age", Math.max(0, Math.min(120, minAge)));
            body.put("interval_minutes", Math.max(10, Math.min(120, interval)));
        } catch (Exception ignored) {
        }
        api.put("/api/v1/locations/members/" + currentMemberId + "/setting", body,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        ElderLocationStore.save(ElderLocationActivity.this, currentMemberId, currentMemberName, data);
                        boolean isSelf = currentMemberId.equals(new SessionStore(ElderLocationActivity.this).memberId());
                        if (isSelf && enabled) {
                            requestBackgroundPermissionIfNeeded();
                            ElderLocationService.enable(ElderLocationActivity.this);
                            status.setText("已开启：离开家 100 米开始记录轨迹，离开提醒半径时通知家人");
                        } else {
                            if (isSelf) ElderLocationService.disable(ElderLocationActivity.this);
                            status.setText(enabled ? "已为 " + currentMemberName + " 开启" : "已关闭");
                        }
                        Toast.makeText(ElderLocationActivity.this, "设置已保存", Toast.LENGTH_SHORT).show();
                    }
                    @Override public void onError(String message) {
                        String reason = "保存失败：" + NativeUi.prettyError(message);
                        status.setText(reason);
                        Toast.makeText(ElderLocationActivity.this, reason, Toast.LENGTH_LONG).show();
                    }
                });
    }

    private void requestBackgroundPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= 29
                && ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this,
                    new String[]{Manifest.permission.ACCESS_BACKGROUND_LOCATION}, REQ_LOCATION + 1);
        }
        if (Build.VERSION.SDK_INT >= 33
                && ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this,
                    new String[]{Manifest.permission.POST_NOTIFICATIONS}, REQ_LOCATION + 2);
        }
    }

    private int configuredMinAge() {
        try {
            return Math.max(0, Math.min(120, Integer.parseInt(minAgeInput.getText().toString().trim())));
        } catch (Exception e) {
            return 65;
        }
    }

    private int ageOf(String birthDate) {        if (birthDate == null || birthDate.trim().isEmpty()) return -1;
        try {
            Date date = new SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(birthDate.substring(0, 10));
            if (date == null) return -1;
            long years = (System.currentTimeMillis() - date.getTime()) / (365L * 24L * 60L * 60L * 1000L);
            return (int) years;
        } catch (Exception e) {
            return -1;
        }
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

    /**
     * 主动请求一次定位（2026-12-13，REC-036）。
     *
     * <p>`getLastKnownLocation()` 只读缓存，室内/刚开定位时经常为空，
     * 用户点「使用当前位置」会觉得点了没用。这里主动 requestSingleUpdate，
     * 10 秒超时给出明确提示。</p>
     */
    private void requestSingleLocation() {
        final LocationManager manager = (LocationManager) getSystemService(LOCATION_SERVICE);
        if (manager == null) {
            Toast.makeText(this, "系统定位服务不可用", Toast.LENGTH_LONG).show();
            return;
        }
        String provider = LocationManager.NETWORK_PROVIDER;
        try {
            if (!manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                provider = LocationManager.GPS_PROVIDER;
            }
        } catch (Throwable ignored) {
        }
        final boolean[] settled = {false};
        final android.os.Handler handler =
                new android.os.Handler(android.os.Looper.getMainLooper());
        final Runnable timeout = () -> {
            if (settled[0]) return;
            settled[0] = true;
            Toast.makeText(this, "定位超时：请到窗边或户外再试，或手动填写家庭地址",
                    Toast.LENGTH_LONG).show();
        };
        try {
            manager.requestSingleUpdate(provider, new android.location.LocationListener() {
                @Override public void onLocationChanged(Location location) {
                    if (settled[0] || location == null) return;
                    settled[0] = true;
                    handler.removeCallbacks(timeout);
                    applyHomeLocation(location);
                }

                @Override public void onStatusChanged(String p, int status, android.os.Bundle extras) { }
                @Override public void onProviderEnabled(String p) { }
                @Override public void onProviderDisabled(String p) { }
            }, android.os.Looper.getMainLooper());
            handler.postDelayed(timeout, 10_000L);
        } catch (SecurityException se) {
            Toast.makeText(this, "缺少定位权限，请到设置里允许定位", Toast.LENGTH_LONG).show();
        } catch (Throwable e) {
            // 部分机型不支持 requestSingleUpdate，退回缓存值
            handler.removeCallbacks(timeout);
            Toast.makeText(this, "当前机型不支持主动定位，请手动填写家庭地址",
                    Toast.LENGTH_LONG).show();
        }
    }

    /** 把定位结果写入家庭位置并反查地址（REC-036 抽出复用）。 */
    private void applyHomeLocation(Location location) {
        homeLat = location.getLatitude();
        homeLng = location.getLongitude();
        if (addressInput.getText().toString().trim().isEmpty()) {
            try {
                Geocoder geocoder = new Geocoder(this, Locale.getDefault());
                List<Address> addresses = geocoder.getFromLocation(homeLat, homeLng, 1);
                if (addresses != null && !addresses.isEmpty()) {
                    Address address = addresses.get(0);
                    StringBuilder sb = new StringBuilder();
                    for (int i = 0; i <= address.getMaxAddressLineIndex(); i++) {
                        String line = address.getAddressLine(i);
                        if (line != null && !line.trim().isEmpty()) sb.append(line);
                    }
                    if (sb.length() > 0) addressInput.setText(sb.toString());
                }
            } catch (Throwable ignored) {
            }
        }
        Toast.makeText(this, String.format(Locale.getDefault(),
                "已设置为当前位置（%.5f, %.5f）", homeLat, homeLng), Toast.LENGTH_SHORT).show();
        if (status != null) {
            status.setText("家庭位置已更新，别忘了点保存");
        }
    }

}
