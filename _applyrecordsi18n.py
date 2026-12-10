import io, json

# 1. Add extra records dictionary to i18n/index.ts
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_records_i18n.json', encoding='utf-8'))
block = 'const extraRecords: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraRecords).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraOverview: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 2. Replace in MemberDossier
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()
tabs = {
    "label: '概览'": "label: 'rec.tab.overview'",
    "label: '基本信息'": "label: 'rec.tab.basic'",
    "label: '康养档案'": "label: 'rec.tab.medical'",
    "label: '人物画像'": "label: 'rec.tab.persona'",
    "label: '健康目标 / 任务'": "label: 'rec.tab.goals'",
    "label: '健康趋势'": "label: 'rec.tab.trends'",
    "label: '设备与数据'": "label: 'rec.tab.devices'",
    "label: '体检表'": "label: 'rec.tab.checkups'",
    "label: '文档'": "label: 'rec.tab.documents'",
    "label: '时间线'": "label: 'rec.tab.timeline'",
    "label: '待确认更新'": "label: 'rec.tab.updates'",
}
for a, b in tabs.items():
    s = s.replace(a, b, 1)
s = s.replace("{tab.label}", "{t(tab.label)}", 1)
s = s.replace('backLabel="返回家庭档案"', "backLabel={t('rec.back')}")
s = s.replace('title="成员档案"', "title={t('rec.member')}")
s = s.replace('label="正在解析上传文档"', "label={t('rec.parsing')}")
s = s.replace('label="过敏"', "label={t('rec.stat.allergy')}")
s = s.replace('label="用药"', "label={t('rec.stat.medication')}")
s = s.replace('label="既往史"', "label={t('rec.stat.past')}")
s = s.replace('label="体检"', "label={t('rec.stat.checkup')}")
s = s.replace('label="文档"', "label={t('rec.stat.document')}")
s = s.replace('label="待确认"', "label={t('rec.stat.pending')}")
s = s.replace('>刷新\n', '>{t(\'rec.refresh\')}\n')
s = s.replace('>设为默认\n', '>{t(\'rec.setDefault\')}\n')
s = s.replace('<Star size={10} /> 对话默认成员', "<Star size={10} /> {t('rec.defaultMember')}")
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('pc records i18n applied')
