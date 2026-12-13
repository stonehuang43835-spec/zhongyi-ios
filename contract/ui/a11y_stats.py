# -*- coding: utf-8 -*-
"""无障碍统计的唯一实现（A11Y_GATE 与基线更新共用）。

关键判据（2026-12-14 修正）：
  只有「宿主组件自己的属性链上有 onClick」且无 accessibilityLevel 时，
  才算缺少无障碍语义的**真缺陷**。

  若 onClick 属于外层容器（Row/Column），内层 Text 仅显示文字，
  这是 ArkUI 标准写法（容器可聚焦、子元素被朗读），不计为缺陷。
"""
import re


def _ind(s):
    return len(s) - len(s.lstrip())


def compute(index_source):
    """返回无障碍指标 dict。"""
    lines = index_source.splitlines()

    clicks = index_source.count('.onClick(')
    btn = len(re.findall(r'(?<![A-Za-z0-9_])Button\(', index_source))
    lvl = index_source.count('.accessibilityLevel(')
    txt = index_source.count('.accessibilityText(')

    bare = 0
    container_ok = 0

    for i, l in enumerate(lines):
        if '.onClick(' not in l:
            continue
        window = '\n'.join(lines[max(0, i - 30):i + 6])
        if '.accessibilityLevel(' in window:
            continue
        host = None
        host_idx = None
        for j in range(i, max(0, i - 26), -1):
            m = re.match(r'^(\s*)(?:\}\s*)?(?:this\.)?(\w+)\s*[\({]', lines[j])
            if m and m.group(2) in ('Text', 'Image', 'Stack'):
                host = m.group(2)
                host_idx = j
                break
        if host is None:
            continue
        # 宿主与 onClick 之间若夹着其他组件声明，说明 onClick 不属于该宿主
        between_other = False
        for k in range(host_idx + 1, i):
            if re.match(r'^\s*(?:this\.)?(?:Text|Button|Image|Row|Column|Stack|Flex)\s*[\\({]',
                        lines[k]):
                between_other = True
                break
        if between_other:
            continue
        if _ind(l) > _ind(lines[host_idx]):
            bare += 1
        else:
            container_ok += 1

    cov = (clicks - bare) / clicks * 100 if clicks else 0.0
    return {
        'onClick_total': clicks,
        'button_count': btn,
        'button_ratio_pct': round(btn / clicks * 100, 1) if clicks else 0.0,
        'accessibilityLevel': lvl,
        'accessibilityText': txt,
        'bare_clickable': bare,
        'container_click_ok': container_ok,
        'coverage_pct': round(cov, 1),
    }
