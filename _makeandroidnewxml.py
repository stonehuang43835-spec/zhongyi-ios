import io, json, os, html
from pathlib import Path

base = Path(r'D:\DSH\zhongyi\hardware\android\app\src\main\res')
data = json.load(open(r'D:\DSH\zhongyi\_android_new_i18n.json', encoding='utf-8'))
folders = {'zh': 'values', 'en': 'values-en', 'th': 'values-th', 'vi': 'values-vi', 'id': 'values-id',
           'ms': 'values-ms', 'fil': 'values-fil', 'km': 'values-km', 'lo': 'values-lo', 'my': 'values-my'}
for code, folder in folders.items():
    d = data.get(code) or data.get('zh')
    lines = ['<?xml version="1.0" encoding="utf-8"?>', '<resources>']
    for k, v in d.items():
        v = str(v).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
        v = v.replace("'", "\\'")
        lines.append(f'    <string name="{k}">{v}</string>')
    lines.append('</resources>')
    target = base / folder / 'strings_new.xml'
    target.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print(target)
print('resources done')
