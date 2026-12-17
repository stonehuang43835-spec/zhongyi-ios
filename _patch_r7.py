# -*- coding: utf-8 -*-
"""补 Info.plist 用途说明（Apple 上传校验 90683）+ build 37→38。"""
import io
import sys

sys.stdout = open(sys.stdout.fileno(), "w", encoding="utf-8", errors="replace", closefd=False)

P = r"D:\DSH\_ios_manual\hardware\ios\LingdongKangyang\project.yml"
s = io.open(P, encoding="utf-8").read()

if "NSHealthShareUsageDescription" not in s:
    anchor = "        NSBluetoothPeripheralUsageDescription: 灵动康养云需要使用蓝牙连接您的智能穿戴设备\n"
    new = (anchor +
           "        NSHealthShareUsageDescription: 灵动康养云需要读取您的健康数据（步数、心率、睡眠、血压等），用于展示健康状态与康养建议\n"
           "        NSHealthUpdateUsageDescription: 灵动康养云需要将康养记录写入「健康」App，便于您统一查看\n"
           "        NSCameraUsageDescription: 灵动康养云需要使用相机拍摄面部与舌象照片，用于健康评估\n"
           "        NSMicrophoneUsageDescription: 灵动康养云需要使用麦克风进行语音问询与语音记录\n"
           "        NSLocationWhenInUseUsageDescription: 灵动康养云需要在您授权后获取位置，用于家人定位与外出记录\n"
           "        NSSpeechRecognitionUsageDescription: 灵动康养云需要使用语音识别，将您的语音转换为文字\n"
           "        NSMotionUsageDescription: 灵动康养云需要读取运动步数，用于健康数据展示\n"
           "        NSPhotoLibraryUsageDescription: 灵动康养云需要访问相册，用于上传体检报告与健康档案\n")
    if anchor not in s:
        print("未找到 NSBluetoothPeripheralUsageDescription 锚点")
        sys.exit(1)
    s = s.replace(anchor, new, 1)
    print("已补 HealthKit 用途说明 + 相机/麦克风/定位/语音/运动/相册 用途说明")

s = s.replace('        CFBundleVersion: "37"', '        CFBundleVersion: "38"')
s = s.replace('        CURRENT_PROJECT_VERSION: "37"', '        CURRENT_PROJECT_VERSION: "38"')
io.open(P, "w", encoding="utf-8", newline="\n").write(s)
print("build 37 → 38")
