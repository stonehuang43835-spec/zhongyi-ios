package com.lingdong.kangyang.voice;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;

import ce.com.cenewbluesdk.CEBC;
import ce.com.cenewbluesdk.entity.K6_sleepData;
import ce.com.cenewbluesdk.entity.MyBleDevice;
import ce.com.cenewbluesdk.entity.k6.K6_Action;
import ce.com.cenewbluesdk.entity.k6.K6_DATA_TYPE_BATTERY_INFO;
import ce.com.cenewbluesdk.entity.k6.K6_DATA_TYPE_REAL_BP;
import ce.com.cenewbluesdk.entity.k6.K6_DATA_TYPE_REAL_O2;
import ce.com.cenewbluesdk.entity.k6.K6_DevInfoStruct;
import ce.com.cenewbluesdk.entity.k6.K6_HeartStruct;
import ce.com.cenewbluesdk.entity.k6.K6_HrvStruct;
import ce.com.cenewbluesdk.entity.k6.K6_Sport;
import ce.com.cenewbluesdk.entity.k6.K6_StressStruct;
import ce.com.cenewbluesdk.entity.k6.K6_TempStruct;
import ce.com.cenewbluesdk.proxy.interfaces.K6BleDataResult;
import ce.com.cenewbluesdk.proxy.sdkhelper.BluetoothHelper;

/**
 * K6 SDK 会话：只负责连接/断开/监听实时数据，写入 K6LiveStore。
 *
 * <p>页面侧统一由 YuchengRingActivity 处理，不再单独开 K6 页面；
 * 后续新 SDK 也按同样方式提供 Session + Driver，页面不感知厂商。</p>
 */
public final class K6Session {
    private static final String TAG = "K6Session";
    private static volatile K6Session instance;

    private final Context app;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final Map<String, String> latest = new LinkedHashMap<>();
    private Listener listener;
    private boolean listenersRegistered;
    private String connectedName = "";
    private String connectedMac = "";

    public interface Listener {
        void onK6Connected(String mac, String name);
        void onK6Disconnected();
        void onK6Metrics(Map<String, String> values);
        void onK6Status(String message);
    }

    private K6Session(Context context) {
        app = context.getApplicationContext();
    }

    public static K6Session get(Context context) {
        if (instance == null) {
            synchronized (K6Session.class) {
                if (instance == null) instance = new K6Session(context);
            }
        }
        return instance;
    }

    public void setListener(Listener listener) {
        this.listener = listener;
    }

