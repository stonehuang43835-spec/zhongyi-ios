package com.lingdong.kangyang.voice;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.os.Bundle;
import android.text.Layout;
import android.text.StaticLayout;
import android.text.TextPaint;
import android.os.Handler;
import android.os.Looper;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;

import com.lingdong.kangyang.voice.EcgWaveformView;

import com.google.android.material.button.MaterialButton;

import org.json.JSONArray;
import org.json.JSONObject;
import com.veepoo.protocol.VPOperateManager;
import com.veepoo.protocol.listener.base.IBleWriteResponse;
import com.veepoo.protocol.listener.data.IECGDetectListener;
import com.veepoo.protocol.model.datas.EcgDetectInfo;
import com.veepoo.protocol.model.datas.EcgDetectResult;
import com.veepoo.protocol.model.datas.EcgDetectState;
import com.veepoo.protocol.model.datas.EcgDiagnosis;
import com.yucheng.ycbtsdk.AITools;
import com.yucheng.ycbtsdk.Constants;
import com.yucheng.ycbtsdk.YCBTClient;
import com.yucheng.ycbtsdk.bean.AIDataBean;
import com.yucheng.ycbtsdk.response.BleAIDiagnosisResponse;
import com.yucheng.ycbtsdk.response.BleConnectResponse;
import com.yucheng.ycbtsdk.response.BleDataResponse;
import com.yucheng.ycbtsdk.response.BleRealDataResponse;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;

/** ECG 单次测量：按厂商 SDK 能力显示；结果仅作参考，非医疗诊断。 */
public class EcgMeasureActivity extends BaseActivity {
    public static boolean pendingAutoStart;

    private TextView status;
    private TextView live;
    private TextView result;
    private TextView waveTitle;
    private EcgWaveformView waveform;
    private MaterialButton aiButton;
    private ProgressBar analysisProgress;
    private MaterialButton reportButton;
    private String completedAt = "";
    private TextView aiAnalysisView;
    private String aiInterpretation = "";
    private com.veepoo.protocol.model.datas.EcgDiagnosis lastDiagnosis;
    private TextView historyView;
    private MaterialButton syncButton;
    private MaterialButton startButton;
    private MaterialButton stopButton;
    private VPOperateManager veepoo;
    private boolean measuring;
    private boolean hasResult;
    private int lastHr;
    private int lastHrv;
    private int lastResp;
    private int samples;
    private String deviceStateText = "";
    /** 「正在分析 / AI 解读中」统一提示（爱马仕橙 + 动态百分比）。 */
    private AnalysisProgress analysisLoad;
    private boolean lastAbnormal;
    private boolean ycEcg;
    private int ycSamples;
    private boolean ycAiRequested;
    private boolean ycEcgResultAvailable;
    private int ycQrsType;
    private boolean ycAtrialFibrillation;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable timeout = () -> {
        if (measuring) stopMeasure("测量超时，请重试");
    };
    /** YC AI 回调可能永远不返回，必须有独立超时兜底，不能一直卡在“正在解析”。 */
    private final Runnable ycAiFallbackRunnable = () -> {
        if (!hasResult) {
            ycAiRequested = false;
            showYcAiFallback();
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 20), NativeUi.dp(this, 28), NativeUi.dp(this, 20), NativeUi.dp(this, 32));
        root.addView(NativeUi.eyebrow(this, "ECG SINGLE LEAD"));
        root.addView(NativeUi.title(this, "测一次心电图"));
        root.addView(NativeUi.body(this, "单导联 ECG 需要形成回路：先把戒指戴在一只手指上，再用另一只手的食指指腹"
                + "按住戒指外侧金属电极，保持静坐不动；只把手指碰在戒指表面不形成回路。"
                + "结果仅作健康趋势参考，不能作为诊断依据，异常请就医。"));

