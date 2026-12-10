package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

/**
 * 原生端个人数据同步：从后端读取当前账号资料、默认成员档案、体检和手环摘要。
 * 所有回调在主线程；失败时回调错误，UI 使用“未填写/暂无数据”而不是演示数据。
 */
public final class NativePersonalData {
    public interface Listener {
        void onLoaded(JSONObject data);
        void onError(String message);
    }

    private NativePersonalData() {}

    public static String clean(String value) {
        if (value == null) return "";
        String text = value.trim();
        if (text.isEmpty() || "null".equalsIgnoreCase(text) || "undefined".equalsIgnoreCase(text)) return "";
        return DisplayText.clean(text);
    }

    public static void load(Context context, Listener listener) {
        Context app = context.getApplicationContext();
        ApiClient api = new ApiClient(app);
        JSONObject result = new JSONObject();
        SessionStore store = new SessionStore(app);

        api.get("/api/v1/users/me", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject me) {
                String name = clean(me.optString("real_name", ""));
                if (name.isEmpty()) name = clean(me.optString("username", ""));
                if (name.isEmpty()) name = clean(me.optString("phone", ""));
                if (!name.isEmpty()) store.save(store.server(), store.email(), store.token(), name);
                put(result, "account_name", name);
                loadOnboarding(api, store, result, listener);
            }

            @Override
            public void onError(String message) {
                loadOnboarding(api, store, result, listener);
            }
        });
    }

    private static void loadOnboarding(ApiClient api, SessionStore store, JSONObject result, Listener listener) {
        api.get("/api/v1/onboarding/status", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject status) {
                String memberId = clean(status.optString("member_id", ""));
                String familyId = clean(status.optString("family_id", ""));
                String familyName = clean(status.optString("family_name", ""));
                store.saveMembership(memberId, familyId, familyName);
                put(result, "member_id", memberId);
                put(result, "family_id", familyId);
                put(result, "family_name", familyName);
                if (memberId.isEmpty()) {
                    loadDefaultMember(api, store, result, listener);
                } else {
                    loadDossier(api, store, result, listener, memberId);
                }
            }

            @Override
            public void onError(String message) {
                loadDefaultMember(api, store, result, listener);
            }
        });
    }

    private static void loadDefaultMember(ApiClient api, SessionStore store, JSONObject result, Listener listener) {
        api.get("/api/v1/records/families", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                JSONArray items = data.optJSONArray("items");
                if (items == null || items.length() == 0) {
                    listener.onError("还没有家庭档案");
                    return;
                }
                JSONObject family = items.optJSONObject(0);
                String memberId = clean(data.optString("default_member_id",
                        family == null ? "" : family.optString("default_member_id")));
                String familyId = clean(data.optString("default_family_id",
                        family == null ? "" : family.optString("id")));
                String familyName = family == null ? "" : clean(family.optString("name"));
                if (memberId.isEmpty()) {
                    listener.onError("还没有成员档案");
                    return;
                }
                store.saveMembership(memberId, familyId, familyName);
                put(result, "member_id", memberId);
                put(result, "family_id", familyId);
                put(result, "family_name", familyName);
                loadDossier(api, store, result, listener, memberId);
            }

            @Override
            public void onError(String message) {
                listener.onError(message);
            }
        });
    }

    private static void loadDossier(ApiClient api, SessionStore store, JSONObject result,
                                    Listener listener, String memberId) {
        api.get("/api/v1/records/members/" + memberId, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject dossier) {
                put(result, "member", dossier.optJSONObject("member"));
                put(result, "family", dossier.optJSONObject("family"));
                put(result, "profile", dossier.optJSONObject("profile"));
                put(result, "checkups", dossier.optJSONArray("checkups"));
                put(result, "documents", dossier.optJSONArray("documents"));
                loadWearable(api, result, listener, memberId);
            }

            @Override
            public void onError(String message) {
                loadWearable(api, result, listener, memberId);
            }
        });
    }

    private static void loadWearable(ApiClient api, JSONObject result, Listener listener, String memberId) {
        api.get("/api/v1/members/" + memberId + "/wearables/summary?days=7", new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject data) {
                put(result, "wearable", data);
                listener.onLoaded(result);
            }

            @Override
            public void onError(String message) {
                listener.onLoaded(result);
            }
        });
    }

    private static void put(JSONObject target, String key, Object value) {
        try {
            target.put(key, value == null ? JSONObject.NULL : value);
        } catch (Exception ignored) {
        }
    }
}
