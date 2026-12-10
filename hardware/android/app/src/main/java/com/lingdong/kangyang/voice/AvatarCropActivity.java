package com.lingdong.kangyang.voice;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;

import com.google.android.material.button.MaterialButton;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;

/** 头像选择后的方形裁剪页：支持拖动、双指缩放、旋转。 */
public class AvatarCropActivity extends BaseActivity {
    public static final String EXTRA_SOURCE = "source_uri";
    private AvatarCropView cropView;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        NativeUi.statusBar(this, true);
        LinearLayout root = NativeUi.column(this);
        root.setBackgroundColor(Color.parseColor("#111116"));
        root.setPadding(dp(16), dp(16), dp(16), dp(24));

        LinearLayout header = NativeUi.row(this);
        FrameLayout back = new FrameLayout(this);
        back.setBackground(NativeUi.rounded(this, Color.parseColor("#2A2A33"), 21));
        back.addView(NativeUi.icon(this, R.drawable.ic_back, R.color.care_white),
                new FrameLayout.LayoutParams(dp(20), dp(20), Gravity.CENTER));
        back.setOnClickListener(v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(42), dp(42)));
        LinearLayout titles = NativeUi.column(this);
        titles.setPadding(dp(12), 0, 0, 0);
        titles.addView(NativeUi.eyebrow(this, "AVATAR"));
        android.widget.TextView cropTitle = NativeUi.title(this, "头像裁剪");
        cropTitle.setTextColor(Color.WHITE);
        titles.addView(cropTitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        root.addView(header);
        root.addView(NativeUi.text(this, "拖动调整位置，双指缩放，可旋转；结果会裁成正方形。", 10,
                Color.parseColor("#B9B6C8"), false));

        cropView = new AvatarCropView(this);
        LinearLayout.LayoutParams cropLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f);
        cropLp.topMargin = dp(12);
        root.addView(cropView, cropLp);

        LinearLayout actions = NativeUi.row(this);
        LinearLayout.LayoutParams actionsLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        actionsLp.topMargin = dp(12);
        MaterialButton rotate = NativeUi.ghostButton(this, "旋转 90°");
        MaterialButton cancel = NativeUi.ghostButton(this, "取消");
        MaterialButton confirm = NativeUi.primaryButton(this, "确定并上传");
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.rightMargin = dp(6);
        actions.addView(rotate, lp);
        actions.addView(cancel, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        actions.addView(confirm, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        rotate.setOnClickListener(v -> cropView.rotate90());
        cancel.setOnClickListener(v -> finish());
        confirm.setOnClickListener(v -> saveAndFinish());
        root.addView(actions, actionsLp);
        setContentView(root);
        load();
    }

    private void load() {
        Uri uri = getIntent() == null ? null : getIntent().getData();
        if (uri == null && getIntent() != null) uri = getIntent().getParcelableExtra(EXTRA_SOURCE);
        if (uri == null) {
            finish();
            return;
        }
        try {
            InputStream in = getContentResolver().openInputStream(uri);
            BitmapFactory.Options options = new BitmapFactory.Options();
            options.inJustDecodeBounds = true;
            BitmapFactory.decodeStream(in, null, options);
            if (in != null) in.close();
            int sample = 1;
            while (options.outWidth / sample > 2048 || options.outHeight / sample > 2048) sample *= 2;
            BitmapFactory.Options decode = new BitmapFactory.Options();
            decode.inSampleSize = sample;
            InputStream second = getContentResolver().openInputStream(uri);
            Bitmap bitmap = BitmapFactory.decodeStream(second, null, decode);
            if (second != null) second.close();
            if (bitmap == null) {
                finish();
                return;
            }
            cropView.setBitmap(bitmap);
        } catch (Throwable e) {
            NativeUi.toast(this, "读取图片失败：" + e.getMessage());
            finish();
        }
    }

    private void saveAndFinish() {
        try {
            Bitmap result = cropView.crop();
            if (result == null) {
                finish();
                return;
            }
            File dir = new File(getCacheDir(), "avatar_crop");
            if (!dir.exists()) dir.mkdirs();
            File file = new File(dir, "avatar_" + System.currentTimeMillis() + ".jpg");
            try (FileOutputStream out = new FileOutputStream(file)) {
                result.compress(Bitmap.CompressFormat.JPEG, 90, out);
            }
            Uri uri = androidx.core.content.FileProvider.getUriForFile(this,
                    getPackageName() + ".fileprovider", file);
            Intent data = new Intent();
            data.setData(uri);
            setResult(Activity.RESULT_OK, data);
            finish();
        } catch (Throwable e) {
            NativeUi.toast(this, "保存裁剪结果失败：" + e.getMessage());
        }
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
