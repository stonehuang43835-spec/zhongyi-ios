package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * TOKEN 加油包（task-85）：额度/购买/流水客户端模型与接口封装。
 *
 * <p>点数口径（docs/membership-token-design.md）：1 点 = 1 次 AI 健康对话；
 * 报告解析 10 点/次、健康分析 5 点/次；有效期 365 天；仅当前账号可用。</p>
 */
public final class TokenPacks {
    public static final String PRODUCTS_URL = "/api/v1/membership/token-products";
    public static final String STATUS_URL = "/api/v1/membership/token-status";
    public static final String ORDERS_URL = "/api/v1/membership/token-orders";
    public static final String USAGE_URL = "/api/v1/membership/usage";

    /** 内置 5 档（后端不可用/未部署时保证 UI 可展示；购买仍需服务端）。 */
    public static final int[][] BUILTIN = {
            {10, 20}, {20, 45}, {30, 72}, {50, 130}, {100, 280}
    };
    public static final int VALID_DAYS = 365;
    /** 每次消耗点数（与技术方案一致）。 */
    public static final int COST_CHAT = 1;
    public static final int COST_ANALYSIS = 5;
    public static final int COST_REPORT = 10;
    public static final int DAILY_LIMIT = 300;

    private TokenPacks() {
    }

    public static final class Pack {
        public String code;
        public int priceCents;
        public int tokens;
        public int validDays;
        public String name;

        public Pack(String code, int priceCents, int tokens, int validDays, String name) {
            this.code = code;
            this.priceCents = priceCents;
            this.tokens = tokens;
            this.validDays = validDays;
            this.name = name;
        }

        public String yuan() {
            return formatYuan(priceCents);
        }

        public String perPoint() {
            if (tokens <= 0) return "-";
            return String.format(java.util.Locale.CHINA, "%.3f", priceCents / 100.0 / tokens);
        }
    }

    public interface PacksCallback {
        void onPacks(List<Pack> packs, boolean fromServer);
    }

    public interface JsonCallback {
        void onData(JSONObject data);

        void onError(String message);
    }

    /** 内置 5 档（离线可用）。 */
    public static List<Pack> builtinPacks() {
        List<Pack> packs = new ArrayList<>();
        for (int[] item : BUILTIN) {
            // 后端目录 product_code 为 pack_10/pack_20/...，必须与服务端一致，否则下单 404/422。
            String code = "pack_" + item[0];
            packs.add(new Pack(code, item[0] * 100, item[1], VALID_DAYS, code));
        }
        return packs;
    }

    public static List<Pack> parsePacks(JSONObject data) {
        List<Pack> packs = new ArrayList<>();
        if (data == null) return packs;
        JSONArray array = data.optJSONArray("items");
        if (array == null) array = data.optJSONArray("products");
        if (array == null && data.has("code")) {
            array = new JSONArray();
            array.put(data);
        }
        if (array == null) return packs;
        for (int i = 0; i < array.length(); i++) {
            JSONObject item = array.optJSONObject(i);
            if (item == null) continue;
            int cents = item.optInt("price_cents", 0);
            if (cents <= 0) {
                double yuan = item.optDouble("price_yuan", item.optDouble("name_yuan", 0));
                cents = (int) Math.round(yuan * 100);
            }
            int tokens = item.optInt("tokens", item.optInt("points", 0));
            if (tokens <= 0) continue;
            packs.add(new Pack(item.optString("code", "token_" + cents / 100), cents, tokens,
                    item.optInt("valid_days", VALID_DAYS),
                    item.optString("name", item.optString("display_name", ""))));
        }
        return packs;
    }

    /** 拉取产品；失败回退内置。 */
    public static void fetchPacks(Context context, PacksCallback callback) {
        if (callback == null) return;
        new ApiClient(context).get(PRODUCTS_URL, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                List<Pack> packs = parsePacks(data);
                if (packs.isEmpty()) packs = builtinPacks();
                callback.onPacks(packs, true);
            }

            @Override public void onError(String message) {
                callback.onPacks(builtinPacks(), false);
            }
        });
    }

    public static void fetchStatus(Context context, JsonCallback callback) {
        new ApiClient(context).get(STATUS_URL, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                callback.onData(data);
            }

            @Override public void onError(String message) {
                callback.onError(message);
            }
        });
    }

    public static void fetchUsage(Context context, JsonCallback callback) {
        new ApiClient(context).get(USAGE_URL, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                callback.onData(data);
            }

            @Override public void onError(String message) {
                callback.onError(message);
            }
        });
    }

    public interface PurchaseCallback {
        void onPaid(int balance, String orderNo);

        void onError(String message);
    }

    /** mock 支付：创建订单 → 调 pay 接口（服务端开发期为 mock），成功后返回余额。 */
    public static void purchase(final Context context, final Pack pack, final PurchaseCallback callback) {
        if (pack == null || callback == null) return;
        JSONObject body = new JSONObject();
        try {
            body.put("product_code", pack.code);
        } catch (Exception ignored) {
        }
        new ApiClient(context).post(ORDERS_URL, body, new ApiClient.JsonCallback() {
            @Override public void onSuccess(JSONObject data) {
                JSONObject order = data == null ? null : data.optJSONObject("order");
                if (order == null) order = data;
                String orderId = order == null ? "" : order.optString("id", order.optString("order_no", ""));
                if (orderId.isEmpty()) {
                    callback.onError("order id missing");
                    return;
                }
                new ApiClient(context).post(ORDERS_URL + "/" + orderId + "/pay", new JSONObject(),
                        new ApiClient.JsonCallback() {
                            @Override public void onSuccess(JSONObject payData) {
                                JSONObject token = payData == null ? null : payData.optJSONObject("token");
                                int balance = token != null ? token.optInt("balance", 0)
                                        : (payData == null ? 0 : payData.optInt("balance", 0));
                                callback.onPaid(balance, orderId);
                            }

                            @Override public void onError(String message) {
                                callback.onError(message);
                            }
                        });
            }

            @Override public void onError(String message) {
                callback.onError(message);
            }
        });
    }

    public static String formatYuan(int cents) {
        if (cents % 100 == 0) return "¥" + (cents / 100);
        return String.format(java.util.Locale.CHINA, "¥%.2f", cents / 100.0);
    }

    /** 从错误信息里解析 TokenRequired（HTTP 402 / code=TokenRequired）。 */
    public static JSONObject extractTokenRequired(String message) {
        if (message == null) return null;
        String text = message.trim();
        if (!(text.contains("TokenRequired") || text.contains("402") || text.contains("402"))) {
            // 仍尝试 JSON 解析（可能仅包含 code）
        }
        int start = text.indexOf('{');
        int end = text.lastIndexOf('}');
        if (start < 0 || end <= start) return null;
        try {
            JSONObject json = new JSONObject(text.substring(start, end + 1));
            String code = json.optString("code", "");
            if ("TokenRequired".equals(code) || json.optInt("status", 0) == 402) return json;
            JSONObject inner = json.optJSONObject("Data");
            if (inner != null && "TokenRequired".equals(inner.optString("code", ""))) return inner;
        } catch (Exception ignored) {
        }
        return null;
    }

    public static boolean isTokenRequired(String message) {
        if (message == null) return false;
        return message.contains("TokenRequired") || extractTokenRequired(message) != null
                || message.contains("402");
    }
}
