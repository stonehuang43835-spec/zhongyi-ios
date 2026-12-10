#!/usr/bin/env python3
"""语音机器人模拟客户端（仅标准库，供硬件团队对照协议）。

用法：
  set ZHONGYI_BASE=http://localhost:7640
  set ZHONGYI_EMAIL=records_demo@example.com
  set ZHONGYI_PASSWORD=Demo123456
  python scripts/voice_robot_sim.py --text-stream "我最近失眠怎么办"
  python scripts/voice_robot_sim.py --turn "我最近失眠怎么办" --out reply.mp3
  python scripts/voice_robot_sim.py --brief
  python scripts/voice_robot_sim.py --health

说明：真实设备把 --text-stream 的每句文本交给本地 TTS 播放；本脚本只打印首句延迟，
不依赖音频库。--turn 会调用服务端 TTS 并保存 mp3，作为无本地 TTS 的兜底示例。
"""
from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

BASE = os.getenv("ZHONGYI_BASE", "http://localhost:7640").rstrip("/")
EMAIL = os.getenv("ZHONGYI_EMAIL", "records_demo@example.com")
PASSWORD = os.getenv("ZHONGYI_PASSWORD", "Demo123456")
TOKEN = os.getenv("ZHONGYI_TOKEN", "").strip()


def request_json(method: str, path: str, body=None, token: str | None = None):
    data = None
    headers = {"Accept": "application/json"}
    if body is not None:
        data = json.dumps(body, ensure_ascii=False).encode("utf-8")
        headers["Content-Type"] = "application/json; charset=utf-8"
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.status, json.loads(resp.read().decode("utf-8"))


def request_audio(path: str, body, token: str):
    data = json.dumps(body, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        BASE + path,
        data=data,
        headers={
            "Content-Type": "application/json; charset=utf-8",
            "Authorization": "Bearer " + token,
            "Accept": "audio/mpeg",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        return resp.status, resp.read()


def stream_sse(path: str, body, token: str):
    """逐个返回 SSE 事件；yield (elapsed_ms, dict)。"""
    data = json.dumps(body, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        BASE + path,
        data=data,
        headers={
            "Content-Type": "application/json; charset=utf-8",
            "Authorization": "Bearer " + token,
            "Accept": "text/event-stream",
        },
        method="POST",
    )
    started = time.perf_counter()
    with urllib.request.urlopen(req, timeout=180) as resp:
        for raw in resp:
            line = raw.decode("utf-8", errors="replace").strip()
            if not line.startswith("data:"):
                continue
            payload = line[5:].strip()
            if payload == "[DONE]":
                return
            try:
                event = json.loads(payload)
            except json.JSONDecodeError:
                continue
            yield round((time.perf_counter() - started) * 1000), event


def login() -> str:
    if TOKEN:
        return TOKEN
    _, data = request_json("POST", "/api/v1/users/login", {"email": EMAIL, "password": PASSWORD})
    token = (data.get("Data") or data).get("access_token")
    if not token:
        raise RuntimeError("登录失败：没有 access_token")
    return token


def cmd_health(token: str) -> int:
    _, data = request_json("GET", "/api/v1/voice/health", token=token)
    print(json.dumps(data.get("Data") or data, ensure_ascii=False, indent=2))
    return 0


def cmd_text_stream(token: str, text: str) -> int:
    print(f"[TEXT_STREAM] {text}")
    sentences = 0
    for elapsed, event in stream_sse(
        "/api/v1/voice/turn/text-stream", {"text": text, "include_audio": False}, token
    ):
        kind = event.get("type")
        if kind == "sentence":
            sentences += 1
            if sentences == 1:
                print(f"[FIRST_SENTENCE_MS] {elapsed}")
            # 真实设备：把 event['text'] 交给本地 TTS，播放完再取下句（可打断）
            print(f"[SPEAK {elapsed}ms] {event.get('text')}")
        elif kind == "done":
            safety = event.get("clinical_safety") or {}
            print(f"[DONE {elapsed}ms] query_type={event.get('query_type')} sentences={sentences}")
            if isinstance(safety, dict) and safety.get("level") in ("emergency", "crisis"):
                print("[SOS] 急症/危机：设备应立即播报 120/12356 并通知家属")
    return 0


def cmd_turn(token: str, text: str, out_path: str) -> int:
    print(f"[TURN] {text}")
    started = time.perf_counter()
    _, data = request_json(
        "POST", "/api/v1/voice/turn", {"text": text, "include_audio": True}, token=token
    )
    payload = data.get("Data") or data
    elapsed = round((time.perf_counter() - started) * 1000)
    reply = payload.get("reply") or ""
    print(f"[REPLY {elapsed}ms] {reply}")
    audio_b64 = payload.get("audio_base64")
    if audio_b64:
        raw = base64.b64decode(audio_b64)
        with open(out_path, "wb") as fh:
            fh.write(raw)
        print(f"[AUDIO] saved {len(raw)} bytes -> {out_path}")
    else:
        print("[AUDIO] no audio (TTS 未配置或失败)", payload.get("audio_error"))
    return 0


def cmd_brief(token: str, include_audio: bool, out_path: str) -> int:
    _, data = request_json(
        "GET",
        "/api/v1/voice/daily-brief?include_audio=" + ("true" if include_audio else "false"),
        token=token,
    )
    payload = data.get("Data") or data
    print("[BRIEF] " + str(payload.get("text") or ""))
    if include_audio and payload.get("audio_base64"):
        with open(out_path, "wb") as fh:
            fh.write(base64.b64decode(payload["audio_base64"]))
        print(f"[AUDIO] saved -> {out_path}")
    return 0


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="zhongyi voice robot simulator")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--health", action="store_true", help="能力探测")
    group.add_argument("--text-stream", metavar="TEXT", help="流式文本对话（推荐）")
    group.add_argument("--turn", metavar="TEXT", help="非流式对话 + 服务端 TTS")
    group.add_argument("--brief", action="store_true", help="每日问候/待办提醒")
    parser.add_argument("--out", default="reply.mp3", help="--turn/--brief 音频保存路径")
    parser.add_argument("--brief-audio", action="store_true", help="每日问候同时生成音频")
    args = parser.parse_args(argv)

    try:
        token = login()
        if args.health:
            return cmd_health(token)
        if args.text_stream:
            return cmd_text_stream(token, args.text_stream)
        if args.turn:
            return cmd_turn(token, args.turn, args.out)
        if args.brief:
            return cmd_brief(token, args.brief_audio, args.out)
    except urllib.error.HTTPError as exc:
        print(f"HTTP {exc.code}: {exc.read()[:500].decode('utf-8', errors='replace')}", file=sys.stderr)
        return 1
    except Exception as exc:  # noqa: BLE001
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
