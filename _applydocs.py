import io, json

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_docs_i18n.json', encoding='utf-8'))
block = 'const extraDocs: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraDocs).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraRecords4: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\components\DocumentsPanel.tsx'
s = io.open(p, encoding='utf-8').read()
s = s.replace("import { recordsApi, toRecordsError } from '../../../api/modules/records';", "import { recordsApi, toRecordsError } from '../../../api/modules/records';\nimport { t } from '../../../i18n';", 1)
s = s.replace('上传康养文档', "{t('docp.upload')}")
s = s.replace('label="选择文件"', "label={t('docp.selectFile')}")
s = s.replace('>选择文件\n', ">{t('docp.selectFile')}\n")
s = s.replace(": '未选择文件（可多选）'", ": t('docp.noFile')")
s = s.replace('label="文档类型"', "label={t('docp.docType')}")
s = s.replace("? `上传 ${selectedFiles.length} 份并解析` : '上传并解析'", "? t('docp.uploadParse') + ` (${selectedFiles.length})` : t('docp.uploadParse')")
s = s.replace('已上传文档（{documents.length}）', "{t('docp.uploaded')} ({documents.length})")
s = s.replace('title="还没有上传文档"', "title={t('docp.emptyTitle')}")
s = s.replace('description="上传体检报告、检查单或病历，系统会提取指标与档案更新建议。"', "description={t('docp.emptyDesc')}")
s = s.replace('上传中…', "{t('docp.uploading')}")
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('docs panel i18n')
