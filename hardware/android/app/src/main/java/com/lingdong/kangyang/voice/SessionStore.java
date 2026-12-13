package com.lingdong.kangyang.voice;

import android.content.Context;
import android.content.SharedPreferences;

/** 设备会话持久化：服务器地址/账号/token（生产请换 EncryptedSharedPreferences）。 */
public class SessionStore {
    private static final String PREF = "voice_robot_session";
    private final SharedPreferences prefs;
    private final android.content.Context appContext;

    public SessionStore(Context context) {
        appContext = context.getApplicationContext();
        prefs = appContext.getSharedPreferences(PREF, Context.MODE_PRIVATE);
    }

    public SharedPreferences prefs() {
        return prefs;
    }

    public void save(String server, String email, String token) {
        save(server, email, token, "");
    }

    public void save(String server, String email, String token, String displayName) {
        prefs.edit()
                .putString("server", server)
                .putString("email", email)
                .putString("token", token)
                .putString("display_name", clean(displayName))
                .apply();
    }

    public void saveMembership(String memberId, String familyId, String familyName) {
        prefs.edit()
                .putString("member_id", clean(memberId))
                .putString("family_id", clean(familyId))
                .putString("family_name", clean(familyName))
                .apply();
    }

    public String memberId() { return clean(prefs.getString("member_id", "")); }

    /** 问询称呼需按年龄/性别变化；由成员档案接口成功后缓存。 */
    public void saveMemberDemographics(String gender, String birthDate) {
        prefs.edit()
                .putString("member_gender", clean(gender))
                .putString("member_birth_date", clean(birthDate))
                .apply();
    }

    public String memberGender() { return clean(prefs.getString("member_gender", "")); }

    public String memberBirthDate() { return clean(prefs.getString("member_birth_date", "")); }


    public String conversationId() { return clean(prefs.getString("conversation_id", "")); }

    public String refreshToken() { return clean(prefs.getString("refresh_token", "")); }

    public String language() {
        String value = clean(prefs.getString("language", ""));
        if (!value.isEmpty()) return value;
        java.util.Locale locale = java.util.Locale.getDefault();
        String lang = locale.getLanguage();
        if ("zh".equals(lang)) return "zh-CN";
        if ("th".equals(lang)) return "th-TH";
        if ("vi".equals(lang)) return "vi-VN";
        if ("id".equals(lang) || "in".equals(lang)) return "id-ID";
        if ("ms".equals(lang)) return "ms-MY";
        if ("fil".equals(lang) || "tl".equals(lang)) return "fil-PH";
        return "en";
    }

    public void saveLanguage(String value) {
        prefs.edit().putString("language", clean(value)).apply();
    }

    public void saveRefreshToken(String value) {
        prefs.edit().putString("refresh_token", clean(value)).apply();
    }

    public void saveConversationId(String value) {
        prefs.edit().putString("conversation_id", clean(value)).apply();
    }
    public String familyId() { return clean(prefs.getString("family_id", "")); }
    public String familyName() { return clean(prefs.getString("family_name", "")); }

    private static String clean(String value) {
        if (value == null) return "";
        String text = value.trim();
        if (text.isEmpty() || "null".equalsIgnoreCase(text) || "undefined".equalsIgnoreCase(text)) return "";
        return text;
    }

    public void clear() {
        prefs.edit().clear().apply();
        // 换账号必须清除智能穿戴设备绑定，否则新账号可能复用旧账号的 ingest token。
        // P0（2026-12-11）：多设备列表 wearable_device_list 也必须清，否则它保存的
        // active_mac/快照会被 ensureActive 恢复成"当前设备"，把别家的 IZ18 显示到新账号上。
        try {
            appContext.getSharedPreferences("ring_device", Context.MODE_PRIVATE).edit().clear().apply();
            appContext.getSharedPreferences("ring_connection", Context.MODE_PRIVATE).edit().clear().apply();
            appContext.getSharedPreferences("wearable_device_list", Context.MODE_PRIVATE)
                    .edit().clear().apply();
        } catch (Throwable ignored) {
        }
    }

    public void saveRole(String role) {
        prefs.edit().putString("role", role).apply();
    }

    /** 家庭邀请申请人待审核标记：审核通过前首页功能需锁定。 */
    public boolean familyApprovalPending() {
        return prefs.getBoolean("family_approval_pending", false);
    }

    public void setFamilyApprovalPending(boolean pending) {
        prefs.edit().putBoolean("family_approval_pending", pending).apply();
    }

    public String role() {
        String value = prefs.getString("role", "user");
        return value == null || value.isEmpty() ? "user" : value;
    }

    public boolean isCoach() {
        return "coach".equals(role());
    }

    public String displayName() {
        String value = clean(prefs.getString("display_name", ""));
        if (!value.isEmpty()) return value;
        String account = clean(email());
        if (account.isEmpty()) return "康养用户";
        int at = account.indexOf('@');
        if (at > 0) return account.substring(0, at);
        if (account.length() >= 11) return "家人 " + account.substring(account.length() - 4);
        return account;
    }

    public String server() {
        String value = prefs.getString("server", "https://tend.ldityun.com");
        if (value == null) return "https://tend.ldityun.com";
        value = value.trim().replaceAll("/+$", "");
        if (value.isEmpty()) return "https://tend.ldityun.com";
        // 老版本默认 http，API 在 http 下会丢失 Bearer 头，统一升级到 https。
        if (value.equalsIgnoreCase("http://tend.ldityun.com")) return "https://tend.ldityun.com";
        return value;
    }
    public String email() { return clean(prefs.getString("email", "")); }
    public String token() { return clean(prefs.getString("token", "")); }
}
