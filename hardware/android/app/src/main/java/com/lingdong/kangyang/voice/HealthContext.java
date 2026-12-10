package com.lingdong.kangyang.voice;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * 用户健康档案上下文：年龄/性别/BMI、慢病既往史、用药、生活方式、中医体质。
 * 用于指标详情页"结合健康档案"的个性化深度分析。
 */
public final class HealthContext {
    public interface Callback {
        void onReady(HealthContext context);
    }

    public int age;
    public String gender = "";
    public double bmi;
    public String constitution = "";
    public final List<String> conditions = new ArrayList<>();
    public final List<String> medications = new ArrayList<>();
    public final List<String> lifestyle = new ArrayList<>();
    public final List<String> allergies = new ArrayList<>();
    public final List<String> tags = new ArrayList<>();
    public String fallbackText = "";
    public boolean loaded;

    private HealthContext() {
    }

    public static HealthContext empty() {
        return new HealthContext();
    }

    public String conditionText() {
        return textOfConditions();
    }

    public boolean hasHepatitis() {
        String text = textOfConditions();
        return text.contains("乙肝") || text.contains("脂肪肝") || text.contains("肝功能")
                || text.contains("肝硬化") || text.contains("肝炎");
    }

    public boolean hasGout() {
        String text = textOfConditions();
        return text.contains("尿酸") || text.contains("痛风") || text.contains("高尿酸");
    }

    public boolean hasKidneyIssue() {
        String text = textOfConditions();
        return text.contains("肾病") || text.contains("肾功能") || text.contains("肌酐")
                || text.contains("尿蛋白") || text.contains("eGFR") || text.contains("CKD");
    }

    /** 是否已经从 member/profile 或今日方案缓存拿到可用档案；用于避免刷新失败覆盖好快照。 */
    public boolean hasMeaningfulData() {
        return age > 0 || bmi > 0 || !conditions.isEmpty() || !constitution.isEmpty()
                || !tags.isEmpty() || !fallbackText.isEmpty();
    }

    public boolean hasConstitution(String... words) {
        if (constitution == null) return false;
        for (String word : words) {
            if (word != null && !word.isEmpty() && constitution.contains(word)) return true;
        }
        return false;
    }

    public static void load(Context context, Callback callback) {
        final Context app = context.getApplicationContext();
        NativePersonalData.load(context, new NativePersonalData.Listener() {
            @Override public void onLoaded(JSONObject data) {
                HealthContext ctx = from(data);
                VoicePlaybackStore.ensureDefault(app, ctx.age);
                ctx.applyGuidanceFallback(app);
                if (callback != null) callback.onReady(ctx);
            }

            @Override public void onError(String message) {
                HealthContext ctx = new HealthContext();
                ctx.applyGuidanceFallback(app);
                if (callback != null) callback.onReady(ctx);
            }
        });
    }

    /**
     * 会员到期/离线时档案接口可能 403；用最近一次今日方案缓存里的档案依据兜底，
     * 至少保住高血压/血脂/乙肝/体质等关键标签，避免个性化卡片退化成"档案不完整"。
     */
    public void applyGuidanceFallback(Context context) {
        if (context == null) return;
        if (!conditions.isEmpty() || !constitution.isEmpty() || !fallbackText.isEmpty()) return;
        try {
            String memberId = new SessionStore(context).memberId();
            if (memberId == null || memberId.isEmpty()) return;
            JSONObject guidance = DailyGuidanceCache.get(context, memberId);
            if (guidance == null) return;
            StringBuilder text = new StringBuilder();
            appendArrayText(text, guidance.optJSONArray("basis"));
            appendArrayText(text, guidance.optJSONArray("personalization"));
            text.append(' ').append(NativePersonalData.clean(guidance.optString("headline", "")));
            fallbackText = text.toString().trim();
            if (fallbackText.contains("高血压")) conditions.add("高血压");
            if (fallbackText.contains("高脂") || fallbackText.contains("血脂")) conditions.add("高脂血症");
            if (fallbackText.contains("乙肝") || fallbackText.contains("肝脏") || fallbackText.contains("肝功能")) conditions.add("肝脏相关");
            if (fallbackText.contains("糖尿病") || fallbackText.contains("血糖")) conditions.add("血糖相关");
            if (fallbackText.contains("胃肠") || fallbackText.contains("胃")) conditions.add("胃肠敏感");
            if (fallbackText.contains("脾虚") || fallbackText.contains("湿")) constitution = "脾虚湿困";
            if (fallbackText.contains("阳虚") || fallbackText.contains("畏寒")) constitution = constitution + " 阳虚畏寒";
            buildTags();
            loaded = true;
        } catch (Throwable ignored) {
        }
    }