    public boolean isConnected() {
        return app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE)
                .getBoolean("connected", false);
    }

    public String mac() {
        return app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE)
                .getString("mac", "");
    }

    public String name() {
        return app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE)
                .getString("name", "");
    }

    public Map<String, String> latest() {
        return new LinkedHashMap<>(latest);
    }

    public void connect(String mac, String name) {
        if (TextUtils.isEmpty(mac)) {
            notifyStatus("K6 MAC 为空，无法连接");
            return;
        }
        if (listenersRegistered) {
            try {
                BluetoothHelper.getInstance().disConnect();
            } catch (Throwable ignored) {
            }
        }
        connectedMac = mac;
        connectedName = TextUtils.isEmpty(name) ? "CoolWear K6 手环" : name;
        try {
            ensureListeners();
            BluetoothHelper helper = BluetoothHelper.getInstance();
            helper.getPersistent().setBlueAddress(mac);
            helper.getPersistent().setDevName(connectedName);
            helper.connectDev(mac, "");
            notifyStatus("正在连接 " + connectedName + "…");
        } catch (Throwable e) {
            notifyStatus("K6 连接失败：" + e.getMessage());
        }
    }

    public void connect(String mac, String name, MyBleDevice item) {
        if (item != null) {
            try {
                String devId = item.getmK6ManufacturerInfo() == null ? ""
                        : item.getmK6ManufacturerInfo().name;
                if (!TextUtils.isEmpty(devId)) {
                    BluetoothHelper.getInstance().getPersistent().setDeviceId(devId);
                }
            } catch (Throwable ignored) {
            }
        }
        connect(mac, name);
    }

    public void disconnect() {
        try {
            BluetoothHelper.getInstance().disConnect();
        } catch (Throwable ignored) {
        }
        app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE).edit()
                .putBoolean("connected", false).apply();
        notifyDisconnected();
    }

    private void ensureListeners() {
        if (listenersRegistered) return;
        listenersRegistered = true;
        BluetoothHelper helper = BluetoothHelper.getInstance();
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_BLUE_CONNECT_STATE_CHANGE,
                (K6BleDataResult<Integer>) code -> {
                    if (code != null) onConnectionState(code);
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_BATTERY,
                (K6BleDataResult<K6_DATA_TYPE_BATTERY_INFO>) info -> {
                    if (info != null) put("电量", info.getBattery() + "%"
                            + (info.isChargerStatus() ? "（充电中）" : ""));
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_DAILY_HEART,
                (K6BleDataResult<ArrayList<K6_HeartStruct>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_HeartStruct last = list.get(list.size() - 1);
                        if (last != null) put("心率", last.getHeartNums() + " bpm");
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_SPORT_HEART_FOR_SHOW,
                (K6BleDataResult<ArrayList<K6_HeartStruct>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_HeartStruct last = list.get(list.size() - 1);
                        if (last != null) put("心率", last.getHeartNums() + " bpm");
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_DATA_TYPE_REAL_O2,
                (K6BleDataResult<ArrayList<K6_DATA_TYPE_REAL_O2>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_DATA_TYPE_REAL_O2 last = list.get(list.size() - 1);
                        if (last != null) put("血氧", last.getValue() + "%");
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_DATA_TYPE_REAL_O2_HISTORY,
                (K6BleDataResult<ArrayList<K6_DATA_TYPE_REAL_O2>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_DATA_TYPE_REAL_O2 last = list.get(list.size() - 1);
                        if (last != null) put("血氧", last.getValue() + "%");
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_DATA_TYPE_REAL_BP,
                (K6BleDataResult<ArrayList<K6_DATA_TYPE_REAL_BP>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_DATA_TYPE_REAL_BP last = list.get(list.size() - 1);
                        if (last != null) put("血压", last.getBp_sbp() + "/" + last.getBp_dbp() + " mmHg");
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_DATA_TYPE_RRI_HRV,
                (K6BleDataResult<ArrayList<K6_HrvStruct>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_HrvStruct last = list.get(list.size() - 1);
                        if (last != null) put("HRV", last.getHrvNums() + " ms");
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_STRESS_SHOW,
                (K6BleDataResult<ArrayList<K6_StressStruct>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_StressStruct last = list.get(list.size() - 1);
                        if (last != null) put("压力", String.valueOf(last.getStressValue()));
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_SPORT_TEMP_FOR_SHOW,
                (K6BleDataResult<ArrayList<K6_TempStruct>>) list -> {
                    if (list != null && !list.isEmpty()) {
                        K6_TempStruct last = list.get(list.size() - 1);
                        if (last != null) put("体温", String.format(Locale.US, "%.1f°C", last.getTempValue()));
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_SPORT_DATA,
                (K6BleDataResult<ArrayList<K6_Sport>>) list -> {
                    if (list == null || list.isEmpty()) return false;
                    int steps = 0;
                    int kcal = 0;
                    int distance = 0;
                    for (K6_Sport item : list) {
                        if (item == null) continue;
                        steps += Math.max(0, item.getWalkSteps());
                        kcal += Math.max(0, item.getCalories());
                        distance += Math.max(0, item.getDistance());
                    }
                    put("步数", String.valueOf(steps));
                    put("活动", kcal + " kcal · " + distance + " m");
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_K6_SLEEP_DATA,
                (K6BleDataResult<K6_sleepData>) data -> {
                    if (data != null) {
                        put("睡眠", data.getSleepTime() + " 分钟（深睡 " + data.getDeepTime() + "）");
                    }
                    return false;
                });
        helper.getRcvDataManager().addBleDataResultListener(
                K6_Action.RCVD.RCVD_DEVINFO,
                (K6BleDataResult<K6_DevInfoStruct>) info -> {
                    if (info != null) put("设备", "固件 " + info.getSoftwareVer());
                    return false;
                });
    }

    private void onConnectionState(int code) {
        if (code == K6_Action.RCVD.BLUE_CONNECTED) {
            app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE).edit()
                    .putBoolean("connected", true)
                    .putString("name", connectedName)
                    .putString("mac", connectedMac)
                    .putLong("at", System.currentTimeMillis())
                    .apply();
            WearableDeviceList.ensure(app, connectedMac, "coolwear_k6",
                    TextUtils.isEmpty(connectedName) ? "CoolWear K6 手环" : connectedName);
            K6LiveStore.clear(app);
            notifyStatus("已连接 " + (TextUtils.isEmpty(connectedName) ? "K6 手环" : connectedName));
            main.post(() -> {
                if (listener != null) listener.onK6Connected(connectedMac, connectedName);
            });
            try {
                BluetoothHelper helper = BluetoothHelper.getInstance();
                helper.getSendDataManager().sendAsynInfo();
                helper.getSendBlueData().sendDevInfo();
                helper.getSendBlueData().sendHeartAutoSwitch(
                        CEBC.OPENSTATUS.OPEN, CEBC.OPENSTATUS.OPEN, 5);
                helper.getSendBlueData().sendHeartRateSwitch(CEBC.OPENSTATUS.OPEN);
                helper.getSendBlueData().sendBloodOxygenDetection(CEBC.OPENSTATUS.OPEN);
                helper.getSendBlueData().sendRriHrvCmd(CEBC.OPENSTATUS.OPEN);
                helper.getSendBlueData().sendStressSwitch(CEBC.OPENSTATUS.OPEN);
            } catch (Throwable ignored) {
            }
        } else if (code == K6_Action.RCVD.BLUE_CONNECTING) {
            notifyStatus("正在连接 K6 手环…");
        } else if (code == K6_Action.RCVD.BLUE_DISCONNECT) {
            app.getSharedPreferences("k6_connection", Context.MODE_PRIVATE).edit()
                    .putBoolean("connected", false).apply();
            notifyStatus("K6 手环已断开");
            main.post(() -> {
                if (listener != null) listener.onK6Disconnected();
            });
        }
    }

    private void put(String key, String value) {
        if (value == null || value.trim().isEmpty()) return;
        K6LiveStore.update(app, key, value);
        main.post(() -> {
            latest.put(key, value);
            if (listener != null) listener.onK6Metrics(new LinkedHashMap<>(latest));
        });
    }

    private void notifyStatus(String message) {
        main.post(() -> {
            if (listener != null) listener.onK6Status(message);
        });
    }

    private void notifyDisconnected() {
        main.post(() -> {
            if (listener != null) listener.onK6Disconnected();
        });
    }
}
