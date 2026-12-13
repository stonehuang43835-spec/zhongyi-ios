# -*- coding: utf-8 -*-
"""UI 结构门禁 v2：检测鸿蒙页面功能退化，不做跨平台数量对齐。

背景（重要）：
  UI 结构快照跨平台对比了三种口径（Button 标签数 / 可点击元素数 / 文本数），
  全部产生大量假阳性：
    - Android 用 MaterialButton，鸿蒙用 Text+onClick，功能等价标签不同
    - Android setOnClickListener 含非 UI 监听
    - 两端内容量本来不同（鸿蒙多处更完善）

  因此 UI 一致性的真实保障交给确定性门禁：
    - FULL_PARITY_GATE P2-P5：颜色/字号/圆角/按钮高度全部令牌化（可机械验证）
    - A11Y_GATE：可点击元素无障碍覆盖率
    - PAGES：80 个页面一一对应

本门禁职责改为：**检测鸿蒙自身的功能退化**（页面少了按钮/输入框/内容）。

检查：
  D1 视图数量不得减少
  D2 任何视图的 Button 数不得减少（防止用 Text 替换 Button）
  D3 任何视图的输入框数不得减少
  D4 任何视图的 onClick 数不得减少（防止交互被删）
  D5 总体文本量不得减少超过 5%（允许小幅重构）
"""
import io
import json
import pathlib
import re
import sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
IDX = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/ets/pages/Index.ets'
BASE = ROOT / 'contract/ui/structure_baseline.json'

if not BASE.exists():
    print('CONTRACT_UI_GATE FAIL — 基线不存在，先跑 contract/ui/STRUCTURE_BASELINE.py')
    sys.exit(1)

base = json.loads(BASE.read_text(encoding='utf-8'))
lines = IDX.read_text(encoding='utf-8').splitlines()


def view_stats(body):
    return {
        'buttons': len(re.findall(r'(?<![A-Za-z0-9_])Button\(', body)),
        'texts': len(re.findall(r'(?<![A-Za-z0-9_])Text\(', body)),
        'inputs': len(re.findall(r'TextInput\(|TextArea\(', body)),
        'clicks': body.count('.onClick('),
        'lines': len(body.splitlines()),
    }


heads = []
for i, l in enumerate(lines):
    m = re.match(r'^  (?:private )?(\w+View)\(\): void \{', l)
    if m:
        heads.append((m.group(1), i))

cur = {}
for idx, (name, start) in enumerate(heads):
    end = heads[idx + 1][1] if idx + 1 < len(heads) else len(lines)
    cur[name] = view_stats('\n'.join(lines[start:end]))

results = []
base_views = base['views']


def d1():
    b, c = len(base_views), len(cur)
    assert c >= b, f'视图数减少: {b} → {c}'
    return f'{c} 个视图（基线 {b}）'


def d2():
    worse = {k: (base_views[k]['buttons'], cur[k]['buttons'])
             for k in cur if k in base_views
             and cur[k]['buttons'] < base_views[k]['buttons']}
    assert not worse, f'{len(worse)} 个视图 Button 减少: {list(worse.items())[:5]}'
    total = sum(s['buttons'] for s in cur.values())
    return f'Button 总数 {total}'


def d3():
    worse = {k: (base_views[k]['inputs'], cur[k]['inputs'])
             for k in cur if k in base_views
             and cur[k]['inputs'] < base_views[k]['inputs']}
    assert not worse, f'{len(worse)} 个视图输入框减少: {list(worse.items())[:5]}'
    total = sum(s['inputs'] for s in cur.values())
    return f'输入框总数 {total}'


def d4():
    worse = {k: (base_views[k]['clicks'], cur[k]['clicks'])
             for k in cur if k in base_views
             and cur[k]['clicks'] < base_views[k]['clicks']}
    assert not worse, f'{len(worse)} 个视图 onClick 减少: {list(worse.items())[:5]}'
    total = sum(s['clicks'] for s in cur.values())
    return f'onClick 总数 {total}'


def d5():
    b = sum(s['texts'] for s in base_views.values())
    c = sum(s['texts'] for s in cur.values())
    assert c >= b * 0.95, f'文本量减少超过 5%: {b} → {c}'
    return f'文本 {c} 处（基线 {b}）'


for code, desc, fn in [
    ('D1', '视图数量不减少', d1),
    ('D2', '各视图 Button 不减少', d2),
    ('D3', '各视图输入框不减少', d3),
    ('D4', '各视图 onClick 不减少', d4),
    ('D5', '总体文本量不减少 >5%', d5),
]:
    try:
        results.append((code, desc, True, fn()))
    except AssertionError as e:
        results.append((code, desc, False, str(e)))

print('=' * 72)
print('CONTRACT_UI_GATE — 鸿蒙页面功能退化检测')
print('=' * 72)
failed = 0
for code, desc, ok, detail in results:
    print(f'  [{"PASS" if ok else "FAIL"}] {code} {desc}')
    print(f'         {detail}')
    if not ok:
        failed += 1
print('=' * 72)
if failed:
    print(f'CONTRACT_UI_GATE FAIL ({failed}/{len(results)})')
    sys.exit(1)
print(f'CONTRACT_UI_GATE PASS ({len(results)}/{len(results)})')
print()
print('说明：跨平台 UI 一致性由 FULL_PARITY_GATE（令牌化）+ A11Y_GATE（无障碍）')
print('     + PAGES（页面映射）保障；本门禁只防鸿蒙自身功能退化。')
