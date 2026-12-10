"""上传 App Store 6.7 英寸截图（APP_IPHONE_67）。
用法：python tools/asc_upload_appstore_screenshots.py <目录> <locale>
目录下按文件名顺序取 png。
"""
import hashlib
import json
import os
import sys
import time
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

APP = os.environ.get("APP_ID", "6845349573")
VERSION = os.environ.get("VERSION", "1.0")
LOCALE = os.environ.get("LOCALE", "zh-Hans")
DISPLAY_TYPE = os.environ.get("DISPLAY_TYPE", "APP_IPHONE_67")


def call(method, path, body=None):
    last = None
    for _ in range(3):
        try:
            return asc.call(method, path, body, asc.token())
        except Exception as exc:  # noqa: BLE001
            last = exc
            time.sleep(2)
    raise last


def upload_part(url: str, data: bytes, headers: dict) -> None:
    req = urllib.request.Request(url, data=data, method="PUT", headers=headers)
    with urllib.request.urlopen(req, timeout=120) as resp:
        resp.read()


def version_localization_id() -> str:
    st, versions = call("GET", f"/v1/apps/{APP}/appStoreVersions?limit=10")
    for v in versions.get("data", []):
        if v["attributes"].get("versionString") != VERSION:
            continue
        st, locs = call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations?limit=10")
        for loc in locs.get("data", []):
            if loc["attributes"].get("locale") == LOCALE:
                return loc["id"]
    raise RuntimeError("version localization not found")


def ensure_set(localization_id: str) -> str:
    st, sets = call("GET", f"/v1/appStoreVersionLocalizations/{localization_id}/appScreenshotSets?limit=20")
    for item in sets.get("data", []):
        if item["attributes"].get("screenshotDisplayType") == DISPLAY_TYPE:
            return item["id"]
    body = {"data": {"type": "appScreenshotSets",
                     "attributes": {"screenshotDisplayType": DISPLAY_TYPE},
                     "relationships": {"appStoreVersionLocalization": {
                         "data": {"type": "appStoreVersionLocalizations", "id": localization_id}}}}}
    st, resp = call("POST", "/v1/appScreenshotSets", body)
    return resp["data"]["id"]


def upload_shot(set_id: str, path: str) -> None:
    raw = open(path, "rb").read()
    checksum = hashlib.md5(raw).hexdigest()
    body = {"data": {"type": "appScreenshots",
                     "attributes": {"fileName": os.path.basename(path), "fileSize": len(raw)},
                     "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}}}}
    st, resp = call("POST", "/v1/appScreenshots", body)
    shot = resp["data"]
    shot_id = shot["id"]
    for op in shot["attributes"].get("uploadOperations", []):
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        offset = op.get("offset", 0)
        length = op.get("length", len(raw) - offset)
        upload_part(op["url"], raw[offset:offset + length], headers)
    patch = {"data": {"type": "appScreenshots", "id": shot_id,
                      "attributes": {"uploaded": True, "sourceFileChecksum": checksum}}}
    call("PATCH", f"/v1/appScreenshots/{shot_id}", patch)
    for _ in range(20):
        time.sleep(4)
        st, resp = call("GET", f"/v1/appScreenshots/{shot_id}")
        state = resp["data"]["attributes"].get("assetDeliveryState", {}).get("state")
        errors = resp["data"]["attributes"].get("assetDeliveryState", {}).get("errors")
        if state in ("COMPLETE", "FAILED"):
            print(os.path.basename(path), state, errors or "")
            return
    print(os.path.basename(path), "state unknown")


def main() -> None:
    directory = sys.argv[1]
    files = sorted(f for f in os.listdir(directory) if f.lower().endswith(".png"))
    if not files:
        raise SystemExit("no png files")
    loc_id = version_localization_id()
    set_id = ensure_set(loc_id)
    print("localization", loc_id, "set", set_id, "files", files)
    for name in files:
        upload_shot(set_id, os.path.join(directory, name))


if __name__ == "__main__":
    main()