    private static void appendArrayText(StringBuilder sb, JSONArray array) {
        if (array == null) return;
        for (int i = 0; i < array.length(); i++) {
            String value = NativePersonalData.clean(array.optString(i, ""));
            if (!value.isEmpty()) sb.append(' ').append(value);
        }
    }

    public static HealthContext from(JSONObject data) {
        HealthContext ctx = new HealthContext();
        if (data == null) return ctx;
        JSONObject member = data.optJSONObject("member");
        JSONObject profile = data.optJSONObject("profile");
        if (profile == null) profile = new JSONObject();

        // 年龄 / 性别 / BMI
        if (member != null) {
            ctx.age = member.optInt("age", 0);
            ctx.gender = NativePersonalData.clean(member.optString("gender", ""));
        }
        JSONObject basic = profile.optJSONObject("basic_info");
        if (basic != null) {
            if (ctx.gender.isEmpty()) ctx.gender = NativePersonalData.clean(basic.optString("gender", ""));
            double height = basic.optDouble("height_cm", 0);
            double weight = basic.optDouble("weight_kg", 0);
            if (height > 0 && weight > 0) ctx.bmi = weight / Math.pow(height / 100.0, 2);
        }
        ctx.constitution = NativePersonalData.clean(profile.optString("constitution", ""));

        JSONArray past = profile.optJSONArray("past_history");
        if (past != null) {
            for (int i = 0; i < past.length(); i++) {
                JSONObject item = past.optJSONObject(i);
                if (item == null) continue;
                String name = NativePersonalData.clean(item.optString("condition", ""));
                if (name.isEmpty()) name = NativePersonalData.clean(item.optString("name", ""));
                if (name.isEmpty()) continue;
                ctx.conditions.add(name);
            }
        }
        JSONArray allergyRows = profile.optJSONArray("allergies");
        if (allergyRows == null) allergyRows = profile.optJSONArray("allergy_history");
        if (allergyRows != null) {
            for (int i = 0; i < allergyRows.length(); i++) {
                JSONObject item = allergyRows.optJSONObject(i);
                String name = item == null ? NativePersonalData.clean(allergyRows.optString(i, ""))
                        : NativePersonalData.clean(item.optString("allergen", ""));
                if (name.isEmpty() && item != null) name = NativePersonalData.clean(item.optString("name", ""));
                if (!name.isEmpty() && !"无".equals(name) && !"未知".equals(name)
                        && !"暂无".equals(name)) ctx.allergies.add(name);
            }
        }
        JSONArray meds = profile.optJSONArray("medications");
        if (meds != null) {
            for (int i = 0; i < meds.length(); i++) {
                JSONObject item = meds.optJSONObject(i);
                if (item == null) continue;
                String name = NativePersonalData.clean(item.optString("name", ""));
                if (name.isEmpty()) name = NativePersonalData.clean(item.optString("drug", ""));
                if (!name.isEmpty()) ctx.medications.add(name);
            }
        }
        JSONArray life = profile.optJSONArray("lifestyle");
        if (life != null) {
            for (int i = 0; i < life.length(); i++) {
                String text = NativePersonalData.clean(life.optString(i, ""));
                if (!text.isEmpty()) ctx.lifestyle.add(text);
            }
        }
        ctx.buildTags();
        ctx.loaded = true;
        return ctx;
    }

