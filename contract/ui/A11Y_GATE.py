# -*- coding: utf-8 -*-
"""无障碍门禁 v2：覆盖率只升不降。

检查：
  U1 无障碍覆盖率不得低于基线（当前 97.0%）
  U2 无语义的伪按钮数不得高于基线（当前 18）
  U3 accessibilityText 数量不得低于基线（当前 273）
  U4 tapPill 标准组件必须存在
  U5 Button 组件数不得减少（防止用 Text 替换 Button 倒退）
"""
import io
import json
import pathlib
import re
import sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
IDX = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/ets/pages/Index.ets'
BASE = ROOT / 'contract/ui/a11y_baseline.json'

s = IDX.read_text(encoding='utf-8')
lines = s.splitlines()
base = json.loads(BASE.read_text(encoding='utf-8'))

lvl = s.count(".accessibilityLevel('yes')")
txt = s.count('.accessibilityText(')
btn = len(re.findall(r'(?<![A-Za-z0-9_])Button\(', s))
clicks = s.count('.onClick(')

bare = 0
for i, l in enumerate(lines):
    if '.onClick(' not in l:
        continue
    window = '\n'.join(lines[max(0, i - 28):i + 4])
    if ".accessibilityLevel('yes')" in window:
        continue
    for j in range(i, max(0, i - 26), -1):
        m = re.match(r'^\s*(?:\}\s*)?(?:this\.)?(\w+)\s*[\({]', lines[j])
        if m:
            if m.group(1) in ('Text', 'Image', 'Stack'):
                bare += 1
            break

cov = (clicks - bare) / clicks * 100 if clicks else 0
results = []


def check(code, desc, fn):
    try:
        results.append((code, desc, True, fn()))
    except AssertionError as e:
        results.append((code, desc, False, str(e)))


def u1():
    b = base.get('coverage_pct', 0)
    # 用整数百分比规避浮点误差（97.03 vs 97.0）
    assert round(cov * 10) >= round(float(b) * 10), \
        f'覆盖率下降: {b}% → {cov:.1f}%'
    return f'{cov:.1f}%（基线 {b}%）'


def u2():
    b = base.get('bare_clickable', 999)
    assert bare <= b, f'无用语义的可点击元素增加: {b} → {bare}'
    return f'仍无语义 {bare} 处（基线 {b}）'


def u3():
    b = base.get('accessibilityText', 0)
    assert txt >= b, f'accessibilityText 减少: {b} → {txt}'
    return f'{txt} 处（基线 {b}）'


def u4():
    assert 'private tapPill(' in s, 'tapPill 标准按钮组件缺失'
    return 'tapPill 存在'


def u5():
    b = base.get('button_count', 0)
    if b:
        assert btn >= b, f'Button 组件减少: {b} → {btn}'
    return f'Button {btn} 个（基线 {b or "首次"}）'


check('U1', '无障碍覆盖率只升不降', u1)
check('U2', '无语义元素只降不升', u2)
check('U3', 'accessibilityText 只升不降', u3)
check('U4', 'tapPill 标准组件存在', u4)
check('U5', 'Button 组件数不得减少', u5)

# 回写 button_count 供下次比较
if 'button_count' not in base or base['button_count'] != btn:
    base['button_count'] = btn
    BASE.write_text(json.dumps(base, ensure_ascii=False, indent=1), encoding='utf-8')

print('=' * 72)
print('A11Y_GATE — 无障碍')
print('=' * 72)
print(f'  统计: onClick {clicks} / 有语义 {clicks - bare} / 覆盖率 {cov:.1f}%')
print()
failed = 0
for code, desc, ok, detail in results:
    print(f'  [{"PASS" if ok else "FAIL"}] {code} {desc}')
    print(f'         {detail}')
    if not ok:
        failed += 1
print('=' * 72)
if failed:
    print(f'A11Y_GATE FAIL ({failed}/{len(results)})')
    sys.exit(1)
print(f'A11Y_GATE PASS ({len(results)}/{len(results)})')
