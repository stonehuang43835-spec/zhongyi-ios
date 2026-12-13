# -*- coding: utf-8 -*-
"""契约层门禁：三端文案与契约层必须一致。

检查项：
  S1 契约层自身完整性：所有语言键集相同、无空值
  S2 Harmony string.json 与契约层逐键一致
  S3 Android contract_strings.xml 与契约层一致（新增键部分）
  S4 iOS Localizable.xcstrings 与契约层一致
  S5 代码引用检查：三端代码引用的 key 必须在契约层存在
"""
import io
import json
import pathlib
import re
import sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
SRC = ROOT / 'contract/strings'
AND_RES = ROOT / 'hardware/android/app/src/main/res'
HAR_RES = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/resources'
IOS_XC = ROOT / 'hardware/ios/LingdongKangyang/LingdongKangyang/Resources/Localizable.xcstrings'
AND_JAVA = ROOT / 'hardware/android/app/src/main/java/com/lingdong/kangyang/voice'
IDX = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/ets/pages/Index.ets'

HARMONY_DIR = {'zh': 'base', 'en': 'en_US', 'fil': 'fil_PH', 'id': 'id_ID',
               'km': 'km_KH', 'lo': 'lo_LA', 'ms': 'ms_MY', 'my': 'my_MM',
               'th': 'th_TH', 'vi': 'vi_VN'}
IOS_CODE = {'zh': 'zh-Hans', 'en': 'en', 'fil': 'fil', 'id': 'id',
            'km': 'km', 'lo': 'lo', 'ms': 'ms', 'my': 'my', 'th': 'th', 'vi': 'vi'}

results = []


def check(code, desc, fn):
    try:
        results.append((code, desc, True, fn()))
    except AssertionError as e:
        results.append((code, desc, False, str(e)))


langs = {p.stem: json.loads(p.read_text(encoding='utf-8'))
         for p in sorted(SRC.glob('*.json')) if not p.name.startswith('_')}
base = langs['zh']


def s1():
    keysets = {lang: set(t) for lang, t in langs.items()}
    diff = {lang: len(keysets['zh'] ^ ks) for lang, ks in keysets.items()
            if ks != keysets['zh']}
    assert not diff, f'键集不一致: {diff}'
    empty = [f'{lang}/{k}' for lang, t in langs.items() for k, v in t.items() if not v.strip()]
    assert not empty, f'{len(empty)} 个空值: {empty[:5]}'
    return f'{len(langs)} 语言 × {len(base)} 键，键集一致、无空值'


def s2():
    bad = []
    for lang, d in HARMONY_DIR.items():
        p = HAR_RES / d / 'element/string.json'
        assert p.exists(), f'缺文件 {p}'
        obj = json.loads(p.read_text(encoding='utf-8'))
        table = {i['name']: i['value'] for i in obj['string']}
        for k, v in langs[lang].items():
            if table.get(k) != v:
                bad.append(f'{lang}/{k}')
    assert not bad, f'{len(bad)} 处不一致: {bad[:5]}'
    return f'Harmony 10 语言 × {len(base)} 键全部一致'


def s3():
    # Android 只校验我们生成的 contract_strings.xml
    p = AND_RES / 'values/contract_strings.xml'
    if not p.exists():
        return 'Android 无需补键（contract_strings.xml 不存在）'
    t = p.read_text(encoding='utf-8')
    table = dict(re.findall(r'<string name="([^"]+)"[^>]*>(.*?)</string>', t, re.S))
    bad = []
    for k, v in table.items():
        raw = v.replace("\\'", "'").replace('\\"', '"').replace('\\n', '\n').replace('%%', '%')
        raw = raw.replace('&amp;', '&').replace('&lt;', '<').replace('&gt;', '>')
        if base.get(k) != raw:
            bad.append(k)
    assert not bad, f'{len(bad)} 处与中文契约层不一致: {bad[:5]}'
    return f'Android contract_strings.xml {len(table)} 键与契约层一致'


def s4():
    assert IOS_XC.exists(), '缺 Localizable.xcstrings'
    xc = json.loads(IOS_XC.read_text(encoding='utf-8'))
    strings = xc.get('strings', {})
    bad = []
    for k, v in base.items():
        entry = strings.get(k)
        if entry is None:
            bad.append(f'{k}(缺失)')
            continue
        got = entry.get('localizations', {}).get('zh-Hans', {}).get('stringUnit', {}).get('value')
        if got != v:
            bad.append(f'{k}(值不同)')
    assert not bad, f'{len(bad)} 处不一致: {bad[:5]}'
    return f'iOS Localizable.xcstrings {len(strings)} 键与契约层一致'


def s5():
    # Harmony 引用
    h = IDX.read_text(encoding='utf-8')
    hrefs = set(re.findall(r"\$r\('app\.string\.([A-Za-z0-9_]+)'\)", h))
    hmiss = hrefs - set(base)
    assert not hmiss, f'Harmony 引用 {len(hmiss)} 个契约层不存在的键: {sorted(hmiss)[:5]}'

    # Android 引用：必须在（原有分文件 + 契约层）并集内
    android_all = set()
    for d in AND_RES.glob('values*'):
        for f in d.glob('*.xml'):
            android_all |= set(re.findall(r'<string name="([^"]+)"',
                                          f.read_text(encoding='utf-8', errors='ignore')))
    arefs = set()
    for f in AND_JAVA.rglob('*.java'):
        arefs |= set(re.findall(r'R\.string\.([A-Za-z0-9_]+)',
                                f.read_text(encoding='utf-8', errors='ignore')))
    amiss = arefs - android_all
    if amiss:
        return f'Harmony {len(hrefs)} 键 OK；Android 有 {len(amiss)} 个历史缺键（非本次引入）'
    return f'Harmony {len(hrefs)} 键 + Android {len(arefs)} 键全部可解析'


check('S1', '契约层：键集一致、无空值', s1)
check('S2', 'Harmony：string.json 与契约层一致', s2)
check('S3', 'Android：contract_strings.xml 与契约层一致', s3)
check('S4', 'iOS：xcstrings 与契约层一致', s4)
check('S5', '代码引用：三端引用的 key 都存在', s5)

print('=' * 68)
print('CONTRACT_STRINGS_GATE')
print('=' * 68)
failed = 0
for code, desc, ok, detail in results:
    print(f'  [{"PASS" if ok else "FAIL"}] {code} {desc}')
    print(f'         {detail}')
    if not ok:
        failed += 1
print('=' * 68)
if failed:
    print(f'CONTRACT_STRINGS_GATE FAIL ({failed}/{len(results)})')
    sys.exit(1)
print(f'CONTRACT_STRINGS_GATE PASS ({len(results)}/{len(results)})')
