package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;

/**
 * 后端反查地点名（小区/商场/学校），弥补系统 Geocoder 只给道路名的问题。
 *
 * 实测：系统 Geocoder 在真机上所有点位都返回「港口镇港口大道辅路」；
 * 后端 Photon 能返回「万民汇MO CITY」「红星美凯龙」「木河迳工业区」这类 POI。
 * 网络失败/未登录时返回空串，由调用方回退系统 Geocoder。
 */
public final class LocationReverseClient {
    private static final int TIMEOUT_MS = 4000;

    private LocationReverseClient() {
    }

    /** 同步请求（必须在后台线程调用）；返回「地点名 · 省市区路」或空串。 */
    public static String label(Context context, double lat, double lng) {
        if (context == null) return "";
        try {
            SessionStore store = new SessionStore(context);
            String token = store.token();
            if (token == null || token.trim().isEmpty()) return "";
            String base = store.server().replaceAll("/+$", "");
            if (base.isEmpty()) return "";
            String url = base + "/api/v1/locations/reverse?lat="
                    + URLEncoder.encode(String.valueOf(lat), "UTF-8")
                    + "&lng=" + URLEncoder.encode(String.valueOf(lng), "UTF-8");
            HttpURLConnection conn = (HttpURLConnection) new URL(url).openConnection();
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            conn.setRequestMethod("GET");
            conn.setRequestProperty("Authorization", "Bearer " + token);
            conn.setRequestProperty("Accept", "application/json");
            int code = conn.getResponseCode();
            if (code != 200) return "";
            StringBuilder builder = new StringBuilder();
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(conn.getInputStream(), "UTF-8"))) {
                String line;
                while ((line = reader.readLine()) != null) builder.append(line);
            } finally {
                conn.disconnect();
            }
            JSONObject page = new JSONObject(builder.toString());
            JSONObject data = page.optJSONObject("Data");
            if (data == null) data = page;
            String label = data.optString("label", "").trim();
            if (!label.isEmpty()) return label;
            String name = data.optString("name", "").trim();
            String street = data.optString("street", "").trim();
            if (!name.isEmpty() && !street.isEmpty()) return name + " · " + street;
            return name;
        } catch (Throwable ignored) {
            return "";
        }
    }
}