    private void buildTags() {
        tags.clear();
        if (age > 0) tags.add(age + " 岁" + ("female".equalsIgnoreCase(gender) ? "·女" : "·男"));
        if (bmi > 0) {
            String bmiText = String.format(Locale.CHINA, "BMI %.1f", bmi);
            if (bmi >= 28) bmiText += " 肥胖";
            else if (bmi >= 24) bmiText += " 超重";
            tags.add(bmiText);
        }
        String all = textOfConditions();
        if (all.contains("高血压")) tags.add("高血压");
        if (all.contains("糖尿病")) tags.add("糖尿病");
        if (all.contains("冠心病") || all.contains("器质性心脏") || all.contains("心律失常")) tags.add("心脏疾病");
        if (all.contains("甲减") || all.contains("甲状腺功能减退")) tags.add("甲状腺功能减退");
        if (all.contains("高血脂") || all.contains("血脂") || all.contains("高脂")) tags.add("高血脂");
        if (all.contains("胃溃疡") || all.contains("胃炎") || all.contains("胃肠")) tags.add("胃肠敏感");
        if (all.contains("乙肝") || all.contains("肝")) tags.add("肝脏相关");
        if (all.contains("睡眠差") || all.contains("失眠") || all.contains("多梦") || all.contains("易醒")) tags.add("睡眠不佳");
        if (constitution.contains("脾虚") || constitution.contains("湿")) tags.add("脾虚湿困");
        if (constitution.contains("肝郁")) tags.add("肝郁");
        if (constitution.contains("阳虚") || constitution.contains("寒")) tags.add("阳虚/畏寒");
        if (!medications.isEmpty()) tags.add("长期用药 " + medications.size() + " 种");
        if (!allergies.isEmpty()) tags.add("过敏 " + allergies.size() + " 项");
    }

    private String textOfConditions() {
        StringBuilder sb = new StringBuilder();
        for (String c : conditions) sb.append(c).append('\n');
        sb.append(constitution).append('\n');
        for (String l : lifestyle) sb.append(l).append('\n');
        if (fallbackText != null) sb.append(fallbackText).append('\n');
        return sb.toString();
    }

    public boolean hasHypertension() {
        return textOfConditions().contains("高血压");
    }

    public boolean hasDiabetes() {
        return textOfConditions().contains("糖尿病");
    }

    public boolean hasHeartDisease() {
        String text = textOfConditions();
        return text.contains("冠心病") || text.contains("器质性心脏") || text.contains("心律失常") || text.contains("心衰");
    }

    public boolean hasHypothyroid() {
        String text = textOfConditions();
        return text.contains("甲减") || text.contains("甲状腺功能减退");
    }

    public boolean hasHyperlipidemia() {
        String text = textOfConditions();
        return text.contains("高血脂") || text.contains("血脂") || text.contains("高脂");
    }

    public boolean hasGastricIssue() {
        String text = textOfConditions();
        return text.contains("胃溃疡") || text.contains("胃炎") || text.contains("胃肠");
    }

    public boolean hasSleepIssue() {
        String text = textOfConditions();
        return text.contains("睡眠差") || text.contains("失眠") || text.contains("多梦") || text.contains("易醒");
    }

    public boolean overweight() {
        return bmi >= 24;
    }

    public boolean hasBetaBlocker() {
        for (String m : medications) if (m.contains("洛尔")) return true;
        return false;
    }

    public String medicationSummary() {
        return medications.isEmpty() ? "" : medications.get(0);
    }

    public String medicationText() {
        StringBuilder sb = new StringBuilder();
        for (String med : medications) {
            if (med != null && !med.isEmpty()) sb.append(med).append(' ');
        }
        sb.append(fallbackText == null ? "" : fallbackText);
        return sb.toString();
    }

    public boolean hasAllergy(String food) {
        if (food == null) return false;
        for (String allergy : allergies) {
            if (allergy != null && !allergy.isEmpty()
                    && (food.contains(allergy) || allergy.contains(food))) return true;
        }
        return false;
    }
}
