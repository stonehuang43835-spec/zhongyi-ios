# -*- coding: utf-8 -*-
"""文案生成器（安全版）：增量合并，不覆盖各端已有的分文件资源。

策略：
  Android  —— 24 个 XML 文件共约 670 条键。生成器**只新增**契约层里有、
              但 Android 全库没有的键，写进一个专用文件 `contract_strings.xml`。
              已有文件一律不碰 → 零回归风险。
  Harmony  —— 单一 string.json，直接以契约层为准重写（键集完全一致）。
  iOS      —— 生成 Localizable.xcstrings（原本不存在，纯新增）。
"""
import io
import json
import pathlib
import re
import sys
import xml.sax.saxutils as sax

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
SRC = ROOT / 'contract/strings'
CHECK_ONLY = '--check' in sys.argv

AND_RES = ROOT / 'hardware/android/app/src/main/res'
HAR_RES = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/resources'
IOS_RES = ROOT / 'hardware/ios/LingdongKangyang/LingdongKangyang/Resources'

ANDROID_DIR = {
    'zh': 'values', 'en': 'values-en', 'fil': 'values-fil', 'id': 'values-id',
    'km': 'values-km', 'lo': 'values-lo', 'ms': 'values-ms',
    'my': 'values-my', 'th': 'values-th', 'vi': 'values-vi',
}
HARMONY_DIR = {
    'zh': 'base', 'en': 'en_US', 'fil': 'fil_PH', 'id': 'id_ID',
    'km': 'km_KH', 'lo': 'lo_LA', 'ms': 'ms_MY',
    'my': 'my_MM', 'th': 'th_TH', 'vi': 'vi_VN',
}
IOS_CODE = {'zh': 'zh-Hans', 'en': 'en', 'fil': 'fil', 'id': 'id',
            'km': 'km', 'lo': 'lo', 'ms': 'ms', 'my': 'my', 'th': 'th', 'vi': 'vi'}

langs = {}
for p in sorted(SRC.glob('*.json')):
    if not p.name.startswith('_'):
        langs[p.stem] = json.loads(p.read_text(encoding='utf-8'))

base = langs['zh']
print(f'契约层: {len(langs)} 语言 × {len(base)} 键')

writes = []
changed = []


def write(path: pathlib.Path, content: str, label: str):
    old = path.read_text(encoding='utf-8') if path.exists() else None
    if old == content:
        return False
    changed.append(label)
    if not CHECK_ONLY:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding='utf-8')
    return True


def android_escape(v: str) -> str:
    """Android strings.xml 转义。

    顺序很重要：先处理反斜杠，再做 XML 转义，最后处理 Android 专有规则。
    反斜杠必须变成 \\\\，否则源码里的 \\' 会被 Android 当成歧义转义。
    """
    # 1) 反斜杠先转义（必须最先，避免后续插入的 \\ 被二次处理）
    v = v.replace('\\', '\\\\')
    # 2) XML 实体
    v = sax.escape(v)
    # 3) Android 专有：单引号 / 双引号 / 换行
    v = v.replace("'", "\\'").replace('"', '\\"').replace('\n', '\\n')
    # 4) 裸 % 转义（保留 %1$s / %d 等格式化占位符）
    out, i = [], 0
    while i < len(v):
        if v[i] == '%' and (i == 0 or v[i - 1] != '\\'):
            nxt = v[i + 1:i + 3]
            if nxt and (nxt[0].isdigit() or nxt[0] in 'sdifeEgGxXoc'):
                out.append('%')
            else:
                out.append('%%')
        else:
            out.append(v[i])
        i += 1
    return ''.join(out)


# ---------- 1) Android：只补缺，写专用文件 ----------
# 先收集 Android 全库已有键（含所有分文件）
android_existing = set()
for d in AND_RES.glob('values*'):
    for f in d.glob('*.xml'):
        t = f.read_text(encoding='utf-8', errors='ignore')
        android_existing |= set(re.findall(r'<string name="([^"]+)"', t))
print(f'Android 全库已有键: {len(android_existing)}')

to_add = [k for k in base if k not in android_existing]
print(f'需补入 Android 的键: {len(to_add)}')

if to_add:
    for lang, table in langs.items():
        d = ANDROID_DIR.get(lang)
        if d is None:
            continue
        lines = ['<?xml version="1.0" encoding="utf-8"?>\n',
                 '<!-- 由 contract/generate.py 从 contract/strings/*.json 生成，请勿手改。 -->\n',
                 '<resources>\n']
        for k in to_add:
            lines.append(f'  <string name="{sax.escape(k)}">{android_escape(table.get(k, base[k]))}</string>\n')
        lines.append('</resources>\n')
        write(AND_RES / d / 'contract_strings.xml', ''.join(lines),
              f'android/{d}/contract_strings.xml')

# ---------- 2) Harmony：契约层为准 ----------
for lang, table in langs.items():
    d = HARMONY_DIR.get(lang)
    if d is None:
        continue
    arr = [{'name': k, 'value': table.get(k, base[k])} for k in base]
    content = json.dumps({'string': arr}, ensure_ascii=False, indent=2) + '\n'
    write(HAR_RES / d / 'element/string.json', content, f'harmony/{d}/string.json')

# ---------- 3) iOS xcstrings ----------
xc = {'sourceLanguage': 'zh-Hans', 'version': '1.0', 'strings': {}}
for k in base:
    loc = {}
    for lang in langs:
        code = IOS_CODE.get(lang)
        if code:
            loc[code] = {'stringUnit': {'state': 'translated',
                                        'value': langs[lang].get(k, base[k])}}
    xc['strings'][k] = {'extractionState': 'manual', 'localizations': loc}
write(IOS_RES / 'Localizable.xcstrings',
      json.dumps(xc, ensure_ascii=False, indent=2) + '\n', 'ios/Localizable.xcstrings')

print()
if CHECK_ONLY:
    if changed:
        print(f'CONTRACT_STRINGS_GATE FAIL — {len(changed)} 个文件待同步（跑生成器修复）')
        for c in changed[:10]:
            print(f'  {c}')
        sys.exit(1)
    print(f'CONTRACT_STRINGS_GATE PASS — 三端与契约层一致（{len(base)} 键 × {len(langs)} 语言）')
else:
    print(f'已同步 {len(changed)} 个文件')
    for c in changed:
        print(f'  {c}')
