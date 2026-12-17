# -*- coding: utf-8 -*-
"""asc_submit_version: create 409 时，复用 DEVELOPER_REJECTED 版本并 PATCH versionString。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\tools\asc_submit_version.py"
s = io.open(P, encoding="utf-8").read()
if "reuse rejected version" in s:
    print("已有复用逻辑")
    sys.exit(0)

OLD = '''    print("create version failed:", str(resp)[:500])
    return None'''
NEW = '''    print("create version failed:", str(resp)[:500])
    # 复用被撤回/拒绝的版本：尝试改 versionString 到 TARGET_VERSION
    for vid, ver, state, plat in vs:
        if state in ("DEVELOPER_REJECTED", "REJECTED"):
            if ver != TARGET_VERSION:
                code, resp = call("PATCH", f"/v1/appStoreVersions/{vid}",
                                  {"data": {"type": "appStoreVersions", "id": vid,
                                            "attributes": {"versionString": TARGET_VERSION}}})
                print("reuse rejected version, patch versionString", ver, "->", TARGET_VERSION,
                      "code", code, str(resp)[:200])
            else:
                print("reuse rejected version", vid, ver)
            return vid
    return None'''
if OLD not in s:
    print("未找到 create failed 锚点")
    sys.exit(1)
s = s.replace(OLD, NEW, 1)
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("✓ 加 DEVELOPER_REJECTED 复用逻辑")
