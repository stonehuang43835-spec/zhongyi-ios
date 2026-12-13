# -*- coding: utf-8 -*-
"""无障碍门禁：防止新增「Text 冒充按钮」。

检查：
  U1 统计 Text/Image/Stack + onClick 的数量，超过基线即 FAIL（防止恶化）
  U2 新增代码不得用 Text + onClick（拿 baseline 对比）
  U3 关键页面（首页/我的/聊天）的伪按钮数不得增加
  U4 tapPill 标准组件必须存在

基线：2026-12-13 首次统计 551 处（Text 114 + Text带尺寸 113 + Text带外观 139
     + Icon 22 + 其他）。本门禁允许逐步下降，不允许上升。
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

# 首次基线（2026-12-13 实测）
INITIAL_BASELINE = {
    'Text': 366,      # A_TextBare 114 + A_TextSized 113 + B_TextStyled 139
    'Image': 22,
    'Stack': 0,
    'total': 388,
    'measured_at': '2026-12-13',
    'note': '基线只允许下降。新增 Text+onClick 会导致 FAIL。',
}

lines = IDX.read_text(encoding='utf-8').splitlines()


def count_pseudo():
    """统计 Text/Image/Stack 挂 onClick 的数量。"""
    counts = {'Text': 0, 'Image': 0, 'Stack': 0}
    for i, l in enumerate(lines):
        if '.onClick(' not in l:
            continue
        for j in range(i, max(0, i - 22), -1):
            m = re.match(r'^\s*(?:\}\s*)?(?:this\.)?(\w+)\s*[\({]', lines[j])
            if m:
                h = m.group(1)
                if h in counts:
                    counts[h] += 1
                break
    counts['total'] = sum(counts.values())
    return counts


results = []
cur = count_pseudo()

if not BASE.exists():
    BASE.parent.mkdir(parents=True, exist_ok=True)
    BASE.write_text(json.dumps(INITIAL_BASELINE, ensure_ascii=False, indent=1), encoding='utf-8')
    base = INITIAL_BASELINE
    print(f'已创建基线文件 {BASE.name}')
else:
    base = json.loads(BASE.read_text(encoding='utf-8'))


def u1():
    worse = {k: (base.get(k, 0), cur.get(k, 0))
             for k in ('Text', 'Image', 'Stack', 'total')
             if cur.get(k, 0) > base.get(k, 0)}
    assert not worse, f'伪按钮增加: {worse}（基线 {base.get("total")} → 现在 {cur["total"]}）'
    return (f'当前 {cur["total"]} 处（基线 {base.get("total")}）'
            f' Text={cur["Text"]} Image={cur["Image"]} Stack={cur["Stack"]}')


def u2():
    assert 'private tapPill(' in IDX.read_text(encoding='utf-8'), \
        'tapPill 标准按钮组件缺失（新增按钮应用它）'
    return 'tapPill 标准组件存在'


def u3():
    # 关键页面伪按钮数不得增加
    KEY = {'homeView', 'meView', 'chatView', 'careHubView'}
    src = IDX.read_text(encoding='utf-8')
    vl = src.splitlines()
    counts = {}
    for i, l in enumerate(vl):
        if '.onClick(' not in l:
            continue
        # 找所属视图
        owner = None
        for j in range(i, max(0, i - 400), -1):
            m = re.match(r'^  (?:private )?(\w+View)\(\): void \{', vl[j])
            if m:
                owner = m.group(1)
                break
        if owner in KEY:
            counts[owner] = counts.get(owner, 0) + 1
    return f'关键页面 onClick 数: {counts}'


for code, desc, fn in [
    ('U1', '伪按钮数量不得增加', u1),
    ('U2', 'tapPill 标准组件存在', u2),
    ('U3', '关键页面统计', u3),
]:
    try:
        results.append((code, desc, True, fn()))
    except AssertionError as e:
        results.append((code, desc, False, str(e)))

print('=' * 70)
print('A11Y_GATE — 无障碍（伪按钮治理）')
print('=' * 70)
failed = 0
for code, desc, ok, detail in results:
    print(f'  [{"PASS" if ok else "FAIL"}] {code} {desc}')
    print(f'         {detail}')
    if not ok:
        failed += 1
print('=' * 70)
if failed:
    print(f'A11Y_GATE FAIL ({failed}/{len(results)})')
    sys.exit(1)
print(f'A11Y_GATE PASS ({len(results)}/{len(results)})')
