import io, json

# merge extraRecords2 into index.ts as another object
p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_records2_i18n.json', encoding='utf-8'))
block = 'const extraRecords2: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraRecords2).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraRecords: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()
s = s.replace('''              <div className="mb-2 flex items-center justify-between">
                <h3 className="font-serif-sc text-sm font-semibold text-[#18181b] dark:text-zinc-400">
                  档案完整度
                </h3>''', '''              <div className="mb-2 flex items-center justify-between">
                <h3 className="font-serif-sc text-sm font-semibold text-[#18181b] dark:text-zinc-400">
                  {t('rec.completeness')}
                </h3>''', 1)
s = s.replace('还差 {missingCompleteness.length} 项，点一下直接去补：', "{t('rec.missingFmt').replace('{n}', String(missingCompleteness.length))}", 1)
s = s.replace('档案已完善，继续保持。', "{t('rec.complete')}", 1)
s = s.replace('label="体质"', "label={t('rec.constitution')}", 1)
s = s.replace('label="版本"', "label={t('rec.version')}", 1)
s = s.replace('label="标签"', "label={t('rec.tags')}", 1)
s = s.replace('label="更新者"', "label={t('rec.updater')}", 1)
s = s.replace('完善康养档案', "{t('rec.improve')}", 1)
s = s.replace('编辑基本信息', "{t('rec.editBasic')}", 1)
s = s.replace('<MessageCircleHeart size={12} /> 已关联 {dossier.conversationCount} 次问询对话', "<MessageCircleHeart size={12} /> {t('rec.linkedConversationsFmt').replace('{n}', String(dossier.conversationCount))}", 1)
s = s.replace('<HeartPulse size={14} /> 最近体检', "<HeartPulse size={14} /> {t('rec.recentCheckups')}", 1)
s = s.replace('<FileHeart size={14} /> 最近文档', "<FileHeart size={14} /> {t('rec.recentDocuments')}", 1)
s = s.replace('>全部 <ChevronRight', ">{t('rec.all')} <ChevronRight", 1)
s = s.replace('>上传 <FileUp', ">{t('rec.upload')} <FileUp", 1)
s = s.replace('>完整时间线 <ChevronRight', ">{t('rec.fullTimeline')} <ChevronRight", 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('records cards i18n')
