# -*- coding: utf-8 -*-
"""页面路由契约生成器：contract/pages/pages.json → 三端路由常量。

用法：
  python contract/pages/generate.py           # 生成
  python contract/pages/generate.py --check   # 只校验
"""
import io
import json
import pathlib
import re
import sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
SRC = ROOT / 'contract/pages/pages.json'
CHECK = '--check' in sys.argv

HAR_ROUTES = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/ets/services/PageRoutes.ets'
AND_ROUTES = ROOT / 'hardware/android/app/src/main/java/com/lingdong/kangyang/voice/PageRoutes.java'
IOS_ROUTES = ROOT / 'hardware/ios/LingdongKangyang/LingdongKangyang/PageRoutes.swift'

contract = json.loads(SRC.read_text(encoding='utf-8'))
pages = contract['pages']
excluded = contract.get('excluded', {})

# 只取有路由的页面
routed = {k: v for k, v in pages.items() if v.get('harmonyRoute')}
print(f'契约: {len(pages)} 个映射，{len(routed)} 个有路由')

writes = []


def write(path: pathlib.Path, content: str, label: str):
    old = path.read_text(encoding='utf-8') if path.exists() else None
    if old == content:
        return False
    writes.append(label)
    if not CHECK:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding='utf-8')
    return True


def camel(act: str) -> str:
    """BurnoutActivity → BURNOUT；MedicationRecordActivity → MEDICATION_RECORD"""
    base = act.replace('Activity', '').replace('Fragment', '')
    base = re.sub(r'(?<!^)(?=[A-Z])', '_', base).upper()
    return base


# ---------- Harmony ----------
lines = [
    '/**',
    ' * 页面路由常量（由 contract/pages/generate.py 从 pages.json 生成，请勿手改）。',
    ' *',
    ' * 用法：this.page = PageRoutes.MEDICATION_RECORD;',
    ' */',
    'export class PageRoutes {',
]
for act, info in sorted(routed.items()):
    name = camel(act)
    lines.append(f"  /** {act} → {info['harmonyView']} */")
    lines.append(f"  static readonly {name}: string = '{info['harmonyRoute']}';")
lines.append('')
lines.append('  /** Android 页面名 → 鸿蒙路由 */')
lines.append('  static readonly ANDROID_TO_ROUTE: Record<string, string> = {')
for act, info in sorted(routed.items()):
    lines.append(f"    '{act}': '{info['harmonyRoute']}',")
lines.append('  };')
lines.append('}')
write(HAR_ROUTES, '\n'.join(lines) + '\n', 'harmony/PageRoutes.ets')

# ---------- Android ----------
alines = [
    'package com.lingdong.kangyang.voice;',
    '',
    '/**',
    ' * 页面路由常量（由 contract/pages/generate.py 从 pages.json 生成，请勿手改）。',
    ' *',
    ' * 与鸿蒙 PageRoutes.ets 同一事实来源；Android 侧仅作对照与埋点用。',
    ' */',
    'public final class PageRoutes {',
    '    private PageRoutes() {}',
    '',
]
for act, info in sorted(routed.items()):
    name = camel(act)
    alines.append(f"    /** {act} → {info['harmonyView']} */")
    alines.append(f"    public static final String {name} = \"{info['harmonyRoute']}\";")
alines.append('}')
write(AND_ROUTES, '\n'.join(alines) + '\n', 'android/PageRoutes.java')

# ---------- iOS ----------
ilines = [
    '//',
    '//  PageRoutes.swift',
    '//  由 contract/pages/generate.py 从 pages.json 生成，请勿手改。',
    '//',
    '',
    'import Foundation',
    '',
    'enum PageRoutes {',
]
for act, info in sorted(routed.items()):
    name = camel(act)
    ilines.append(f"    /// {act} → {info['harmonyView']}")
    ilines.append(f"    static let {name.lower()} = \"{info['harmonyRoute']}\"")
ilines.append('')
ilines.append('    /// Android 页面名 → 鸿蒙路由')
ilines.append('    static let androidToRoute: [String: String] = [')
for act, info in sorted(routed.items()):
    ilines.append(f"        \"{act}\": \"{info['harmonyRoute']}\",")
ilines.append('    ]')
ilines.append('}')
write(IOS_ROUTES, '\n'.join(ilines) + '\n', 'ios/PageRoutes.swift')

print()
if CHECK:
    if writes:
        print(f'CONTRACT_PAGES_GATE FAIL — {len(writes)} 个文件待同步:')
        for w in writes:
            print(f'  {w}')
        sys.exit(1)
    print(f'CONTRACT_PAGES_GATE PASS — 三端路由常量与契约层一致（{len(routed)} 个路由）')
else:
    if writes:
        print(f'已生成 {len(writes)} 个文件:')
        for w in writes:
            print(f'  {w}')
    else:
        print('已一致，无需写入')
