# -*- coding: utf-8 -*-
"""asc_submit_version.ensure_version: 接受 READY_FOR_REVIEW 状态的同名版本（待提交）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_submit_version.py"
s = io.open(P, encoding="utf-8").read()
if "READY_FOR_REVIEW_TARGET" in s:
    print("已有")
    sys.exit(0)

OLD = '''    for vid, ver, state, plat in vs:
        if state == "PREPARE_FOR_SUBMISSION":
            print("use existing PREPARE_FOR_SUBMISSION version with other string", ver)
            return vid'''
NEW = OLD + '''
    # 2026-12-17：vercheck 关联 build 后版本会处于 READY_FOR_REVIEW（待提交），直接用
    # READY_FOR_REVIEW_TARGET
    for vid, ver, state, plat in vs:
        if ver == TARGET_VERSION and state == "READY_FOR_REVIEW":
            print("use existing READY_FOR_REVIEW version", ver)
            return vid'''
if OLD not in s:
    print("未找到锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ ensure_version 接受 READY_FOR_REVIEW 版本")
