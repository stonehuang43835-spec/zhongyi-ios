# -*- coding: utf-8 -*-
"""project.yml Release 配置：SWIFT_COMPILATION_MODE=incremental（加速归档编译）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\hardware\ios\LingdongKangyang\project.yml"
s = io.open(P, encoding="utf-8").read()
if "SWIFT_COMPILATION_MODE" in s:
    print("已设置")
    sys.exit(0)
OLD = '        Release:\n          CODE_SIGN_IDENTITY: "Apple Distribution"\n'
NEW = ('        Release:\n          CODE_SIGN_IDENTITY: "Apple Distribution"\n'
       '          # 2026-12-17：Release 归档用 incremental 编译（仍 -O）；\n'
       '          # 默认 wholemodule -O 编译超过 60 分钟把 ios-release 打到超时（run 50056200785 / 50062129347）。\n'
       '          SWIFT_COMPILATION_MODE: incremental\n')
if OLD not in s:
    print("未找到 Release 锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ Release SWIFT_COMPILATION_MODE=incremental")
