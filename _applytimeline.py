import io, json

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_timeline_i18n.json', encoding='utf-8'))
block = 'const extraTimeline: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraTimeline).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraCheckups: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\components\TimelinePanel.tsx'
s = io.open(p, encoding='utf-8').read()
s = s.replace("import { recordsApi, toRecordsError } from '../../../api/modules/records';", "import { recordsApi, toRecordsError } from '../../../api/modules/records';\nimport { t } from '../../../i18n';", 1)
s = s.replace("setFormError('请填写事件标题');", "setFormError(t('tl.required'));", 1)
s = s.replace("push('事件已添加到时间线', 'success');", "push(t('tl.added'), 'success');", 1)
s = s.replace('title="时间线还是空的"', "title={t('tl.empty')}", 1)
s = s.replace('description="发起一次问询对话、上传文档或录入体检后，相关事件会自动出现在这里。"', "description={t('tl.emptyHint')}", 1)
s = s.replace('title="记录一个健康事件"', "title={t('tl.add')}", 1)
s = s.replace('label="事件标题"', "label={t('tl.title')}", 1)
s = s.replace('label="事件类型"', "label={t('tl.type')}", 1)
s = s.replace('label="发生时间"', "label={t('tl.time')}", 1)
s = s.replace('label="摘要"', "label={t('tl.summary')}", 1)
s = s.replace('placeholder="补充描述，如症状变化、康养师建议…"', "placeholder={t('tl.note')}", 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('timeline i18n')
