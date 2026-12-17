# -*- coding: utf-8 -*-
"""asc_submit_version.submit: add item 409 时，若 submission 已有 item 则继续提交。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_submit_version.py"
s = io.open(P, encoding="utf-8").read()
if "already has item" in s:
    print("已有处理")
    sys.exit(0)

OLD = '''    print("add item:", code)
    if code != 201:
        errs = ((resp or {}).get("errors") or [{}])[0].get("meta", {}).get("associatedErrors", {})
        for path, items in errs.items():
            for e in items:
                print(f"BLOCKER {path} {e.get('code')}: {e.get('detail')}")
        return False'''
NEW = '''    print("add item:", code)
    if code != 201:
        errs = ((resp or {}).get("errors") or [{}])[0].get("meta", {}).get("associatedErrors", {})
        for path, items in errs.items():
            for e in items:
                print(f"BLOCKER {path} {e.get('code')}: {e.get('detail')}")
        # 2026-12-17：vercheck 已加过 item 时再跑会冲突；若 submission 已有 item 就继续提交
        code2, items2 = call("GET", f"/v1/reviewSubmissions/{sid}/items?limit=10")
        if (items2.get("data") or []):
            print("already has item, continue submit")
        else:
            return False'''
if OLD not in s:
    print("未找到 add item 段")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ submit 容忍已存在 item")
