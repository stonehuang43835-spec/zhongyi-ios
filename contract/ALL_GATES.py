# -*- coding: utf-8 -*-
"""契约层总门禁：串联四项检查。

  STRINGS  文案契约（contract/GATE.py）
  API      API 契约（contract/api/GATE.py）
  PAGES    页面路由契约（contract/pages/generate.py --check）
  UI       UI 结构快照（contract/ui/SNAPSHOT.py --check）

用法：
  python contract/ALL_GATES.py
"""
import io
import subprocess
import sys
import pathlib

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
PY = sys.executable

GATES = [
    ('STRINGS', '文案契约', [PY, str(ROOT / 'contract/GATE.py')], True),
    ('API', 'API 契约', [PY, str(ROOT / 'contract/api/GATE.py')], True),
    ('PAGES', '页面路由契约', [PY, str(ROOT / 'contract/pages/generate.py'), '--check'], True),
    ('UI', 'UI 结构快照', [PY, str(ROOT / 'contract/ui/SNAPSHOT.py'), '--check'], False),
    ('A11Y', '无障碍（伪按钮治理）', [PY, str(ROOT / 'contract/ui/A11Y_GATE.py')], True),
    ('IOS', 'iOS Swift 语法', [PY, str(ROOT / 'contract/ios/SWIFT_PARSE_GATE.py')], True),
]

banner = '=' * 72
print(banner)
print('CONTRACT_LAYER_ALL_GATES')
print(banner)

failed_hard = 0
warned = 0
summary = []

for code, name, cmd, hard in GATES:
    r = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True,
                       encoding='utf-8', errors='replace')
    out = (r.stdout or '') + (r.stderr or '')
    # 取最后一行「GATE PASS/FAIL」结论（跳过末尾的说明文字）
    lines = [l.strip() for l in out.splitlines() if l.strip()]
    verdict = '(无输出)'
    for l in reversed(lines):
        if 'GATE' in l and ('PASS' in l or 'FAIL' in l):
            verdict = l
            break
    else:
        verdict = lines[-1] if lines else '(无输出)'
    ok = r.returncode == 0
    is_warn = (not ok) and (not hard)

    if ok:
        status = 'PASS'
        summary.append((code, name, status, verdict))
    elif is_warn:
        status = 'WARN'
        warned += 1
        summary.append((code, name, status, verdict))
    else:
        status = 'FAIL'
        failed_hard += 1
        summary.append((code, name, status, verdict + ' ← 需要修复'))

print()
for code, name, status, verdict in summary:
    mark = {'PASS': '✓', 'WARN': '⚠', 'FAIL': '✗'}[status]
    print(f'  {mark} [{status:4s}] {code:8s} {name:12s}  {verdict[:88]}')

print()
print(banner)
if failed_hard:
    print(f'CONTRACT_LAYER_ALL_GATES FAIL — {failed_hard} 项硬失败，{warned} 项警告')
    sys.exit(1)
if warned:
    print(f'CONTRACT_LAYER_ALL_GATES PASS（含 {warned} 项警告）')
else:
    print('CONTRACT_LAYER_ALL_GATES PASS')
