# -*- coding: utf-8 -*-
"""asc_submit_version.py: 增加旧版 appStoreVersionSubmissions 撤回探针。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_submit_version.py"
s = io.open(P, encoding="utf-8").read()
if "appStoreVersionSubmissions" in s:
    print("已有 legacy 探针")
    sys.exit(0)

OLD = '''def try_withdraw():
    _, subs = call("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=10")'''
NEW = '''def try_withdraw(version_id=""):
    # 旧版 appStoreVersionSubmissions（历史上 DELETE = 移除在审提交）
    for path in [f"/v1/appStoreVersions/{version_id}/appStoreVersionSubmission",
                 f"/v1/appStoreVersionSubmissions?filter[appStoreVersion]={version_id}"]:
        if not version_id:
            break
        code, resp = call("GET", path)
        print("GET", path, "->", code, str(resp)[:300])
        data = resp.get("data")
        sid = None
        if isinstance(data, list) and data:
            sid = data[0].get("id")
        elif isinstance(data, dict):
            sid = data.get("id")
        if sid:
            code, resp = call("DELETE", f"/v1/appStoreVersionSubmissions/{sid}")
            print("DELETE appStoreVersionSubmissions", sid, "->", code, str(resp)[:200])
            return True
    _, subs = call("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=10")'''

if OLD not in s:
    print("未找到 try_withdraw 锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)

# 调用处传 version_id
OLD2 = '''    print("no PREPARE_FOR_SUBMISSION version; try withdraw in-review submissions")
    try_withdraw()'''
NEW2 = '''    print("no PREPARE_FOR_SUBMISSION version; try withdraw in-review submissions")
    wid = ""
    for vid, ver, state, plat in vs:
        if state in ("WAITING_FOR_REVIEW", "IN_REVIEW"):
            wid = vid
            break
    try_withdraw(wid)'''
if OLD2 not in s:
    print("未找到调用锚点")
    sys.exit(1)
s = s.replace(OLD2, NEW2, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ 加 legacy appStoreVersionSubmissions 探测")
