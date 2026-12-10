package com.lingdong.kangyang.voice;

import android.content.Context;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.provider.OpenableColumns;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.UUID;

/** 康养文档上传：multipart 到 /records/members/{id}/documents。 */
public final class DocumentUploader {
    public interface Callback {
        void onDone(boolean ok, String message, String documentId);
    }

    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private DocumentUploader() { }

    public static void upload(Context context, String memberId, Uri uri, Callback callback) {
        upload(context, memberId, uri, "exam", callback);
    }

    public static void upload(Context context, String memberId, Uri uri, String docType, Callback callback) {
        final Context app = context.getApplicationContext();
        final SessionStore store = new SessionStore(app);
        new Thread(() -> {
            HttpURLConnection conn = null;
            try {
                String displayName = "health-document";
                long size = -1;
                try (android.database.Cursor cursor = app.getContentResolver().query(uri, null, null, null, null)) {
                    if (cursor != null && cursor.moveToFirst()) {
                        int nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                        int sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE);
                        if (nameIndex >= 0) displayName = cursor.getString(nameIndex);
                        if (sizeIndex >= 0) size = cursor.getLong(sizeIndex);
                    }
                }
                if (size > 20 * 1024 * 1024) {
                    throw new IllegalStateException("文件超过 20MB，请压缩后再上传");
                }
                String mime = app.getContentResolver().getType(uri);
                if (mime == null || mime.isEmpty()) mime = "application/octet-stream";
                InputStream in = app.getContentResolver().openInputStream(uri);
                ByteArrayOutputStream bytes = new ByteArrayOutputStream();
                byte[] buffer = new byte[8192];
                int read;
                while (in != null && (read = in.read(buffer)) != -1) bytes.write(buffer, 0, read);
                if (in != null) in.close();
                byte[] content = bytes.toByteArray();
                if (content.length == 0) throw new IllegalStateException("文件为空");

                String boundary = "----ld" + UUID.randomUUID().toString().replace("-", "");
                URL url = new URL(store.server().replaceAll("/+$", "")
                        + "/api/v1/records/members/" + memberId + "/documents");
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(120000);
                conn.setDoOutput(true);
                conn.setRequestProperty("Authorization", "Bearer " + store.token());
                conn.setRequestProperty("Accept", "application/json");
                conn.setRequestProperty("Content-Type", "multipart/form-data; boundary=" + boundary);

                StringBuilder head = new StringBuilder();
                head.append("--").append(boundary).append("\r\n")
                        .append("Content-Disposition: form-data; name=\"doc_type\"\r\n\r\n")
                        .append((docType == null || docType.trim().isEmpty() ? "exam" : docType.trim()) + "\r\n")
                        .append("--").append(boundary).append("\r\n")
                        .append("Content-Disposition: form-data; name=\"file\"; filename=\"")
                        .append(displayName.replace("\"", "_")).append("\"\r\n")
                        .append("Content-Type: ").append(mime).append("\r\n\r\n");
                String tail = "\r\n--" + boundary + "--\r\n";
                try (OutputStream os = conn.getOutputStream()) {
                    os.write(head.toString().getBytes(StandardCharsets.UTF_8));
                    os.write(content);
                    os.write(tail.getBytes(StandardCharsets.UTF_8));
                }
                int code = conn.getResponseCode();
                InputStream response = code >= 200 && code < 300 ? conn.getInputStream() : conn.getErrorStream();
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                while (response != null && (read = response.read(buffer)) != -1) out.write(buffer, 0, read);
                if (response != null) response.close();
                String text = new String(out.toByteArray(), StandardCharsets.UTF_8);
                if (code < 200 || code >= 300) {
                    String message = "HTTP " + code;
                    try {
                        JSONObject envelope = new JSONObject(text);
                        message = envelope.optString("Message", message);
                    } catch (Exception ignored) { }
                    throw new IllegalStateException(message);
                }
                JSONObject envelope = new JSONObject(text);
                JSONObject data = envelope.optJSONObject("Data");
                String title = data == null ? displayName : data.optString("title", displayName);
                String documentId = data == null ? "" : data.optString("id", "");
                MAIN.post(() -> callback.onDone(true, title, documentId));
            } catch (Exception e) {
                String msg = e.getMessage() == null ? e.toString() : e.getMessage();
                MAIN.post(() -> callback.onDone(false, msg, ""));
            } finally {
                if (conn != null) conn.disconnect();
            }
        }).start();
    }
}
