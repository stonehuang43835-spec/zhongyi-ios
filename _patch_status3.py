# -*- coding: utf-8 -*-
"""asc_status: buildUploads 列表加入 build 39 的 delivery uuid。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_status.py"
s = io.open(P, encoding="utf-8").read()
if "b1cab527" in s:
    print("已包含 build 39 uuid")
    sys.exit(0)
old = '    for uid in ["357f0beb-4a6c-4d21-a484-6dcbdd6d0f32"]:'
new = '    for uid in ["b1cab527-060d-475d-a822-59eef71656a3", "357f0beb-4a6c-4d21-a484-6dcbdd6d0f32"]:'
if old not in s:
    print("未找到 uid 列表")
    sys.exit(1)
s = s.replace(old, new, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ asc_status 加 build 39 uuid")
