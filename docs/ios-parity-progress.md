# iOS 涓?Android 瀵归綈杩涘害锛?026-12-01 璧凤紝鎸夎疆娆¤拷鍔狅級

Android 鍩哄噯锛?7 Activity + 4 Fragment銆?1,916 琛屻€?02 涓?`/api/v1` 绔偣銆?iOS 宸ョ▼锛歚hardware/ios/LingdongKangyang`锛圶codeGen + SwiftUI锛宨OS 16+锛夈€?缂栬瘧楠岃瘉锛欸itHub Actions `macos-latest`锛坢acOS 26.7 / Xcode 26.6锛屽厤绛惧悕妯℃嫙鍣ㄦ瀯寤猴級锛屾棩蹇楄 `ci-logs` 鍒嗘敮銆?
## 绗?1 杞紙2026-12-01锛?
宸插畬鎴愶細

| 妯″潡 | 璇存槑 |
|---|---|
| Core/APIClient | 缁熶竴淇″皝 `Code/Message/Data` + 瀛楁鍙栧€煎姪鎵?|
| Core/HealthAPI | P0 绔偣锛氬缓妗ｃ€侀棶鍊欍€佹。妗堛€佸仴搴锋瑙?AI銆佸綊妗ｃ€佽秼鍔裤€佺敾鍍忋€佷粖鏃ュ噯鍒欍€佷粖鏃ユ彁閱掋€佹棩鎶ャ€佷綋妫€銆佹枃妗ｃ€佹椂闂寸嚎銆佽垖璞″巻鍙层€佺┛鎴?summary/metrics/daily銆佺洰鏍囥€佷换鍔°€佽澶囥€佷細鍛?|
| Core/SessionStore | 鐧诲綍銆乣member_id`銆佽处鍙疯瑷€ |
| Core/ChatService | `POST /api/v1/voice/turn/text-stream` SSE 閫愬彞娴佸紡锛堜笌 Android 鍚屽绾︼級 |
| Core/RealtimeVoiceClient | `/api/v1/voice/realtime`锛?6k PCM銆佷簨浠躲€乵p3 闃熷垪銆丷MS 鎵撴柇 |
| DesignSystem | care_* tokens + 12 缁勪欢 |
| 鐧诲綍椤?| 鉁?瀹屾垚 |
| 浠婃棩椤?| 馃煛 闂€?/ AI 浠婃棩琛屽姩 / 10 椤瑰仴搴锋暟鎹?/ 涓嬫媺鍒锋柊 / 鍏嶈矗澹版槑锛涚己蹇嵎鍏ュ彛璺宠浆涓庢椂娈靛噯鍒欎簩绾ч〉 |
| 闂椤?| 鉁?榛樿闂銆佹皵娉°€丼SE 娴佸紡銆?02 棰濆害鎻愮ず銆佽闊冲叆鍙?|
| 鎴戠殑椤?| 馃煛 浼氬憳棰濆害銆佽瑷€鍒囨崲锛?0 绉嶏級銆侀暱杈堟ā寮忓紑鍏炽€侀€€鍑猴紱鑿滃崟椤瑰皻鏈帴閫氫簩绾ч〉 |
| 妗ｆ椤?| 鉀?鍗犱綅 |
| 璇煶瀵硅瘽 Sheet | 鉁?|

## 绗?2 杞紙2026-12-01锛?
宸插畬鎴愶細

| 妯″潡 | 璇存槑 |
|---|---|
| 妗ｆ椤碉紙CareFragment锛?| 馃煛 鎴愬憳 hero銆佸仴搴锋瑙堝崱锛堣瘎鍒?椋庨櫓灏侀《/璇存槑锛夈€?1 涓垎鏍忓叆鍙ｏ紙鐐硅繘鍘绘槸銆屽緟鎺ュ叆銆嶅崰浣嶏級銆佷笅鎷夊埛鏂?|
| 鍋ュ悍鐘舵€侀〉 | 鉁?璇勫垎鐜€侀闄╁皝椤?鏁版嵁瀹屾暣搴?chip銆佺淮搴﹀垪琛ㄣ€佸缓璁€丄I 瑙ｈ锛堟噿鍔犺浇 `/health-overview/ai`锛夈€佸厤璐?|
| 缂栬瘧 | `BUILD SUCCEEDED`锛堢 2 娆¤繛缁豢锛?|

