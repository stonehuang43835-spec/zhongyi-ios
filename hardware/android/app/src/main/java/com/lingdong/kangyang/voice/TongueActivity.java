package com.lingdong.kangyang.voice;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.Bundle;
import android.provider.MediaStore;
import android.util.Base64;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.core.content.ContextCompat;
import androidx.core.content.FileProvider;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 舌象观察：拍照/相册、方向修正、AI 分析、按日期保存并同步健康档案。 */
public class TongueActivity extends BaseActivity {
    private ActivityResultLauncher<String> picker;
    private ActivityResultLauncher<Uri> camera;
    private ActivityResultLauncher<String> cameraPermission;
    private ImageView preview;
    private TextView result;
    private TextView status;
    private LinearLayout historyBox;
    private byte[] imageBytes;
    private String mime = "image/jpeg";
    private File pendingPhoto;
    private Uri pendingPhotoUri;
    private AnalysisProgress analysisLoad;
    /** 分析失败/未保存时的重试入口（图片仍在内存，可直接重试）。 */
    private com.google.android.material.button.MaterialButton retryAnalysis;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        picker = registerForActivityResult(new ActivityResultContracts.GetContent(), this::onPicked);
        camera = registerForActivityResult(new ActivityResultContracts.TakePicture(), ok -> {
            if (ok && pendingPhotoUri != null) onPicked(pendingPhotoUri);
            else status.setText("已取消拍照");
        });
        cameraPermission = registerForActivityResult(new ActivityResultContracts.RequestPermission(), granted -> {
            if (granted) openCamera();
            else status.setText("未获得相机权限，可从相册选择照片");
        });

        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14), NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        root.addView(topBar());

        ScrollView scroll = new ScrollView(this);
        LinearLayout content = NativeUi.column(this);
        content.setPadding(0, NativeUi.dp(this, 12), 0, NativeUi.dp(this, 40));

        com.google.android.material.card.MaterialCardView hero = NativeUi.card(this);
        LinearLayout heroBody = NativeUi.column(this);
        heroBody.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18));
        heroBody.addView(NativeUi.eyebrow(this, "TONGUE OBSERVATION"));
        heroBody.addView(NativeUi.title(this, "舌象观察"));
        TextView intro = NativeUi.body(this, "在自然光下拍一张正面舌面照片。结果只用于日常康养参考，不替代专业判断；每次记录会按日期保存并写入健康档案。");
        intro.setPadding(0, NativeUi.dp(this, 6), 0, 0);
        heroBody.addView(intro);
        preview = new ImageView(this);
        preview.setScaleType(ImageView.ScaleType.FIT_CENTER);
        preview.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_lavender), 18));
        LinearLayout.LayoutParams previewLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 220));
        previewLp.topMargin = NativeUi.dp(this, 14);
        heroBody.addView(preview, previewLp);
        status = NativeUi.text(this, "尚未选择照片", 11, NativeUi.color(this, R.color.care_sub), false);
        status.setPadding(0, NativeUi.dp(this, 8), 0, 0);
        heroBody.addView(status);
        com.google.android.material.button.MaterialButton choose = NativeUi.primaryButton(this, "拍照 / 选择舌象照片");
        choose.setOnClickListener(v -> choosePhoto());
        LinearLayout.LayoutParams chooseLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        chooseLp.topMargin = NativeUi.dp(this, 12);
        heroBody.addView(choose, chooseLp);
        hero.addView(heroBody);
        content.addView(hero);

        com.google.android.material.card.MaterialCardView resultCard = NativeUi.card(this);
        LinearLayout resultBody = NativeUi.column(this);
        resultBody.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18));
        resultBody.addView(NativeUi.sectionTitle(this, "本次观察"));
        result = NativeUi.body(this, "选择照片后，我会把舌色、苔色、形态与调养提示整理在这里，并同步到健康档案时间线。");
        resultBody.addView(result);
        resultCard.addView(resultBody);
        content.addView(resultCard);

        com.google.android.material.card.MaterialCardView historyCard = NativeUi.card(this);
        LinearLayout historyBody = NativeUi.column(this);
        historyBody.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18), NativeUi.dp(this, 18));
        historyBody.addView(NativeUi.sectionTitle(this, "舌象记录（按日期）"));
        historyBox = NativeUi.column(this);
        historyBody.addView(historyBox);
        historyCard.addView(historyBody);
        content.addView(historyCard);

        scroll.addView(content);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
    }

    private LinearLayout topBar() {
        LinearLayout row = NativeUi.row(this);
        TextView back = NativeUi.text(this, "‹", 34, NativeUi.color(this, R.color.care_ink), true);
        back.setGravity(Gravity.CENTER);
        back.setOnClickListener(v -> finish());
        row.addView(back, new LinearLayout.LayoutParams(NativeUi.dp(this, 42), NativeUi.dp(this, 46)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(NativeUi.dp(this, 8), 0, 0, 0);
        titles.addView(NativeUi.text(this, "舌象观察", 17, NativeUi.color(this, R.color.care_ink), true));
        titles.addView(NativeUi.text(this, "TONGUE · CARE", 9, NativeUi.color(this, R.color.care_muted), false));
        row.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        return row;
    }

    private void choosePhoto() {
        new androidx.appcompat.app.AlertDialog.Builder(this)
                .setTitle("添加舌象照片")
                .setItems(new String[]{"拍照", "从相册选择"}, (d, which) -> {
                    if (which == 0) {
                        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA)
                                == PackageManager.PERMISSION_GRANTED) openCamera();
                        else cameraPermission.launch(Manifest.permission.CAMERA);
                    } else {
                        picker.launch("image/*");
                    }
                })
                .show();
    }

    private void openCamera() {
        try {
            File dir = new File(getCacheDir(), "tongue");
            if (!dir.exists()) dir.mkdirs();
            pendingPhoto = File.createTempFile("tongue_", ".jpg", dir);
            pendingPhotoUri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", pendingPhoto);
            camera.launch(pendingPhotoUri);
        } catch (Exception e) {
            status.setText("无法打开相机，请从相册选择照片");
        }
    }

    private void onPicked(Uri uri) {
        if (uri == null) return;
        try {
            ImageData data = normalize(uri);
            imageBytes = data.bytes;
            preview.setImageBitmap(data.bitmap);
            status.setText(getString(R.string.analysis_tongue_title, 5));
            analyze();
        } catch (Exception e) {
            status.setText("照片读取失败，请重新拍照或选择");
        }
    }

    private static final class ImageData {
        byte[] bytes;
        Bitmap bitmap;
    }

    private ImageData normalize(Uri uri) throws Exception {
        InputStream raw = getContentResolver().openInputStream(uri);
        if (raw == null) throw new Exception("empty");
        Bitmap bitmap = BitmapFactory.decodeStream(raw);
        raw.close();
        if (bitmap == null) throw new Exception("decode failed");
        int rotation = 0;
        try {
            InputStream exifStream = getContentResolver().openInputStream(uri);
            if (exifStream != null) {
                ExifInterface exif = new ExifInterface(exifStream);
                int o = exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL);
                if (o == ExifInterface.ORIENTATION_ROTATE_90) rotation = 90;
                else if (o == ExifInterface.ORIENTATION_ROTATE_180) rotation = 180;
                else if (o == ExifInterface.ORIENTATION_ROTATE_270) rotation = 270;
                exifStream.close();
            }
        } catch (Exception ignored) {
        }
        if (rotation != 0) {
            Matrix matrix = new Matrix();
            matrix.postRotate(rotation);
            bitmap = Bitmap.createBitmap(bitmap, 0, 0, bitmap.getWidth(), bitmap.getHeight(), matrix, true);
        }
        int max = 1280;
        if (Math.max(bitmap.getWidth(), bitmap.getHeight()) > max) {
            float scale = max / (float) Math.max(bitmap.getWidth(), bitmap.getHeight());
            bitmap = Bitmap.createScaledBitmap(bitmap, Math.round(bitmap.getWidth() * scale),
                    Math.round(bitmap.getHeight() * scale), true);
        }
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out);
        ImageData data = new ImageData();
        data.bitmap = bitmap;
        data.bytes = out.toByteArray();
        mime = "image/jpeg";
        return data;
    }

    private void startAnalysisProgress() {
        if (analysisLoad != null) analysisLoad.cancel();
        analysisLoad = AnalysisProgress.create();
        analysisLoad.bind(status, getString(R.string.analysis_tongue_title));
        analysisLoad.bind(result, getString(R.string.analysis_tongue_body));
        analysisLoad.start();
    }

    private void stopAnalysisProgress(boolean success) {
        if (analysisLoad == null) return;
        if (success) {
            analysisLoad.succeed();
        } else {
            analysisLoad.fail();
        }
        analysisLoad = null;
    }

    private void analyze() {
        if (imageBytes == null || imageBytes.length == 0) return;
        // 图片体积兜底：避免上传超大图片静默失败（后端/网关 413 时也给出明确提示）。
        if (imageBytes.length > 6 * 1024 * 1024) {
            status.setText(getString(R.string.fb_tongue_too_large));
            result.setText(getString(R.string.fb_tongue_too_large));
            return;
        }
        hideRetryAnalysis();
        String dataUrl = "data:" + mime + ";base64," + Base64.encodeToString(imageBytes, Base64.NO_WRAP);
        JSONObject body = new JSONObject();
        try {
            body.put("image_url", dataUrl);
            body.put("additional_info", "来自原生 APP 的日常康养观察");
            String memberId = new SessionStore(this).memberId();
            if (memberId != null && !memberId.isEmpty()) body.put("member_id", memberId);
        } catch (Exception e) {
            status.setText("请求参数异常，请重试");
            return;
        }
        startAnalysisProgress();
        new ApiClient(this).post("/api/v1/tongue/analyze", body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                stopAnalysisProgress(true);
                // 后端收尾会带 saved 语义：saved=false 表示本次分析结果未落库，必须明确提示并保留重试。
                boolean saved = data == null || data.optBoolean("saved", true);
                showResult(data);
                if (!saved) {
                    status.setText(getString(R.string.fb_tongue_not_saved));
                    result.append("\n\n" + getString(R.string.fb_tongue_analysis_failed));
                    showRetryAnalysis();
                } else {
                    hideRetryAnalysis();
                }
                loadHistory();
            }

            @Override public void onError(String message) {
                stopAnalysisProgress(false);
                String hint = tongueFailureHint(message);
                status.setText(hint);
                result.setText(DisplayText.paragraphs(NativeUi.prettyError(message) + "\n\n" + hint));
                showRetryAnalysis();
            }
        });
    }

    /** 舌象分析失败提示：区分图片体积/网络/其它，避免静默失败。 */
    private String tongueFailureHint(String message) {
        String lower = message == null ? "" : message.toLowerCase(Locale.ROOT);
        if (lower.contains("413") || lower.contains("too large") || lower.contains("entity too large")
                || lower.contains("request entity") || lower.contains("exceed")) {
            return getString(R.string.fb_tongue_too_large);
        }
        if (lower.contains("timeout") || lower.contains("timed out") || lower.contains("connect")
                || lower.contains("network") || lower.contains("failed to")
                || lower.contains("unavailable") || lower.contains("502")
                || lower.contains("503") || lower.contains("504")) {
            return getString(R.string.fb_tongue_network_failed);
        }
        return getString(R.string.fb_tongue_analysis_failed);
    }

    private void showRetryAnalysis() {
        if (result == null) return;
        if (!(result.getParent() instanceof LinearLayout)) return;
        if (retryAnalysis == null) {
            retryAnalysis = NativeUi.ghostButton(this, getString(R.string.fb_tongue_retry));
            retryAnalysis.setOnClickListener(v -> {
                hideRetryAnalysis();
                analyze();
            });
        } else if (retryAnalysis.getParent() != null) {
            return;
        }
        LinearLayout parent = (LinearLayout) result.getParent();
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 8);
        parent.addView(retryAnalysis, lp);
    }

    private void hideRetryAnalysis() {
        if (retryAnalysis == null) return;
        ViewGroup parent = (ViewGroup) retryAnalysis.getParent();
        if (parent != null) parent.removeView(retryAnalysis);
    }

    private void showResult(JSONObject data) {
        StringBuilder builder = new StringBuilder();
        builder.append("舌色：").append(value(data, "tongue_color")).append("\n");
        builder.append("舌形：").append(value(data, "tongue_shape")).append("\n");
        builder.append("苔色：").append(value(data, "coating_color")).append("\n");
        builder.append("苔质：").append(value(data, "coating_texture")).append("\n\n");
        String analysis = data.optString("analysis", "");
        if (!analysis.isEmpty()) builder.append(analysis).append("\n\n");
        JSONArray hints = data.optJSONArray("syndrome_hints");
        if (hints != null && hints.length() > 0) {
            builder.append("调养提示：");
            for (int i = 0; i < hints.length(); i++) {
                if (i > 0) builder.append(" · ");
                builder.append(hints.optString(i));
            }
        }
        result.setText(DisplayText.paragraphs(builder.toString()));
        status.setText("分析完成，已保存到舌象记录和健康档案");
    }

    private AnalysisProgress historyProgress;

    private void loadHistory() {
        if (historyBox == null) return;
        final String memberId = new SessionStore(this).memberId();
        final String cacheKey = LastKnownStore.key("tongue_history", memberId);
        // task-25：先渲染最近一次成功历史（不空白），再后台刷新；失败保留旧数据。
        JSONObject cached = LastKnownStore.get(this, cacheKey);
        if (cached != null) {
            renderHistoryData(cached);
        } else if (historyBox.getChildCount() == 0) {
            TextView loading = NativeUi.body(this, getString(R.string.lk_loading, 5));
            historyBox.addView(loading);
            if (historyProgress != null) historyProgress.cancel();
            historyProgress = AnalysisProgress.start(loading, getString(R.string.lk_loading));
        }
        Log.i("TongueHistory", "GET /api/v1/tongue/history?page=1&page_size=20 member=" + memberId);
        new ApiClient(this).get("/api/v1/tongue/history?page=1&page_size=20",
                new ApiClient.JsonCallback() {
                    @Override public void onSuccess(JSONObject data) {
                        if (historyBox == null) return;
                        if (historyProgress != null) {
                            historyProgress.succeed();
                            historyProgress = null;
                        }
                        JSONArray items = data == null ? null : data.optJSONArray("items");
                        Log.i("TongueHistory", "history items=" + (items == null ? -1 : items.length())
                                + " total=" + (data == null ? -1 : data.optInt("total", -1)));
                        if (data != null) LastKnownStore.put(TongueActivity.this, cacheKey, data);
                        renderHistoryData(data);
                    }

                    @Override public void onError(String message) {
                        Log.i("TongueHistory", "history error=" + message);
                        if (historyBox == null) return;
                        if (historyProgress != null) {
                            historyProgress.fail();
                            historyProgress = null;
                        }
                        if (LastKnownStore.get(TongueActivity.this, cacheKey) != null) {
                            TextView hint = NativeUi.text(TongueActivity.this,
                                    getString(R.string.lk_refresh_failed_keep), 9,
                                    NativeUi.color(TongueActivity.this, R.color.care_muted), false);
                            hint.setPadding(0, NativeUi.dp(TongueActivity.this, 4), 0, 0);
                            historyBox.addView(hint);
                            return;
                        }
                        historyBox.removeAllViews();
                        renderHistoryEmpty();
                    }
                });
    }

    /** 历史记录渲染（今日分组置顶）；供缓存优先与网络刷新复用。 */
    private void renderHistoryData(JSONObject data) {
        if (historyBox == null) return;
        JSONArray items = data == null ? null : data.optJSONArray("items");
        historyBox.removeAllViews();
        if (items == null || items.length() == 0) {
            renderHistoryEmpty();
            return;
        }
        TextView hint = NativeUi.text(this, getString(R.string.fb_tongue_hint), 9,
                NativeUi.color(this, R.color.care_muted), false);
        hint.setPadding(0, NativeUi.dp(this, 4), 0, NativeUi.dp(this, 6));
        historyBox.addView(hint);

        // 按 created_at 倒序兜底排序，再按本地日期分组（今天/昨天/MM-dd），今日记录在顶部。
        java.util.List<JSONObject> list = new java.util.ArrayList<>();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item != null) list.add(item);
        }
        java.util.Collections.sort(list, (a, b) ->
                Long.compare(historyMillis(b), historyMillis(a)));
        String lastGroup = "";
        for (JSONObject item : list) {
            String group = historyGroupLabel(item);
            if (!group.equals(lastGroup)) {
                lastGroup = group;
                TextView groupView = NativeUi.text(this, group, 10,
                        NativeUi.color(this, R.color.care_purple_deep), true);
                groupView.setPadding(0, NativeUi.dp(this, 8), 0,
                        NativeUi.dp(this, 2));
                historyBox.addView(groupView);
            }
            historyBox.addView(buildHistoryRow(item));
        }
    }

    /** 空列表/失败时的友好兜底：不暴露内部错误，提示可刷新与档案时间线。 */
    private void renderHistoryEmpty() {
        if (historyBox == null) return;
        TextView empty = NativeUi.body(this, getString(R.string.fb_tongue_history_empty));
        empty.setPadding(0, NativeUi.dp(this, 4), 0, 0);
        historyBox.addView(empty);
        com.google.android.material.button.MaterialButton refresh =
                NativeUi.ghostButton(this, getString(R.string.fb_tongue_refresh));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = NativeUi.dp(this, 8);
        refresh.setLayoutParams(lp);
        refresh.setOnClickListener(v -> loadHistory());
        historyBox.addView(refresh);
    }

    /** 可点击展开完整详情的单条历史记录。 */
    private View buildHistoryRow(final JSONObject item) {
        LinearLayout wrap = NativeUi.column(this);
        LinearLayout row = NativeUi.row(this);
        row.setPadding(0, NativeUi.dp(this, 6), 0, NativeUi.dp(this, 6));

        LinearLayout texts = NativeUi.column(this);
        String time = historyTimeText(item);
        String summary = item.optString("analysis_summary", "");
        texts.addView(NativeUi.text(this, time, 12,
                NativeUi.color(this, R.color.care_ink), true));
        TextView summaryView = NativeUi.text(this,
                summary.isEmpty() ? getString(R.string.fb_tongue_analysis) : summary,
                10, NativeUi.color(this, R.color.care_sub), false);
        summaryView.setMaxLines(2);
        summaryView.setPadding(0, NativeUi.dp(this, 2), 0, 0);
        texts.addView(summaryView);

        // 2026-12-06：历史记录补上舌象照片缩略图（后端已落盘并返回 image_url）。
        String imageUrl = item.optString("image_url", "");
        // 旧记录可能返回 "local"（没有真实文件），不显示空缩略图。
        if (!imageUrl.startsWith("/") && !imageUrl.startsWith("http")) imageUrl = "";
        if (!imageUrl.isEmpty()) {
            ImageView thumb = new ImageView(this);
            thumb.setScaleType(ImageView.ScaleType.CENTER_CROP);
            thumb.setBackground(NativeUi.rounded(this,
                    NativeUi.color(this, R.color.care_lavender), 10));
            MediaImageLoader.loadThumb(this, thumb, imageUrl);
            LinearLayout.LayoutParams thumbLp = new LinearLayout.LayoutParams(
                    NativeUi.dp(this, 54), NativeUi.dp(this, 54));
            thumbLp.rightMargin = NativeUi.dp(this, 10);
            row.addView(thumb, 0, thumbLp);
        }

        row.addView(texts, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        row.addView(NativeUi.icon(this, R.drawable.ic_chevron, R.color.care_muted),
                new LinearLayout.LayoutParams(NativeUi.dp(this, 14), NativeUi.dp(this, 14)));

        final LinearLayout detail = NativeUi.column(this);
        detail.setPadding(0, 0, 0, NativeUi.dp(this, 8));
        detail.setVisibility(View.GONE);
        fillHistoryDetail(detail, item);
        row.setOnClickListener(v -> detail.setVisibility(
                detail.getVisibility() == View.VISIBLE ? View.GONE : View.VISIBLE));

        wrap.addView(row);
        wrap.addView(detail);
        wrap.addView(NativeUi.divider(this));
        return wrap;
    }

    /** 展开后的完整分析：舌色/舌形/苔色/苔质/analysis/调养提示/记录时间。 */
    private void fillHistoryDetail(LinearLayout detail, JSONObject item) {
        boolean any = false;
        // 展开时显示大图（有照片才显示）。
        String imageUrl = item.optString("image_url", "");
        // 旧记录可能返回 "local"（没有真实文件），不显示空缩略图。
        if (!imageUrl.startsWith("/") && !imageUrl.startsWith("http")) imageUrl = "";
        if (!imageUrl.isEmpty()) {
            ImageView photo = new ImageView(this);
            photo.setAdjustViewBounds(true);
            photo.setScaleType(ImageView.ScaleType.FIT_CENTER);
            MediaImageLoader.load(this, photo, imageUrl, 900);
            LinearLayout.LayoutParams photoLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 180));
            photoLp.topMargin = NativeUi.dp(this, 6);
            photoLp.bottomMargin = NativeUi.dp(this, 6);
            detail.addView(photo, photoLp);
        }
        String shape = item.optString("tongue_shape", "");
        String texture = item.optString("coating_texture", "");
        any |= addHistoryDetailLine(detail, getString(R.string.fb_tongue_color),
                item.optString("tongue_color", ""));
        any |= addHistoryDetailLine(detail, getString(R.string.fb_tongue_shape), shape);
        any |= addHistoryDetailLine(detail, getString(R.string.fb_tongue_coating_color),
                item.optString("coating_color", ""));
        any |= addHistoryDetailLine(detail, getString(R.string.fb_tongue_coating_texture), texture);
        String analysis = item.optString("analysis", "");
        if (analysis.isEmpty()) analysis = item.optString("analysis_summary", "");
        if (!analysis.isEmpty()) {
            TextView head = NativeUi.text(this, getString(R.string.fb_tongue_analysis), 10,
                    NativeUi.color(this, R.color.care_purple_deep), true);
            head.setPadding(0, NativeUi.dp(this, 6), 0, 0);
            detail.addView(head);
            TextView body = NativeUi.text(this, analysis, 11,
                    NativeUi.color(this, R.color.care_ink), false);
            body.setTextIsSelectable(true);
            detail.addView(body);
            any = true;
        }
        JSONArray hints = item.optJSONArray("syndrome_hints");
        if (hints != null && hints.length() > 0) {
            StringBuilder builder = new StringBuilder();
            for (int i = 0; i < hints.length(); i++) {
                String hint = hints.optString(i, "").trim();
                if (hint.isEmpty()) continue;
                if (builder.length() > 0) builder.append(" · ");
                builder.append(hint);
            }
            if (builder.length() > 0) {
                any |= addHistoryDetailLine(detail, getString(R.string.fb_tongue_hints),
                        builder.toString());
            }
        }
        if (!any || shape.trim().isEmpty() || texture.trim().isEmpty()) {
            TextView note = NativeUi.body(this, getString(R.string.fb_tongue_fields_missing));
            note.setPadding(0, NativeUi.dp(this, 4), 0, 0);
            detail.addView(note);
        }
    }

    private boolean addHistoryDetailLine(LinearLayout detail, String label, String value) {
        if (value == null) return false;
        String text = value.trim();
        if (text.isEmpty() || "null".equalsIgnoreCase(text) || "未识别".equals(text)) return false;
        TextView line = NativeUi.text(this, label + "：" + text, 11,
                NativeUi.color(this, R.color.care_sub), false);
        line.setPadding(0, NativeUi.dp(this, 3), 0, 0);
        detail.addView(line);
        return true;
    }

    private long historyMillis(JSONObject item) {
        return item == null ? 0L : WearableFreshness.toMillis(item.optString("created_at", ""));
    }

    /** 分组标题：今天 / 昨天 / MM-dd。 */
    private String historyGroupLabel(JSONObject item) {
        long millis = historyMillis(item);
        if (millis <= 0) return historyTimeText(item);
        java.time.LocalDate date = java.time.Instant.ofEpochMilli(millis)
                .atZone(java.time.ZoneId.systemDefault()).toLocalDate();
        java.time.LocalDate today = java.time.LocalDate.now();
        if (date.equals(today)) return getString(R.string.fb_tongue_group_today);
        if (date.equals(today.minusDays(1))) return getString(R.string.fb_tongue_group_yesterday);
        return date.format(java.time.format.DateTimeFormatter.ofPattern("MM-dd"));
    }

    /** 记录时间：本地 yyyy-MM-dd HH:mm；无法解析时退回原始字符串。 */
    private String historyTimeText(JSONObject item) {
        String raw = item == null ? "" : item.optString("created_at", "");
        long millis = historyMillis(item);
        if (millis > 0) {
            return java.time.Instant.ofEpochMilli(millis)
                    .atZone(java.time.ZoneId.systemDefault())
                    .format(java.time.format.DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm"));
        }
        return raw.replace("T", " ");
    }

    private String value(JSONObject data, String key) {
        String value = data.optString(key, "");
        return value.isEmpty() || "null".equals(value) ? "未识别" : value;
    }

    @Override
    protected void onResume() {
        super.onResume();
        // 每次进入页面都强制刷新历史：避免"今日记录不出现"（分析写入/后端列表延迟）。
        loadHistory();
    }

    @Override
    protected void onDestroy() {
        if (analysisLoad != null) {
            analysisLoad.cancel();
            analysisLoad = null;
        }
        super.onDestroy();
    }
}
