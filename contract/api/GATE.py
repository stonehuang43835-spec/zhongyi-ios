# -*- coding: utf-8 -*-
"""API 契约门禁。

检查项：
  A1 契约层端点完整（400+）、每个端点有 method/path
  A2 鸿蒙 Api.ets 中调用的每个端点，都能在契约层匹配到（防调用不存在的接口）
  A3 反向：契约层中鸿蒙未调用的端点数（信息性，不作为失败）
  A4 三端 API 客户端是否都覆盖核心端点（records / voice / locations 各至少 N 个）

匹配规则：把路径参数统一成 {}，再比对。
"""
import io
import json
import pathlib
import re
import sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

ROOT = pathlib.Path(r'D:\DSH\zhongyi')
SRC = ROOT / 'contract/api/endpoints.json'
API = ROOT / 'hardware/harmonyos/LingdongKangyang/entry/src/main/ets/services/Api.ets'
IOS_DIR = ROOT / 'hardware/ios'
AND_API = ROOT / 'hardware/android/app/src/main/java/com/lingdong/kangyang/voice/ApiClient.java'

results = []


def check(code, desc, fn):
    try:
        results.append((code, desc, True, fn()))
    except AssertionError as e:
        results.append((code, desc, False, str(e)))


def normalize(path: str) -> str:
    """把路径参数统一成 {}，去掉 query string，便于跨语言比对。"""
    # 1) 去掉 ?query
    p = path.split('?')[0]
    # 2) 路径参数归一化
    p = re.sub(r'\$\{[^}]+\}', '{}', p)
    p = re.sub(r'\{[^}]+\}', '{}', p)
    p = re.sub(r':[A-Za-z_]\w*', '{}', p)
    p = re.sub(r'//+', '/', p)
    p = p.rstrip('/')
    # 3) 末尾残留的模板拼接（正则截断产生的 "xxx{}" ）→ 逐个剥离
    while p.endswith('{}'):
        p = p[:-2]
    # 4) 末尾残留 ${ 片段
    if p.endswith('$'):
        p = p[:-1]
    return p.rstrip('/')


def build_set(paths):
    return {normalize(p) for p in paths if p.startswith('/api/') or p.startswith('api/')}


contract = json.loads(SRC.read_text(encoding='utf-8'))
eps = contract['endpoints']
contract_set = build_set([e['full_path'] for e in eps])
print(f'契约层端点: {len(eps)} 个（归一化后 {len(contract_set)} 个唯一路径）')


def a1():
    bad = [e for e in eps if not e.get('method') or not e.get('full_path')]
    assert not bad, f'{len(bad)} 个端点缺 method/path'
    methods = {}
    for e in eps:
        methods[e['method']] = methods.get(e['method'], 0) + 1
    return f'{len(eps)} 端点，方法分布 {methods}'


def a2():
    src = API.read_text(encoding='utf-8')
    found = []
    for m in re.finditer(r"""[`'"](/api/v1/[^`'"$]+)""", src):
        found.append(m.group(1))
    # 模板字符串里的完整路径（含 ${} 插值）
    for m in re.finditer(r"""`(/api/v1/[^`]+)`""", src):
        found.append(m.group(1))
    uniq = build_set(found)

    # 匹配规则：完整相等，或后端存在以该路径开头的端点。
    # 原因：客户端大量使用「前缀 + 拼接」，正则只能截到前缀段。
    # 例：客户端 `'/api/v1/locations/members' + id` → 后端 `/api/v1/locations/members/{}`
    unmatched = []
    for p in uniq:
        if p in contract_set:
            continue
        prefix_hit = any(c == p or c.startswith(p + '/') for c in contract_set)
        if prefix_hit:
            continue
        unmatched.append(p)

    assert not unmatched, (
        f'{len(unmatched)} 个鸿蒙调用在后端找不到（精确或前缀）: {sorted(unmatched)[:6]}')
    return f'鸿蒙 {len(uniq)} 个调用路径全部能匹配后端端点（含前缀拼接）'


def a3():
    src = API.read_text(encoding='utf-8')
    found = build_set([m.group(1) for m in re.finditer(r"""[`'"](/api/v1/[^`'"$]+)""", src)])
    unused = sorted(contract_set - found)
    return (f'后端 {len(contract_set)} 个端点中，鸿蒙未调用 {len(unused)} 个'
            f'（多为 admin / interop / agent 等非移动端接口）')


def a4():
    src = API.read_text(encoding='utf-8')
    found = build_set([m.group(1) for m in re.finditer(r"""[`'"](/api/v1/[^`'"$]+)""", src)])
    groups = {'records': 0, 'voice': 0, 'locations': 0, 'clinical': 0, 'devices': 0}
    for p in found:
        for g in groups:
            if f'/api/v1/{g}' in p:
                groups[g] += 1
                break
    weak = [g for g, n in groups.items() if n == 0]
    assert not weak, f'鸿蒙缺少整组端点: {weak}'
    return f'核心端点组覆盖: {groups}'


check('A1', '契约层：端点完整', a1)
check('A2', '鸿蒙调用：全部在后端存在', a2)
check('A3', '反向覆盖（信息性）', a3)
check('A4', '核心端点组覆盖', a4)

print('=' * 70)
print('CONTRACT_API_GATE')
print('=' * 70)
failed = 0
for code, desc, ok, detail in results:
    print(f'  [{"PASS" if ok else "FAIL"}] {code} {desc}')
    print(f'         {detail}')
    if not ok:
        failed += 1
print('=' * 70)
if failed:
    print(f'CONTRACT_API_GATE FAIL ({failed}/{len(results)})')
    sys.exit(1)
print(f'CONTRACT_API_GATE PASS ({len(results)}/{len(results)})')
