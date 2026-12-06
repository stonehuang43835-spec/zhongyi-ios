"""上传订阅的 App Store 审核截图（subscriptionAppStoreReviewScreenshots）。

用法：
  python tools/asc_upload_iap_screenshot.py <png/jpg 路径>

环境变量：ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID；SUB_ID 可覆盖。
"""
import base64
import hashlib
import json
import os
import sys
import time
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

SUB_ID = os.environ.get("SUB_ID", "6843286193")


def upload_file(url: str, data: bytes, headers: dict) -> None:
    req = urllib.request.Request(url, data=data, method="PUT", headers=headers)
    with urllib.request.urlopen(req, timeout=120) as resp:
        resp.read()


def main() -> None:
    path = sys.argv[1]
    raw = open(path, "rb").read()
    sha = hashlib.md5(raw).hexdigest()
    auth = asc.token()

    body = {"data": {
        "type": "subscriptionAppStoreReviewScreenshots",
        "attributes": {"fileSize": len(raw), "fileName": os.path.basename(path)},
        "relationships": {"subscription": {"data": {"type": "subscriptions", "id": SUB_ID}}},
    }}
    status, resp = asc.call("POST", "/v1/subscriptionAppStoreReviewScreenshots", body, auth)
    data = resp["data"]
    shot_id = data["id"]
    ops = data["attributes"]["uploadOperations"]
    print("created", shot_id, "operations", len(ops))

    for op in ops:
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        offset = op.get("offset", 0)
        length = op.get("length", len(raw) - offset)
        upload_file(op["url"], raw[offset:offset + length], headers)
    print("uploaded parts")

    patch = {"data": {"type": "subscriptionAppStoreReviewScreenshots", "id": shot_id,
                      "attributes": {"uploaded": True, "sourceFileChecksum": sha}}}
    status, resp = asc.call("PATCH", f"/v1/subscriptionAppStoreReviewScreenshots/{shot_id}", patch, auth)
    print("commit", status)

    for _ in range(20):
        time.sleep(5)
        status, resp = asc.call("GET", f"/v1/subscriptionAppStoreReviewScreenshots/{shot_id}", auth)
        state = resp["data"]["attributes"].get("assetDeliveryState", {}).get("state")
        errors = resp["data"]["attributes"].get("assetDeliveryState", {}).get("errors")
        print("state", state, errors or "")
        if state in ("COMPLETE", "FAILED"):
            break
    status, sub = asc.call("GET", f"/v1/subscriptions/{SUB_ID}", auth)
    print("subscription state:", sub["data"]["attributes"].get("state"))


if __name__ == "__main__":
    main()
