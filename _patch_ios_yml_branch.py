# -*- coding: utf-8 -*-
"""ios.yml：限定 push 只在 main 分支触发，避免 tag 推送也触发 40 分钟长 CI 抢占 runner。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\.github\workflows\ios.yml"
s = io.open(P, encoding="utf-8").read()
if "    branches:" in s.split("push:", 1)[1][:200]:
    print("已有 branches 限制")
    sys.exit(0)

OLD = """  push:
    paths:
      - "hardware/ios/**"
      - ".github/workflows/ios.yml"
"""
NEW = """  push:
    # 2026-12-17：tag 推送（ios-v*/ios-ops-*）不应触发这个 40 分钟的长 CI —— 渲染与采集只在 main 上跑。
    # 之前只写了 paths，GitHub 对 tag push 也会触发（实测 ci-start 被 tag 推送刷新），导致 release/ops 排队。
    branches:
      - main
    paths:
      - "hardware/ios/**"
      - ".github/workflows/ios.yml"
"""
if OLD not in s:
    print("未找到锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ ios.yml push 限定 main 分支")
