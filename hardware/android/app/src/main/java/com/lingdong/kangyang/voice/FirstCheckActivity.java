package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.graphics.Matrix;
import android.hardware.Camera;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.Build;
import android.speech.tts.TextToSpeech;
import android.util.Base64;
import android.util.Log;
import android.view.Gravity;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ProgressBar;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.ContextCompat;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.card.MaterialCardView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.util.Locale;

/**
 * 今日首检：小安引导拍正面照 + 舌照 → 分析 → 今日注意事项。
 *
 * 2026-12-06 用户反馈修正：
 * 1. 打开不能立刻拍：等相机预览就绪，先语音+倒计时（面 5 秒、舌 5 秒），有节奏地拍；
 * 2. 第二张没拍完不能说完成：面拍完先重新起预览，再倒计时拍舌；
 * 3. 照片必须是正面正位：按 EXIF/前置相机方向旋转后再上传。
 */
public class FirstCheckActivity extends BaseActivity implements SurfaceHolder.Callback {
    private static final String TAG = "FirstCheck";
    private static final int REQ_CAMERA = 9101;
    private static final int PREP_SECONDS = 5;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private TextToSpeech tts;
    private boolean ttsReady;
    private String pendingSpeech;

    private TextView status;
    private TextView progressText;
    private ProgressBar progressBar;
    private final android.os.Handler progressHandler = new android.os.Handler(Looper.getMainLooper());
    private int progressValue = 0;
    private BroadcastReceiver bgReceiver;
    private TextView countdown;
    private TextView resultSummary;
    private TextView photoHint;
    private LinearLayout resultBox;
    private ImageView facePreview;
    private ImageView resultFace;
    private ImageView resultTongue;
    private LinearLayout historyBox;
    private MaterialButton retryButton;
    private MaterialButton actionPrimary;
    private MaterialButton actionRetake;
    private MaterialButton startButton;
    private LinearLayout actionRow;
    private MaterialButton backToToday;
    private SurfaceView surface;
    private FrameLayout previewBox;

    private Camera camera;
    private int cameraOrientation = 270;
    private boolean surfaceReady;
    private boolean previewStarted;
    private boolean surfaceCallbackAdded;
    private byte[] faceBytes;
    private byte[] tongueBytes;
    private boolean capturing;
    private boolean busy;
    private String memberId = "";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        memberId = new SessionStore(this).memberId();

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(dp(18), dp(14), dp(18), dp(24));

