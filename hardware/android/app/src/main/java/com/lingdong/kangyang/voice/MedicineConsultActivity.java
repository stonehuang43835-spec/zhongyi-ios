package com.lingdong.kangyang.voice;

import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.os.Bundle;
import android.provider.MediaStore;
import android.util.Base64;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.core.content.FileProvider;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;

/**
 * 用药咨询：拍药盒/说明书 + 文字提问，后端结合健康档案给“康养建议”，明确非处方。
 */
public class MedicineConsultActivity extends BaseActivity {
    private static final int REQ_CAMERA = 401;
    private static final int REQ_GALLERY = 402;

    private ImageView preview;
    private EditText questionInput;
    private TextView answerView;
    private TextView statusView;
    private byte[] imageBytes;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        setContentView(buildRoot());
    }

    private ViewGroup buildRoot() {
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(NativeUi.color(this, R.color.care_bg));
        root.setFitsSystemWindows(true);
        LinearLayout content = NativeUi.column(this);
        content.setPadding(NativeUi.dp(this, 18), NativeUi.dp(this, 14),
                NativeUi.dp(this, 18), NativeUi.dp(this, 24));
        TextView back = NativeUi.ghostButton(this, "返回");
        back.setOnClickListener(v -> finish());
        content.addView(back);
        content.addView(NativeUi.eyebrow(this, "MEDICINE CONSULT"));
        content.addView(NativeUi.title(this, "用药咨询"));
        TextView hint = NativeUi.body(this,
                "拍下药盒正面、说明书剂量页，或直接输入药名和您的问题。我会结合您的档案和近期数据，"
                        + "说明常见用途、注意事项和需要问医生/药师的问题；这是康养建议，不是处方。");
        hint.setPadding(0, NativeUi.dp(this, 6), 0, NativeUi.dp(this, 10));
        content.addView(hint);

        preview = new ImageView(this);
        preview.setAdjustViewBounds(true);
        preview.setVisibility(ViewGroup.GONE);
        content.addView(preview, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 180)));

        LinearLayout photoRow = NativeUi.row(this);
        com.google.android.material.button.MaterialButton camera = NativeUi.primaryButton(this, "拍照");
        camera.setOnClickListener(v -> takePhoto());
        com.google.android.material.button.MaterialButton gallery = NativeUi.ghostButton(this, "从相册选择");
        gallery.setOnClickListener(v -> pickPhoto());
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.rightMargin = NativeUi.dp(this, 8);
        photoRow.addView(camera, lp);
        photoRow.addView(gallery, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        content.addView(photoRow);

        questionInput = new EditText(this);
        questionInput.setHint("例如：这个药有什么用处？适合我现在的情况吗？能和正在吃的药一起吃吗？");
        questionInput.setTextSize(13);
        questionInput.setPadding(NativeUi.dp(this, 12), NativeUi.dp(this, 10),
                NativeUi.dp(this, 12), NativeUi.dp(this, 10));
        questionInput.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_surface), 14));
        LinearLayout.LayoutParams inputLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, NativeUi.dp(this, 92));
        inputLp.topMargin = NativeUi.dp(this, 12);
        content.addView(questionInput, inputLp);

        com.google.android.material.button.MaterialButton submit = NativeUi.primaryButton(this, "提交咨询");
        submit.setOnClickListener(v -> submit());
        LinearLayout.LayoutParams submitLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        submitLp.topMargin = NativeUi.dp(this, 12);
        content.addView(submit, submitLp);

        statusView = NativeUi.body(this, "");
        statusView.setPadding(0, NativeUi.dp(this, 10), 0, 0);
        content.addView(statusView);
        answerView = NativeUi.body(this, "");
        answerView.setTextSize(14);
        answerView.setPadding(NativeUi.dp(this, 14), NativeUi.dp(this, 12),
                NativeUi.dp(this, 14), NativeUi.dp(this, 12));
        answerView.setBackground(NativeUi.rounded(this, NativeUi.color(this, R.color.care_white), 16));
        LinearLayout.LayoutParams answerLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        answerLp.topMargin = NativeUi.dp(this, 12);
        content.addView(answerView, answerLp);
        content.addView(NativeUi.body(this,
                "急症、严重过敏、黑便呕血、意识改变请立即就医或拨打120；用药调整以医生/药师意见为准。"),
                new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.WRAP_CONTENT));

        root.addView(NativeUi.scroll(this, content), new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        return root;
    }

    private void takePhoto() {
        try {
            File file = new File(getCacheDir(), "medicine_camera.jpg");
            Uri uri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", file);
            Intent intent = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
            intent.putExtra(MediaStore.EXTRA_OUTPUT, uri);
            intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
            startActivityForResult(intent, REQ_CAMERA);
        } catch (Exception e) {
            NativeUi.toast(this, "无法打开相机：" + e.getMessage());
        }
    }

    private void pickPhoto() {
        Intent intent = new Intent(Intent.ACTION_GET_CONTENT);
        intent.setType("image/*");
        startActivityForResult(intent, REQ_GALLERY);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (resultCode != RESULT_OK) return;
        try {
            if (requestCode == REQ_CAMERA) {
                File file = new File(getCacheDir(), "medicine_camera.jpg");
                imageBytes = readBytes(new java.io.FileInputStream(file));
            } else if (requestCode == REQ_GALLERY && data != null && data.getData() != null) {
                try (InputStream in = getContentResolver().openInputStream(data.getData())) {
                    imageBytes = readBytes(in);
                }
            }
            showPreview();
        } catch (Exception e) {
            NativeUi.toast(this, "读取图片失败：" + e.getMessage());
        }
    }

    private void showPreview() {
        if (imageBytes == null || imageBytes.length == 0) return;
        Bitmap bitmap = BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.length);
        if (bitmap != null) {
            preview.setImageBitmap(bitmap);
            preview.setVisibility(ViewGroup.VISIBLE);
            statusView.setText("已选择图片，可补充问题后提交。");
        }
    }

    private void submit() {
        String question = questionInput.getText() == null ? "" : questionInput.getText().toString().trim();
        if ((question.isEmpty()) && (imageBytes == null || imageBytes.length == 0)) {
            NativeUi.toast(this, "请拍照/选图，或输入药名和问题");
            return;
        }
        statusView.setText("正在识别药盒/说明书并核对档案…");
        answerView.setText("");
        try {
            JSONObject body = new JSONObject();
            body.put("question", question.isEmpty() ? "这个药适合我吗？" : question);
            body.put("member_id", new SessionStore(this).memberId());
            if (imageBytes != null && imageBytes.length > 0) {
                body.put("image_base64", Base64.encodeToString(imageBytes, Base64.NO_WRAP));
            }
            new ApiClient(this).post("/api/v1/voice/medicine", body, new ApiClient.JsonCallback() {
                @Override public void onSuccess(JSONObject data) {
                    String reply = data == null ? "" : data.optString("reply", "");
                    if (reply.isEmpty()) reply = "暂时没有生成建议，请稍后再试。";
                    statusView.setText("康养建议（非处方）");
                    answerView.setText(reply);
                }

                @Override public void onError(String message) {
                    statusView.setText("咨询失败：" + NativeUi.prettyError(message));
                }
            });
        } catch (Exception e) {
            statusView.setText("提交失败：" + e.getMessage());
        }
    }

    private static byte[] readBytes(InputStream in) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buffer = new byte[8192];
        int read;
        while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
        return out.toByteArray();
    }

}
