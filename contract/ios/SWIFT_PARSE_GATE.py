# -*- coding: utf-8 -*-
"""用本地 Swift 工具链对 iOS 源码做真实语法解析（-parse）。

Windows 上有 Swift 6.4.3，可做 `swiftc -parse`（纯语法，不需要 UIKit/Xcode）。
这能在 CI 不可用时提供真实的下限验证：语法错误必然导致 Xcode 编译失败。

限制：只验证语法，不验证类型/链接（UIKit、蓝牙 SDK 等平台框架无法在 Windows 解析）。
"""
import io
import pathlib
import subprocess
import sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
SWIFTC = pathlib.Path(r'C:\Users\surface\AppData\Local\Programs\Swift'
                      r'\Toolchains\6.4.3+Asserts\usr\bin\swiftc.exe')
IOS = ROOT / 'hardware/ios/LingdongKangyang'

if not SWIFTC.exists():
    print('CONTRACT_IOS_GATE SKIP — 本机无 Swift 工具链')
    sys.exit(0)

files = sorted(IOS.rglob('*.swift'))
print(f'iOS Swift 文件: {len(files)} 个')
print(f'工具链: {SWIFTC.name} ({SWIFTC.parent.parent.parent.parent.name})')
print()

ok, failed = 0, []
for f in files:
    r = subprocess.run([str(SWIFTC), '-parse', str(f)],
                       capture_output=True, text=True,
                       encoding='utf-8', errors='replace', timeout=120)
    if r.returncode == 0:
        ok += 1
    else:
        err = (r.stderr or r.stdout or '').strip()
        # 只保留 error 行
        lines = [l for l in err.splitlines() if ': error:' in l]
        failed.append((f, lines[:3] if lines else [err[:200]]))

print('=' * 72)
print('CONTRACT_IOS_GATE — Swift 语法解析')
print('=' * 72)
print(f'  通过: {ok} / {len(files)}')

if failed:
    print(f'\n  失败 {len(failed)} 个:')
    for f, errs in failed[:15]:
        print(f'    {f.relative_to(IOS)}')
        for e in errs:
            print(f'      {e[:150]}')
    print('=' * 72)
    print(f'CONTRACT_IOS_GATE FAIL — {len(failed)} 个文件有语法错误')
    sys.exit(1)

print('=' * 72)
print(f'CONTRACT_IOS_GATE PASS — {len(files)} 个 Swift 文件语法全部正确')
print()
print('说明：本门禁只验证语法（swiftc -parse）。')
print('     类型检查与链接需 Xcode（macOS），仍须 iOS CI 或 Mac 本机验证。')
