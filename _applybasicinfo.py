import io, json

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\i18n\index.ts'
s = io.open(p, encoding='utf-8').read()
data = json.load(open(r'D:\DSH\zhongyi\_basicinfo_i18n.json', encoding='utf-8'))
block = 'const extraBasicInfo: Record<string, Record<string, string>> = ' + json.dumps(data, ensure_ascii=False, indent=2) + ';\nObject.entries(extraBasicInfo).forEach(([code, dict]) => Object.assign(dictionaries[code as LanguageCode], dict));\n\n'
marker = "const extraTimeline: Record<string, Record<string, string>> ="
idx = s.index(marker)
s = s[:idx] + block + s[idx:]
io.open(p, 'w', encoding='utf-8', newline='').write(s)

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Records\components\BasicInfoEditor.tsx'
s = io.open(p, encoding='utf-8').read()
s = s.replace("import { recordsApi, toRecordsError } from '../../../api/modules/records';", "import { recordsApi, toRecordsError } from '../../../api/modules/records';\nimport { t } from '../../../i18n';", 1)
s = s.replace("setError('姓名不能超过 50 个字符');", "setError(t('bi.nameTooLong'));", 1)
s = s.replace("push('基本信息已保存', 'success');", "push(t('bi.saved'), 'success');", 1)
s = s.replace('label="姓名"', "label={t('bi.name')}", 1)
s = s.replace('label="与本人关系"', "label={t('bi.relation')}", 1)
s = s.replace('label="性别"', "label={t('bi.gender')}", 1)
s = s.replace('label="出生日期"', "label={t('bi.birth')}", 1)
s = s.replace('label="手机号"', "label={t('bi.phone')}", 1)
s = s.replace('label="血型"', "label={t('bi.blood')}", 1)
s = s.replace('label="脱敏证件号"', "label={t('bi.idMasked')}", 1)
s = s.replace('hint="如：310***********1234"', "hint={t('bi.idHint')}", 1)
s = s.replace('label="头像 URL"', "label={t('bi.avatar')}", 1)
s = s.replace('hint="可选，用于成员卡片展示"', "hint={t('bi.avatarHint')}", 1)
s = s.replace('label="常住地址"', "label={t('bi.address')}", 1)
s = s.replace('placeholder="可选"', "placeholder={t('bi.optional')}", 1)
s = s.replace('placeholder="仅填脱敏后的号码"', "placeholder={t('bi.idPlaceholder')}", 1)
for ch in ['保存']:
    s = s.replace('>'+ch+'<', ">{t('bi.save')}<")
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('basic info i18n')
