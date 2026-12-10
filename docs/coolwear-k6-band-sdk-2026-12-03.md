# CoolWear K6 鎵嬬幆 SDK 鎺ュ叆璁板綍锛?026-12-03锛?
鏉ユ簮锛歚D:\DSH\zhongyi\鐜夋垚SDK\Android&iOS_SDK20260910.zip`
- 澶栧眰锛歚Android&iOS_SDK20260910`
- Android锛歚Android_SDK_DEMO_1.4.3.zip` 鈫?`coolwear_bluesdk-release.aar`
- iOS锛歚IOS sdk_en.zip` 鈫?`sdk/SDk/BluetoothLibrary.framework`
- 鏂囨。锛歚CoolWear_iOS_SDK_Guide_EN.docx`銆丄ndroid `SDK Guide.md`

## 1. Android 宸叉帴鍏?
| 椤?| 鍐呭 |
|---|---|
| SDK AAR | `hardware/android/app/libs/coolwear_bluesdk-release.aar` |
| AAR SHA256 | `242D4F677860C304DDD5461ABFAB5E3E16442942464E9FBD3F7CAAE70866D998` |
| 鍒濆鍖?| `LingdongApp.onCreate`锛歚BluetoothHelper.init()` + `initProxy(this)`锛屽紓甯镐笉闃诲 App |
| SDK 椤甸潰 | `K6BandActivity`锛氭壂鎻忋€佽繛鎺ャ€佹柇寮€銆佸疄鏃剁數閲?蹇冪巼/琛€姘?琛€鍘?HRV/鍘嬪姏/浣撴俯/鐫＄湢/姝ユ暟 |
| 鍏ュ彛 | 銆屾垜鐨勩€嶁啋 鐜夋垚鎴掓寚涓嬫柟鏂板 **CoolWear K6 鎵嬬幆** |
| Profile | `WearableProfiles` 鍐呯疆 `coolwear_k6`锛坧rotocol=coolwear锛?|
| 鐗堟湰 | Android **1.5.413 / 447**锛堟湰鍦版瀯寤猴紝鏈彂甯冿級 |
| 鏋勫缓 | `assembleDebug + lintDebug` BUILD SUCCESSFUL |

### 浣跨敤

1. 鎴戠殑 鈫?CoolWear K6 鎵嬬幆锛?2. 鍏佽钃濈墮鎵弿/杩炴帴鏉冮檺锛?3. 鎵嬬幆浜睆/杩涘叆閰嶅鐘舵€侊紝鐐光€滄壂鎻忛檮杩戞墜鐜€濓紱
4. 鐐硅澶囪繛鎺ワ紱杩炴帴鎴愬姛鍚庨〉闈㈡樉绀哄疄鏃舵暟鎹紱
5. 褰撳墠鏄?**SDK 楠岃瘉椤?*锛屼笉鍐欏叆鍋ュ悍妗ｆ/浜戠锛涚‘璁よ澶囧瀷鍙蜂笌瀛楁鍚庡啀鍋氱粦瀹?涓婃姤銆?
### 瀹夊叏/宸ョ▼绾︽潫

- AAR 鍝堝笇鍦?`app/build.gradle` 鐨?`verifyK6Sdk` 涓攣瀹氾紱鏇挎崲 SDK 蹇呴』鍚屾鏇存柊鍝堝笇涓庢湰璁板綍銆?- 涓庣幇鏈?Veepoo IZ18/C16銆佺帀鎴?YC 鎴掓寚 SDK 骞跺瓨锛涘垵濮嬪寲澶辫触涓嶅奖鍝嶇幇鏈夎澶囥€?- AAR manifest 鑷甫 `JobSchedulerService`锛坄:yuedong` 杩涚▼锛夊拰 exact alarm 鏉冮檺锛岀敱 Manifest 鍚堝苟杩涘叆銆?- 褰撳墠鏈帴鍚庣锛氫笉鎶婃湭楠岃瘉鐨?K6 鎸囨爣鍐欏叆 `daily_reports`/`health_events`/`LocalDataDb`锛岄伩鍏嶆薄鏌撳仴搴锋。妗堛€?
## 2. iOS 宸叉殏瀛?
- Framework锛歚hardware/ios/LingdongKangyang/Vendor/CoolWear/BluetoothLibrary.framework`锛堜簩杩涘埗 + Headers + Modules锛?- 鎸囧崡锛歚hardware/ios/LingdongKangyang/Vendor/CoolWear/CoolWear_iOS_SDK_Guide_EN.docx`
- 鏈慨鏀?Xcode 宸ョ▼銆佹湭鍦?Mac 涓婄紪璇戯紱闇€瑕佸湪 Xcode 涓細
  1. Add Files 鍒?target锛?  2. General 鈫?Frameworks, Libraries, and Embedded Content 閫夋嫨 Embed & Sign锛?  3. Info.plist 澧炲姞钃濈墮鐢ㄩ€旇鏄庯紱
  4. 鎸?`BluetoothLibrary.h` / `CEProductK6.h` 鎺ユ壂鎻?杩炴帴/鍥炶皟銆?- 褰撳墠 iOS App 鐨勮闊?璁惧浠嶆槸楠ㄦ灦锛孠6 iOS 杩愯鏃舵湭楠岃瘉銆?
## 3. 寰呭姙锛堟寜浼樺厛绾э級

1. 鐢ㄧ湡瀹?CoolWear K6 鎵嬬幆楠岃瘉鎵弿銆佽繛鎺ャ€佸績鐜?琛€姘?HRV/鍘嬪姏/浣撴俯/鐫＄湢/姝ユ暟瀛楁鍜屽崟浣嶏紱
2. 纭璁惧鍨嬪彿/鑳藉姏浣嶅悗锛屾妸鎸囨爣鏄犲皠鍒扮幇鏈夊悗绔?metric_type锛岃ˉ 5 鍒嗛挓鍚屾/10 鍒嗛挓钀藉簱锛?3. 缁戝畾/鎹㈡満鎭㈠锛氬鐢?`RingDeviceStore`/`RingDeviceRestore`锛屾柊澧?`coolwear_k6` 骞冲彴锛?4. 椤甸潰 i18n锛堝綋鍓嶄腑鑻辨枃鍝佺墝鍚?涓枃璇存槑锛変笌绌烘€?閿欒鎬侊紱
5. iOS Xcode 闆嗘垚涓庣湡鏈洪獙璇侊紱
6. 鑻ユ寮忓彂甯冿紝鍏堝仛鎵嬬幆鐪熸満楠屾敹锛屽啀鏇存柊绾夸笂 APK銆?
## 4. 澶嶇幇

```powershell
# Android 鏋勫缓
$env:JAVA_HOME='D:\tools\jdk17'; $env:ANDROID_HOME='D:\tools\android-sdk'
Set-Location D:\DSH\zhongyi\hardware\android
D:\tools\gradle-8.2.1\bin\gradle.bat assembleDebug lintDebug --console=plain

# 瑁呭埌宸茶繛鎺ヨ澶囧悗
adb install -r app\build\outputs\apk\debug\app-debug.apk
adb shell am start -n com.lingdong.kangyang.voice/.K6BandActivity
```

