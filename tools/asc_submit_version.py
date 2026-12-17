"""App Store 正式版本提交流程：确保版本 → 关联构建 → 校验 → 提交审核。

用于当 App Store Connect 中已有版本处于 WAITING_FOR_REVIEW（旧构建）时，
按用户要求提交**最新版**（marketing 版本如 1.0.1 + 新构建号）。

- 若存在 PREPARE_FOR_SUBMISSION 版本 → 直接用
- 否则尝试撤回在审提交：删除 reviewSubmissionItems、PATCH submitted=false，
  重读版本；若版本回到可编辑态，PATCH versionString 到 TARGET_VERSION 复用；
  仍不行则 POST 创建新版本（当前 ASC 状态可能 409）
环境变量：
  ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID
  APP_ID          默认 6845584375
  TARGET_VERSION  marketing version，如 1.0.1
  TARGET_BUILD    CFBundleVersion，如 39
用法：python tools/asc_submit_version.py [--check]
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

APP = os.environ.get("APP_ID", "6845584375")
TARGET_VERSION = os.environ.get("TARGET_VERSION", "").strip()
TARGET_BUILD = os.environ.get("TARGET_BUILD", "").strip()
CHECK_ONLY = "--check" in sys.argv


def call(method, path, body=None, quiet=False):
    try:
        return asc.call(method, path, body, asc.token())
    except Exception as exc:  # noqa: BLE001
        if not quiet:
            print("CALL_FAIL", method, path, str(exc)[:200], file=sys.stderr)
        return None, {}


def list_versions():
    _, resp = call("GET", f"/v1/apps/{APP}/appStoreVersions?limit=20")
    out = []
    for v in resp.get("data") or []:
        a = v["attributes"]
        out.append((v["id"], a.get("versionString"), a.get("appStoreState"), a.get("platform")))
    return out


def find_build(wait_attempts=60):
    for n in range(wait_attempts):
        _, resp = call("GET", f"/v1/builds?filter[app]={APP}&limit=20&sort=-uploadedDate")
        for b in resp.get("data") or []:
            if (b["attributes"].get("version") == TARGET_BUILD
                    and b["attributes"].get("processingState") == "VALID"):
                return b
        print(f"waiting build {TARGET_BUILD} VALID ({n})", flush=True)
        time.sleep(30)
    return None


def try_withdraw(version_id=""):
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
    _, subs = call("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=10")
    for s in subs.get("data") or []:
        st = s["attributes"].get("state")
        if st not in ("WAITING_FOR_REVIEW", "IN_REVIEW"):
            continue
        _, items = call("GET", f"/v1/reviewSubmissions/{s['id']}/items?limit=10")
        for it in items.get("data") or []:
            code, resp = call("DELETE", f"/v1/reviewSubmissionItems/{it['id']}")
            print(f"delete item {it['id']} -> {code}")
        code, resp = call("PATCH", f"/v1/reviewSubmissions/{s['id']}",
                          {"data": {"type": "reviewSubmissions", "id": s["id"],
                                    "attributes": {"submitted": False}}})
        print(f"patch submitted=false {s['id']} -> {code}")


def ensure_version():
    vs = list_versions()
    print("versions:")
    for vid, ver, state, plat in vs:
        print(f"  {ver} state={state} id={vid}")
    for vid, ver, state, plat in vs:
        if state == "PREPARE_FOR_SUBMISSION" and ver == TARGET_VERSION:
            print("use existing PREPARE_FOR_SUBMISSION version", ver)
            return vid
    for vid, ver, state, plat in vs:
        if state == "PREPARE_FOR_SUBMISSION":
            print("use existing PREPARE_FOR_SUBMISSION version with other string", ver)
            return vid
    # 2026-12-17：vercheck 关联 build 后版本会处于 READY_FOR_REVIEW（待提交），直接用
    # READY_FOR_REVIEW_TARGET
    for vid, ver, state, plat in vs:
        if ver == TARGET_VERSION and state == "READY_FOR_REVIEW":
            print("use existing READY_FOR_REVIEW version", ver)
            return vid
    print("no PREPARE_FOR_SUBMISSION version; try withdraw in-review submissions")
    wid = ""
    for vid, ver, state, plat in vs:
        if state in ("WAITING_FOR_REVIEW", "IN_REVIEW"):
            wid = vid
            break
    try_withdraw(wid)
    vs = list_versions()
    print("versions after withdraw:")
    for vid, ver, state, plat in vs:
        print(f"  {ver} state={state} id={vid}")
    editable = [(vid, ver) for vid, ver, state, plat in vs if state == "PREPARE_FOR_SUBMISSION"]
    if editable:
        vid, ver = editable[0]
        if ver != TARGET_VERSION:
            code, resp = call("PATCH", f"/v1/appStoreVersions/{vid}",
                              {"data": {"type": "appStoreVersions", "id": vid,
                                        "attributes": {"versionString": TARGET_VERSION}}})
            print(f"patch versionString {ver} -> {TARGET_VERSION}: {code}")
        return vid
    # 创建新版本
    body = {"data": {"type": "appStoreVersions",
                     "attributes": {"platform": "IOS", "versionString": TARGET_VERSION},
                     "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}}
    code, resp = call("POST", "/v1/appStoreVersions", body)
    print("create version", TARGET_VERSION, "->", code)
    if code == 201:
        return resp["data"]["id"]
    print("create version failed:", str(resp)[:500])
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
    return None


def attach_build(vid, build_id):
    code, _ = call("PATCH", f"/v1/appStoreVersions/{vid}",
                   {"data": {"type": "appStoreVersions", "id": vid,
                             "relationships": {"build": {"data": {"type": "builds", "id": build_id}}}}})
    print("attach build", TARGET_BUILD, "->", code)
    return code is not None


def submit(vid):
    sub = None
    _, subs = call("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=10")
    for s in subs.get("data") or []:
        if s["attributes"].get("state") == "READY_FOR_REVIEW":
            sub = s
            break
    if not sub:
        code, resp = call("POST", "/v1/reviewSubmissions",
                          {"data": {"type": "reviewSubmissions",
                                    "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
        print("create submission:", code)
        sub = (resp or {}).get("data")
    if not sub:
        print("no submission available")
        return False
    sid = sub["id"]
    code, resp = call("POST", "/v1/reviewSubmissionItems",
                      {"data": {"type": "reviewSubmissionItems",
                                "relationships": {
                                    "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sid}},
                                    "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
    print("add item:", code)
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
            return False
    if CHECK_ONLY:
        print("READY_TO_SUBMIT (check only)")
        return True
    code, resp = call("PATCH", f"/v1/reviewSubmissions/{sid}",
                      {"data": {"type": "reviewSubmissions", "id": sid,
                                "attributes": {"submitted": True}}})
    print("submit:", code)
    if code == 200:
        _, after = call("GET", f"/v1/reviewSubmissions/{sid}")
        print("state:", (after.get("data") or {}).get("attributes", {}).get("state"))
        print("SUBMIT_DONE")
        return True
    print("submit failed:", str(resp)[:400])
    return False


def main():
    if not TARGET_VERSION or not TARGET_BUILD:
        raise SystemExit("need TARGET_VERSION and TARGET_BUILD")
    build = find_build()
    if not build:
        raise SystemExit(f"build {TARGET_BUILD} not VALID/found")
    print("build id:", build["id"])
    vid = ensure_version()
    if not vid:
        raise SystemExit("no target version")
    if not attach_build(vid, build["id"]):
        raise SystemExit("attach failed")
    if not submit(vid):
        raise SystemExit("submit failed")
    print("DONE version=%s build=%s" % (TARGET_VERSION, TARGET_BUILD))


if __name__ == "__main__":
    main()
