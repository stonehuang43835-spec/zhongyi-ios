import io, json

p = r'D:\DSH\zhongyi\zhongyi-agentic\frontend\src\views\Public\PublicModelManagementPage.tsx'
s = io.open(p, encoding='utf-8').read()
if "from '../../i18n/modelText'" not in s:
    s = s.replace(
        "import { getProviderIconPath, getModelIconPath, isDarkInvert } from '../../utils/iconMap';",
        "import { getProviderIconPath, getModelIconPath, isDarkInvert } from '../../utils/iconMap';\nimport { tm } from '../../i18n/modelText';",
        1,
    )
tr = json.load(open(r'D:\DSH\zhongyi\_model_tr.json', encoding='utf-8'))
keys = [k for k in tr['en'] if not any(x in k for x in '<${>"\'`')]
keys.sort(key=len, reverse=True)
out = []
for line in s.splitlines():
    stripped = line.lstrip()
    if stripped.startswith('//') or stripped.startswith('*') or stripped.startswith('/*'):
        out.append(line)
        continue
    for k in keys:
        q = json.dumps(k, ensure_ascii=False)
        for attr in ['title', 'placeholder', 'aria-label']:
            line = line.replace(attr + '="' + k + '"', attr + '={' + 'tm(' + q + ')' + '}')
        line = line.replace('>' + k + '<', '>{' + 'tm(' + q + ')' + '}<')
        line = line.replace("'" + k + "'", 'tm(' + q + ')')
        line = line.replace('"' + k + '"', 'tm(' + q + ')')
    out.append(line)
s = '\n'.join(out) + '\n'
io.open(p, 'w', encoding='utf-8', newline='').write(s)
print('patched', len(keys))
