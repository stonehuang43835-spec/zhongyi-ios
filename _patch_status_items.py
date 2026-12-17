# -*- coding: utf-8 -*-
"""asc_status: 打印每个 reviewSubmission 的 items（用于撤回/改版本号的路径）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_status.py"
s = io.open(P, encoding="utf-8").read()
if "reviewSubmissionItems" in s:
    print("已有 items 查询")
    sys.exit(0)

anchor = '    print("review submission:", sid)'
if anchor not in s:
    print("未找到 anchor")
    sys.exit(1)
new = anchor + '''
    for sub in subs.get("data") or []:
        st = sub["attributes"].get("state")
        code, items = call("GET", f"/v1/reviewSubmissions/{sub['id']}/items?limit=10")
        print(f"sub {sub['id']} state={st} items_code={code} count={len(items.get('data') or [])}")
        for it in items.get("data") or []:
            ia = it.get("attributes") or {}
            rel = it.get("relationships") or {}
            av = (((rel.get("appStoreVersion") or {}).get("data") or {}).get("id") or "")
            print(f"   item {it['id']} state={ia.get('state')} versionId={av}")
'''
s = s.replace(anchor, new, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ asc_status 加 reviewSubmission items 查询")
