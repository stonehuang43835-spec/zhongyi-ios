"""App Store 版本操作：关联构建 / 校验 / 提交审核（在 CI 中用仓库内 ASC 密钥）。

环境变量：ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID
  TARGET_BUILD   CFBundleVersion（如 19）
  APP_ID         默认 6843284382
  MODE           attach | check | submit
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

APP = os.environ.get("APP_ID", "6843284382")
TARGET = os.environ.get("TARGET_BUILD", "")
MODE = os.environ.get("MODE", "check")


def call(method, path, body=None):
    last = None
    for _ in range(3):
        try:
            return asc.call(method, path, body, asc.token())
        except Exception as exc:  # noqa: BLE001
            last = exc
            time.sleep(2)
    print(f"{method} {path} failed: {str(last)[:200]}")
    return None, {}


def find_build():
    for attempt in range(40):
        _, resp = call("GET", f"/v1/builds?filter[app]={APP}&limit=20&sort=-uploadedDate")
        for build in resp.get("data") or []:
            if build["attributes"].get("version") == TARGET and build["attributes"].get("processingState") == "VALID":
                return build
        print(f"waiting build {TARGET} VALID ({attempt})", flush=True)
        time.sleep(30)
    raise SystemExit(f"build {TARGET} not VALID/found")


def target_version():
    _, resp = call("GET", f"/v1/apps/{APP}/appStoreVersions?limit=10")
    for v in resp.get("data") or []:
        if v["attributes"].get("appStoreState") == "PREPARE_FOR_SUBMISSION":
            return v
    raise SystemExit("no PREPARE_FOR_SUBMISSION version")


def attach(version, build):
    code, resp = call("PATCH", f"/v1/appStoreVersions/{version['id']}",
                      {"data": {"type": "appStoreVersions", "id": version["id"],
                                "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})
    print(f"attach build {build['attributes'].get('version')} -> version {version['attributes'].get('versionString')}: {code}")
    _, check = call("GET", f"/v1/appStoreVersions/{version['id']}/build")
    b = check.get("data") or {}
    print("attached:", b.get("attributes", {}).get("version"))


def submission():
    _, resp = call("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=10")
    for s in resp.get("data") or []:
        if s["attributes"].get("state") == "READY_FOR_REVIEW":
            return s
    code, resp = call("POST", "/v1/reviewSubmissions",
                      {"data": {"type": "reviewSubmissions",
                                "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
    print("create submission:", code)
    return resp.get("data")


def validate(version):
    sub = submission()
    if not sub:
        raise SystemExit("cannot get review submission")
    code, payload = call("POST", "/v1/reviewSubmissionItems",
                         {"data": {"type": "reviewSubmissionItems",
                                   "relationships": {
                                       "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                                       "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}}}}})
    print("add item:", code)
    if code == 201:
        return sub, []
    if code is None:
        print("NOT_READY: reviewSubmissionItems request failed (see HTTP error above)")
        raise SystemExit("NOT_READY request failed")
    errs = (payload.get("errors") or [{}])[0].get("meta", {}).get("associatedErrors", {})
    blockers = []
    for path, items in errs.items():
        for e in items:
            blockers.append((path, e.get("code"), e.get("detail")))
            print(f"BLOCKER {path} {e.get('code')}: {e.get('detail')}")
    return sub, blockers


def main():
    build = find_build()
    print(f"target build {TARGET} id={build['id']}")
    version = target_version()
    print(f"version {version['attributes'].get('versionString')} id={version['id']}")

    if MODE in ("attach", "check", "submit"):
        attach(version, build)

    if MODE == "attach":
        return

    sub, blockers = validate(version)
    if blockers:
        raise SystemExit(f"NOT_READY {len(blockers)} blockers")
    print("READY_TO_SUBMIT")
    if MODE == "submit":
        code, resp = call("PATCH", f"/v1/reviewSubmissions/{sub['id']}",
                          {"data": {"type": "reviewSubmissions", "id": sub["id"],
                                    "attributes": {"submitted": True}}})
        print("submit:", code)
        _, after = call("GET", f"/v1/reviewSubmissions/{sub['id']}")
        print("state:", (after.get("data") or {}).get("attributes", {}).get("state"))
        print("SUBMIT_DONE", json.dumps({"build": TARGET, "version": version["attributes"].get("versionString")}))


if __name__ == "__main__":
    main()
