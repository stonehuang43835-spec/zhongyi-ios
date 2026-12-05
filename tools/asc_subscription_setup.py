"""配置 App Store Connect 订阅商品（名称/描述/价格），幂等：已存在就不重复创建。

用法：
  python tools/asc_subscription_setup.py [价格，如 199]

环境变量：ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID；SUB_ID / GROUP_ID 可用环境变量覆盖。
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_signing as asc  # noqa: E402

SUB_ID = os.environ.get("SUB_ID", "6843286193")
GROUP_ID = os.environ.get("GROUP_ID", "22665308")
LOCALE = "zh-Hans"
NAME = "灵动康养年度会员"
DESCRIPTION = "含 AI 康养问询额度；按年自动续订，可随时在 App Store 订阅设置中取消。"


def main() -> None:
    price = sys.argv[1] if len(sys.argv) > 1 else "199"
    auth = asc.token()

    loc = asc.call("GET", f"/v1/subscriptions/{SUB_ID}/subscriptionLocalizations", auth=auth)[1]
    if not loc.get("data"):
        body = {
            "data": {
                "type": "subscriptionLocalizations",
                "attributes": {"name": NAME, "description": DESCRIPTION, "locale": LOCALE},
                "relationships": {"subscription": {"data": {"type": "subscriptions", "id": SUB_ID}}},
            }
        }
        status, resp = asc.call("POST", "/v1/subscriptionLocalizations", body, auth)
        print("subscription localization:", status)
    else:
        print("subscription localization exists:", loc["data"][0]["attributes"].get("locale"))

    gloc = asc.call("GET", f"/v1/subscriptionGroups/{GROUP_ID}/subscriptionGroupLocalizations", auth=auth)[1]
    if not gloc.get("data"):
        body = {
            "data": {
                "type": "subscriptionGroupLocalizations",
                "attributes": {"name": "灵动康养会员", "locale": LOCALE},
                "relationships": {"subscriptionGroup": {"data": {"type": "subscriptionGroups", "id": GROUP_ID}}},
            }
        }
        status, resp = asc.call("POST", "/v1/subscriptionGroupLocalizations", body, auth)
        print("group localization:", status)
    else:
        print("group localization exists:", gloc["data"][0]["attributes"].get("locale"))

    try:
        asc.call("GET", f"/v1/subscriptions/{SUB_ID}/subscriptionAvailability", auth=auth)
    except Exception:
        body = {"data": {"type": "subscriptionAvailabilities",
                "attributes": {"availableInNewTerritories": True},
                "relationships": {
                    "subscription": {"data": {"type": "subscriptions", "id": SUB_ID}},
                    "availableTerritories": {"data": [{"type": "territories", "id": "CHN"}]}}}}
        status, _ = asc.call("POST", "/v1/subscriptionAvailabilities", body, auth)
        print("availability:", status)

    existing = asc.call("GET", f"/v1/subscriptions/{SUB_ID}/prices?limit=5", auth=auth)[1]
    if existing.get("data"):
        print("price already set")
    else:
        price_id = None
        url = f"/v1/subscriptions/{SUB_ID}/pricePoints?filter[territory]=CHN&limit=200"
        while url:
            status, page = asc.call("GET", url, auth=auth)
            for point in page.get("data", []):
                if str(point["attributes"].get("customerPrice")) == str(float(price)):
                    price_id = point["id"]
                    break
            if price_id:
                break
            nxt = page.get("links", {}).get("next")
            url = nxt.replace(asc.API, "") if nxt else None
        if not price_id:
            raise SystemExit(f"CHN 没有价格为 {price} 的订阅价格点")
        body = {
            "data": {
                "type": "subscriptionPrices",
                "attributes": {},
                "relationships": {
                    "subscription": {"data": {"type": "subscriptions", "id": SUB_ID}},
                    "subscriptionPricePoint": {"data": {"type": "subscriptionPricePoints", "id": price_id}},
                },
            }
        }
        status, resp = asc.call("POST", "/v1/subscriptionPrices", body, auth)
        print("price set:", status, "CNY", price, "point", price_id)

    sub = asc.call("GET", f"/v1/subscriptions/{SUB_ID}", auth=auth)[1]["data"]["attributes"]
    print("state:", sub.get("state"), "period:", sub.get("subscriptionPeriod"))


if __name__ == "__main__":
    main()
