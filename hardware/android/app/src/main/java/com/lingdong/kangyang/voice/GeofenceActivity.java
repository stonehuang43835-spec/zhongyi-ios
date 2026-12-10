package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.pm.PackageManager;
import android.location.Location;
import android.location.LocationManager;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * S1 多区域围栏：家、子女家、医院、危险区各一条，进入/离开分别提醒家人。
 */
public class GeofenceActivity extends BaseActivity {

    private LinearLayout listBox;
    private TextView status;
    private String memberId = "";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        memberId = new SessionStore(this).memberId();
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
        titles.addView(NativeUi.eyebrow(this, "GEOFENCE"));
        titles.addView(NativeUi.title(this, "多区域围栏"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        root.addView(NativeUi.body(this,
                "家、子女家、医院、危险区都可以各设一个；老人进入或离开时通知家人。第一次只记录状态，不提醒。"));
        status = NativeUi.body(this, "正在读取围栏…");
        status.setPadding(0, dp(8), 0, dp(6));
        root.addView(status);

        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(12), dp(16), dp(12));
        listBox = NativeUi.column(this);
        body.addView(listBox);
        card.addView(body);
        root.addView(card);

        MaterialButton add = NativeUi.primaryButton(this, "把当前位置设为新围栏");
        add.setOnClickListener(v -> addFence());
        LinearLayout.LayoutParams addLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        addLp.topMargin = dp(12);
        root.addView(add, addLp);

        TextView note = NativeUi.text(this,
                "长按围栏可删除；修改位置请删除后重新添加。", 9,
                NativeUi.color(this, R.color.care_muted), false);
        note.setPadding(0, dp(10), 0, 0);
        root.addView(note);

        setContentView(NativeUi.scroll(this, root));
        if (memberId == null || memberId.isEmpty()) {
            status.setText("请先登录并选择家庭成员。");
            return;
        }
        loadFences();
    }

    private void loadFences() {
        new ApiClient(this).get("/api/v1/locations/members/" + memberId + "/fences",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject page = data == null ? null : data.optJSONObject("Data");
                        if (page == null) page = data;
                        JSONArray items = page == null ? null : page.optJSONArray("items");
                        render(items);
                    }

                    @Override public void onError(String message) {
                        status.setText("围栏读取失败：" + NativeUi.prettyError(message));
                    }
                });
    }

    private void render(JSONArray items) {
        listBox.removeAllViews();
        if (items == null || items.length() == 0) {
            status.setText("还没有设置围栏。");
            listBox.addView(NativeUi.body(this,
                    "建议先加「家」：站在家里点下面的按钮，名字写“家”，半径 300 米。"));
            return;
        }
        status.setText("共 " + items.length() + " 个围栏");
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String name = item.optString("name", "围栏");
            boolean enter = item.optBoolean("notify_enter", true);
            boolean leave = item.optBoolean("notify_leave", true);
            boolean enabled = item.optBoolean("enabled", true);
            int radius = item.optInt("radius_m", 300);
            String state = item.isNull("last_inside") ? "尚未判断"
                    : (item.optBoolean("last_inside") ? "目前在范围内" : "目前在范围外");
            LinearLayout row = NativeUi.column(this);
            row.setPadding(0, dp(8), 0, dp(8));
            row.addView(NativeUi.text(this, name + (enabled ? "" : "（已停用）"), 13,
                    NativeUi.color(this, R.color.care_ink), true));
            row.addView(NativeUi.text(this,
                    "半径 " + radius + " 米 · " + (enter ? "进入提醒" : "进入不提醒")
                            + " · " + (leave ? "离开提醒" : "离开不提醒") + " · " + state,
                    9, NativeUi.color(this, R.color.care_sub), false));
            String id = item.optString("id", "");
            row.setOnLongClickListener(v -> {
                confirmDelete(id, name);
                return true;
            });
            listBox.addView(row);
            if (i < items.length() - 1) listBox.addView(NativeUi.divider(this));
        }
    }

    private void addFence() {
        double[] coords = currentPosition();
        if (coords == null) {
            NativeUi.toast(this, "暂时取不到当前位置，请到户外或打开定位后重试");
            return;
        }
        LinearLayout box = NativeUi.column(this);
        box.setPadding(dp(20), dp(8), dp(20), 0);
        EditText nameInput = NativeUi.input(this, "围栏名称，如：家 / 医院 / 小区", false);
        box.addView(nameInput);
        EditText radiusInput = NativeUi.input(this, "半径（米，50–5000），默认 300", false);
        radiusInput.setInputType(InputType.TYPE_CLASS_NUMBER);
        radiusInput.setText("300");
        box.addView(radiusInput);

        new AlertDialog.Builder(this)
                .setTitle("新增围栏")
                .setView(box)
                .setNegativeButton("取消", null)
                .setPositiveButton("保存", (dialog, which) -> {
                    String name = nameInput.getText().toString().trim();
                    if (name.isEmpty()) name = "围栏";
                    int radius = 300;
                    try {
                        radius = Integer.parseInt(radiusInput.getText().toString().trim());
                    } catch (NumberFormatException ignored) {
                    }
                    radius = Math.max(50, Math.min(5000, radius));
                    postFence(name, coords[0], coords[1], radius);
                })
                .show();
    }

    private void postFence(String name, double lat, double lng, int radius) {
        JSONObject body = new JSONObject();
        try {
            body.put("name", name);
            body.put("lat", lat);
            body.put("lng", lng);
            body.put("radius_m", radius);
            body.put("notify_enter", true);
            body.put("notify_leave", true);
            body.put("enabled", true);
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/locations/members/" + memberId + "/fences", body,
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        NativeUi.toast(GeofenceActivity.this, "围栏已添加");
                        loadFences();
                    }

                    @Override public void onError(String message) {
                        NativeUi.toast(GeofenceActivity.this,
                                "添加失败：" + NativeUi.prettyError(message));
                    }
                });
    }

    private void confirmDelete(String id, String name) {
        new AlertDialog.Builder(this)
                .setTitle("删除围栏")
                .setMessage("确定删除「" + name + "」吗？")
                .setNegativeButton("取消", null)
                .setPositiveButton("删除", (dialog, which) ->
                        new ApiClient(GeofenceActivity.this)
                                .delete("/api/v1/locations/fences/" + id,
                                        new ApiClient.JsonCallback() {
                                            @Override public void onSuccess(JSONObject data) {
                                                NativeUi.toast(GeofenceActivity.this, "已删除");
                                                loadFences();
                                            }

                                            @Override public void onError(String message) {
                                                NativeUi.toast(GeofenceActivity.this,
                                                        "删除失败：" + NativeUi.prettyError(message));
                                            }
                                        }))
                .show();
    }

    /** 当前位置：GPS/网络最近一次；没有定位权限或没有结果返回 null。 */
    private double[] currentPosition() {
        try {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
                    != PackageManager.PERMISSION_GRANTED) {
                return null;
            }
            LocationManager manager = (LocationManager) getSystemService(LOCATION_SERVICE);
            if (manager == null) return null;
            Location best = null;
            for (String provider : manager.getProviders(true)) {
                Location location = manager.getLastKnownLocation(provider);
                if (location == null) continue;
                if (best == null || location.getTime() > best.getTime()) best = location;
            }
            if (best == null) return null;
            return new double[]{best.getLatitude(), best.getLongitude()};
        } catch (Throwable ignored) {
            return null;
        }
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
