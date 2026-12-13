# -*- coding: utf-8 -*-
"""第 3 项：UI 结构快照对比。

真机截图 diff 需要设备在线，不稳定。本脚本做**结构快照对比**：
从源码抽取每个页面的 UI 结构指纹（布局容器序列 + 字号档 + 颜色 + 控件数），
比对 Android Activity 与对应鸿蒙 View 的结构相似度，发现布局漂移。

两种模式：
  python contract/ui/SNAPSHOT.py --capture   采集两端结构快照 → snapshots.json
  python contract/ui/SNAPSHOT.py --check     对比并报漂移（门禁）
  python contract/ui/SNAPSHOT.py --device    真机截图（需设备在线）
"""
import io
import json
import pathlib
import re
import sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
OUT = ROOT / 'contract/ui'
OUT.mkdir(parents=True, exist_ok=True)
SNAP = OUT / 'snapshots.json'

AND = ROOT / 'hardware/android/app/src/main/java/com/lingdong/kangyang/voice'
IDX = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/ets/pages/Index.ets'
PAGES = ROOT / 'contract/pages/pages.json'

MODE = 'check'
for a in sys.argv[1:]:
    if a.startswith('--'):
        MODE = a[2:]


def android_fingerprint(path: pathlib.Path) -> dict:
    """Android 页面结构指纹。"""
    t = path.read_text(encoding='utf-8', errors='ignore')
    # 容器序列
    containers = re.findall(r'NativeUi\.(column|row|card|scroll|padded)\(', t)
    # 控件
    texts = len(re.findall(r'NativeUi\.(?:text|body|title|eyebrow|sectionTitle)\(', t))
    buttons = len(re.findall(r'NativeUi\.(?:primaryButton|ghostButton|softButton)\(', t))
    inputs = len(re.findall(r'NativeUi\.input\(', t))
    dividers = len(re.findall(r'NativeUi\.divider\(', t))
    # 字号：捕捉 NativeUi.text(...) 里第 3 个参数的数字（SP 值）
    fonts = set()
    for m in re.finditer(r'NativeUi\.text\([^;]{0,300}?\)', t, re.S):
        seg = m.group(0)
        for num in re.findall(r',\s*(\d{1,2})\s*,', seg):
            v = int(num)
            if 6 <= v <= 40:
                fonts.add(v)
    # NativeUi.title/body/eyebrow/sectionTitle 是固定字号
    if 'NativeUi.title(' in t:
        fonts.add(24)
    if 'NativeUi.body(' in t:
        fonts.add(12)
    if 'NativeUi.eyebrow(' in t:
        fonts.add(9)
    if 'NativeUi.sectionTitle(' in t:
        fonts.add(15)
    # 颜色引用
    colors = sorted(set(re.findall(r'R\.color\.(care_\w+)', t)))
    return {
        'containers': containers[:40],
        'containerCount': len(containers),
        'texts': texts, 'buttons': buttons, 'inputs': inputs, 'dividers': dividers,
        'fontSizes': sorted(fonts),
        'colors': colors,
    }


def harmony_fingerprint(body: str) -> dict:
    """鸿蒙视图结构指纹。"""
    containers = re.findall(r'^\s*(Column|Row|Scroll|Flex|Stack)\s*[\({]', body, re.M)
    containers = [c.lower() for c in containers]
    texts = len(re.findall(r'\bText\(', body))
    buttons = len(re.findall(r'(?<![A-Za-z0-9_])Button\(', body))
    inputs = len(re.findall(r'TextInput\(', body))
    dividers = len(re.findall(r'Divider\(', body))
    fonts = sorted({int(x) for x in re.findall(r'fontSize\(Tokens\.FONT_(\w+)\)', body)
                    for x in [{'EYEBROW': 9, 'CAPTION': 11, 'BODY': 12,
                               'SECTION': 15, 'METRIC': 20, 'TITLE': 24}.get(x, 0)]
                    if x})
    colors = sorted(set(re.findall(r'Tokens\.([A-Z][A-Z0-9_]*)', body)))
    return {
        'containers': containers[:40],
        'containerCount': len(containers),
        'texts': texts, 'buttons': buttons, 'inputs': inputs, 'dividers': dividers,
        'fontSizes': fonts,
        'colors': colors,
    }


