# -*- coding: utf-8 -*-
"""asc_status: buildUploads 改成 GET 单实例（id 来自 r7 上传日志 Delivery UUID）。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_status.py"
s = io.open(P, encoding="utf-8").read()
if "buildUploads/" in s:
    print("已是单实例查询")
    sys.exit(0)

OLD_START = '    _, uploads = call("GET", f"/v1/buildUploads?filter[app]={APP}&limit=10&sort=-uploadedDate")'
i = s.find(OLD_START)
if i < 0:
    print("未找到集合查询段")
    sys.exit(1)
# 替换从 OLD_START 到 "    if uploads.get(\"errors\"):" 之后两行的整段
end_marker = '        print("buildUploads errors:", str(uploads.get("errors"))[:400])\n'
j = s.find(end_marker, i)
if j < 0:
    print("未找到段尾")
    sys.exit(1)
j += len(end_marker)
new_block = '''    for uid in ["357f0beb-4a6c-4d21-a484-6dcbdd6d0f32"]:
        _, up = call("GET", f"/v1/buildUploads/{uid}")
        u = up.get("data") or {}
        a = u.get("attributes") or {}
        if a:
            print(f"buildUpload {uid}: v={a.get('cfBundleShortVersionString')} "
                  f"build={a.get('cfBundleVersion')} state={a.get('state')} "
                  f"created={a.get('createdDate')}")
        else:
            print(f"buildUpload {uid}: {str(up)[:300]}")
'''
s = s[:i] + new_block + s[j:]
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ asc_status buildUploads → 单实例查询")
