import io, json

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_records3_i18n.json', encoding='utf-8'))
block = 'const extraRecords3: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraRecords3).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraRecords2: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\MemberDossier.tsx'
s = io.open(p, encoding='utf-8').read()
s = s.replace("hint={abnormalCheckupItems ? `${abnormalCheckupItems} 项异常` : ''}", "hint={abnormalCheckupItems ? t('rec.abnormalFmt').replace('{n}', String(abnormalCheckupItems)) : ''}", 1)
s = s.replace('>暂无体检记录</p>', ">{t('rec.noCheckups')}</p>", 1)
s = s.replace(": '未填日期'}", ": t('rec.noDate')}", 1)
s = s.replace("<AlertTriangle size={10} /> {abnormal} 项异常", "<AlertTriangle size={10} /> {t('rec.abnormalFmt').replace('{n}', String(abnormal))}", 1)
s = s.replace('>无异常</span>', ">{t('rec.normal')}</span>", 1)
s = s.replace("{checkup.institution || '未填写机构'} · {(checkup.items || []).length} 项指标", "{checkup.institution || t('rec.noInstitution')} · {t('rec.metricsFmt').replace('{n}', String((checkup.items || []).length))}", 1)
s = s.replace('>暂无上传文档</p>', ">{t('rec.noDocuments')}</p>", 1)
s = s.replace("document.title || document.file_name || '未命名文档'", "document.title || document.file_name || t('rec.unnamedDoc')", 1)
s = s.replace('<History size={14} /> 最近动态', "<History size={14} /> {t('rec.recentActivity')}", 1)
s = s.replace('暂无事件；发起一次问询对话后会自动生成', "{t('rec.noEvents')}", 1)
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('records3 applied')
