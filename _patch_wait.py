# -*- coding: utf-8 -*-
"""asc_submit_version.py: 等构建 VALID 的等待从 20 次 ×30s 提到 60 次 ×30s（30 分钟）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_submit_version.py"
s = io.open(P, encoding="utf-8").read()
if "wait_attempts=60" in s:
    print("已是 60")
    sys.exit(0)
s = s.replace("def find_build(wait_attempts=20):", "def find_build(wait_attempts=60):")
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ 等待次数 20 → 60（30 分钟）")
