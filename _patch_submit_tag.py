# -*- coding: utf-8 -*-
"""ios-ops.yml: ver 分支同时支持 submit-* 后缀（新标签名，绕过队列卡住）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\.github\workflows\ios-ops.yml"
s = io.open(P, encoding="utf-8").read()
if "submit-*" in s:
    print("已有 submit-*")
    sys.exit(0)

OLD = '''elif [[ "$SUFFIX" == ver-* || "$SUFFIX" == vercheck-* ]]; then
            REST="${SUFFIX#ver-}"
            MODE_CHECK=""
            if [[ "$SUFFIX" == vercheck-* ]]; then REST="${SUFFIX#vercheck-}"; MODE_CHECK="--check"; fi'''
NEW = '''elif [[ "$SUFFIX" == ver-* || "$SUFFIX" == vercheck-* || "$SUFFIX" == submit-* ]]; then
            REST="${SUFFIX#ver-}"
            MODE_CHECK=""
            if [[ "$SUFFIX" == vercheck-* ]]; then REST="${SUFFIX#vercheck-}"; MODE_CHECK="--check"; fi
            if [[ "$SUFFIX" == submit-* ]]; then REST="${SUFFIX#submit-}"; fi'''
if OLD not in s:
    print("未找到 ver 分支锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ ios-ops.yml 支持 submit-* 标签")
