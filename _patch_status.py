# -*- coding: utf-8 -*-
"""asc_status.py 增加 buildUploads 状态查询（看 build 38 是 PROCESSING 还是 FAILED）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_status.py"
s = io.open(P, encoding="utf-8").read()
if "buildUploads" in s:
    print("已有 buildUploads 查询")
    sys.exit(0)

ANCHOR = '    _, subs = call("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=5")'
NEW = ('''    _, uploads = call("GET", f"/v1/buildUploads?filter[app]={APP}&limit=10&sort=-uploadedDate")
    print("=== buildUploads ===")
    for u in uploads.get("data") or []:
        a = u["attributes"]
        print(f"upload {a.get('cfBundleShortVersionString')} ({a.get('cfBundleVersion')}) "
              f"state={a.get('state')} platform={a.get('platform')} created={a.get('createdDate')}")
        st = u.get("relationships", {})
        print("   rel:", list(st.keys())[:6])
    if uploads.get("errors"):
        print("buildUploads errors:", str(uploads.get("errors"))[:400])

''' + ANCHOR)
if ANCHOR not in s:
    print("未找到 reviewSubmissions 锚点")
    sys.exit(1)
s = s.replace(ANCHOR, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ asc_status 加 buildUploads 查询")
