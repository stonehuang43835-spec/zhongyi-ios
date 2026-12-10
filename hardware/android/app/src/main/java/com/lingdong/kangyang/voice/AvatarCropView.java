package com.lingdong.kangyang.voice;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Matrix;
import android.graphics.Paint;
import android.graphics.RectF;
import android.view.MotionEvent;
import android.view.View;

/** 方形头像裁剪视图：拖动、双指缩放、旋转 90°（旋转后自动重新适配，避免图片移出可视区）。 */
public class AvatarCropView extends View {
    private Bitmap source;
    private Bitmap bitmap;
    private int rotation = 0;
    private float scale = 1f;
    private float minScale = 1f;
    private float dx, dy;
    private final RectF cropRect = new RectF();
    private final Paint border = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint overlay = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint grid = new Paint(Paint.ANTI_ALIAS_FLAG);
    private float lastX, lastY, lastSpan;

    public AvatarCropView(Context context) {
        super(context);
        overlay.setColor(0xAA000000);
        border.setColor(Color.WHITE);
        border.setStyle(Paint.Style.STROKE);
        border.setStrokeWidth(3f);
        grid.setColor(0x66FFFFFF);
        grid.setStrokeWidth(1f);
    }

    public void setBitmap(Bitmap bitmap) {
        this.source = bitmap;
        this.bitmap = bitmap;
        this.rotation = 0;
        requestLayout();
        post(this::reset);
    }

    public void rotate90() {
        if (source == null) return;
        rotation = (rotation + 90) % 360;
        try {
            Matrix m = new Matrix();
            m.postRotate(90);
            bitmap = Bitmap.createBitmap(source, 0, 0, source.getWidth(), source.getHeight(), m, true);
        } catch (Throwable ignored) {
            bitmap = source;
        }
        reset();
    }

    private void reset() {
        if (bitmap == null || getWidth() == 0 || getHeight() == 0) return;
        float pad = dp(18);
        float size = Math.min(getWidth(), getHeight()) - pad * 2;
        float left = (getWidth() - size) / 2f;
        float top = (getHeight() - size) / 2f;
        cropRect.set(left, top, left + size, top + size);
        scale = Math.max(size / bitmap.getWidth(), size / bitmap.getHeight());
        minScale = scale;
        dx = cropRect.centerX() - bitmap.getWidth() * scale / 2f;
        dy = cropRect.centerY() - bitmap.getHeight() * scale / 2f;
        clamp();
        invalidate();
    }

    @Override
    protected void onSizeChanged(int w, int h, int oldw, int oldh) {
        super.onSizeChanged(w, h, oldw, oldh);
        if (bitmap != null) reset();
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        if (bitmap == null || cropRect.width() <= 0) return;
        canvas.save();
        canvas.translate(dx, dy);
        canvas.scale(scale, scale);
        canvas.drawBitmap(bitmap, 0, 0, null);
        canvas.restore();

        canvas.save();
        canvas.clipOutRect(cropRect);
        canvas.drawRect(0, 0, getWidth(), getHeight(), overlay);
        canvas.restore();
        canvas.drawRect(cropRect, border);
        for (int i = 1; i < 3; i++) {
            float x = cropRect.left + cropRect.width() * i / 3f;
            float y = cropRect.top + cropRect.height() * i / 3f;
            canvas.drawLine(x, cropRect.top, x, cropRect.bottom, grid);
            canvas.drawLine(cropRect.left, y, cropRect.right, y, grid);
        }
    }

    @Override
    public boolean onTouchEvent(MotionEvent event) {
        if (bitmap == null) return false;
        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                lastX = event.getX();
                lastY = event.getY();
                return true;
            case MotionEvent.ACTION_POINTER_DOWN:
                lastSpan = spacing(event);
                return true;
            case MotionEvent.ACTION_MOVE:
                if (event.getPointerCount() >= 2) {
                    float span = spacing(event);
                    if (lastSpan > 1f && span > 1f) {
                        float factor = span / lastSpan;
                        float newScale = Math.max(minScale, Math.min(minScale * 6f, scale * factor));
                        float cx = cropRect.centerX();
                        float cy = cropRect.centerY();
                        dx = cx - (cx - dx) * (newScale / scale);
                        dy = cy - (cy - dy) * (newScale / scale);
                        scale = newScale;
                    }
                    lastSpan = span;
                } else {
                    dx += event.getX() - lastX;
                    dy += event.getY() - lastY;
                    lastX = event.getX();
                    lastY = event.getY();
                }
                clamp();
                invalidate();
                return true;
            case MotionEvent.ACTION_UP:
            case MotionEvent.ACTION_CANCEL:
                lastSpan = 0;
                return true;
            default:
                return super.onTouchEvent(event);
        }
    }

    private float spacing(MotionEvent event) {
        if (event.getPointerCount() < 2) return 0;
        float x = event.getX(0) - event.getX(1);
        float y = event.getY(0) - event.getY(1);
        return (float) Math.sqrt(x * x + y * y);
    }

    private void clamp() {
        if (bitmap == null) return;
        scale = Math.max(minScale, scale);
        float w = bitmap.getWidth() * scale;
        float h = bitmap.getHeight() * scale;
        if (dx > cropRect.left) dx = cropRect.left;
        if (dy > cropRect.top) dy = cropRect.top;
        if (dx + w < cropRect.right) dx = cropRect.right - w;
        if (dy + h < cropRect.bottom) dy = cropRect.bottom - h;
    }

    public Bitmap crop() {
        if (bitmap == null || cropRect.width() <= 0) return null;
        int size = 512;
        Bitmap out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(out);
        canvas.drawColor(Color.WHITE);
        float s = size / cropRect.width();
        Matrix m = new Matrix();
        m.postTranslate(-cropRect.left, -cropRect.top);
        m.postScale(s, s);
        m.postTranslate(dx, dy);
        m.postScale(scale, scale);
        // 上面的顺序需要反向组合；改为直接等价变换：先平移到图片，再缩放，再映射裁剪框
        Matrix correct = new Matrix();
        correct.postScale(scale, scale);
        correct.postTranslate(dx, dy);
        correct.postTranslate(-cropRect.left, -cropRect.top);
        correct.postScale(size / cropRect.width(), size / cropRect.width());
        canvas.drawBitmap(bitmap, correct, null);
        return out;
    }

    private float dp(float value) {
        return value * getResources().getDisplayMetrics().density;
    }
}