        LinearLayout header = NativeUi.row(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        MaterialButton back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        header.addView(back);
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(10), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "DAILY FIRST CHECK"));
        titles.addView(NativeUi.title(this, "今日首检"));
        header.addView(titles, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);

        status = NativeUi.body(this, "正在准备相机，请稍等…");
        status.setPadding(0, dp(10), 0, dp(6));
        root.addView(status);

        progressText = NativeUi.body(this, "");
        progressText.setVisibility(View.GONE);
        progressText.setPadding(0, dp(4), 0, 0);
        root.addView(progressText);
        progressBar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        progressBar.setMax(100);
        progressBar.setProgress(0);
        progressBar.setVisibility(View.GONE);
        root.addView(progressBar, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(8)));

        previewBox = new FrameLayout(this);
        previewBox.setBackground(NativeUi.rounded(this, 0xFF1B2030, 18));
        surface = new SurfaceView(this);
        surface.getHolder().addCallback(this);
        previewBox.addView(surface, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        facePreview = new ImageView(this);
        facePreview.setVisibility(View.GONE);
        previewBox.addView(facePreview, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        countdown = NativeUi.text(this, "", 54, Color.WHITE, true);
        countdown.setGravity(Gravity.CENTER);
        previewBox.addView(countdown, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        root.addView(previewBox, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(360)));
        previewBox.setVisibility(View.GONE);

        startButton = NativeUi.primaryButton(this, "开始首检");
        startButton.setOnClickListener(v -> {
            startButton.setVisibility(View.GONE);
            previewBox.setVisibility(View.VISIBLE);
            previewBox.setAlpha(1f);
            status.setText(UiTranslator.tr(FirstCheckActivity.this, "正在准备相机，请稍等…"));
            ensureCameraPermission();
        });
        LinearLayout.LayoutParams startLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        startLp.topMargin = dp(10);
        root.addView(startButton, startLp);

        retryButton = NativeUi.primaryButton(this, "重新开始");
        retryButton.setVisibility(View.GONE);
        retryButton.setOnClickListener(v -> restart());
        LinearLayout.LayoutParams retryLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        retryLp.topMargin = dp(10);
        root.addView(retryButton, retryLp);

        // 按用户要求：每张照片拍完都要人工确认（下一步/提交 或 重拍），不再自动连拍。
        actionRow = NativeUi.row(this);
        actionRow.setVisibility(View.GONE);
        actionPrimary = NativeUi.primaryButton(this, "下一步");
        actionPrimary.setLayoutParams(new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        actionRetake = NativeUi.ghostButton(this, "重拍");
        LinearLayout.LayoutParams retakeLp = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        retakeLp.leftMargin = dp(10);
        actionRetake.setLayoutParams(retakeLp);
        actionRow.addView(actionPrimary);
        actionRow.addView(actionRetake);
        LinearLayout.LayoutParams actionLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionLp.topMargin = dp(10);
        root.addView(actionRow, actionLp);

        resultBox = NativeUi.column(this);
        resultBox.setVisibility(View.GONE);
        MaterialCardView card = NativeUi.card(this);
        LinearLayout body = NativeUi.column(this);
        body.setPadding(dp(16), dp(14), dp(16), dp(14));
        body.addView(NativeUi.sectionTitle(this, "今日首检结果"));
        resultSummary = NativeUi.body(this, "");
        resultSummary.setPadding(0, dp(8), 0, dp(8));
        body.addView(resultSummary);
        LinearLayout photos = NativeUi.row(this);
        resultFace = new ImageView(this);
        resultFace.setAdjustViewBounds(true);
        resultFace.setLayoutParams(new LinearLayout.LayoutParams(0, dp(160), 1f));
        resultTongue = new ImageView(this);
        resultTongue.setAdjustViewBounds(true);
        resultTongue.setLayoutParams(new LinearLayout.LayoutParams(0, dp(160), 1f));
        photos.addView(resultFace);
        photos.addView(resultTongue);
        body.addView(photos);
        photoHint = NativeUi.body(this, "");
        photoHint.setVisibility(View.GONE);
        body.addView(photoHint);
        resultFace.setOnClickListener(v -> openPhoto(resultFace));
        resultTongue.setOnClickListener(v -> openPhoto(resultTongue));
        card.addView(body);
        resultBox.addView(card);

        // 历史首检独立成卡：进入页面即可看到，点日期看完整结果。
        MaterialCardView historyCard = NativeUi.card(this);
        LinearLayout historyBody = NativeUi.column(this);
        historyBody.setPadding(dp(16), dp(12), dp(16), dp(12));
        historyBody.addView(NativeUi.sectionTitle(this, "历史首检"));
        historyBox = NativeUi.column(this);
        historyBody.addView(historyBox);
        historyCard.addView(historyBody);
        LinearLayout.LayoutParams historyLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        historyLp.topMargin = dp(10);
        root.addView(resultBox);
        root.addView(historyCard, historyLp);

        // 历史详情里返回今日
        backToToday = NativeUi.ghostButton(this, "回到今日");
        backToToday.setOnClickListener(v -> {
            resultBox.setVisibility(View.GONE);
            startButton.setVisibility(View.VISIBLE);
            actionRow.setVisibility(View.GONE);
            status.setText(UiTranslator.tr(FirstCheckActivity.this, "准备好了就点「开始首检」。小安会先帮您拍正面照，再拍舌照，每张中间都会倒计时。"));
        });
        LinearLayout.LayoutParams backLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        backLp.topMargin = dp(8);
        root.addView(backToToday, backLp);
        backToToday.setVisibility(View.GONE);

        setContentView(NativeUi.scroll(this, root));
        initTts();
        loadHistory();
        status.setText(UiTranslator.tr(FirstCheckActivity.this, "准备好了就点「开始首检」。小安会先帮您拍正面照，再拍舌照，每张中间都会倒计时。"));
    }

    @Override
    protected void onStart() {
        super.onStart();
        registerBgReceiver();
        showPendingBackgroundResult();
        if (FirstCheckAnalysisService.isRunning()) {
            busy = true;
            status.setText(UiTranslator.tr(FirstCheckActivity.this,
                    "首检正在后台分析，可以离开此页面，回来即可查看结果。"));
            startProgress("正在后台分析", 20);
        }
    }

    @Override
    protected void onStop() {
        if (bgReceiver != null) {
            try { unregisterReceiver(bgReceiver); } catch (Throwable ignored) {}
            bgReceiver = null;
        }
        super.onStop();
    }

    private void showPendingBackgroundResult() {
        try {
            android.content.SharedPreferences prefs =
                    getSharedPreferences(FirstCheckAnalysisService.PREFS, MODE_PRIVATE);
            long at = prefs.getLong(FirstCheckAnalysisService.KEY_AT, 0L);
            if (at <= 0 || System.currentTimeMillis() - at > 24L * 3600L * 1000L) return;
            boolean ok = prefs.getBoolean(FirstCheckAnalysisService.EXTRA_OK, false);
            String message = prefs.getString(FirstCheckAnalysisService.EXTRA_MESSAGE, "");
            if (!ok) {
                if (!message.isEmpty()) status.setText(message);
                return;
            }
            String json = prefs.getString(FirstCheckAnalysisService.KEY_RESULT, "");
            if (!json.isEmpty()) {
                busy = false;
                showResult(new JSONObject(json));
                status.setText("首检完成");
                prefs.edit().putLong(FirstCheckAnalysisService.KEY_AT, 0L).apply();
            }
        } catch (Throwable ignored) {
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        loadHistory();
    }

    private void initTts() {
        try {
            tts = new TextToSpeech(this, code -> {
                if (code == TextToSpeech.SUCCESS && tts != null) {
                    tts.setLanguage(Locale.CHINA);
                    ttsReady = true;
                    if (pendingSpeech != null) {
                        speak(pendingSpeech);
                        pendingSpeech = null;
                    }
                }
            });
        } catch (Throwable ignored) {
        }
    }

    private void speak(String text) {
        if (text == null || text.isEmpty()) return;
        if (!ttsReady || tts == null) {
            pendingSpeech = text;
            return;
        }
        try {
            tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "first-check");
        } catch (Throwable ignored) {
        }
    }

    private void ensureCameraPermission() {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA)
                == PackageManager.PERMISSION_GRANTED) {
            openCamera();
        } else {
            requestPermissions(new String[]{Manifest.permission.CAMERA}, REQ_CAMERA);
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(requestCode, permissions, results);
        if (requestCode == REQ_CAMERA) {
            if (results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED) {
                openCamera();
            } else {
                status.setText(UiTranslator.tr(FirstCheckActivity.this, "没有相机权限，无法做首检。请到系统设置里允许相机。"));
                retryButton.setVisibility(View.VISIBLE);
            }
        }
    }

    private void openCamera() {
        if (camera != null) {
            maybeBeginFlow();
            return;
        }
        try {
            int index = -1;
            Camera.CameraInfo info = new Camera.CameraInfo();
            for (int i = 0; i < Camera.getNumberOfCameras(); i++) {
                Camera.getCameraInfo(i, info);
                if (info.facing == Camera.CameraInfo.CAMERA_FACING_FRONT) {
                    index = i;
                    break;
                }
            }
            camera = Camera.open(index >= 0 ? index : 0);
            // 记录摄像头自然方向，用于把 JPEG 转正（前置常见 270）。
            Camera.getCameraInfo(index >= 0 ? index : 0, info);
            cameraOrientation = info.orientation;
            camera.setDisplayOrientation(90);
            if (surfaceReady) {
                startPreview();
            }
            status.setText(UiTranslator.tr(FirstCheckActivity.this, "相机已就绪，正在准备…"));
        } catch (Throwable exc) {
            Log.w(TAG, "open camera failed: " + exc.getMessage());
            status.setText(UiTranslator.tr(FirstCheckActivity.this, "相机打开失败，请检查相机权限或关闭其它占用相机的应用。"));
            retryButton.setVisibility(View.VISIBLE);
            camera = null;
        }
    }

    private void startPreview() {
        if (camera == null) return;
        try {
            camera.setPreviewDisplay(surface.getHolder());
            camera.startPreview();
            previewStarted = true;
            // 预览真正起来了才允许开始倒计时，避免“打开就拍”。
            handler.post(this::maybeBeginFlow);
        } catch (Throwable exc) {
            Log.w(TAG, "start preview failed: " + exc.getMessage());
        }
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {
        surfaceReady = true;
        if (camera != null && !previewStarted) startPreview();
        maybeBeginFlow();
    }

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        surfaceReady = false;
        previewStarted = false;
    }

    /** 预览真正起来才开始；避免“打开就拍”。 */
    private void maybeBeginFlow() {
        if (!previewStarted || busy) return;
        beginFaceStep();
    }

    private void beginFaceStep() {
        busy = true;
        faceBytes = null;
        tongueBytes = null;
        capturing = false;
        resultBox.setVisibility(View.GONE);
        retryButton.setVisibility(View.GONE);
        actionRow.setVisibility(View.GONE);
        previewBox.setVisibility(View.VISIBLE);
        facePreview.setVisibility(View.GONE);
        status.setText(UiTranslator.tr(FirstCheckActivity.this, "请站好，正对镜头，保持不动。倒计时结束后拍正面照。"));
        speak("请站好，正对镜头，保持不动。五秒后拍照。");
        handler.postDelayed(() -> countdown(PREP_SECONDS, () -> capture("face")), 800);
    }

    private void beginTongueStep() {
        actionRow.setVisibility(View.GONE);
        previewBox.setVisibility(View.VISIBLE);
        facePreview.setVisibility(View.GONE);
        if (camera == null) {
            openCamera();
        } else {
            startPreview();
        }
        status.setText(UiTranslator.tr(FirstCheckActivity.this, "正面照已拍好。请伸出舌头，注意光线，倒计时结束后拍舌照。"));
        speak("很好。请伸出舌头，注意光线。五秒后拍舌照。");
        handler.postDelayed(() -> countdown(PREP_SECONDS, () -> capture("tongue")), 1000);
    }

    private void showActions(String primaryText, Runnable onPrimary, Runnable onRetake) {
        actionPrimary.setText(primaryText);
        actionPrimary.setOnClickListener(v -> {
            actionRow.setVisibility(View.GONE);
            onPrimary.run();
        });
        actionRetake.setOnClickListener(v -> {
            actionRow.setVisibility(View.GONE);
            onRetake.run();
        });
        actionRow.setVisibility(View.VISIBLE);
    }

    private void countdown(int seconds, Runnable onFinish) {
        countdown.setVisibility(View.VISIBLE);
        final int[] left = {seconds};
        countdown.setText(String.valueOf(left[0]));
        handler.postDelayed(new Runnable() {
            @Override public void run() {
                if (isFinishing() || isDestroyed()) return;
                left[0]--;
                if (left[0] > 0) {
                    countdown.setText(String.valueOf(left[0]));
                    speakNumber(left[0]);
                    handler.postDelayed(this, 1000);
                } else {
                    countdown.setText("");
                    countdown.setVisibility(View.GONE);
                    // 必须等“一”真的播完再拍，否则用户会觉得 3、2、1 没说完就拍了。
                    waitSpeechIdleThen(onFinish);
                }
            }
        }, 1000);
    }

    private void speakNumber(int number) {
        if (!ttsReady || tts == null) return;
        String text = number == 3 ? "三" : number == 2 ? "二" : number == 1 ? "一" : String.valueOf(number);
        try {
            tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "count");
        } catch (Throwable ignored) {
        }
    }

    /** 等 TTS 不再发声（最多 2.5 秒），再延迟 350ms 执行抓拍。 */
    private void waitSpeechIdleThen(Runnable action) {
        if (!ttsReady || tts == null) {
            handler.postDelayed(action, 400);
            return;
        }
        final long deadline = System.currentTimeMillis() + 2500;
        Runnable check = new Runnable() {
            @Override public void run() {
                boolean speaking = false;
                try {
                    speaking = tts.isSpeaking();
                } catch (Throwable ignored) {
                }
                if (!speaking || System.currentTimeMillis() > deadline) {
                    handler.postDelayed(action, 350);
                } else {
                    handler.postDelayed(this, 120);
                }
            }
        };
        handler.postDelayed(check, 100);
    }

    private void capture(String kind) {
        if (camera == null) {
            status.setText(UiTranslator.tr(FirstCheckActivity.this, "相机未就绪，请点“重新开始”。"));
            retryButton.setVisibility(View.VISIBLE);
            busy = false;
            return;
        }
        if (capturing) return;
        capturing = true;
        try {
            camera.takePicture(null, null, (data, cam) -> {
                capturing = false;
                if (data == null) {
                    status.setText(UiTranslator.tr(FirstCheckActivity.this, "拍照失败，请点“重新开始”再试一次。"));
                    retryButton.setVisibility(View.VISIBLE);
                    busy = false;
                    return;
                }
                if ("face".equals(kind)) {
                    faceBytes = rotateAndCompress(data);
                    showPreview(faceBytes);
                    status.setText(UiTranslator.tr(FirstCheckActivity.this, "正面照已拍好。请看一下是否正位；确认点“下一步”，不满意点“重拍”。"));
                    speak("正面照已拍好。请点下一步拍舌照，或者点重拍。");
                    showActions("下一步", this::beginTongueStep, this::beginFaceStep);
                } else {
                    tongueBytes = rotateAndCompress(data);
                    showPreview(tongueBytes);
                    status.setText(UiTranslator.tr(FirstCheckActivity.this, "舌照已拍好。请确认；点“提交”开始分析，不满意点“重拍”。"));
                    speak("舌照已拍好。请点提交开始分析，或者点重拍。");
                    showActions("提交", this::submitNow, this::beginTongueStep);
                }
            });
        } catch (Throwable exc) {
            capturing = false;
            Log.w(TAG, "capture failed: " + exc.getMessage());
            status.setText("拍照失败：" + exc.getMessage());
            retryButton.setVisibility(View.VISIBLE);
            busy = false;
        }
    }

    private void showPreview(byte[] data) {
        Bitmap bitmap = BitmapFactory.decodeByteArray(data, 0, data.length);
        if (bitmap != null) {
            facePreview.setImageBitmap(bitmap);
            facePreview.setVisibility(View.VISIBLE);
        }
    }

    /** 按 EXIF 方向把照片转正；没有 EXIF 时按前置相机竖拍兜底转 90°。 */
    private byte[] rotateAndCompress(byte[] data) {
        try {
            Bitmap source = BitmapFactory.decodeByteArray(data, 0, data.length);
            if (source == null) return data;
            int degrees = exifDegrees(data);
            if (degrees == 0) {
                // 真机实测：JPEG 已经是竖图但上下颠倒（无 EXIF）→ 转 180；
                // 横图（传感器原始方向）→ 按摄像头自然方向转。
                degrees = source.getHeight() >= source.getWidth() ? 180 : cameraOrientation;
            }
            Log.i(TAG, "rotate raw=" + source.getWidth() + "x" + source.getHeight()
                    + " applied=" + degrees);
            if (degrees != 0) {
                Matrix matrix = new Matrix();
                matrix.postRotate(degrees);
                Bitmap rotated = Bitmap.createBitmap(source, 0, 0,
                        source.getWidth(), source.getHeight(), matrix, true);
                if (rotated != source) source = rotated;
            }
            int max = 1024;
            int larger = Math.max(source.getWidth(), source.getHeight());
            if (larger > max) {
                float scale = max / (float) larger;
                source = Bitmap.createScaledBitmap(source,
                        Math.round(source.getWidth() * scale),
                        Math.round(source.getHeight() * scale), true);
            }
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            source.compress(Bitmap.CompressFormat.JPEG, 82, out);
            return out.toByteArray();
        } catch (Throwable ignored) {
            return data;
        }
    }

    private int exifDegrees(byte[] data) {
        try (java.io.ByteArrayInputStream in = new java.io.ByteArrayInputStream(data)) {
            android.media.ExifInterface exif = new android.media.ExifInterface(in);
            int orientation = exif.getAttributeInt(android.media.ExifInterface.TAG_ORIENTATION,
                    android.media.ExifInterface.ORIENTATION_NORMAL);
            switch (orientation) {
                case android.media.ExifInterface.ORIENTATION_ROTATE_90:
                    return 90;
                case android.media.ExifInterface.ORIENTATION_ROTATE_180:
                    return 180;
                case android.media.ExifInterface.ORIENTATION_ROTATE_270:
                    return 270;
                default:
                    break;
            }
        } catch (Throwable ignored) {
        }
        return 0;
    }

    private void submitNow() {
        releaseCamera();
        previewBox.setVisibility(View.GONE);
        status.setText(UiTranslator.tr(FirstCheckActivity.this, "首检分析已开始，可以离开此页面，回来即可查看结果。"));
        speak("首检分析已开始。您可以离开这个页面，回来就能看到结果。");
        busy = true;
        startProgress("正在上传照片", 8);
        String face = writeTemp(faceBytes, "first_check_face.jpg");
        String tongue = writeTemp(tongueBytes, "first_check_tongue.jpg");
        if (face.isEmpty() || tongue.isEmpty()) {
            busy = false;
            stopProgress("照片保存失败，请重新拍照");
            retryButton.setVisibility(View.VISIBLE);
            return;
        }
        Intent intent = new Intent(this, FirstCheckAnalysisService.class)
                .setAction(FirstCheckAnalysisService.ACTION_START)
                .putExtra(FirstCheckAnalysisService.EXTRA_FACE, face)
                .putExtra(FirstCheckAnalysisService.EXTRA_TONGUE, tongue)
                .putExtra(FirstCheckAnalysisService.EXTRA_MEMBER, memberId);
        try {
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent);
            else startService(intent);
        } catch (Throwable exc) {
            busy = false;
            stopProgress("后台分析启动失败，请重试");
            retryButton.setVisibility(View.VISIBLE);
        }
    }

    private String writeTemp(byte[] data, String name) {
        if (data == null || data.length == 0) return "";
        try {
            File file = new File(getCacheDir(), name);
            try (FileOutputStream out = new FileOutputStream(file)) {
                out.write(data);
            }
            return file.getAbsolutePath();
        } catch (Throwable exc) {
            return "";
        }
    }

    private void startProgress(String phase, int base) {
        progressValue = Math.max(progressValue, base);
        progressBar.setVisibility(View.VISIBLE);
        progressText.setVisibility(View.VISIBLE);
        progressBar.setProgress(progressValue);
        progressText.setText(phase + " " + progressValue + "%");
        progressHandler.removeCallbacksAndMessages(null);
        progressHandler.postDelayed(new Runnable() {
            @Override public void run() {
                if (!busy) return;
                if (progressValue < 90) {
                    progressValue += progressValue < 50 ? 3 : 1;
                    progressBar.setProgress(progressValue);
                    String label = progressValue < 35 ? "正在分析正面照"
                            : progressValue < 65 ? "正在分析舌照" : "正在结合健康档案";
                    progressText.setText(label + " " + progressValue + "%");
                }
                progressHandler.postDelayed(this, 600);
            }
        }, 600);
    }

    private void stopProgress(String message) {
        progressHandler.removeCallbacksAndMessages(null);
        progressBar.setVisibility(View.GONE);
        progressText.setVisibility(View.GONE);
        if (message != null && !message.isEmpty()) status.setText(message);
    }

    private void registerBgReceiver() {
        if (bgReceiver != null) return;
        bgReceiver = new BroadcastReceiver() {
            @Override public void onReceive(Context context, Intent intent) {
                if (intent == null) return;
                boolean ok = intent.getBooleanExtra(FirstCheckAnalysisService.EXTRA_OK, false);
                String message = intent.getStringExtra(FirstCheckAnalysisService.EXTRA_MESSAGE);
                if (!ok) {
                    busy = false;
                    stopProgress(message == null ? "首检分析失败，请稍后重试" : message);
                    retryButton.setVisibility(View.VISIBLE);
                    return;
                }
                busy = false;
                progressValue = 100;
                progressBar.setProgress(100);
                progressText.setText("分析完成 100%");
                progressHandler.postDelayed(() -> stopProgress("首检完成"), 500);
                try {
                    String json = intent.getStringExtra(FirstCheckAnalysisService.KEY_RESULT);
                    if (json != null && !json.isEmpty()) {
                        showResult(new JSONObject(json));
                        speak("首检完成。今天要注意的事项已经写在结果里了。");
                        loadHistory();
                    }
                } catch (Throwable ignored) {
                }
            }
        };
        IntentFilter filter = new IntentFilter(FirstCheckAnalysisService.ACTION_RESULT);
        // 2026-12-11：统一走 ContextCompat，避免低版本分支缺少
        // RECEIVER_NOT_EXPORTED 导致 Android 14+ 抛 SecurityException。
        androidx.core.content.ContextCompat.registerReceiver(
                this, bgReceiver, filter,
                androidx.core.content.ContextCompat.RECEIVER_NOT_EXPORTED);
    }

    private void analyze() {
        if (busy) return;
        busy = true;
        JSONObject body = new JSONObject();
        try {
            body.put("face_image", "data:image/jpeg;base64," + Base64.encodeToString(faceBytes, Base64.NO_WRAP));
            body.put("tongue_image", "data:image/jpeg;base64," + Base64.encodeToString(tongueBytes, Base64.NO_WRAP));
            if (memberId != null && !memberId.isEmpty()) body.put("member_id", memberId);
        } catch (Exception ignored) {
        }
        new ApiClient(this).post("/api/v1/first-check/analyze", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                busy = false;
                JSONObject payload = data == null ? null : data.optJSONObject("Data");
                if (payload == null) payload = data;
                if (payload == null) {
                    status.setText(UiTranslator.tr(FirstCheckActivity.this, "首检没有返回结果，请稍后再试。"));
                    retryButton.setVisibility(View.VISIBLE);
                    return;
                }
                showResult(payload);
                speak("首检完成。今天要注意的事项已经写在结果里了。");
                loadHistory();
            }

            @Override public void onError(String message) {
                busy = false;
                status.setText("首检分析失败：" + NativeUi.prettyError(message));
                retryButton.setVisibility(View.VISIBLE);
            }
        });
    }

    /** 打开某天的完整首检结果（摘要 + 两张照片）。 */
    private void showHistory(JSONObject item, String date) {
        if (item == null) return;
        previewBox.setVisibility(View.GONE);
        startButton.setVisibility(View.GONE);
        actionRow.setVisibility(View.GONE);
        resultBox.setVisibility(View.VISIBLE);
        backToToday.setVisibility(View.VISIBLE);
        status.setText("历史首检 · " + date);
        resultSummary.setText(item.optString("summary", ""));
        resultFace.setImageDrawable(null);
        resultTongue.setImageDrawable(null);
        JSONObject images = item.optJSONObject("images");
        String face = images == null ? "" : images.optString("face", "");
        String tongue = images == null ? "" : images.optString("tongue", "");
        if (!face.isEmpty()) MediaImageLoader.load(this, resultFace, face, 640);
        if (!tongue.isEmpty()) MediaImageLoader.load(this, resultTongue, tongue, 640);
        if (face.isEmpty() && tongue.isEmpty()) {
            photoHint.setText(UiTranslator.tr(FirstCheckActivity.this, "这条记录没有保存照片（旧记录或照片已清理）。"));
            photoHint.setVisibility(View.VISIBLE);
        } else {
            photoHint.setVisibility(View.GONE);
            handler.postDelayed(() -> {
                if (isFinishing() || isDestroyed()) return;
                if (resultFace.getDrawable() == null && resultTongue.getDrawable() == null) {
                    photoHint.setText(UiTranslator.tr(FirstCheckActivity.this, "照片加载失败或已被清理，可重拍一次保留新照片。"));
                    photoHint.setVisibility(View.VISIBLE);
                }
            }, 2500);
        }
    }

    /** 点照片全屏查看，再点一下关闭。 */
    private void openPhoto(ImageView source) {
        if (source.getDrawable() == null) return;
        android.app.Dialog dialog = new android.app.Dialog(this, android.R.style.Theme_Black_NoTitleBar_Fullscreen);
        FrameLayout container = new FrameLayout(this);
        container.setBackgroundColor(Color.BLACK);
        ImageView view = new ImageView(this);
        view.setScaleType(ImageView.ScaleType.FIT_CENTER);
        try {
            view.setImageDrawable(source.getDrawable());
        } catch (Throwable ignored) {
        }
        container.addView(view, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        container.setOnClickListener(v -> dialog.dismiss());
        dialog.setContentView(container);
        dialog.show();
    }

    private void showResult(JSONObject payload) {
        previewBox.setVisibility(View.GONE);
        resultBox.setVisibility(View.VISIBLE);
        backToToday.setVisibility(View.GONE);
        status.setText(UiTranslator.tr(FirstCheckActivity.this, "首检完成"));
        resultSummary.setText(payload.optString("summary", ""));
        JSONObject images = payload.optJSONObject("images");
        String face = images == null ? "" : images.optString("face", "");
        String tongue = images == null ? "" : images.optString("tongue", "");
        if (!face.isEmpty()) MediaImageLoader.load(this, resultFace, face, 640);
        if (!tongue.isEmpty()) MediaImageLoader.load(this, resultTongue, tongue, 640);
        photoHint.setVisibility(face.isEmpty() && tongue.isEmpty() ? View.VISIBLE : View.GONE);
        if (face.isEmpty() && tongue.isEmpty()) {
            photoHint.setText(UiTranslator.tr(FirstCheckActivity.this, "本次首检照片未能保存，可点“重新开始”再试一次。"));
        }
    }

    private void restart() {
        handler.removeCallbacksAndMessages(null);
        releaseCamera();
        busy = false;
        faceBytes = null;
        tongueBytes = null;
        facePreview.setVisibility(View.GONE);
        countdown.setVisibility(View.GONE);
        resultBox.setVisibility(View.GONE);
        retryButton.setVisibility(View.GONE);
        actionRow.setVisibility(View.GONE);
        previewBox.setVisibility(View.GONE);
        startButton.setVisibility(View.VISIBLE);
        status.setText(UiTranslator.tr(FirstCheckActivity.this, "准备好了就点「开始首检」。小安会先帮您拍正面照，再拍舌照，每张中间都会倒计时。"));
    }

    private void loadHistory() {
        if (memberId == null || memberId.isEmpty()) return;
        new ApiClient(this).get("/api/v1/first-check/history?limit=7",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        JSONObject page = data == null ? null : data.optJSONObject("Data");
                        if (page == null) page = data;
                        JSONArray items = page == null ? null : page.optJSONArray("items");
                        historyBox.removeAllViews();
                        if (items == null || items.length() == 0) {
                            historyBox.addView(NativeUi.body(FirstCheckActivity.this, "还没有历史首检记录。"));
                            return;
                        }
                        for (int i = 0; i < items.length(); i++) {
                            JSONObject item = items.optJSONObject(i);
                            if (item == null) continue;
                            String date = item.optString("check_date", "");
                            String summary = item.optString("summary", "");
                            String first = summary.isEmpty() ? "（无结论）" : summary.split("\n")[0];
                            LinearLayout row = NativeUi.column(FirstCheckActivity.this);
                            row.setPadding(0, dp(8), 0, dp(8));
                            row.addView(NativeUi.text(FirstCheckActivity.this, date, 12,
                                    NativeUi.color(FirstCheckActivity.this, R.color.care_ink), true));
                            TextView line = NativeUi.body(FirstCheckActivity.this, first);
                            line.setMaxLines(2);
                            row.addView(line);
                            row.setOnClickListener(v -> showHistory(item, date));
                            historyBox.addView(row);
                            historyBox.addView(NativeUi.divider(FirstCheckActivity.this));
                        }
                    }

                    @Override public void onError(String message) {
                    }
                });
    }

    private void releaseCamera() {
        if (camera != null) {
            try {
                camera.stopPreview();
            } catch (Throwable ignored) {
            }
            try {
                camera.release();
            } catch (Throwable ignored) {
            }
            camera = null;
        }
        previewStarted = false;
    }

    @Override
    protected void onDestroy() {
        handler.removeCallbacksAndMessages(null);
        releaseCamera();
        if (tts != null) {
            try {
                tts.stop();
                tts.shutdown();
            } catch (Throwable ignored) {
            }
            tts = null;
        }
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
