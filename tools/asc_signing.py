"""App Store Connect 签名材料助手（CI 用，不含任何密钥本身）。

用法：
  python tools/asc_signing.py cert <csr.pem> <out_cert.cer> <out_cert_id.txt>
  python tools/asc_signing.py profile <certificate_id> <out.mobileprovision> <out_profile_name.txt>

环境变量：ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID，可选 ASC_BUNDLE_ID。
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

API = "https://api.appstoreconnect.apple.com"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def token() -> str:
    key_path = os.environ["ASC_KEY_PATH"]
    key_id = os.environ["ASC_KEY_ID"]
    issuer = os.environ["ASC_ISSUER_ID"]
    with open(key_path, "rb") as f:
        key = serialization.load_pem_private_key(f.read(), password=None)
    now = int(time.time())
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    payload = {"iss": issuer, "iat": now - 20, "exp": now + 900, "aud": "appstoreconnect-v1"}
    signing_input = b64url(json.dumps(header, separators=(",", ":")).encode()) + "." + b64url(
        json.dumps(payload, separators=(",", ":")).encode()
    )
    der = key.sign(signing_input.encode(), ec.ECDSA(hashes.SHA256()))
    r, s = decode_dss_signature(der)
    return signing_input + "." + b64url(r.to_bytes(32, "big") + s.to_bytes(32, "big"))


def call(method: str, path: str, body=None, auth: str = ""):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method, headers={
        "Authorization": "Bearer " + auth,
        "Content-Type": "application/json",
    })
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            raw = resp.read().decode()
            return resp.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode()
        print(f"HTTP {exc.code} {method} {path}: {detail}", file=sys.stderr)
        raise


def create_cert(csr_path: str) -> tuple[str, bytes]:
    auth = token()
    csr = open(csr_path, "r", encoding="utf-8").read()
    status, resp = call("POST", "/v1/certificates", {
        "data": {
            "type": "certificates",
            "attributes": {"certificateType": "DISTRIBUTION", "csrContent": csr},
        }
    }, auth)
    data = resp["data"]
    cert_id = data["id"]
    content = data["attributes"]["certificateContent"]
    return cert_id, base64.b64decode(content)


def create_profile(cert_id: str) -> tuple[str, bytes]:
    auth = token()
    bundle = os.environ.get("ASC_BUNDLE_ID", "com.lingdongyun.lively")
    status, ids = call("GET", f"/v1/bundleIds?filter[identifier]={bundle}", auth=auth)
    bundle_id = ids["data"][0]["id"]
    name = f"Lingdong App Store CI {time.strftime('%Y%m%d-%H%M')}"
    status, resp = call("POST", "/v1/profiles", {
        "data": {
            "type": "profiles",
            "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
            "relationships": {
                "bundleId": {"data": {"type": "bundleIds", "id": bundle_id}},
                "certificates": {"data": [{"type": "certificates", "id": cert_id}]},
            },
        }
    }, auth)
    data = resp["data"]
    return name, base64.b64decode(data["attributes"]["profileContent"])


def newest_distribution_cert_id() -> str:
    auth = token()
    status, resp = call("GET", "/v1/certificates?filter[certificateType]=DISTRIBUTION&limit=10", auth=auth)
    items = resp.get("data", [])
    if not items:
        raise SystemExit("团队没有可用的 Distribution 证书")
    items.sort(key=lambda c: c["attributes"].get("expirationDate", ""), reverse=True)
    return items[0]["id"]


def cleanup_ci_certs() -> None:
    """发布前清空团队现有 Distribution 证书：CI 每次自建新证书 + 新私钥。

    注意：这会吊销团队下所有分发证书；本仓库当前只有 Lingdong 一个 App，
    发布流程由 CI 独占签名材料。若团队后续有其它 App 也需要分发证书，必须改为
    使用固定的 p12 Secret，而不要走这个清理逻辑。
    """
    auth = token()
    status, resp = call("GET", "/v1/certificates?filter[certificateType]=DISTRIBUTION&limit=20", auth=auth)
    for cert in resp.get("data", []):
        call("DELETE", f"/v1/certificates/{cert['id']}", auth=auth)
        print("deleted distribution certificate", cert["id"], cert["attributes"].get("name"))


def main() -> None:
    if len(sys.argv) < 2:
        print(__doc__)
        raise SystemExit(2)
    action = sys.argv[1]
    if action == "cleanup":
        cleanup_ci_certs()
    elif action == "certid":
        print(newest_distribution_cert_id())
    elif action == "cert":
        csr_path, out_cer, out_id = sys.argv[2], sys.argv[3], sys.argv[4]
        cert_id, cer = create_cert(csr_path)
        open(out_cer, "wb").write(cer)
        open(out_id, "w").write(cert_id)
        print(f"certificate_created id={cert_id} bytes={len(cer)}")
    elif action == "profile":
        cert_id, out_profile, out_name = sys.argv[2], sys.argv[3], sys.argv[4]
        name, content = create_profile(cert_id)
        open(out_profile, "wb").write(content)
        open(out_name, "w").write(name)
        print(f"profile_created name={name} bytes={len(content)}")
    else:
        raise SystemExit(f"未知操作：{action}")


if __name__ == "__main__":
    main()
