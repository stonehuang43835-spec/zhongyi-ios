# -*- coding: utf-8 -*-
"""ios-release.yml：timeout-minutes 60 → 180。

证据：run 50056200785（tag ios-v1.0.1 @ c4e2c97）12:47 开始（signing.log 创建的 profile 名 20261217-1247），
13:46:58 发布的 archive.log 停在 `CompileSwiftSources normal arm64 ...`（WMO -O 编译中），
无 ARCHIVE FAILED/SUCCEEDED → 被 60 分钟 timeout 杀掉（job timeout-minutes: 60）。
"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\.github\workflows\ios-release.yml"
s = io.open(P, encoding="utf-8").read()
if "timeout-minutes: 180" in s:
    print("已是 180")
    sys.exit(0)
if "timeout-minutes: 60" not in s:
    print("未找到 timeout-minutes: 60")
    for l in s.split("\n"):
        if "timeout-minutes" in l:
            print("   ", l.strip())
    sys.exit(1)
s = s.replace("timeout-minutes: 60", "timeout-minutes: 180", 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ ios-release timeout-minutes 60 → 180")
