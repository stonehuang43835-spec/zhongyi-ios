"""打印 App Store 提交就绪状态（在 CI 里用仓库内 ASC 密钥运行）。"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

APP = os.environ.get("APP_ID", "6845584375")


def call(method, path, body=None):
    for _ in range(3):
        try:
            return asc.call(method, path, body, asc.token())
        except Exception:
            time.sleep(2)
    return None, {}


def main():
    _, versions = call("GET", f"/v1/apps/{APP}/appStoreVersions?limit=10")
    for v in versions.get("data") or []:
        attrs = v["attributes"]
        print(f"version {attrs.get('versionString')} state={attrs.get('appStoreState')} id={v['id']}")
        _, build = call("GET", f"/v1/appStoreVersions/{v['id']}/build")
        b = build.get("data") or {}
        if b:
            print(f"  build={b['attributes'].get('version')} state={b['attributes'].get('processingState')}")

    _, builds = call("GET", f"/v1/builds?filter[app]={APP}&limit=8&sort=-uploadedDate")
    for b in builds.get("data") or []:
        print(f"latest build {b['attributes'].get('version')} {b['attributes'].get('processingState')} {b['id']}")

    _, uploads = call("GET", f"/v1/buildUploads?filter[app]={APP}&limit=10&sort=-uploadedDate")
    print("=== buildUploads ===")
    for u in uploads.get("data") or []:
        a = u["attributes"]
        print(f"upload {a.get('cfBundleShortVersionString')} ({a.get('cfBundleVersion')}) "
              f"state={a.get('state')} platform={a.get('platform')} created={a.get('createdDate')}")
        st = u.get("relationships", {})
        print("   rel:", list(st.keys())[:6])
    if uploads.get("errors"):
        print("buildUploads errors:", str(uploads.get("errors"))[:400])

    _, subs = call("GET", f"/v1/apps/{APP}/reviewSubmissions?limit=5")
    sid = None
    for s in subs.get("data") or []:
        if s["attributes"].get("state") == "READY_FOR_REVIEW":
            sid = s["id"]
    print("review submission:", sid)
    if sid:
        _, versions2 = call("GET", f"/v1/apps/{APP}/appStoreVersions?limit=10&filter[appStoreState]=PREPARE_FOR_SUBMISSION")
        for v in versions2.get("data") or []:
            code, payload = call("POST", "/v1/reviewSubmissionItems",
                                 {"data": {"type": "reviewSubmissionItems",
                                           "relationships": {
                                               "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sid}},
                                               "appStoreVersion": {"data": {"type": "appStoreVersions", "id": v["id"]}}}}})
            print(f"add version {v['attributes'].get('versionString')}: {code}")
            if code != 201:
                errs = (payload.get("errors") or [{}])[0].get("meta", {}).get("associatedErrors", {})
                for path, items in errs.items():
                    for e in items:
                        print(f"  BLOCKER {path} {e.get('code')}: {e.get('detail')}")

    _, beta = call("GET", f"/v1/betaAppReviewSubmissions?limit=10")
    for row in beta.get("data") or []:
        print("beta:", row["attributes"].get("betaReviewState"), row["relationships"]["build"]["data"]["id"])


if __name__ == "__main__":
    main()
