# -*- coding: utf-8 -*-
"""TestFlight 测试构建的 What to Test 文案加「（测试）」标注（用户 2026-12-17 要求）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_finalize_build.py"
s = io.open(P, encoding="utf-8").read()
if "（测试）" in s:
    print("已有（测试）标注")
    sys.exit(0)

OLD = '''WHATS = (
    "修复真机启动崩溃（动态框架未嵌入）。请确认 App 能正常进入登录/首页，"
    "再逐页试用：首页、问询、档案、我的、设备。测试账号见 Test Information。"
)'''
NEW = '''WHATS = (
    "（测试）修复真机启动崩溃（动态框架未嵌入）。请确认 App 能正常进入登录/首页，"
    "再逐页试用：首页、问询、档案、我的、设备。测试账号见 Test Information。"
)'''
if OLD not in s:
    print("未找到 WHATS 锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ TestFlight What to Test 加「（测试）」")