        com.google.android.material.card.MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(NativeUi.dp(this, 16), NativeUi.dp(this, 14), NativeUi.dp(this, 16), NativeUi.dp(this, 16));
        card.addView(body);
        boolean ycReady = false;
        try { ycReady = YCBTClient.connectState() == Constants.BLEState.ReadWriteOK; } catch (Throwable ignored) { }
        status = NativeUi.body(this, (RingConnectionState.isConnected() || ycReady)
                ? "设备已连接，可以开始测量。" : "设备未连接，请先在智能穿戴设备页连接设备。");
        body.addView(status);
        analysisProgress = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        analysisProgress.setIndeterminate(true);
        analysisProgress.setVisibility(android.view.View.GONE);
        AnalysisProgress.tint(analysisProgress);
        LinearLayout.LayoutParams progressLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 6));
        progressLp.topMargin = NativeUi.dp(this, 8);
        body.addView(analysisProgress, progressLp);
        live = NativeUi.body(this, "心率 -- bpm · HRV --");
        body.addView(live, topLp(8));
        waveTitle = NativeUi.text(this, "实时心电图波形（纸格式网格）", 11,
                NativeUi.color(this, R.color.care_sub), true);
        body.addView(waveTitle, topLp(10));
        waveform = new EcgWaveformView(this);
        android.widget.FrameLayout waveWrap = new android.widget.FrameLayout(this);
        waveWrap.setBackgroundColor(android.graphics.Color.WHITE);
        waveWrap.addView(waveform, new android.widget.FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 190)));
        body.addView(waveWrap, topLp(6));
        result = NativeUi.body(this, "");
        body.addView(result, topLp(8));
        body.addView(NativeUi.sectionTitle(this, "AI 深度解读（非诊断）"));
        aiAnalysisView = NativeUi.body(this, "");
        body.addView(aiAnalysisView, topLp(4));

        LinearLayout row = NativeUi.row(this);
        startButton = NativeUi.primaryButton(this, "开始测量");
        stopButton = NativeUi.ghostButton(this, "停止");
        startButton.setOnClickListener(v -> startMeasure());
        stopButton.setOnClickListener(v -> stopMeasure("已停止"));
        LinearLayout.LayoutParams lp1 = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp1.rightMargin = NativeUi.dp(this, 6);
        row.addView(startButton, lp1);
        row.addView(stopButton, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        body.addView(row, topLp(14));
        aiButton = NativeUi.ghostButton(this, "重新生成 AI 解读");
        aiButton.setEnabled(false);
        aiButton.setOnClickListener(v -> {
            if (!hasResult) {
                NativeUi.toast(this, "请先完成一次测量");
                return;
            }
            if (analysisLoad != null) analysisLoad.cancel();
            analysisLoad = AnalysisProgress.start(status, getString(R.string.analysis_ecg_ai));
            if (lastDiagnosis != null) {
                requestAiInterpretation(lastHr, lastHrv, lastResp, lastDiagnosis);
            } else if (ycEcgResultAvailable) {
                requestYcAiInterpretation(lastHr, lastHrv, ycQrsType, ycAtrialFibrillation);
            } else {
                NativeUi.toast(this, "当前没有可用于解读的心电结果");
            }
        });        body.addView(aiButton, topLp(8));
        reportButton = NativeUi.ghostButton(this, "汇总成一张图（报告）");
        reportButton.setEnabled(false);
        reportButton.setOnClickListener(v -> openEcgReport());
        body.addView(reportButton, topLp(8));
        syncButton = NativeUi.ghostButton(this, "同步到健康档案");
        syncButton.setEnabled(false);
        syncButton.setOnClickListener(v -> uploadEcgToArchive(false));
        body.addView(syncButton, topLp(8));
        historyView = NativeUi.body(this, "");
        body.addView(historyView, topLp(10));

        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.topMargin = NativeUi.dp(this, 16);
        root.addView(card, cardLp);
        setContentView(NativeUi.scroll(this, root));
        if (pendingAutoStart) {
            pendingAutoStart = false;
            handler.postDelayed(this::startMeasure, 600);
        }

        try {
            veepoo = VPOperateManager.getInstance();
            veepoo.init(getApplicationContext());
        } catch (Throwable ignored) {
            veepoo = null;
        }
        updateButtons();
        autoReconnectYcIfNeeded();
    }

    /**
     * 页面打开时若当前设备确实是玉成（YC），才按已绑定 MAC 静默重连。
     *
     * <p>2026-12-12 事故修复：原实现用 {@code !isBandDevice()} 反推 YC，
     * 只要不是手环就当成玉成设备。黄磊账号戴的是 IZ18 戒指，于是本页去走
     * YC SDK 重连，必然报「玉成设备重连失败（code=1）」，属于典型的张冠李戴。
     *
     * <p>现在必须 {@link WearableProfiles#isYuchengDevice} 明确为真才重连，
     * 且文案不再写死"玉成"，改用当前设备真实名称。
     */
    private void autoReconnectYcIfNeeded() {
        if (!WearableProfiles.isYuchengDevice(this)) {
            // 非玉成设备（IZ18/C16/K6 等）一律不走 YC SDK。
            return;
        }
        try {
            if (YCBTClient.connectState() == Constants.BLEState.ReadWriteOK) return;
        } catch (Throwable ignored) { }
        final String mac = new RingDeviceStore(this).mac();
        if (mac == null || mac.isEmpty()) return;
        final String deviceName = currentDeviceLabel();
        status.setText(UiTranslator.tr(EcgMeasureActivity.this,
                "正在重新连接" + deviceName + "…"));
        try {
            YCBTClient.reconnectDevice(mac, new BleConnectResponse() {
                @Override public void onConnectResponse(int code) {
                    runOnUiThread(() -> {
                        if (code == Constants.BLEState.ReadWriteOK) {
                            status.setText(UiTranslator.tr(EcgMeasureActivity.this, "设备已连接，可以开始测量。"));
                        } else {
                            status.setText(deviceName + "重连失败（code=" + code + "），请回设备页重连。");
                        }
                        updateButtons();
                    });
                }
            });
        } catch (Throwable e) {
            status.setText(deviceName + "重连失败：" + e.getClass().getSimpleName());
        }
    }

    /** 当前绑定设备的展示名（不写死型号，符合「设备归属禁止张冠李戴」规则）。 */
    private String currentDeviceLabel() {
        String name = "";
        try {
            name = WearableProfiles.currentDisplayName(this);
        } catch (Throwable ignored) {
        }
        if (name == null || name.trim().isEmpty()) {
            try {
                name = RingConnectionState.deviceName();
            } catch (Throwable ignored) {
            }
        }
        return name == null || name.trim().isEmpty() ? "智能穿戴设备" : name.trim();
    }

    private LinearLayout.LayoutParams topLp(int dp) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, dp);
        return lp;
    }

    private final IECGDetectListener listener = new IECGDetectListener() {
        @Override public void onEcgDetectInfoChange(EcgDetectInfo info) {
            runOnUiThread(() -> live.setText("采样中… 采样率 " + (info == null ? 0 : info.getFrequency())));
        }

        @Override public void onEcgDetectStateChange(EcgDetectState state) {
            if (state == null) return;
            runOnUiThread(() -> {
                if (state.getHr1() > 0) lastHr = state.getHr1();
                if (state.getHrv() > 0 && state.getHrv() < 250) lastHrv = state.getHrv();
                if (state.getBr1() > 0) lastResp = state.getBr1();
                deviceStateText = stateText(state.getDeviceState());
                live.setText(String.format(Locale.CHINA, "%s · 进度 %d%%\n心率 %d bpm · HRV %d · 呼吸 %d",
                        deviceStateText, state.getProgress(), lastHr, lastHrv, lastResp));
                if (state.getWear() == 0 || state.getDeviceState() == com.veepoo.protocol.model.enums.EDeviceStatus.UNPASS_WEAR) {
                    status.setText(UiTranslator.tr(EcgMeasureActivity.this, "未检测到有效佩戴/接触：请戴好智能穿戴设备，并用另一只手指轻触智能穿戴设备外侧形成单导联回路。"));
                }
            });
        }

        @Override public void onEcgDetectResultChange(EcgDetectResult data) {
            runOnUiThread(() -> {
                if (data != null && data.getDetectHeart() != null && data.getDetectHeart().length > 0) {
                    lastHr = data.getDetectHeart()[data.getDetectHeart().length - 1];
                }
                if (data != null && data.getDetectHrv() != null && data.getDetectHrv().length > 0) {
                    lastHrv = data.getDetectHrv()[data.getDetectHrv().length - 1];
                }
                if (data != null && data.getDetectBreath() != null && data.getDetectBreath().length > 0) {
                    lastResp = data.getDetectBreath()[data.getDetectBreath().length - 1];
                }
                live.setText(String.format(Locale.CHINA, "心率 %d bpm · HRV %d · 呼吸 %d",
                        lastHr, lastHrv, lastResp));
            });
        }

        @Override public void onEcgDetectDiagnosisChange(EcgDiagnosis diagnosis) {
            if (diagnosis == null) return;
            runOnUiThread(() -> {
                analysisProgress.setVisibility(android.view.View.VISIBLE);
                if (analysisLoad != null) analysisLoad.cancel();
                analysisLoad = AnalysisProgress.start(status, getString(R.string.analysis_measure_done));
            });
            handler.postDelayed(() -> runOnUiThread(() -> {
                analysisProgress.setVisibility(android.view.View.GONE);
                int hr = diagnosis.getHeartRate();
                int hrv = diagnosis.getHrv();
                int resp = diagnosis.getRespRate();
                StringBuilder sb = new StringBuilder();
                sb.append("心率  ").append(hr > 0 ? hr + " bpm" : "-- bpm").append("\n")
                        .append("HRV  ").append(hrv > 0 ? hrv + " ms" : "-- ms").append("\n")
                        .append("呼吸  ").append(resp > 0 ? resp + " 次/分" : "--");
                int[] codes = diagnosis.getDiagnosis8();
                StringBuilder codeText = new StringBuilder();
                if (codes != null) {
                    for (int code : codes) {
                        if (code != 0) {
                            if (codeText.length() > 0) codeText.append("、");
                            codeText.append(code);
                        }
                    }
                }
                if (codeText.length() > 0) {
                    sb.append("\n\n设备诊断码：").append(codeText)
                            .append("\n（仅供医生参考，不代表诊断结论）");
                } else {
                    sb.append("\n\n设备未提供分类诊断（单导联结果仅作趋势参考）");
                }
                if (diagnosis.getQtTime() > 0 || diagnosis.getQrsTime() > 0
                        || diagnosis.getPwvMeanVal() > 0 || diagnosis.getStMeanAmp() != 0) {
                    sb.append("\n\nQT ").append(diagnosis.getQtTime()).append(" ms")
                            .append(" · QRS ").append(diagnosis.getQrsTime()).append(" ms")
                            .append(" · PWV ").append(diagnosis.getPwvMeanVal())
                            .append(" · ST ").append(diagnosis.getStMeanAmp());
                }
                if (diagnosis.getDiseaseRisk() > 0 || diagnosis.getMyocarditisRisk() > 0
                        || diagnosis.getChdRisk() > 0 || diagnosis.getAngioscleroticRisk() > 0) {
                    sb.append("\n设备风险指数：疾病 ").append(diagnosis.getDiseaseRisk())
                            .append(" · 心肌炎 ").append(diagnosis.getMyocarditisRisk())
                            .append(" · 冠心病 ").append(diagnosis.getChdRisk())
                            .append(" · 动脉硬化 ").append(diagnosis.getAngioscleroticRisk());
                }
                sb.append("\n\n—— 分析 ——\n");
                if (hr > 0) {
                    if (hr < 60) sb.append("· 心率 ").append(hr).append(" bpm：偏慢，若伴头晕/乏力建议复测并咨询医生。\n");
                    else if (hr > 100) sb.append("· 心率 ").append(hr).append(" bpm：偏快，静息下持续偏快建议复测并评估。\n");
                    else sb.append("· 心率 ").append(hr).append(" bpm：在成人静息常见范围（60–100 bpm）。\n");
                }
                if (hrv > 0) {
                    if (hrv < 20) sb.append("· HRV ").append(hrv).append(" ms：偏低，常见于压力大、疲劳或睡眠不足，可结合近况观察。\n");
                    else if (hrv < 100) sb.append("· HRV ").append(hrv).append(" ms：中等水平，建议继续看个人趋势。\n");
                    else sb.append("· HRV ").append(hrv).append(" ms：偏高，建议结合运动与休息状态复测。\n");
                }
                if (diagnosis.getQtTime() > 0) {
                    sb.append("· QT ").append(diagnosis.getQtTime()).append(" ms：")
                            .append(diagnosis.getQtTime() > 440 ? "偏长，建议携带记录咨询医生。" : "在常见成人范围参考内。").append("\n");
                }
                if (diagnosis.getQrsTime() <= 0 && diagnosis.getPwvMeanVal() <= 0 && diagnosis.getStMeanAmp() == 0) {
                    sb.append("· QRS/PWV/ST：设备本次未返回有效数值，不作为判断依据。\n");
                }
                sb.append("· 本次为单导联节律记录，仅作趋势参考，不能替代医院 12 导联检查与医生判断。");
                result.setText(sb.toString());
                hasResult = true;
                boolean abnormal = (hr < 50 || hr > 110) || diagnosis.getQtTime() > 440;
                if (diagnosis.getDiagnosis8() != null) {
                    for (int c : diagnosis.getDiagnosis8()) if (c != 0) abnormal = true;
                }
                if (abnormal) {
                    result.setTextColor(NativeUi.color(EcgMeasureActivity.this, R.color.care_hermes_orange));
                    status.setTextColor(NativeUi.color(EcgMeasureActivity.this, R.color.care_hermes_orange));
                }
                lastAbnormal = abnormal;
                AnomalyNotifier.checkEcg(EcgMeasureActivity.this, hr, hrv, diagnosis.getQtTime(), diagnosis.getDiagnosis8());
                lastDiagnosis = diagnosis;
                aiButton.setEnabled(true);
                reportButton.setEnabled(true);
                syncButton.setEnabled(true);
                saveEcgHistory(diagnosis);
                refreshHistoryView();
                uploadEcgToArchive(true);
                completedAt = new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm", java.util.Locale.CHINA)
                        .format(new java.util.Date());
                live.setVisibility(android.view.View.GONE);
                if (analysisLoad != null) {
                    analysisLoad.succeed();
                    analysisLoad = null;
                }
                stopMeasure("测量完成 · " + new java.text.SimpleDateFormat("HH:mm", java.util.Locale.CHINA)
                        .format(new java.util.Date()));
                analysisLoad = AnalysisProgress.start(status, getString(R.string.analysis_ecg_ai));
                requestAiInterpretation(hr, hrv, resp, diagnosis);
            }), 1500);
        }

        @Override public void onEcgADCChange(int[] raw, int[] filtered) {
            // 第一个数组 ecgData 是波形；第二个数组 powerData 是功率，不能当波形画。
            int[] data = raw;
            if (data == null || data.length == 0) data = filtered;
            final int[] adc = data;
            if (adc != null && adc.length > 1) {
                android.util.Log.i("EcgAdc", "chunk=" + adc.length + " first=" + adc[0]
                        + " last=" + adc[adc.length - 1]);
            }
            samples += adc == null ? 0 : adc.length;
            runOnUiThread(() -> {
                if (waveform != null) waveform.append(adc);
                if (waveTitle != null) {
                    String amp = waveform == null ? "--"
                            : String.format(java.util.Locale.CHINA, "%.0f", waveform.amplitude());
                    String invalid = waveform == null || waveform.invalidCount() == 0 ? ""
                            : " · 无效 " + waveform.invalidCount();
                    waveTitle.setText("实时心电图波形（采样 " + samples + " 点 · 幅度 " + amp + invalid + "）");
                }
            });
        }
    };

    private static boolean isConstant(int[] data) {
        if (data == null || data.length < 2) return true;
        int first = data[0];
        for (int value : data) {
            if (value != first) return false;
        }
        return true;
    }

    private String stateText(com.veepoo.protocol.model.enums.EDeviceStatus status) {
        if (status == null) return "测量中";
        switch (status) {
            case FREE: return "设备空闲";
            case BUSY: return "设备忙";
            case DETECT_PPG: return "检测脉搏中";
            case DETECT_HEART: return "检测心率中";
            case DETECT_BP: return "检测血压中";
            case DETECT_SP: return "检测中";
            case DETECT_FTG: return "检测疲劳中";
            case DETECT_AUTO_FIVE: return "自动检测中";
            case CHARGING: return "充电中";
            case CHARG_LOW: return "电量低";
            case UNPASS_WEAR: return "佩戴检测未通过";
            case FINISH: return "测量完成";
            case KEEP_QUIT: return "测量已中止";
            default: return "测量中";
        }
    }

    /** 生成一张汇总报告图：波形 + 指标 + 设备结果 + 声明，可保存/分享。 */
    private void openEcgReport() {
        Bitmap bitmap;
        try {
            bitmap = buildReportBitmap();
        } catch (Throwable e) {
            NativeUi.toast(this, "生成报告图失败：" + e.getMessage());
            return;
        }
        android.widget.ImageView image = new android.widget.ImageView(this);
        image.setAdjustViewBounds(true);
        image.setImageBitmap(bitmap);
        int padding = NativeUi.dp(this, 10);
        image.setPadding(padding, padding, padding, padding);
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("心电图报告汇总")
                .setView(image)
                .setNegativeButton("关闭", null)
                .setPositiveButton("分享/保存图片", (d, w) -> shareReport(bitmap))
                .show();
    }

    private Bitmap buildReportBitmap() {
        int width = 1080;
        int height = 2100;
        Bitmap bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(bitmap);
        canvas.drawColor(Color.WHITE);

        Paint text = new Paint(Paint.ANTI_ALIAS_FLAG);
        text.setColor(Color.parseColor("#20212F"));
        text.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        text.setTextSize(44);
        canvas.drawText("单导联心电图报告", 60, 90, text);

        Paint sub = new Paint(Paint.ANTI_ALIAS_FLAG);
        sub.setColor(Color.parseColor("#8A87A0"));
        sub.setTextSize(26);
        canvas.drawText("灵动康养云 · " + (completedAt.isEmpty() ? "" : completedAt), 60, 132, sub);
        canvas.drawText("心率 " + (lastHr > 0 ? lastHr + " bpm" : "--") + " · HRV "
                + (lastHrv > 0 ? lastHrv + " ms" : "--") + " · 呼吸 "
                + (lastResp > 0 ? lastResp + " 次/分" : "--"), 60, 170, sub);

        int left = 60, top = 210, right = width - 60, bottom = 900;
        Paint grid = new Paint(Paint.ANTI_ALIAS_FLAG);
        grid.setColor(Color.parseColor("#EFEAFB"));
        grid.setStrokeWidth(1f);
        Paint gridBold = new Paint(Paint.ANTI_ALIAS_FLAG);
        gridBold.setColor(Color.parseColor("#E2DAF7"));
        gridBold.setStrokeWidth(1.6f);
        int cell = 20;
        for (int x = left; x <= right; x += cell) {
            canvas.drawLine(x, top, x, bottom, ((x - left) / cell) % 5 == 0 ? gridBold : grid);
        }
        for (int y = top; y <= bottom; y += cell) {
            canvas.drawLine(left, y, right, y, ((y - top) / cell) % 5 == 0 ? gridBold : grid);
        }

        float[] samples = waveform == null ? new float[0] : waveform.snapshot();
        if (samples.length > 2) {
            float[] sorted = samples.clone();
            java.util.Arrays.sort(sorted);
            float lo = sorted[samples.length * 2 / 100];
            float hi = sorted[Math.max(samples.length * 2 / 100 + 1, samples.length * 98 / 100 - 1)];
            float range = Math.max(1f, hi - lo);
            float mid = (lo + hi) / 2f;
            Paint wave = new Paint(Paint.ANTI_ALIAS_FLAG);
            wave.setColor(Color.parseColor("#5140C8"));
            wave.setStyle(Paint.Style.STROKE);
            wave.setStrokeWidth(3f);
            android.graphics.Path path = new android.graphics.Path();
            for (int i = 0; i < samples.length; i++) {
                float x = left + (right - left) * i / (float) (samples.length - 1);
                float v = Math.max(mid - range * 3f, Math.min(mid + range * 3f, samples[i]));
                float y = (top + bottom) / 2f - (v - mid) / range * ((bottom - top) * 0.40f);
                if (i == 0) path.moveTo(x, y);
                else path.lineTo(x, y);
            }
            canvas.drawPath(path, wave);
        } else {
            Paint flat = new Paint(Paint.ANTI_ALIAS_FLAG);
            flat.setColor(Color.parseColor("#B9B2D6"));
            canvas.drawLine(left, (top + bottom) / 2f, right, (top + bottom) / 2f, flat);
        }

        TextPaint body = new TextPaint(Paint.ANTI_ALIAS_FLAG);
        body.setColor(Color.parseColor("#20212F"));
        body.setTextSize(30);
        String detail = result.getText().toString().trim();
        if (detail.isEmpty()) detail = "暂无测量结果";
        if (!aiInterpretation.isEmpty()) {
            detail += "\n\nAI 解读（非诊断）：\n" + aiInterpretation;
        }
        StaticLayout layout = StaticLayout.Builder.obtain(detail, 0, detail.length(), body, width - 120)
                .setLineSpacing(10f, 1f).setAlignment(Layout.Alignment.ALIGN_NORMAL).build();
        canvas.save();
        canvas.translate(60, 940);
        layout.draw(canvas);
        canvas.restore();

        Paint foot = new Paint(Paint.ANTI_ALIAS_FLAG);
        foot.setColor(Color.parseColor("#A6A8BA"));
        foot.setTextSize(24);
        canvas.drawText("单导联 ECG 仅作节律与趋势参考，不能替代医院 12 导联心电图与医生诊断。", 60, 2020, foot);
        canvas.drawText("灵动康养云 · 健康参考，不构成医疗建议", 60, 2060, foot);
        return bitmap;
    }

    private void shareReport(Bitmap bitmap) {
        try {
            java.io.File dir = new java.io.File(getCacheDir(), "ecg");
            if (!dir.exists() && !dir.mkdirs()) throw new java.io.IOException("无法创建缓存目录");
            java.io.File file = new java.io.File(dir,
                    "ecg-report-" + System.currentTimeMillis() + ".png");
            try (java.io.FileOutputStream out = new java.io.FileOutputStream(file)) {
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, out);
            }
            android.net.Uri uri = androidx.core.content.FileProvider.getUriForFile(this,
                    getPackageName() + ".fileprovider", file);
            android.content.Intent share = new android.content.Intent(android.content.Intent.ACTION_SEND);
            share.setType("image/png");
            share.putExtra(android.content.Intent.EXTRA_STREAM, uri);
            share.putExtra(android.content.Intent.EXTRA_SUBJECT, "单导联心电图报告");
            share.addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION);
            startActivity(android.content.Intent.createChooser(share, "分享心电图报告"));
        } catch (Throwable e) {
            NativeUi.toast(this, "分享失败：" + e.getMessage());
        }
    }

    private android.content.SharedPreferences ecgPrefs() {
        return getSharedPreferences("ecg_history", MODE_PRIVATE);
    }

    /** 本地保存最近 20 次 ECG 结果（不含波形，仅指标）。 */
    private void saveEcgHistory(com.veepoo.protocol.model.datas.EcgDiagnosis d) {
        if (d == null || completedAt.isEmpty()) return;
        try {
            JSONObject item = new JSONObject();
            item.put("at", completedAt);
            item.put("hr", d.getHeartRate());
            item.put("hrv", d.getHrv());
            item.put("resp", d.getRespRate());
            item.put("qt", d.getQtTime());
            item.put("qrs", d.getQrsTime());
            item.put("pwv", d.getPwvMeanVal());
            item.put("st", d.getStMeanAmp());
            JSONArray codes = new JSONArray();
            int[] raw = d.getDiagnosis8();
            if (raw != null) {
                for (int code : raw) if (code != 0) codes.put(code);
            }
            item.put("codes", codes);
            item.put("amplitude", waveform == null ? 0 : waveform.amplitude());
            item.put("invalid", waveform == null ? 0 : waveform.invalidCount());
            JSONArray history = new JSONArray(ecgPrefs().getString("items", "[]"));
            JSONArray next = new JSONArray();
            next.put(item);
            for (int i = 0; i < history.length() && next.length() < 20; i++) {
                next.put(history.optJSONObject(i) == null ? new JSONObject() : history.optJSONObject(i));
            }
            ecgPrefs().edit().putString("items", next.toString()).apply();
        } catch (Exception ignored) {
        }
    }

    private void refreshHistoryView() {
        if (historyView == null) return;
        try {
            JSONArray history = new JSONArray(ecgPrefs().getString("items", "[]"));
            if (history.length() == 0) {
                historyView.setText("");
                return;
            }
            StringBuilder sb = new StringBuilder("最近 ECG 记录：\n");
            int limit = Math.min(3, history.length());
            for (int i = 0; i < limit; i++) {
                JSONObject item = history.optJSONObject(i);
                if (item == null) continue;
                sb.append("· ").append(item.optString("at"))
                        .append("  心率 ").append(item.optInt("hr")).append(" bpm")
                        .append(" · HRV ").append(item.optInt("hrv"));
                if (item.optInt("qt") > 0) sb.append(" · QT ").append(item.optInt("qt")).append(" ms");
                sb.append("\n");
            }
            historyView.setText(sb.toString().trim());
        } catch (Exception ignored) {
        }
    }

    /** 自动把本次 ECG 结果与解读写入健康档案时间线（不需要用户点按钮）。 */
    private void saveEcgEvent(String interpretation) {
        String memberId = new SessionStore(this).memberId();
        if (memberId == null || memberId.isEmpty()) return;
        try {
            JSONObject payload = new JSONObject();
            payload.put("event_type", "ecg_measurement");
            payload.put("title", "单导联节律记录");
            String summary = (interpretation == null || interpretation.trim().isEmpty())
                    ? result.getText().toString() : interpretation.trim();
            payload.put("summary", summary.length() > 1900 ? summary.substring(0, 1900) : summary);
            payload.put("event_time", java.time.OffsetDateTime.now().format(
                    java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME));
            JSONObject details = new JSONObject();
            details.put("hr", lastHr);
            details.put("hrv", lastHrv);
            details.put("resp", lastResp);
            if (lastDiagnosis != null) {
                details.put("qt", lastDiagnosis.getQtTime());
                details.put("qrs", lastDiagnosis.getQrsTime());
                details.put("pwv", lastDiagnosis.getPwvMeanVal());
                details.put("st", lastDiagnosis.getStMeanAmp());
                JSONArray codes = new JSONArray();
                int[] raw = lastDiagnosis.getDiagnosis8();
                if (raw != null) for (int code : raw) if (code != 0) codes.put(code);
                details.put("codes", codes);
            }
            payload.put("details", details);
            payload.put("source_type", "device");
            payload.put("source_id", RingConnectionState.lastMac(this));
            new ApiClient(this).post("/api/v1/records/members/" + memberId + "/events", payload,
                    new ApiClient.JsonCallback() {
                        @Override public void onSuccess(JSONObject data) {
                        }
                        @Override public void onError(String message) {
                        }
                    });
        } catch (Exception ignored) {
        }
    }

    /** 把本次 ECG 的心率/HRV 同步到当前成员健康档案（复用智能穿戴设备上报链路）。 */
    private void uploadEcgToArchive(boolean quiet) {
        String mac = RingConnectionState.lastMac(this);
        if (mac == null || mac.isEmpty()) mac = new RingDeviceStore(this).mac();
        if (mac == null || mac.isEmpty()) {
            NativeUi.toast(this, "未找到已绑定设备，请先在智能穿戴设备页连接");
            return;
        }
        JSONArray metrics = new JSONArray();
        try {
            String now = java.time.OffsetDateTime.now().format(
                    java.time.format.DateTimeFormatter.ISO_OFFSET_DATE_TIME);
            if (lastHr > 0) {
                JSONObject m = new JSONObject();
                m.put("metric_type", "heart_rate");
                m.put("value", lastHr);
                m.put("unit", "bpm");
                m.put("start_at", now);
                m.put("source", "ecg_detect");
                metrics.put(m);
            }
            if (lastHrv > 0) {
                JSONObject m = new JSONObject();
                m.put("metric_type", "hrv");
                m.put("value", lastHrv);
                m.put("unit", "ms");
                m.put("start_at", now);
                m.put("source", "ecg_detect");
                metrics.put(m);
            }
            if (completedAt.isEmpty() || metrics.length() == 0) {
                NativeUi.toast(this, "暂无可同步的数据");
                return;
            }
            syncButton.setEnabled(false);
            syncButton.setText(UiTranslator.tr(EcgMeasureActivity.this, "正在同步…"));
            RingSyncManager.sync(this, mac, metrics, new RingSyncManager.Callback() {
                @Override public void onStatus(String message) { }
                @Override public void onSynced(String summary) {
                    runOnUiThread(() -> {
                        syncButton.setEnabled(true);
                        syncButton.setText(UiTranslator.tr(EcgMeasureActivity.this, "同步到健康档案"));
                        if (!quiet) NativeUi.toast(EcgMeasureActivity.this, "ECG 数据已同步到健康档案");
                    });
                }
                @Override public void onError(String message) {
                    runOnUiThread(() -> {
                        syncButton.setEnabled(true);
                        syncButton.setText(UiTranslator.tr(EcgMeasureActivity.this, "同步到健康档案"));
                        if (!quiet) NativeUi.toast(EcgMeasureActivity.this, "同步失败：" + message);
                    });
                }
            });
        } catch (Exception e) {
            if (!quiet) NativeUi.toast(this, "同步失败：" + e.getMessage());
        }
    }

    /** 调用后端「设备数据解读」专用接口（非诊断、独立提示词，不受中医问诊范围限制）。 */
    private void requestAiInterpretation(int hr, int hrv, int resp,
                                         com.veepoo.protocol.model.datas.EcgDiagnosis diagnosis) {
        JSONObject payload = new JSONObject();
        try {
            payload.put("device", currentDeviceLabel());
            payload.put("metric_name", "静息节律记录");
            if (hr > 0) payload.put("hr", hr);
            if (hrv > 0) payload.put("hrv", hrv);
            if (resp > 0) payload.put("resp", resp);
            if (diagnosis != null) {
                if (diagnosis.getQtTime() > 0) payload.put("qt", diagnosis.getQtTime());
                if (diagnosis.getQrsTime() > 0) payload.put("qrs", diagnosis.getQrsTime());
                if (diagnosis.getPwvMeanVal() > 0) payload.put("pwv", diagnosis.getPwvMeanVal());
                if (diagnosis.getStMeanAmp() != 0) payload.put("st", diagnosis.getStMeanAmp());
                JSONArray codes = new JSONArray();
                int[] raw = diagnosis.getDiagnosis8();
                if (raw != null) {
                    for (int code : raw) if (code != 0) codes.put(code);
                }
                payload.put("codes", codes);
            }
            payload.put("local_analysis", result.getText().toString());
            if (!completedAt.isEmpty()) payload.put("measured_at", completedAt);
            payload.put("lang", "zh-CN");
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/device-interpret", payload, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String text = data == null ? "" : data.optString("interpretation", "");
                boolean fallback = data != null && data.optBoolean("fallback", false);
                if (text.isEmpty()) text = "AI 解读暂不可用，请以上方本地分析为参考。";
                aiInterpretation = text;
                String shown = (fallback ? "（本地参考）" : "") + text;
                aiAnalysisView.setText(shown);
                if (analysisLoad != null) {
                    analysisLoad.succeed(getString(R.string.analysis_ecg_done));
                    analysisLoad = null;
                }
                if (lastAbnormal) {
                    status.setTextColor(NativeUi.color(EcgMeasureActivity.this, R.color.care_hermes_orange));
                }
                saveEcgEvent(text);
            }

            @Override public void onError(String message) {
                if (analysisLoad != null) {
                    analysisLoad.fail(getString(R.string.analysis_ecg_failed));
                    analysisLoad = null;
                }
                String localText = result.getText().toString();
                aiAnalysisView.setText("AI 解读服务暂时不可用（" + NativeUi.prettyError(message)
                        + "）。请以上方本地分析为参考；如有不适及时就医。");
                saveEcgEvent(localText);
            }
        });
    }

    /** YC 结果也走和 IZ18 相同的后端「AI 深度解读」接口，避免只有本地一行结果。 */
    private void requestYcAiInterpretation(int hr, int hrv, int qrsType, boolean afib) {
        JSONObject payload = new JSONObject();
        try {
            payload.put("device", currentDeviceLabel());
            payload.put("metric_name", qrsType == 14 ? "单导联心电（信号噪声较大）" : "单导联心电（YC AI）");
            if (hr > 0) payload.put("hr", hr);
            if (hrv > 0) payload.put("hrv", hrv);
            // 注意：后端 device-interpret 有 local-first 规则，传 local_analysis 会直接把它原样返回，
            // 用户看到的就是“本地一行结果冒充 AI 深度解读”。这里不传本地文本，强制走后端 LLM 深度解读。
            if (!completedAt.isEmpty()) payload.put("measured_at", completedAt);
            payload.put("lang", "zh-CN");
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/device-interpret", payload, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                String text = data == null ? "" : data.optString("interpretation", "");
                boolean fallback = data != null && data.optBoolean("fallback", false);
                if (text.isEmpty()) text = "AI 解读暂不可用，请以上方本地分析为参考。";
                aiInterpretation = text;
                aiAnalysisView.setText((fallback ? "（本地参考）" : "") + text);
                if (analysisLoad != null) {
                    analysisLoad.succeed(getString(R.string.analysis_ecg_done));
                    analysisLoad = null;
                }
                saveEcgEvent(text);
            }

            @Override public void onError(String message) {
                if (analysisLoad != null) {
                    analysisLoad.fail(getString(R.string.analysis_ecg_failed));
                    analysisLoad = null;
                }
                aiAnalysisView.setText("AI 解读服务暂时不可用（" + NativeUi.prettyError(message)
                        + "）。请以上方本地分析为参考；如有不适及时就医。");
            }
        });
    }

    private void startMeasure() {
        if (measuring) return;
        boolean ycReady = false;
        // 2026-12-12：只有"当前设备确实是玉成"才允许走 YC 链路。
        // 否则 IZ18/C16 只要残留过 YC 连接态就会被误派到 YC SDK，
        // 表现就是用户看到的「玉成设备重连失败（code=1）」。
        if (WearableProfiles.isYuchengDevice(this)) {
            try { ycReady = YCBTClient.connectState() == Constants.BLEState.ReadWriteOK; } catch (Throwable ignored) { }
        }
        if (!RingConnectionState.isConnected() && !ycReady) {
            status.setText(UiTranslator.tr(this, "设备未连接或 SDK 未初始化，无法测量。"));
            return;
        }
        if (analysisLoad != null) {
            analysisLoad.cancel();
            analysisLoad = null;
        }
        lastAbnormal = false;
        ycAiRequested = false;
        ycEcgResultAvailable = false;
        measuring = true;
        hasResult = false;
        samples = 0;
        lastHr = 0;
        lastHrv = 0;
        lastResp = 0;
        result.setText("");
        aiInterpretation = "";
        lastDiagnosis = null;
        if (aiAnalysisView != null) aiAnalysisView.setText("");
        if (waveform != null) waveform.clear();
        aiButton.setEnabled(false);
        live.setVisibility(android.view.View.VISIBLE);
        live.setText(UiTranslator.tr(EcgMeasureActivity.this, "等待设备数据…"));
        status.setText(UiTranslator.tr(EcgMeasureActivity.this, "正在测量，请保持静坐、不要说话…"));
        updateButtons();
        handler.removeCallbacks(timeout);
        handler.removeCallbacks(ycAiFallbackRunnable);
        handler.postDelayed(timeout, 90000);
        if (ycReady) {
            startYcEcg();
            return;
        }
        try {
            veepoo.startDetectECG(new IBleWriteResponse() {
                @Override public void onResponse(int code) {
                }
            }, true, listener);
        } catch (Throwable e) {
            String msg = e.getMessage() == null ? "" : e.getMessage();
            if (msg.contains("libnative-lib") || msg.contains("dlopen")) {
                stopMeasure("该设备 ECG 需要厂商原生库（libnative-lib.so），当前 SDK 包未包含，暂不可用");
            } else {
                stopMeasure("启动测量失败：" + msg);
            }
        }
    }

    /** 玉成 SDK 的实时数据走全局注册回调（appRegisterRealDataCallBack），不是 appEcgTestStart 的入参。 */
    private void handleYcRealData(int type, HashMap map) {
        android.util.Log.i("EcgYc", "real type=" + type + " map=" + map);
        if (map == null) return;
        Object dataTypeObj = map.get("dataType");
        int dataType = dataTypeObj instanceof Number ? ((Number) dataTypeObj).intValue() : type;
        if (type == 788 || dataType == 788) {
            Object ecg = map.get("EcgStatus");
            Object ppg = map.get("PPGStatus");
            runOnUiThread(() -> live.setText("ECG 接触状态 " + ecg + " · PPG " + ppg
                    + " · 请另一只手指贴紧戒指外侧保持不动"));
            return;
        }
        if (type == Constants.DATATYPE.Real_UploadECG
                || dataType == Constants.DATATYPE.Real_UploadECG) {
            Object data = map.get("data");
            if (data instanceof List) {
                List<Integer> list = (List<Integer>) data;
                int[] adc = new int[list.size()];
                for (int i = 0; i < adc.length; i++) {
                    Number n = list.get(i);
                    adc[i] = n == null ? 0 : n.intValue();
                }
                android.util.Log.i("EcgYc", "adc chunk=" + adc.length + " samples=" + ycSamples);
                runOnUiThread(() -> {
                    if (!measuring) return;
                    if (waveform != null && adc.length > 0) waveform.append(adc);
                    ycSamples += adc.length;
                    waveTitle.setText("实时心电图波形（采样 " + ycSamples + " 点 · " + currentDeviceLabel() + "）");
                    if (ycSamples >= 3000) stopMeasure("采集完成（" + ycSamples + " 点）");
                });
            }
        } else if (type == Constants.DATATYPE.Real_UploadECGHrv
                || dataType == Constants.DATATYPE.Real_UploadECGHrv) {
            Object v = map.get("data");
            if (v instanceof Number && ((Number) v).floatValue() > 0) {
                lastHrv = (int) ((Number) v).floatValue();
                runOnUiThread(() -> live.setText("心率 " + lastHr + " bpm · HRV " + lastHrv));
            }
        } else if (type == Constants.DATATYPE.Real_UploadBlood
                || dataType == Constants.DATATYPE.Real_UploadBlood) {
            Object hr = map.get("heartValue");
            Object hrv = map.get("hrv");
            if (hr instanceof Number && ((Number) hr).intValue() > 0) {
                lastHr = ((Number) hr).intValue();
            }
            if (hrv instanceof Number && ((Number) hrv).intValue() > 0) {
                lastHrv = ((Number) hrv).intValue();
            }
            runOnUiThread(() -> live.setText("心率 " + lastHr + " bpm · HRV " + lastHrv));
        }
    }

    /** 玉成 YC 设备的 ECG 链路与 Veepoo 不同：appEcgTestStart + Real_UploadECG 波形。 */
    private void startYcEcg() {
        ycEcg = true;
        ycSamples = 0;
        final String name = currentDeviceLabel();
        status.setText(UiTranslator.tr(EcgMeasureActivity.this,
                "正在测" + name + "心电，请把设备戴在手指上，另一只手指按住外侧金属电极…"));
        live.setText(UiTranslator.tr(EcgMeasureActivity.this, "等待" + name + " ECG 数据…"));
        try {
            // 厂商 Demo 强制要求：开始 ECG 前必须先清空命令队列，否则设备会继续发
            // 上一次会话的 End/Start 命令，实时波形回调不触发（实测 WaveUpload 只有 BLE 日志）。
            YCBTClient.resetQueue();
            // 只注册 appEcgTestStart 的 ECG 回调。YC SDK 对 type=1541 会同时派发
            // mBleRealDataResponse 和 mECGBleRealDataResponse；两个都注册会把同一包波形追加两遍，
            // 表现就是波形抖动/不稳。厂商 Demo 也只使用 appEcgTestStart 的第二个参数。
            YCBTClient.appEcgTestStart(new BleDataResponse() {
                @Override public void onDataResponse(int code, float ratio, HashMap resultMap) {
                    android.util.Log.i("EcgYc", "start code=" + code + " ratio=" + ratio + " map=" + resultMap);
                    if (code != Constants.CODE.Code_OK) {
                        runOnUiThread(() -> stopMeasure(currentDeviceLabel() + " ECG 启动失败 code=" + code));
                    }
                }
            }, new BleRealDataResponse() {
                @Override public void onRealDataResponse(int type, HashMap map) {
                    handleYcRealData(type, map);
                }
            });
        } catch (Throwable e) {
            stopMeasure(currentDeviceLabel() + " ECG 启动失败：" + e.getClass().getSimpleName());
        }
    }

    private void stopYcEcg() {
        try {
            YCBTClient.appEcgTestEnd(new BleDataResponse() {
                @Override public void onDataResponse(int code, float ratio, HashMap resultMap) {
                    android.util.Log.i("EcgYc", "end code=" + code + " samples=" + ycSamples);
                    if (code == Constants.CODE.Code_OK && ycSamples > 0) requestYcAiDiagnosis();
                }
            });
        } catch (Throwable ignored) {
        }
    }

    /** 采集结束后用 YC AITools 生成心电结果；仅作趋势参考，不替代医院诊断。 */
    private void requestYcAiDiagnosis() {
        if (ycAiRequested) return;
        ycAiRequested = true;
        status.setText(UiTranslator.tr(EcgMeasureActivity.this, "采集完成，正在解析心电结果…"));
        handler.removeCallbacks(ycAiFallbackRunnable);
        handler.postDelayed(ycAiFallbackRunnable, 2500);
        // AITools.getAIDiagnosisResult 可能阻塞在 native 算法里；绝不能在主线程调用，
        // 否则“正在解析…”会冻结，连 2.5s 超时都跑不到。
        new Thread(() -> {
        try {
            AITools.getInstance().getAIDiagnosisResult(new BleAIDiagnosisResponse() {
                @Override public void onAIDiagnosisResponse(AIDataBean bean) {
                    if (bean == null) {
                        android.util.Log.w("EcgYc", "AI diagnosis null");
                        handler.removeCallbacks(ycAiFallbackRunnable);
                        ycAiRequested = false;
                        runOnUiThread(() -> showYcAiFallback());
                        return;
                    }
                    handler.removeCallbacks(ycAiFallbackRunnable);
                    runOnUiThread(() -> {
                        handler.removeCallbacks(ycAiFallbackRunnable);
                        lastHr = bean.heart;
                        int hrv = 0;
                        try { hrv = AITools.getInstance().getHRV(); } catch (Throwable ignored) { }
                        lastHrv = hrv;
                        String rhythm;
                        if (bean.qrstype == 1) {
                            rhythm = "节律未见明显异常";
                        } else if (bean.qrstype == 14) {
                            rhythm = "信号噪声较大（qrstype=14），无法可靠判断节律，请重新测量";
                        } else {
                            rhythm = "节律需关注（qrstype=" + bean.qrstype + "）";
                        }
                        String afib = bean.is_atrial_fibrillation ? "房颤提示：是" : "房颤提示：否";
                        result.setText("YC 心电分析：心率 " + lastHr + " bpm · " + rhythm + " · " + afib
                                + "\n仅作趋势参考，不能替代医院心电图与医生诊断。");
                        String hrvLabel = hrv > 0 ? hrv + ""
                                : (WearableProfiles.supports(EcgMeasureActivity.this, "hrv") ? "--" : "设备不支持");
                        live.setText("心率 " + lastHr + " bpm · HRV " + hrvLabel);
                        hasResult = true;
                        ycEcgResultAvailable = true;
                        ycQrsType = bean.qrstype;
                        ycAtrialFibrillation = bean.is_atrial_fibrillation;
                        completedAt = new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm",
                                java.util.Locale.CHINA).format(new java.util.Date());
                        aiButton.setEnabled(true);
                        // 与 IZ18 保持一致：报告/同步按钮在结果出来后必须可用，不能只禁用。
                        reportButton.setEnabled(true);
                        syncButton.setEnabled(true);
                        syncButton.setText(UiTranslator.tr(EcgMeasureActivity.this, "同步到健康档案"));
                        status.setText(UiTranslator.tr(EcgMeasureActivity.this, "采集完成，心电分析结果已生成"));
                        updateButtons();
                        // 与 IZ18 一致：结果出来后自动请求 AI 深度解读，而不是只显示本地结果。
                        analysisLoad = AnalysisProgress.start(status, getString(R.string.analysis_ecg_ai));
                        requestYcAiInterpretation(lastHr, lastHrv, bean.qrstype, bean.is_atrial_fibrillation);
                        android.util.Log.i("EcgYc", "AI result heart=" + lastHr + " qrs=" + bean.qrstype
                                + " afib=" + bean.is_atrial_fibrillation + " hrv=" + hrv);
                    });
                }
            });
        } catch (Throwable e) {
            android.util.Log.w("EcgYc", "AI diagnosis failed: " + e.getMessage());
        }
        }, "yc-ecg-ai").start();
    }

    /** AI 异步回调丢失/采样不足时的兜底，避免采集完成后页面无任何结果。 */
    private void showYcAiFallback() {
        if (hasResult) return;
        ycAiRequested = false;
        handler.removeCallbacks(ycAiFallbackRunnable);
        result.setText("采集完成，但 YC AI 未返回可解析结果（采样 " + ycSamples + " 点）。"
                + "\n请重新测量，保持戒指佩戴、另一只手指贴紧外侧电极 60 秒。"
                + "\n结果仅作趋势参考，不能替代医院心电图与医生诊断。");
        status.setText(UiTranslator.tr(EcgMeasureActivity.this, "采集完成，AI 解析未返回结果"));
        updateButtons();
    }

    private void stopMeasure(String message) {
        if (!measuring && "已停止".equals(message)) return;
        if (ycEcg) {
            ycEcg = false;
            stopYcEcg();
            // appEcgTestEnd 的回调不保证一定回；独立兜底触发 AI 解析，避免“采集完成无结果”。
            final int collected = ycSamples;
            handler.postDelayed(() -> {
                if (collected > 0 && !hasResult) requestYcAiDiagnosis();
            }, 900);
        }
        measuring = false;
        handler.removeCallbacks(timeout);
        status.setText(message);
        updateButtons();
        try {
            if (veepoo != null) {
                veepoo.stopDetectECG(new IBleWriteResponse() {
                    @Override public void onResponse(int code) {
                    }
                }, true, listener);
            }
        } catch (Throwable ignored) {
        }
    }

    private void updateButtons() {
        boolean connected = RingConnectionState.isConnected();
        try { connected = connected || YCBTClient.connectState() == Constants.BLEState.ReadWriteOK; } catch (Throwable ignored) { }
        startButton.setEnabled(connected && !measuring);
        startButton.setText(measuring ? "测量中…" : (hasResult ? "重新测量" : "开始测量"));
        stopButton.setText(measuring ? "停止" : "停止");
        stopButton.setEnabled(measuring);
    }

    @Override
    protected void onResume() {
        super.onResume();
        // 心电测量期间禁止 RingAutoSync 后台连设备/发命令，避免打断 ECG 实时波形。
        // 2026-12-12：这里必须是"独占 BLE"而不是普通页面可见——ECG 有实时音频流/波形回调，
        // 期间任何并发 BLE 指令都会丢帧；而普通设备页只做 90 秒短时让路。
        RingAutoSync.setBleExclusive(true);
        updateButtons();
    }

    @Override
    protected void onPause() {
        // 释放独占：离开心电页后自动同步必须立即恢复，否则用户一整天不同步。
        RingAutoSync.setBleExclusive(false);
        super.onPause();
    }

    @Override
    protected void onDestroy() {
        if (analysisLoad != null) {
            analysisLoad.cancel();
            analysisLoad = null;
        }
        handler.removeCallbacks(timeout);
        if (measuring) stopMeasure("已停止");
        super.onDestroy();
    }
}
