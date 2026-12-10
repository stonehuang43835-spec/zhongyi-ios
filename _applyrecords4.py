import io, json

# add extra dict
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_records4_i18n.json', encoding='utf-8'))
block = 'const extraRecords4: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraRecords4).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraRecords3: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# patch constants
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\constants.ts'
s = io.open(p, encoding='utf-8').read()
s = s.replace("import type {\n", "import { t } from '../../i18n';\nimport type {\n", 1)
repls = {
    "label: '本人'": "label: t('rec.rel.self')",
    "label: '配偶'": "label: t('rec.rel.spouse')",
    "label: '子女'": "label: t('rec.rel.child')",
    "label: '父母'": "label: t('rec.rel.parent')",
    "label: '其他亲属'": "label: t('rec.rel.other')",
    "label: '男'": "label: t('rec.gender.male')",
    "label: '女'": "label: t('rec.gender.female')",
    "label: '其他'": "label: t('rec.gender.other')",
    "label: '未知'": "label: t('rec.gender.unknown')",
    "label: '体检报告'": "label: t('rec.docType.exam')",
    "label: '检查报告'": "label: t('rec.docType.report')",
    "label: '病历'": "label: t('rec.docType.record')",
    "label: '处方'": "label: t('rec.docType.prescription')",
    "label: '出院小结'": "label: t('rec.docType.discharge')",
    "label: '疫苗记录'": "label: t('rec.docType.vaccine')",
    "label: '健康体检'": "label: t('rec.checkupType.physical')",
    "label: '化验检查'": "label: t('rec.checkupType.lab')",
    "label: '影像检查'": "label: t('rec.checkupType.imaging')",
    "label: '对话'": "label: t('rec.eventType.conversation')",
    "label: '文档'": "label: t('rec.eventType.document')",
    "label: '体检'": "label: t('rec.eventType.exam')",
    "label: '舌象'": "label: t('rec.eventType.tongue')",
    "label: '手动'": "label: t('rec.eventType.manual')",
    "label: '咨询'": "label: t('rec.eventType.visit')",
    "uploaded: '已上传·排队解析'": "uploaded: t('rec.docStatus.uploaded')",
    "parsing: '解析中'": "parsing: t('rec.docStatus.parsing')",
    "parsed: '已解析'": "parsed: t('rec.docStatus.parsed')",
    "failed: '解析失败'": "failed: t('rec.docStatus.failed')",
    "confirmed: '已确认'": "confirmed: t('rec.docStatus.confirmed')",
}
for a, b in repls.items():
    s = s.replace(a, b)
# remaining '其他' options (docType/checkupType)
s = s.replace("label: '其他'", "label: t('rec.docType.other')")
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('constants i18n')
