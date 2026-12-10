#!/usr/bin/env python3
"""Android 用户可见中文 i18n 覆盖率扫描（只读，不改源码）。

用途：
  1. 找出 Java/Kotlin 里"用户可见调用"中的硬编码中文字面量；
  2. 找出 layout XML 里 android:text/android:hint 等属性的硬编码中文；
  3. 对照 assets/ui_consent_i18n.json（UiTranslator 运行时字典）统计每种语言的覆盖；
  4. 输出缺失清单（按文件分组），作为 i18n backlog / 回归门禁基线。

用法（工作区根目录）：
  python scripts/i18n_coverage.py
  python scripts/i18n_coverage.py --json _scratch/text_audit/i18n/coverage.json

退出码：始终 0（只报告，不阻断）；CI 需要阻断时可加 --fail-missing。
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from collections import OrderedDict, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT / "hardware" / "android" / "app" / "src" / "main"
JAVA_DIR = ANDROID / "java"
RES_DIR = ANDROID / "res"
ASSET = ANDROID / "assets" / "ui_consent_i18n.json"
LANGUAGES = ["en", "th", "vi", "id", "ms", "fil", "km", "lo", "my"]

CJK = r"\u4e00-\u9fff\u3400-\u4dbf"
CJK_RE = re.compile(f"[{CJK}]")
STR_LIT_RE = re.compile(r'"((?:[^"\\]|\\.)*)"')

# 认为是"用户可见文本"的调用/上下文关键词（出现任意一个即视为 UI 文案）
UI_MARKERS = (
    "NativeUi.",
    "setText(",
    "setHint(",
    "setTitle(",
    "setMessage(",
    "setNegativeButton(",
    "setPositiveButton(",
    "setItems(",
    "Toast.makeText(",
    "NativeUi.toast(",
    "addDailyCareRow(",
    "alert(",
    "contentDescription",
)

# 明显不是 UI 文案的上下文（日志/提示词/注释行），扫描时排除
NON_UI_HINTS = (
    "Log.",
    "logger.",
    "System.out",
    "//",
    "/*",
    "* ",
    "prompt",
    "Prompt",
    "SKIP",
    "assert",
)

LAYOUT_ATTRS = re.compile(r'android:(text|hint|title|contentDescription|summary)\s*=\s*"([^"]*)"')
XML_COMMENT = re.compile(r"<!--.*?-->", re.S)


def load_dict() -> dict:
    if not ASSET.exists():
        return {}
    return json.loads(ASSET.read_text(encoding="utf-8"))


def covered_langs(text: str, dictionary: dict) -> list[str]:
    return [lang for lang in LANGUAGES if isinstance(dictionary.get(lang), dict) and text in dictionary[lang]]


def scan_java(dictionary: dict) -> dict:
    """返回 {"strings": {text: {files:set, lines:set, direct_settext:bool}}, "files": n}"""
    found: dict[str, dict] = OrderedDict()
    files_scanned = 0
    if not JAVA_DIR.exists():
        return {"strings": found, "files": 0}
    for path in sorted(JAVA_DIR.rglob("*.java")) + sorted(JAVA_DIR.rglob("*.kt")):
        try:
            source = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            source = path.read_text(encoding="utf-8", errors="ignore")
        files_scanned += 1
        rel = path.relative_to(ROOT).as_posix()
        lines = source.splitlines()
        for idx, line in enumerate(lines, start=1):
            if not CJK_RE.search(line):
                continue
            stripped = line.strip()
            if stripped.startswith("//") or stripped.startswith("*") or stripped.startswith("/*"):
                continue
            # 调用可能跨行：把当前行与下一行拼起来做上下文判断
            context = line + (" " + lines[idx] if idx < len(lines) else "")
            if not any(marker in context for marker in UI_MARKERS):
                continue
            if any(hint in stripped for hint in NON_UI_HINTS):
                continue
            for match in STR_LIT_RE.finditer(context):
                literal = match.group(1)
                if not CJK_RE.search(literal):
                    continue
                entry = found.setdefault(literal, {"files": set(), "lines": [], "direct_settext": False})
                entry["files"].add(rel)
                entry["lines"].append(f"{rel}:{idx}")
                if "setText(" in line and "NativeUi" not in line:
                    entry["direct_settext"] = True
    return {"strings": found, "files": files_scanned}


def scan_layouts() -> list[dict]:
    hits: list[dict] = []
    if not RES_DIR.exists():
        return hits
    for path in sorted(RES_DIR.rglob("*.xml")):
        try:
            source = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        source = XML_COMMENT.sub("", source)
        rel = path.relative_to(ROOT).as_posix()
        for match in LAYOUT_ATTRS.finditer(source):
            attr, value = match.group(1), match.group(2)
            if CJK_RE.search(value):
                hits.append({"file": rel, "attr": attr, "text": value})
    return hits


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", default="_scratch/text_audit/i18n/coverage.json")
    parser.add_argument("--md", default="_scratch/text_audit/i18n/coverage.md")
    parser.add_argument("--fail-missing", action="store_true")
    args = parser.parse_args()

    dictionary = load_dict()
    java = scan_java(dictionary)
    layouts = scan_layouts()

    missing: list[dict] = []
    fully_covered = 0
    for text, meta in java["strings"].items():
        langs = covered_langs(text, dictionary)
        if len(langs) == len(LANGUAGES):
            fully_covered += 1
        else:
            missing.append({
                "text": text,
                "files": sorted(meta["files"]),
                "lines": meta["lines"][:6],
                "direct_settext": meta["direct_settext"],
                "covered_langs": langs,
                "missing_langs": [l for l in LANGUAGES if l not in langs],
                "occurrences": len(meta["lines"]),
            })
    missing.sort(key=lambda item: (-item["occurrences"], item["text"]))

    by_file: dict[str, int] = defaultdict(int)
    for item in missing:
        for f in item["files"]:
            by_file[f] += 1

    summary = {
        "java_files_scanned": java["files"],
        "distinct_ui_cjk_strings": len(java["strings"]),
        "fully_covered_strings": fully_covered,
        "missing_strings": len(missing),
        "direct_settext_strings": sum(1 for item in missing if item["direct_settext"]),
        "layout_hardcoded_attrs": len(layouts),
        "languages": LANGUAGES,
        "dictionary_entries": {lang:len(dictionary.get(lang, {})) for lang in LANGUAGES},
        "missing_by_file_top": sorted(by_file.items(), key=lambda kv: -kv[1])[:25],
        "missing": missing,
        "layout_hits": layouts,
    }

    out_json = ROOT / args.json
    out_md = ROOT / args.md
    out_json.parent.mkdir(parents=True, exist_ok=True)
    out_json.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")

    lines = [
        "# Android 用户可见中文 i18n 覆盖率（自动扫描）",
        "",
        f"- Java/Kotlin 文件：{summary['java_files_scanned']}",
        f"- 用户可见中文文案（去重）：**{summary['distinct_ui_cjk_strings']}**",
        f"- 9 门外语全部覆盖：**{fully_covered}**",
        f"- 缺翻译：**{len(missing)}**（其中 setText 直出未走 NativeUi 的 {summary['direct_settext_strings']}）",
        f"- 布局 XML 硬编码中文属性：**{len(layouts)}**",
        "",
        "## 缺失 Top 30",
        "",
        "| 次数 | 文案 | 覆盖语言 | 首个位置 |",
        "|---|---|---|---|",
    ]
    for item in missing[:30]:
        covered = ",".join(item["covered_langs"]) or "-"
        lines.append(f"| {item['occurrences']} | {item['text'][:40]} | {covered} | {item['lines'][0] if item['lines'] else '-'} |")
    lines += ["", "## 按文件统计（缺失数 Top 25）", ""]
    for file, count in summary["missing_by_file_top"]:
        lines.append(f"- {file}: {count}")
    out_md.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"UI CJK strings: {summary['distinct_ui_cjk_strings']}, fully covered: {fully_covered}, "
          f"missing: {len(missing)}, layout hardcoded: {len(layouts)}")
    print(f"report: {args.md} / {args.json}")
    if args.fail_missing and missing:
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
