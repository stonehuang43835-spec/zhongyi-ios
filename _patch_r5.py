# -*- coding: utf-8 -*-
"""r5 备选：build 号 36→37，Release 编译改 -Onone（快速产出可上传包）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\hardware\ios\LingdongKangyang\project.yml"
s = io.open(P, encoding="utf-8").read()
if "SWIFT_OPTIMIZATION_LEVEL" in s:
    print("已有 SWIFT_OPTIMIZATION_LEVEL")
    sys.exit(0)

s = s.replace('        CFBundleVersion: "36"', '        CFBundleVersion: "37"')
s = s.replace('        CURRENT_PROJECT_VERSION: "36"', '        CURRENT_PROJECT_VERSION: "37"')
old = ('          SWIFT_COMPILATION_MODE: incremental\n')
new = ('          SWIFT_COMPILATION_MODE: incremental\n'
       '          # 2026-12-17：备选 build 37 —— Release 暂用 -Onone（-O/WMO 编译 >90 分钟仍未完成，r3/r4 在跑）；\n'
       '          # 拿到可上传包先提交审核，后续可再换优化包。\n'
       '          SWIFT_OPTIMIZATION_LEVEL: "-Onone"\n')
if old not in s:
    print("未找到 incremental 行")
    sys.exit(1)
s = s.replace(old, new, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ build 36→37，Release -Onone")
