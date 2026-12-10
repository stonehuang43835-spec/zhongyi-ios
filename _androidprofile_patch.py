import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace('tvName.setText(memberName + "的康养档案");',
              'tvName.setText(getString(R.string.care_profile_suffix, memberName));', 1)
s = s.replace('''                String relationLabel = "self".equals(relation) ? "本人"
                        : "spouse".equals(relation) ? "配偶"
                        : "child".equals(relation) ? "子女"
                        : "parent".equals(relation) ? "父母"
                        : relation.isEmpty() ? "成员" : relation;''',
              '''                String relationLabel = "self".equals(relation) ? getString(R.string.care_relation_self)
                        : "spouse".equals(relation) ? getString(R.string.care_relation_spouse)
                        : "child".equals(relation) ? getString(R.string.care_relation_child)
                        : "parent".equals(relation) ? getString(R.string.care_relation_parent)
                        : relation.isEmpty() ? getString(R.string.care_relation_member) : relation;''', 1)
s = s.replace('''                String genderLabel = "female".equalsIgnoreCase(genderRaw) || "女".equals(genderRaw) ? "女"
                        : "male".equalsIgnoreCase(genderRaw) || "男".equals(genderRaw) ? "男"
                        : "其他".equals(genderRaw) ? "其他" : "性别未填";''',
              '''                String genderLabel = "female".equalsIgnoreCase(genderRaw) || "女".equals(genderRaw) ? getString(R.string.care_gender_female)
                        : "male".equalsIgnoreCase(genderRaw) || "男".equals(genderRaw) ? getString(R.string.care_gender_male)
                        : "其他".equals(genderRaw) ? getString(R.string.care_gender_other) : getString(R.string.care_gender_unknown);''', 1)
s = s.replace('if (years >= 0 && years <= 130) age = years + " 岁";',
              'if (years >= 0 && years <= 130) age = getString(R.string.care_age_years, years);', 1)
s = s.replace('''                tvMeta.setText(relationLabel + " · " + genderLabel + " · " + (age.isEmpty() ? "年龄未知" : age)
                        + " · " + (constitution.isEmpty() ? "体质未评估" : constitution));''',
              '''                tvMeta.setText(relationLabel + " · " + genderLabel + " · " + (age.isEmpty() ? getString(R.string.care_age_unknown) : age)
                        + " · " + (constitution.isEmpty() ? getString(R.string.care_constitution_unassessed) : constitution));''', 1)
s = s.replace('tvDevice.setText(types > 0 ? "已同步 " + types + " 项数据" : "未连接设备 · 点此添加");',
              'tvDevice.setText(types > 0 ? getString(R.string.care_metric_synced, types) : getString(R.string.care_device_disconnected));', 1)
s = s.replace('tvCheckupTitle.setText(title);', 'tvCheckupTitle.setText(title.isEmpty() ? getString(R.string.care_checkup_record) : title);', 1)
s = s.replace('tvCheckupDate.setText(summary.isEmpty() ? "已归档" : summary);',
              'tvCheckupDate.setText(summary.isEmpty() ? getString(R.string.care_archived) : summary);', 1)
s = s.replace('String familyName = NativePersonalData.clean(family.optString("name", "家庭空间"));',
              'String familyName = NativePersonalData.clean(family.optString("name", getString(R.string.care_family_space)));', 1)
s = s.replace('tvFamily.setText(familyName + (count > 0 ? " · " + count + " 人" : ""));',
              'tvFamily.setText(familyName + (count > 0 ? " · " + getString(R.string.care_member_count, count) : ""));', 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('profile i18n patch')
