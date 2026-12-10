import io, json, re

# 1. Append extra dictionaries to i18n/index.ts
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_overview_i18n.json', encoding='utf-8'))
block = 'const extraOverview: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraOverview).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const dictionaries: Record<LanguageCode, Dict> = {"
assert marker in s
# insert after dictionaries declaration closing (find subsequent '};' after marker)
idx = s.index(marker)
close = s.index('\n};', idx) + len('\n};')
s = s[:close] + '\n\n' + block + s[close:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 2. API lang
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\api\modules\records.ts'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    "  getHealthOverviewAi: async (memberId: string, refresh = false): Promise<any> => {\n    const res = await get<any>(`${BASE}/members/${memberId}/health-overview/ai`, { params: refresh ? { refresh: 1 } : {} });",
    "  getHealthOverviewAi: async (memberId: string, refresh = false, lang = 'zh-CN'): Promise<any> => {\n    const res = await get<any>(`${BASE}/members/${memberId}/health-overview/ai`, { params: { ...(refresh ? { refresh: 1 } : {}), lang } });",
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

# 3. MemberDossier locale strings + lang
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()
s = s.replace(
    "import { recordsApi, toRecordsError } from '../../api/modules/records';",
    "import { recordsApi, toRecordsError } from '../../api/modules/records';\nimport { currentLanguage, t } from '../../i18n';",
    1,
)
s = s.replace(
    "      setAiOverview(await recordsApi.getHealthOverviewAi(memberId, refresh));",
    "      setAiOverview(await recordsApi.getHealthOverviewAi(memberId, refresh, currentLanguage()));",
    1,
)
repls = {
    '健康档案综合概览': "t('ov.title')",
    '综合评分': "t('ov.scoreUnit')",
    '刷新分析': "t('ov.refresh')",
    '正在根据档案、体检、文档和日常记录生成概览…': "t('ov.analyzing')",
    '暂无足够数据生成概览。': "t('ov.empty')",
    '优势': "t('ov.strengths')",
    '短板 / 风险': "t('ov.weaknesses')",
    '康养建议': "t('ov.advice')",
    'AI 综合解读': "t('ov.aiTitle')",
    '正在结合档案、体检、文档和近期记录生成综合评析…': "t('ov.aiLoading')",
    'AI 解读暂不可用：': "t('ov.aiUnavailable')",
    '身体综合素质：': "t('ov.aiBody')",
    '当前情况与风险：': "t('ov.aiSituation')",
    '关键发现': "t('ov.aiFindings')",
    '需要重点关注': "t('ov.aiWatch')",
    '综合建议': "t('ov.aiAdvice')",
    '重新解读': "t('ov.aiRedo')",
}
for src, dst in repls.items():
    s = s.replace(src, dst)
io.open(p, 'w', encoding='utf-8', newline='').write(s)

print('pc overview i18n')
