"""提交 iOS 1.0 到 App Store 审核（App 隐私发布后运行）。

用法：
  python tools/submit_app_store.py --check     # 只做提交校验，不提交
  python tools/submit_app_store.py --submit    # 校验通过后正式提交

环境变量：ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID；APP_ID 可覆盖。
"""
import argparse
import json
import os
import sys
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

APP = os.environ.get("APP_ID", "6845349573")
VERSION = os.environ.get("APP_VERSION", "1.0")


def raw(method: str, path: str, payload=None):
    token = asc.token()
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(
        f"https://api.appstoreconnect.apple.com{path}",
        data=data, method=method,
        headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=90) as resp:
            body = resp.read()
            return resp.status, json.loads(body.decode()) if body else {}
    except urllib.error.HTTPError as exc:
        body = exc.read()
        try:
            return exc.code, json.loads(body.decode())
        except Exception:
            return exc.code, {"raw": body.decode("utf-8", "replace")[:400]}


def version_id() -> str:
    code, resp = raw("GET", f"/v1/apps/{APP}/appStoreVersions?limit=10")
    for v in resp.get("data") or []:
        if v["attributes"].get("versionString") == VERSION:
            return v["id"]
    raise SystemExit(f"version {VERSION} not found")


def existing_submission() -> str:
    code, resp = raw("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=5")
    for s in resp.get("data") or []:
        if s["attributes"].get("state") == "READY_FOR_REVIEW":
            return s["id"]
    code, resp = raw("POST", "/v1/reviewSubmissions",
                     {"data": {"type": "reviewSubmissions",
                               "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
    if code != 201:
        raise SystemExit(f"create submission failed: {code} {resp}")
    return resp["data"]["id"]


def main() -> None:
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--check", action="store_true")
    group.add_argument("--submit", action="store_true")
    args = parser.parse_args()

    vid = version_id()
    sid = existing_submission()
    code, resp = raw("POST", "/v1/reviewSubmissionItems",
                     {"data": {"type": "reviewSubmissionItems",
                               "relationships": {
                                   "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sid}},
                                   "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
    errors = (resp.get("errors") or [{}])[0].get("meta", {}).get("associatedErrors", {})
    if code == 201:
        print("PASS 版本已加入审核提交")
    elif errors:
        print(f"FAIL 仍有 {len(errors)} 类缺失：")
        for path, items in errors.items():
            for item in items:
                print(f"  {path} {item.get('code')}: {item.get('detail')}")
        raise SystemExit(2)
    else:
        print(f"FAIL 无法加入审核提交：{code} {json.dumps(resp, ensure_ascii=False)[:400]}")
        raise SystemExit(2)

    if args.check:
        print("CHECK OK（未提交）")
        return

    code, resp = raw("PATCH", f"/v1/reviewSubmissions/{sid}",
                     {"data": {"type": "reviewSubmissions", "id": sid,
                               "attributes": {"submitted": True}}})
    if code == 200:
        print("SUBMITTED 已提交 App Store 审核")
        print(json.dumps(resp.get("data", {}).get("attributes", {}), ensure_ascii=False))
    else:
        print(f"SUBMIT FAILED {code} {json.dumps(resp, ensure_ascii=False)[:400]}")
        raise SystemExit(2)


if __name__ == "__main__":
    main()
