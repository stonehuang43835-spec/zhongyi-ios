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
        # onClick 之后是否跟着无障碍属性：窗口必须覆盖整个属性链。
        # 原实现只看 +6 行，而 onClick 回调常跨 5~10 行（回调体里有多条语句），
        # 导致 `.accessibilityLevel('yes')` 写在回调之后的行里被漏判成「真缺陷」。
        # 改为：从 onClick 起跳过回调体，直到行尾不再是缩进更深的代码，
        # 再看接下来几行有没有无障碍属性。
        click_ind = _ind(l)
        k = i + 1
        has_a11y = False
        # 跳过回调体（缩进 ≥ onClick 行）直到属性链继续或缩进更浅
        while k < len(lines):
            nxt = lines[k]
            if not nxt.strip():
                k += 1
                continue
            if '.accessibilityLevel(' in nxt:
                has_a11y = True
                break
            # 属性链继续（以 . 开头）就继续看；否则说明回调体结束
            if nxt.lstrip().startswith('.'):
                k += 1
                continue
            if _ind(nxt) >= click_ind:
                k += 1
                continue
            break
        if has_a11y:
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
