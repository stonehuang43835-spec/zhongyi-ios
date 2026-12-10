#pragma once
// 复制为 config.h 并修改；生产不要提交明文密码/token
#define WIFI_SSID "YOUR_WIFI"
#define WIFI_PASSWORD "YOUR_PASSWORD"
#define API_BASE "http://192.168.1.100:7640"
#define DEVICE_TOKEN "PASTE_ACCESS_TOKEN"   // 家庭成员账号登录后获取；后续可换设备 token
#define MEMBER_ID ""                        // 可选：绑定老人成员 ID
#define DFPLAYER_RX 16                      // DFPlayer Mini TX -> ESP32 RX
#define DFPLAYER_TX 17                      // DFPlayer Mini RX -> ESP32 TX
