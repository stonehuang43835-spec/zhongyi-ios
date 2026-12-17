# -*- coding: utf-8 -*-
"""r6 备选：build 36→37，Release 配置加 SWIFT_OPTIMIZATION_LEVEL=-Onone（精确插入在 incremental 后）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\hardware\ios\LingdongKangyang\project.yml"
s = io.open(P, encoding="utf-8").read()

if 'CFBundleVersion: "37"' not in s:
    s = s.replace('CFBundleVersion: "36"', 'CFBundleVersion: "37"')
    s = s.replace('CURRENT_PROJECT_VERSION: "36"', 'CURRENT_PROJECT_VERSION: "37"')
    print("build 36 → 37")

anchor = '          SWIFT_COMPILATION_MODE: incremental\n'
if anchor not in s:
    print("未找到 Release incremental 行")
    sys.exit(1)
if 'Release 暂用 -Onone' not in s:
    s = s.replace(anchor, anchor +
                  '          # 2026-12-17：备选 build 37 —— Release 暂用 -Onone（-O 编译 >90 分钟仍未完成，r3/r4 在跑）；\n'
                  '          # 拿到可上传包先提交审核，后续可再换优化包。\n'
                  '          SWIFT_OPTIMIZATION_LEVEL: "-Onone"\n', 1)
    print("Release 加 -Onone")
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
