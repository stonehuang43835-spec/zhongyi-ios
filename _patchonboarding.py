import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\OnboardingActivity.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    "    private String gender = \"\";\n",
    "    private String gender = \"\";\n    private String prefillName = \"\";\n    private String prefillBirth = \"\";\n    private String prefillPhone = \"\";\n    private String prefillHeight = \"\";\n    private String prefillWeight = \"\";\n    private String prefillCity = \"\";\n",
    1,
)

old = '''                applyStatus(data);
                if (statusFamilyId.isEmpty()) {
                    renderForm();
                } else {
                    loadFamilySeatThenRender();
                }'''
new = '''                applyStatus(data);
                loadSavedBasicInfo(() -> {
                    if (statusFamilyId.isEmpty()) {
                        renderForm();
                    } else {
                        loadFamilySeatThenRender();
                    }
                });'''
assert old in s
s = s.replace(old, new, 1)

anchor = "    /** 已有家庭时先取真实人数上限，避免重新提交把家庭名额改小。 */"
method = '''    /** 编辑档案时先回填已保存的 basic_info，避免移动端显示为空。 */
    private void loadSavedBasicInfo(Runnable next) {
        prefillName = "";
        prefillBirth = "";
        prefillPhone = "";
        prefillHeight = "";
        prefillWeight = "";
        prefillCity = "";
        prefillGender = "";
        if (memberId.isEmpty()) {
            next.run();
            return;
        }
        api.get("/api/v1/records/members/" + memberId, new ApiClient.JsonCallback() {
            @Override
            public void onSuccess(JSONObject dossier) {
                JSONObject member = dossier.optJSONObject("member");
                JSONObject profile = dossier.optJSONObject("profile");
                JSONObject basic = profile == null ? null : profile.optJSONObject("basic_info");
                if (member != null) {
                    prefillName = str(member, "name");
                    prefillBirth = str(member, "birth_date");
                    String g = str(member, "gender");
                    if (!g.isEmpty() && !"unknown".equalsIgnoreCase(g)) prefillGender = g;
                }
                if (basic != null) {
                    if (prefillName.isEmpty()) prefillName = str(basic, "name");
                    if (prefillBirth.isEmpty()) prefillBirth = str(basic, "birth_date");
                    if (prefillPhone.isEmpty()) prefillPhone = str(basic, "phone");
                    prefillHeight = str(basic, "height_cm");
                    prefillWeight = str(basic, "weight_kg");
                    prefillCity = str(basic, "city");
                    String g = str(basic, "gender");
                    if ("女".equals(g)) prefillGender = "female";
                    else if ("男".equals(g)) prefillGender = "male";
                    else if (!g.isEmpty() && prefillGender.isEmpty()) prefillGender = g;
                }
                if (!prefillGender.isEmpty()) gender = prefillGender;
                next.run();
            }

            @Override
            public void onError(String message) {
                next.run();
            }
        });
    }

    /** 已有家庭时先取真实人数上限，避免重新提交把家庭名额改小。 */'''
assert anchor in s
s = s.replace(anchor, method, 1)

# Apply prefill values after city input is added
anchor2 = "        cityInput = NativeUi.input(this, \"所在城市\", false);\n        body.addView(cityInput);"
add2 = anchor2 + "\n\n        if (!prefillName.isEmpty()) nameInput.setText(prefillName);\n        if (!prefillBirth.isEmpty()) birthInput.setText(prefillBirth);\n        if (!prefillPhone.isEmpty()) phoneInput.setText(prefillPhone);\n        if (!prefillHeight.isEmpty()) heightInput.setText(prefillHeight);\n        if (!prefillWeight.isEmpty()) weightInput.setText(prefillWeight);\n        if (!prefillCity.isEmpty()) cityInput.setText(prefillCity);"
assert anchor2 in s
s = s.replace(anchor2, add2, 1)

# Add prefillGender field near gender
s = s.replace(
    "    private String prefillName = \"\";\n",
    "    private String prefillName = \"\";\n    private String prefillGender = \"\";\n",
    1,
)

io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('onboarding prefill')
