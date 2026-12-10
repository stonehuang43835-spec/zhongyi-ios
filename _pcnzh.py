import io

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()

# language flag
s = s.replace(
    "  const member = dossier?.member;",
    "  const isZh = currentLanguage().startsWith('zh');\n  const member = dossier?.member;",
    1,
)
# summary / label / dimensions / strengths when non-zh
s = s.replace(
    "{healthOverview?.summary || (overviewLoading ? t('ov.analyzing') : t('ov.empty'))}",
    "{isZh ? (healthOverview?.summary || (overviewLoading ? t('ov.analyzing') : t('ov.empty'))) : (aiOverview?.overall || (overviewLoading ? t('ov.analyzing') : t('ov.empty')))}",
    1,
)
s = s.replace(
    "{healthOverview?.label && (\n                      <span className=\"rounded-full bg-[#EFF7EC] px-2 py-0.5 text-[10px] font-semibold text-[#2E6B57]\">\n                        {healthOverview.label}\n                      </span>\n                    )}",
    "{isZh && healthOverview?.label && (\n                      <span className=\"rounded-full bg-[#EFF7EC] px-2 py-0.5 text-[10px] font-semibold text-[#2E6B57]\">\n                        {healthOverview.label}\n                      </span>\n                    )}",
    1,
)
s = s.replace(
    "{healthOverview?.dimensions?.length > 0 && (",
    "{isZh && healthOverview?.dimensions?.length > 0 && (",
    1,
)
s = s.replace(
    "{healthOverview && (\n              <div className=\"mt-4 grid grid-cols-1 gap-3 md:grid-cols-3\">",
    "{isZh && healthOverview && (\n              <div className=\"mt-4 grid grid-cols-1 gap-3 md:grid-cols-3\">",
    1,
)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('PC non-zh rule hide')
