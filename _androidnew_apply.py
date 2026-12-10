import io

# Layout strings
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\res\layout\fragment_care.xml'
s = io.open(p, encoding='utf-8').read()
s = s.replace('android:text="健康综合概览"', 'android:text="@string/care_overview_title"')
s = s.replace('android:text="正在根据档案、体检、文档和日常记录生成概览…"', 'android:text="@string/care_overview_loading"')
s = s.replace('android:text="刷新分析"', 'android:text="@string/care_overview_refresh"')
s = s.replace('android:text="语音解读"', 'android:text="@string/care_overview_voice"')
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# CareFragment dynamic strings
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\CareFragment.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace('aiText.setText("AI 综合解读\\n正在结合档案、体检、文档和近期记录生成评析…");',
              'aiText.setText(getString(R.string.care_overview_ai_title) + "\\n" + getString(R.string.care_overview_ai_loading));')
s = s.replace('aiText.setText("AI 综合解读\\n暂不可用：" + data.optString("error", "服务未配置"));',
              'aiText.setText(getString(R.string.care_overview_ai_title) + "\\n" + getString(R.string.care_overview_ai_unavailable) + data.optString("error", ""));')
s = s.replace('aiText.setText("AI 综合解读\\n生成失败：" + message);',
              'aiText.setText(getString(R.string.care_overview_ai_title) + "\\n" + getString(R.string.care_overview_ai_failed) + message);')
s = s.replace('StringBuilder text = new StringBuilder("AI 综合解读\\n");',
              'StringBuilder text = new StringBuilder(getString(R.string.care_overview_ai_title) + "\\n");')
s = s.replace('appendLabeled(text, "身体综合素质", data.optString("body_quality", ""));',
              'appendLabeled(text, getString(R.string.care_overview_ai_body), data.optString("body_quality", ""));')
s = s.replace('appendLabeled(text, "当前情况与风险", data.optString("situation", ""));',
              'appendLabeled(text, getString(R.string.care_overview_ai_situation), data.optString("situation", ""));')
s = s.replace('if (!findings.isEmpty()) text.append("\\n关键发现\\n").append(findings);',
              'if (!findings.isEmpty()) text.append("\\n").append(getString(R.string.care_overview_ai_findings)).append("\\n").append(findings);')
s = s.replace('if (!watch.isEmpty()) text.append("\\n需要重点关注\\n").append(watch);',
              'if (!watch.isEmpty()) text.append("\\n").append(getString(R.string.care_overview_ai_watch)).append("\\n").append(watch);')
s = s.replace('if (!suggestions.isEmpty()) text.append("\\n综合建议\\n").append(suggestions);',
              'if (!suggestions.isEmpty()) text.append("\\n").append(getString(R.string.care_overview_ai_advice)).append("\\n").append(suggestions);')
s = s.replace('if (button != null) button.setText("语音解读");',
              'if (button != null) button.setText(R.string.care_overview_voice);')
s = s.replace('if (button != null) button.setText("停止解读");',
              'if (button != null) button.setText(R.string.care_overview_stop_voice);')
s = s.replace('Toast.makeText(requireContext(), "AI 解读还未生成，请稍候", Toast.LENGTH_SHORT).show();',
              'Toast.makeText(requireContext(), R.string.care_overview_ai_not_ready, Toast.LENGTH_SHORT).show();')
s = s.replace('Toast.makeText(requireContext(), "语音服务不可用", Toast.LENGTH_SHORT).show();',
              'Toast.makeText(requireContext(), R.string.care_overview_voice_unavailable, Toast.LENGTH_SHORT).show();')
s = s.replace('if (strengths != null) strengths.setText("优势\\n" + joinArray(data.optJSONArray("strengths"), "\\n"));',
              'if (strengths != null) strengths.setText(getString(R.string.care_overview_strengths) + "\\n" + joinArray(data.optJSONArray("strengths"), "\\n"));')
s = s.replace('if (weaknesses != null) weaknesses.setText("短板 / 风险\\n" + joinArray(data.optJSONArray("weaknesses"), "\\n"));',
              'if (weaknesses != null) weaknesses.setText(getString(R.string.care_overview_weaknesses) + "\\n" + joinArray(data.optJSONArray("weaknesses"), "\\n"));')
s = s.replace('if (recommendations != null) recommendations.setText("康养建议\\n" + joinArray(data.optJSONArray("recommendations"), "\\n"));',
              'if (recommendations != null) recommendations.setText(getString(R.string.care_overview_advice) + "\\n" + joinArray(data.optJSONArray("recommendations"), "\\n"));')
# upload type dialog
s = s.replace('final String[] labels = {"体检报告", "检查报告", "就诊记录", "用药记录", "其他"};',
              'final String[] labels = {getString(R.string.care_upload_type_exam), getString(R.string.care_upload_type_report), getString(R.string.care_upload_type_record), getString(R.string.care_upload_type_medication), getString(R.string.care_upload_type_other)};')
s = s.replace('.setTitle("选择文档类型")', '.setTitle(R.string.care_upload_type_title)')
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# RecordsCenter new button
p = r'D:\DSH\zhongyi\hardware\android\app\src\main\java\com\lingdong\kangyang\voice\RecordsCenterActivity.java'
s = io.open(p, encoding='utf-8').read()
s = s.replace('MaterialButton uploadArchive = NativeUi.primaryButton(this, "上传健康档案");',
              'MaterialButton uploadArchive = NativeUi.primaryButton(this, getString(R.string.records_upload_archive));')
io.open(p, 'w', encoding='utf-8', newline='').write(s)

print('android new i18n code')
