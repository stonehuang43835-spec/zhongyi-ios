package com.lingdong.kangyang.voice;

import android.content.Context;

/**
 * 天气穿衣建议：按体感温度、早晚温差、风雨、空气质量与用户健康档案生成。
 *
 * <p>只做日常康养提醒，不做诊断/治疗建议。返回的文案已经是目标语言（走 UiTranslator）。</p>
 */
public final class WeatherAdvice {
    public static final class Advice {
        public final String dress;
        public final String personal;

        Advice(String dress, String personal) {
            this.dress = dress == null ? "" : dress;
            this.personal = personal == null ? "" : personal;
        }
    }

    private WeatherAdvice() {
    }

    public static Advice build(Context context, HomeWeather.Snapshot weather, HealthContext health) {
        if (weather == null) return new Advice("", "");
        StringBuilder dress = new StringBuilder(tr(context, baseDress(weather.feelsLike())));
        String extra = extraDress(context, weather);
        if (!extra.isEmpty()) {
            dress.append(' ').append(extra);
        }
        return new Advice(dress.toString(), personalAdvice(context, weather, health));
    }

    /** 体感温度分档。 */
    private static String baseDress(double feels) {
        if (feels <= 0) return "天气很冷，穿厚羽绒服，戴帽子、围巾和手套。";
        if (feels <= 8) return "天气冷，穿羽绒服或厚棉衣，注意保暖。";
        if (feels <= 15) return "天气偏凉，穿厚外套加毛衣，别着凉。";
        if (feels <= 20) return "天气凉爽，穿薄外套或风衣，里面配长袖。";
        if (feels <= 25) return "温度舒适，穿长袖或薄外套即可。";
        if (feels <= 30) return "天气偏热，穿短袖或薄衣，注意防晒补水。";
        return "天气炎热，穿轻薄透气的衣服，避开正午外出。";
    }

    /** 雨雪/大风/温差/空气，最多补一条，避免卡片太长。 */
    private static String extraDress(Context context, HomeWeather.Snapshot weather) {
        if (weather.rainProbability >= 60 || weather.precipitation > 0.3
                || isRainOrSnow(weather.weatherCode)) {
            return tr(context, "有雨雪，出门带伞，路滑慢走。");
        }
        if (weather.windKph >= 29) {
            return tr(context, "风大，穿防风外套，戴帽子护住头颈。");
        }
        if (weather.tempMax - weather.tempMin >= 8) {
            return tr(context, "早晚温差大，先穿外套，热了再脱。");
        }
        if (weather.aqi >= 100 || weather.pm25 >= 75) {
            return tr(context, "空气不太好，出门戴口罩，少去人多的地方。");
        }
        return "";
    }

    /** 结合档案给一条个性化提醒；没有档案时返回空，不编造。 */
    private static String personalAdvice(Context context, HomeWeather.Snapshot weather,
                                         HealthContext health) {
        if (health == null || !health.hasMeaningfulData()) return "";
        String all = health.conditionText() + " " + health.constitution;
        if (health.hasHypertension()) {
            if (weather.feelsLike() >= 30) {
                return tr(context, "高温天血压容易波动，避开正午外出，按医嘱补水。");
            }
            return tr(context, "您有高血压，清晨和夜里注意保暖，别让头颈受凉。");
        }
        if (health.hasHeartDisease()) {
            return tr(context, "您有心脏方面的问题，天冷别太早出门，注意保暖。");
        }
        if (all.contains("哮喘") || all.contains("慢阻肺") || all.contains("肺气肿")
                || all.contains("支气管") || all.contains("呼吸系统")) {
            return tr(context, "您有呼吸方面的问题，降温或空气差时戴口罩，少去户外。");
        }
        if (all.contains("关节炎") || all.contains("风湿") || all.contains("腰椎")
                || all.contains("颈椎") || all.contains("骨质疏松")) {
            return tr(context, "有关节或风湿不适，阴雨天注意关节保暖，别坐在湿冷处。");
        }
        if (health.hasDiabetes()) {
            return tr(context, "您有糖尿病，注意足部保暖，用暖水袋别烫伤。");
        }
        if (health.hasConstitution("阳虚", "畏寒", "怕冷")
                || all.contains("阳虚") || all.contains("畏寒")) {
            return tr(context, "您体质偏阳虚或怕冷，注意腰腹和脚部保暖。");
        }
        if (health.hasConstitution("阴虚", "内热")
                || all.contains("阴虚") || all.contains("内热")) {
            return tr(context, "您体质偏阴虚，别捂得太厚，出汗后及时减衣。");
        }
        if (health.age >= 65) {
            return tr(context, "您年纪偏大，衣服分层穿，热了再脱，别一次减太多。");
        }
        return "";
    }

    private static boolean isRainOrSnow(int code) {
        return (code >= 51 && code <= 67) || (code >= 71 && code <= 77)
                || (code >= 80 && code <= 86) || code >= 95;
    }

    private static String tr(Context context, String text) {
        return UiTranslator.tr(context, text);
    }
}
