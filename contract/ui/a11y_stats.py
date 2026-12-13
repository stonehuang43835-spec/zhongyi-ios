# -*- coding: utf-8 -*-
"""无障碍统计的唯一实现（A11Y_GATE 与基线更新共用，避免口径漂移）。"""
import re


def compute(index_source):
    """统计鸿蒙 Index.ets 的无障碍指标。

    返回 dict：
      onClick_total       onclick 总数
      button_count        Button 组件数（自带无障碍语义）
      button_ratio_pct    Button 占 onclick 比例
      accessibilityLevel  accessibilityLevel 声明数
      accessibilityText   accessibilityText 声明数
      bare_clickable      宿主为 Text/Image/Stack 且无 accessibilityLevel 的 onclick
      coverage_pct        有语义覆盖率
    """
    lines = index_source.splitlines()
    clicks = index_source.count('.onClick(')
    btn = len(re.findall(r'(?<![A-Za-z0-9_])Button\(', index_source))
    lvl = index_source.count('.accessibilityLevel(')
    txt = index_source.count('.accessibilityText(')

    bare = 0
    for i, l in enumerate(lines):
        if '.onClick(' not in l:
            continue
        window = '\n'.join(lines[max(0, i - 30):i + 6])
        if '.accessibilityLevel(' in window:
            continue
        for j in range(i, max(0, i - 26), -1):
            m = re.match(r'^\s*(?:\}\s*)?(?:this\.)?(\w+)\s*[\({]', lines[j])
            if m:
                if m.group(1) in ('Text', 'Image', 'Stack'):
                    bare += 1
                break

    cov = (clicks - bare) / clicks * 100 if clicks else 0.0
    return {
        'onClick_total': clicks,
        'button_count': btn,
        'button_ratio_pct': round(btn / clicks * 100, 1) if clicks else 0.0,
        'accessibilityLevel': lvl,
        'accessibilityText': txt,
        'bare_clickable': bare,
        'coverage_pct': round(cov, 1),
    }