## 绗?3 杞紙2026-12-01锛?
宸插畬鎴愶細

| 妯″潡 | 璇存槑 |
|---|---|
| 鎸囨爣璇︽儏椤?`MetricDetailView` | 鉁?10 涓寚鏍囥€佹棩/鍛?鏈堝垏鎹€乣Path` 鑷粯鎶樼嚎鍥俱€佹渶鏂板€?鏇存柊鏃堕棿銆佸钩鍧?鏈€楂?鏈€浣庛€丄I 杩介棶锛堣烦闂椤佃嚜鍔ㄥ彂閫侊級 |
| 浠婃棩鏂规椤?`DailyGuidanceView` | 鉁?headline + 鍒嗗潡锛堜粖澶╁厛鍋氫粈涔?涓夐/娲诲姩/灏戠/鍏虫敞/澶嶆煡锛? 鍏嶈矗 |
| 浠婃棩椤佃烦杞?| 鉁?鎸囨爣鍗?鈫?鎸囨爣璇︽儏锛汚I 鍗?鈫?浠婃棩鏂规 |
| 璺ㄩ〉鑱斿姩 | 鉁?`SessionStore.pendingChatPrompt` + Tab 鑷姩鍒囨崲 + 闂椤垫秷璐瑰悗娓呯┖ |
| 缂栬瘧 | `BUILD SUCCEEDED`锛堢疮璁＄ 5 娆＄豢锛?|

## 瑕嗙洊鐭╅樀锛堝鐓?docs/android-full-page-inventory.md锛?
| P0 椤甸潰 | iOS 鐘舵€?|
|---|---|
| MainActivity锛? Tab 瀹瑰櫒锛?| 鉁?|
| HomeFragment锛堜粖鏃ワ級 | 馃煛 |
| ChatFragment锛堥棶璇級 | 鉁?|
| CareFragment锛堟。妗堬級 | 馃煛 |
| ProfileFragment锛堟垜鐨勶級 | 馃煛 |
| HealthStatusActivity | 鉁?|
| MetricDetailActivity锛?0 鎸囨爣锛?| 鉀?|
| ExtraMetricDetailActivity | 鉀?|
| RecordsCenterActivity | 鉀?|
| HealthArchiveActivity | 鉀?|
| DailyGuidanceActivity | 鉀?|
| DailyReportActivity | 鉀?|
| TongueActivity | 鉀?|
| GoalsTasksActivity | 鉀?|
| DevicesActivity / DeviceCapabilitiesActivity | 鉀?|
| YuchengRingActivity锛堢┛鎴?BLE锛?| 鉀?|
| Membership / TokenCenter | 鉀?|
| 鍒嗕韩鍗?| 鉀?|
| VoiceActivity | 馃煛锛堝疄鏃惰闊冲凡閫氾紝鎸囦护涓婃姤鏈帴锛?|
| Login / Register / Onboarding | 馃煛锛堜粎鐧诲綍锛?|
| 瀹跺涵閭€璇?/ 鍔犲叆 / 瀹℃壒 | 鉀?|
| 棰勮 / 鍚庡彴鐩戞祴 / 鐭ユ儏鍚屾剰 | 鉀?|

## 鏈獙璇侀」锛堜笉寰楀啓鎴愬凡瀹屾垚锛?
- 杩愯鏃舵湭楠岃瘉锛氭病鏈?iOS 妯℃嫙鍣?鐪熸満浜や簰锛屽彧鏈夌紪璇戣瘉鎹€?- 椤甸潰甯冨眬涓€鑷存€ф湭鍋氭埅鍥炬瘮瀵癸紙璁″垝缁?CI 鍔犳ā鎷熷櫒鎴浘姝ラ锛夈€?- 绌挎埓 BLE锛圴eepoo iOS SDK 鏈嬁鍒帮級銆佷細鍛?IAP銆佹帹閫併€佸璇█璧勬簮鏂囦欢鍧囨湭寮€濮嬨€?

