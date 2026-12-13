package com.lingdong.kangyang.voice;

import java.time.LocalDate;
import java.time.Period;
import java.time.format.DateTimeParseException;

/** 问询问候语里的称呼：按性别、年龄变化，而不是一律叫全名。 */
public final class MemberSalutation {
    private MemberSalutation() {
    }

    /**
     * 黄磊，男，51 岁 → 黄叔叔；65 岁以上女性 → 张奶奶。
     * 年龄/性别缺失时退回全名，不猜测。
     */
    public static String of(String name, String gender, String birthDate, String language) {
        String who = name == null ? "" : name.trim();
        if (who.isEmpty()) who = "您";
        String lang = language == null ? "zh-CN" : language;
        if (!lang.toLowerCase().startsWith("zh")) return who;
        if (who.endsWith("爷爷") || who.endsWith("奶奶")
                || who.endsWith("叔叔") || who.endsWith("阿姨")) {
            return who;
        }
        int age = ageOf(birthDate);
        if (age <= 0) return who;
        String genderValue = gender == null ? "" : gender.trim().toLowerCase();
        boolean male = genderValue.equals("male") || genderValue.equals("m") || genderValue.equals("男");
        boolean female = genderValue.equals("female") || genderValue.equals("f") || genderValue.equals("女");
        if (!male && !female) return who;
        String base = surnameOf(who);
        if (age >= 65) return base + (female ? "奶奶" : "爷爷");
        if (age >= 50) return base + (female ? "阿姨" : "叔叔");
        if (age >= 30) return base + (female ? "姐" : "哥");
        return who;
    }

    private static boolean isFemale(String gender) {
        String value = gender == null ? "" : gender.trim().toLowerCase();
        return value.equals("female") || value.equals("f") || value.equals("女");
    }

    private static String surnameOf(String name) {
        String value = name.replace("先生", "").replace("女士", "").trim();
        if (value.isEmpty()) return name;
        // 中文姓名取姓；英文名保留完整称呼，不在没有把握时硬拆。
        if (value.codePointAt(0) > 127) {
            return new String(Character.toChars(value.codePointAt(0)));
        }
        return value;
    }

    private static int ageOf(String birthDate) {
        String value = birthDate == null ? "" : birthDate.trim();
        if (value.length() < 10) return 0;
        try {
            LocalDate birth = LocalDate.parse(value.substring(0, 10));
            if (birth.isAfter(LocalDate.now())) return 0;
            return Period.between(birth, LocalDate.now()).getYears();
        } catch (DateTimeParseException ignored) {
            return 0;
        }
    }
}
