import io

p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()

s = s.replace(
    "import android.content.Intent;\nimport android.os.Bundle;",
    "import android.content.Intent;\nimport android.net.Uri;\nimport android.os.Bundle;",
    1,
)
s = s.replace(
    "import android.widget.LinearLayout;\nimport android.widget.TextView;",
    "import android.widget.LinearLayout;\nimport android.widget.TextView;\nimport android.widget.Toast;",
    1,
)
s = s.replace(
    "import androidx.annotation.NonNull;",
    "import androidx.activity.result.ActivityResultLauncher;\nimport androidx.activity.result.contract.ActivityResultContracts;\nimport androidx.annotation.NonNull;",
    1,
)
s = s.replace(
    "public class CareFragment extends Fragment {\n",
    "public class CareFragment extends Fragment {\n    private String careMemberId = \"\";\n    private final ActivityResultLauncher<String> documentPicker =\n            registerForActivityResult(new ActivityResultContracts.GetContent(), this::onDocumentPicked);\n\n",
    1,
)
# set member id
s = s.replace(
    "                JSONArray documents = data.optJSONArray(\"documents\");",
    "                JSONArray documents = data.optJSONArray(\"documents\");\n                careMemberId = NativePersonalData.clean(data.optString(\"member_id\", \"\"));",
    1,
)
# meta from basic_info
old = '''                String relation = member == null ? "" : NativePersonalData.clean(member.optString("relation", ""));
                String relationLabel = "self".equals(relation) ? "本人"
                        : "spouse".equals(relation) ? "配偶"
                        : "child".equals(relation) ? "子女"
                        : "parent".equals(relation) ? "父母"
                        : relation.isEmpty() ? "成员" : relation;
                String age = "";
                if (member != null) {
                    String birth = NativePersonalData.clean(member.optString("birth_date", ""));
                    if (birth.length() >= 10) {
                        try {
                            Date date = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).parse(birth.substring(0, 10));
                            if (date != null) {
                                Calendar birthCal = Calendar.getInstance();
                                birthCal.setTime(date);
                                Calendar now = Calendar.getInstance();
                                int years = now.get(Calendar.YEAR) - birthCal.get(Calendar.YEAR);
                                if (now.get(Calendar.DAY_OF_YEAR) < birthCal.get(Calendar.DAY_OF_YEAR)) years--;
                                if (years >= 0 && years <= 130) age = years + " 岁";
                            }
                        } catch (Exception ignored) {
                        }
                    }
                }
                String constitution = profile == null ? "" : NativePersonalData.clean(profile.optString("constitution", ""));
                tvMeta.setText(relationLabel + " · " + (age.isEmpty() ? "年龄未知" : age)
                        + " · " + (constitution.isEmpty() ? "体质未评估" : constitution));'''
new = '''                String relation = member == null ? "" : NativePersonalData.clean(member.optString("relation", ""));
                String relationLabel = "self".equals(relation) ? "本人"
                        : "spouse".equals(relation) ? "配偶"
                        : "child".equals(relation) ? "子女"
                        : "parent".equals(relation) ? "父母"
                        : relation.isEmpty() ? "成员" : relation;
                JSONObject basic = profile == null ? null : profile.optJSONObject("basic_info");
                String genderRaw = member == null ? "" : NativePersonalData.clean(member.optString("gender", ""));
                if (genderRaw.isEmpty() || "unknown".equalsIgnoreCase(genderRaw)) {
                    genderRaw = basic == null ? "" : NativePersonalData.clean(basic.optString("gender", ""));
                }
                String genderLabel = "female".equalsIgnoreCase(genderRaw) || "女".equals(genderRaw) ? "女"
                        : "male".equalsIgnoreCase(genderRaw) || "男".equals(genderRaw) ? "男"
                        : "其他".equals(genderRaw) ? "其他" : "性别未填";
                String birth = member == null ? "" : NativePersonalData.clean(member.optString("birth_date", ""));
                if (birth.isEmpty() && basic != null) birth = NativePersonalData.clean(basic.optString("birth_date", ""));
                String age = "";
                if (birth.length() >= 10) {
                    try {
                        Date date = new SimpleDateFormat("yyyy-MM-dd", Locale.CHINA).parse(birth.substring(0, 10));
                        if (date != null) {
                            Calendar birthCal = Calendar.getInstance();
                            birthCal.setTime(date);
                            Calendar now = Calendar.getInstance();
                            int years = now.get(Calendar.YEAR) - birthCal.get(Calendar.YEAR);
                            if (now.get(Calendar.DAY_OF_YEAR) < birthCal.get(Calendar.DAY_OF_YEAR)) years--;
                            if (years >= 0 && years <= 130) age = years + " 岁";
                        }
                    } catch (Exception ignored) {
                    }
                }
                String constitution = profile == null ? "" : NativePersonalData.clean(profile.optString("constitution", ""));
                tvMeta.setText(relationLabel + " · " + genderLabel + " · " + (age.isEmpty() ? "年龄未知" : age)
                        + " · " + (constitution.isEmpty() ? "体质未评估" : constitution));'''
assert old in s
s = s.replace(old, new, 1)
# upload click + methods before formatSleep
s = s.replace(
    "        view.findViewById(R.id.btnAddCheckup).setOnClickListener(v ->\n                startActivity(new Intent(requireContext(), RecordsCenterActivity.class)));",
    "        view.findViewById(R.id.btnAddCheckup).setOnClickListener(v ->\n                startActivity(new Intent(requireContext(), RecordsCenterActivity.class)));\n        view.findViewById(R.id.btnUploadCareDoc).setOnClickListener(v -> documentPicker.launch(\"*/*\"));",
    1,
)
s = s.replace(
    "\n    private static String formatSleep(double hours) {",
    "\n    private void onDocumentPicked(Uri uri) {\n        if (uri == null || careMemberId.isEmpty()) {\n            Toast.makeText(requireContext(), \"档案尚未加载，请稍后重试\", Toast.LENGTH_SHORT).show();\n            return;\n        }\n        Toast.makeText(requireContext(), \"正在上传…\", Toast.LENGTH_SHORT).show();\n        DocumentUploader.upload(requireContext(), careMemberId, uri, (ok, message) -> {\n            if (!isAdded()) return;\n            if (ok) {\n                Toast.makeText(requireContext(), \"已上传：\" + message + \"，后台解析中\", Toast.LENGTH_LONG).show();\n            } else {\n                Toast.makeText(requireContext(), \"上传失败：\" + message, Toast.LENGTH_LONG).show();\n            }\n        });\n    }\n\n    private static String formatSleep(double hours) {",
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('care patched')
