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

/** 上传到个人私库 /api/v1/private-kb/docs（L1，服务端按账号隔离）。 */
public final class PrivateKbUploader {
    public interface Callback {
        void onDone(boolean ok, String message, String docId, boolean duplicate);
    }

    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private PrivateKbUploader() { }

    public static void upload(Context context, Uri uri, String title, String tags,
                              String docType, Callback callback) {
        final Context app = context.getApplicationContext();
        final SessionStore store = new SessionStore(app);
        new Thread(() -> {
            HttpURLConnection conn = null;
            try {
                String displayName = "private-knowledge";
                long size = -1;
                try (android.database.Cursor cursor = app.getContentResolver()
                        .query(uri, null, null, null, null)) {
                    if (cursor != null && cursor.moveToFirst()) {
                        int nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                        int sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE);
                        if (nameIndex >= 0) displayName = cursor.getString(nameIndex);
                        if (sizeIndex >= 0) size = cursor.getLong(sizeIndex);
                    }
                }
                if (size > 20L * 1024 * 1024) {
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

                String boundary = "----pkb" + UUID.randomUUID().toString().replace("-", "");
                URL url = new URL(store.server().replaceAll("/+$", "") + "/api/v1/private-kb/docs");
                conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setConnectTimeout(15000);
                conn.setReadTimeout(120000);
                conn.setDoOutput(true);
                conn.setRequestProperty("Authorization", "Bearer " + store.token());
                conn.setRequestProperty("Accept", "application/json");
                conn.setRequestProperty("Content-Type", "multipart/form-data; boundary=" + boundary);

                StringBuilder head = new StringBuilder();
                addField(head, boundary, "title", title == null ? "" : title.trim());
                addField(head, boundary, "tags", tags == null ? "" : tags.trim());
                addField(head, boundary, "doc_type",
                        docType == null || docType.trim().isEmpty() ? "wiki" : docType.trim());
                head.append("--").append(boundary).append("\r\n")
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
                InputStream response = code >= 200 && code < 300
                        ? conn.getInputStream() : conn.getErrorStream();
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
                JSONObject document = data == null ? null : data.optJSONObject("document");
                String id = document == null ? "" : document.optString("id", "");
                String docTitle = document == null ? displayName : document.optString("title", displayName);
                boolean duplicate = data != null && data.optBoolean("duplicate", false);
                MAIN.post(() -> callback.onDone(true, docTitle, id, duplicate));
            } catch (Exception e) {
                String msg = e.getMessage() == null ? e.toString() : e.getMessage();
                MAIN.post(() -> callback.onDone(false, msg, "", false));
            } finally {
                if (conn != null) conn.disconnect();
            }
        }).start();
    }

    private static void addField(StringBuilder head, String boundary, String name, String value) {
        head.append("--").append(boundary).append("\r\n")
                .append("Content-Disposition: form-data; name=\"").append(name).append("\"\r\n\r\n")
                .append(value == null ? "" : value).append("\r\n");
    }
}
