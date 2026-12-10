import io, json

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_checkups_i18n.json', encoding='utf-8'))
block = 'const extraCheckups: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraCheckups).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraDocs: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\components\CheckupsPanel.tsx'
s = io.open(p, encoding='utf-8').read()
s = s.replace("import { recordsApi, toRecordsError } from '../../../api/modules/records';", "import { recordsApi, toRecordsError } from '../../../api/modules/records';\nimport { t } from '../../../i18n';", 1)
s = s.replace("push('体检报告已上传，程序已自动进入解析任务', 'success');", "push(t('chk.uploadedHint'), 'success');", 1)
s = s.replace('上传体检报告\n', "{t('chk.uploadReport')}\n")
s = s.replace('description="可以手工录入一次体检/化验的指标，也可以在上传体检报告后由系统自动解析。"', "description={t('chk.manualHint')}", 1)
s = s.replace('>上传体检报告<', ">{t('chk.uploadReport')}<")
s = s.replace('title="上传体检报告"', "title={t('chk.uploadReport')}", 1)
s = s.replace('<span>{uploading ? "正在上传…" : "处理中…"}</span>', "<span>{uploading ? t('chk.saving') : t('chk.saving')}</span>", 1)
s = s.replace('label="体检日期"', "label={t('chk.date')}", 1)
s = s.replace('label="体检机构"', "label={t('chk.institution')}", 1)
s = s.replace('label="体检类型"', "label={t('chk.type')}", 1)
s = s.replace('label="体检结论 / 摘要"', "label={t('chk.conclusion')}", 1)
s = s.replace('>添加指标<', ">{t('chk.addItem')}<")
s = s.replace('aria-label="删除指标"', "aria-label={t('chk.deleteItem')}", 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('checkups i18n')
