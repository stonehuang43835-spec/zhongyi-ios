# -*- coding: utf-8 -*-
"""补 Info.plist 用途说明（ASC 处理校验 build 38 FAILED: NSAppleMusic / NSLocationAlwaysAndWhenInUse）+ build 39。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\hardware\ios\LingdongKangyang\project.yml"
s = io.open(P, encoding="utf-8").read()

existing = ["NSAppleMusicUsageDescription", "NSLocationAlwaysAndWhenInUseUsageDescription"]
if not all(k in s for k in existing):
    anchor = "        NSPhotoLibraryUsageDescription: 灵动康养云需要访问相册，用于上传体检报告与健康档案\n"
    add = ""
    if "NSAppleMusicUsageDescription" not in s:
        add += "        NSAppleMusicUsageDescription: 灵动康养云需要使用媒体播放接口播放语音与提示音\n"
    if "NSLocationAlwaysAndWhenInUseUsageDescription" not in s:
        add += "        NSLocationAlwaysAndWhenInUseUsageDescription: 灵动康养云需要在您授权后持续获取位置，用于家人定位与外出记录\n"
    add += "        NSLocationAlwaysUsageDescription: 灵动康养云需要在您授权后持续获取位置，用于家人定位与外出记录\n"
    add += "        NSPhotoLibraryAddUsageDescription: 灵动康养云需要保存分享卡片与健康截图到相册\n"
    add += "        NSContactsUsageDescription: 灵动康养云需要访问联系人以邀请家人加入家庭\n"
    add += "        NSCalendarsUsageDescription: 灵动康养云需要访问日历以添加复检与用药提醒\n"
    add += "        NSRemindersUsageDescription: 灵动康养云需要访问提醒事项以添加复检与用药提醒\n"
    add += "        NSFaceIDUsageDescription: 灵动康养云需要使用面容 ID 保护您的个人健康档案\n"
    add += "        NSLocalNetworkUsageDescription: 灵动康养云需要访问本地网络以连接智能穿戴设备\n"
    add += "        NSHomeKitUsageDescription: 灵动康养云需要通过家庭共享访问智能穿戴设备数据\n"
    add += "        NSHealthClinicalHealthRecordsShareUsageDescription: 灵动康养云需要读取临床健康记录用于健康档案整理\n"
    add += "        NSSiriUsageDescription: 灵动康养云需要使用 Siri 进行语音康养问询\n"
    add += "        NSUserTrackingUsageDescription: 灵动康养云不会将数据用于跨应用追踪\n"
    if anchor not in s:
        print("未找到 NSPhotoLibraryUsageDescription 锚点")
        sys.exit(1)
    s = s.replace(anchor, anchor + add, 1)
    print("已补 12 条用途说明（含 NSAppleMusic / NSLocationAlwaysAndWhenInUse）")

s = s.replace('CFBundleVersion: "38"', 'CFBundleVersion: "39"')
s = s.replace('CURRENT_PROJECT_VERSION: "38"', 'CURRENT_PROJECT_VERSION: "39"')
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("build 38 → 39")
