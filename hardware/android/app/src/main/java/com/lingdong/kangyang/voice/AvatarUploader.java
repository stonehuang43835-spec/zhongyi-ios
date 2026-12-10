package com.lingdong.kangyang.voice;

import android.content.Context;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.UUID;

/** 成员头像 multipart 上传；不依赖第三方库。 */
public final class AvatarUploader {
    public interface Callback { void onDone(boolean ok, String avatarUrl, String error); }

    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private AvatarUploader() { }

    public static void upload(Context context, String memberId, Uri uri, Callback callback) {
        final Context app = context.getApplicationContext();
        final SessionStore store = new SessionStore(app);
        new Thread(() -> {
            HttpURLConnection conn = null;
            try {
                String mime = app.getContentResolver().getType(uri);
                if (mime == null || !mime.startsWith("image/")) mime = "image/jpeg";
                String ext = mime.contains("png") ? "png" : mime.contains("webp") ? "webp" : "jpg";
                InputStream in = app.getContentResolver().openInputStream(uri);
                ByteArrayOutputStream bytes = new ByteArrayOutputStream();
                byte[] buffer = new byte[8192];
                int read;
                while (in != null && (read = in.read(buffer)) != -1) bytes.write(buffer, 0, read);
                if (in != null) in.close();
                byte[] image = bytes.toByteArray();
                if (image.length == 0) throw new IllegalStateException("empty image");
                if (image.length > 5 * 1024 * 1024) throw new IllegalStateException("图片超过 5MB");

                String boundary = "----ld" + UUID.randomUUID().toString().replace("-", "");
                URL url = new URL(store.server().replaceAll("/+$", "") + "/api/v1/records/members/" + memberId + "/avatar");
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(45000);
                conn.setDoOutput(true);
                conn.setRequestProperty("Authorization", "Bearer " + store.token());
                conn.setRequestProperty("Accept", "application/json");
                conn.setRequestProperty("Content-Type", "multipart/form-data; boundary=" + boundary);
                String head = "--" + boundary + "\r\n"
                        + "Content-Disposition: form-data; name=\"file\"; filename=\"avatar." + ext + "\"\r\n"
                        + "Content-Type: " + mime + "\r\n\r\n";
                String tail = "\r\n--" + boundary + "--\r\n";
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(head.getBytes(StandardCharsets.UTF_8));
                    os.write(image);
                    os.write(tail.getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                InputStream response = code >= 200 && code < 300 ? conn.getInputStream() : conn.getErrorStream();
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                while (response != null && (read = response.read(buffer)) != -1) out.write(buffer, 0, read);
                if (response != null) response.close();
                String text = new String(out.toByteArray(), StandardCharsets.UTF_8);
                if (code < 200 || code >= 300) throw new IllegalStateException("HTTP " + code + " " + text);
                JSONObject envelope = new JSONObject(text);
                JSONObject data = envelope.optJSONObject("Data");
                if (data == null) data = envelope.optJSONObject("data");
                JSONObject member = data == null ? null : data.optJSONObject("member");
                String avatar = member != null
                        ? member.optString("avatar_url", "")
                        : (data == null ? "" : data.optString("avatar_url", ""));
                MAIN.post(() -> callback.onDone(true, avatar, ""));
            } catch (Exception e) {
                MAIN.post(() -> callback.onDone(false, "", e.getMessage() == null ? e.toString() : e.getMessage()));
            } finally {
                if (conn != null) conn.disconnect();
            }
        }).start();
    }
}
