"""把刚上传的 iOS 构建加入 TestFlight 组、写 What to Test、提交 Beta 审核。

环境变量：
  ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID    App Store Connect API 私钥
  TARGET_BUILD         CFBundleVersion，例如 18
  TARGET_MARKETING     可选，版本号，例如 1.0.1
  APP_ID              默认 6843284382
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

APP = os.environ.get("APP_ID", "6845584375")
TARGET = os.environ["TARGET_BUILD"]
def resolve_groups():
    _, resp = call("GET", f"/v1/betaGroups?filter[app]={APP}&limit=20")
    internal = None
    external = None
    for group in resp.get("data") or []:
        if group["attributes"].get("isInternalGroup"):
            internal = group["id"]
        else:
            external = group["id"]
    if not external:
        code, created = call("POST", "/v1/betaGroups",
                             {"data": {"type": "betaGroups", "attributes": {"name": "外部测试"},
                                       "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
        external = (created.get("data") or {}).get("id")
        if external:
            call("PATCH", f"/v1/betaGroups/{external}",
                 {"data": {"type": "betaGroups", "id": external,
                           "attributes": {"publicLinkEnabled": True, "publicLinkLimitEnabled": False}}})
    print(f"groups: internal={internal} external={external}")
    return internal, external
WHATS = (
    "（测试）修复真机启动崩溃（动态框架未嵌入）。请确认 App 能正常进入登录/首页，"
    "再逐页试用：首页、问询、档案、我的、设备。测试账号见 Test Information。"
)


def call(method, path, body=None):
    last = None
    for _ in range(3):
        try:
            return asc.call(method, path, body, asc.token())
        except Exception as exc:  # noqa: BLE001
            last = exc
            time.sleep(3)
    raise SystemExit(f"{method} {path} failed: {last}")


def find_build():
    for attempt in range(50):
        _, resp = call("GET", f"/v1/builds?filter[app]={APP}&limit=8&sort=-uploadedDate")
        for build in resp.get("data") or []:
            if build["attributes"].get("version") == TARGET and build["attributes"].get("processingState") == "VALID":
                print(f"found build {TARGET} id={build['id']}")
                return build
        print(f"waiting for build {TARGET} VALID ({attempt})", flush=True)
        time.sleep(30)
    raise SystemExit(f"build {TARGET} never became VALID")


def main():
    build = find_build()
    bid = build["id"]

    internal, external = resolve_groups()
    for gid, name in ((internal, "internal"), (external, "external")):
        if not gid:
            continue
        code, _ = call("POST", f"/v1/betaGroups/{gid}/relationships/builds",
                       {"data": [{"type": "builds", "id": bid}]})
        print(f"group {name}: {code}")

    _, locs = call("GET", f"/v1/builds/{bid}/betaBuildLocalizations?limit=5")
    rows = locs.get("data") or []
    if rows:
        for row in rows:
            call("PATCH", f"/v1/betaBuildLocalizations/{row['id']}",
                 {"data": {"type": "betaBuildLocalizations", "id": row["id"],
                           "attributes": {"whatsNew": WHATS}}})
        print("whatsNew patched")
    else:
        code, _ = call("POST", "/v1/betaBuildLocalizations",
                       {"data": {"type": "betaBuildLocalizations",
                                 "attributes": {"locale": "zh-Hans", "whatsNew": WHATS},
                                 "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}})
        print(f"whatsNew created: {code}")

    # 同一个 pre-release train 里其它正在审核的旧构建先置过期，否则会 422
    _, with_pre = call("GET", f"/v1/builds/{bid}?include=preReleaseVersion")
    train = None
    for inc in with_pre.get("included") or []:
        if inc.get("type") == "preReleaseVersions":
            train = inc["id"]
    if train:
        _, siblings = call("GET", f"/v1/preReleaseVersions/{train}/builds?limit=20")
        for sib in siblings.get("data") or []:
            if sib["id"] == bid:
                continue
            _, subs = call("GET", f"/v1/betaAppReviewSubmissions?filter[build]={sib['id']}&limit=3")
            states = [s["attributes"].get("betaReviewState") for s in subs.get("data") or []]
            if any(s in ("WAITING_FOR_REVIEW", "IN_REVIEW") for s in states):
                code, _ = call("PATCH", f"/v1/builds/{sib['id']}",
                               {"data": {"type": "builds", "id": sib["id"], "attributes": {"expired": True}}})
                print(f"expired stale build {sib['attributes'].get('version')}: {code}")

    code, resp = call("POST", "/v1/betaAppReviewSubmissions",
                      {"data": {"type": "betaAppReviewSubmissions",
                                "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}})
    print(f"submit beta review: {code}")
    _, subs = call("GET", f"/v1/betaAppReviewSubmissions?filter[build]={bid}&limit=3")
    for row in subs.get("data") or []:
        print("betaReviewState:", row["attributes"].get("betaReviewState"))
    print("FINALIZE_OK", json.dumps({"build": TARGET, "id": bid}, ensure_ascii=False))


if __name__ == "__main__":
    main()