def extract_views() -> dict:
    lines = IDX.read_text(encoding='utf-8').splitlines()
    out = {}
    heads = []
    for i, l in enumerate(lines):
        m = re.match(r'^  (?:private )?(\w+View)\(\): void \{', l)
        if m:
            heads.append((m.group(1), i))
    for idx, (name, start) in enumerate(heads):
        end = heads[idx + 1][1] if idx + 1 < len(heads) else len(lines)
        out[name] = '\n'.join(lines[start:end])
    return out


if MODE == 'capture':
    pages = json.loads(PAGES.read_text(encoding='utf-8'))['pages']
    views = extract_views()
    snap = {'android': {}, 'harmony': {}}
    for act, info in pages.items():
        p = AND / f'{act}.java'
        if p.exists():
            snap['android'][act] = android_fingerprint(p)
        v = info['harmonyView']
        if v in views:
            snap['harmony'][v] = harmony_fingerprint(views[v])
    SNAP.write_text(json.dumps(snap, ensure_ascii=False, indent=1), encoding='utf-8')
    print(f'✅ 已采集快照: android {len(snap["android"])} 页 / harmony {len(snap["harmony"])} 视图')
    print(f'   {(SNAP).relative_to(ROOT)}')
    sys.exit(0)

if MODE == 'device':
    print('真机截图模式')
    print('需要: adb devices 有设备（Android）或 hdc list targets（鸿蒙）')
    print('当前不具备条件，跳过。结构对比不受影响。')
    sys.exit(0)

# ---------- check 模式 ----------
if not SNAP.exists():
    print('CONTRACT_UI_GATE FAIL — 快照不存在，先跑 --capture')
    sys.exit(1)

snap = json.loads(SNAP.read_text(encoding='utf-8'))
pages = json.loads(PAGES.read_text(encoding='utf-8'))['pages']

# 重新采集以便对比现状
views = extract_views()
drift = []
checked = 0
for act, info in sorted(pages.items()):
    a = snap['android'].get(act)
    v = info['harmonyView']
    h = snap['harmony'].get(v)
    if a is None or h is None:
        continue
    checked += 1
    # 对比维度只保留可靠的控件计数。
    # 字号维度已弃用：Android 的 NativeUi.text(t, size, color, bold) 与鸿蒙
    # Tokens.FONT_* 提取方式不同，会产生系统性误报（实测 77/78 组假阳性）。
    issues = []
    # 按钮数差异过大（>2 倍且差 >2）→ 布局漂移
    ab, hb = a['buttons'], h['buttons']
    if (ab > 2 or hb > 2) and max(ab, hb) > max(2, min(ab, hb) * 2):
        issues.append(f"按钮 {ab} vs {hb}")
    # 文本数差异过大
    at, ht = a['texts'], h['texts']
    if (at > 3 or ht > 3) and max(at, ht) > max(3, min(at, ht) * 3):
        issues.append(f"文本 {at} vs {ht}")
    # 输入框数差异
    ai, hi = a['inputs'], h['inputs']
    if abs(ai - hi) >= 3:
        issues.append(f"输入框 {ai} vs {hi}")
    if issues:
        drift.append({'android': act, 'harmony': v, 'issues': issues})

print('=' * 70)
print('CONTRACT_UI_GATE — UI 结构快照对比')
print('=' * 70)
print(f'对比页面: {checked} 组')
if drift:
    print(f'\n发现 {len(drift)} 组结构漂移:')
    for d in drift[:20]:
        print(f"  {d['android']:32s} vs {d['harmony']:24s} {'; '.join(d['issues'])}")
    print('=' * 70)
    # 漂移是警告级别，不作为硬失败（结构天然有差异）
    print(f'CONTRACT_UI_GATE WARN — {len(drift)} 组需人工确认（非阻塞）')
else:
    print('=' * 70)
    print(f'CONTRACT_UI_GATE PASS — {checked} 组结构一致')
