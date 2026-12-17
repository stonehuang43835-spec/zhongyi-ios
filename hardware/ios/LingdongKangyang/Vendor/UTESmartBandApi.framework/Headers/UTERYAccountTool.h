//
//  UTERYAccountTool.h
//  UTESmartBandApi
//
//  Created by 罗彪 on 2026/4/8.
//  Copyright © 2026 vv. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "UTEDefine.h"

NS_ASSUME_NONNULL_BEGIN



@interface UTERYAccountTool : NSObject

+ (instancetype) sharedInstance;

/**
 @parma account
 如果app有账号管理，以自己app登录后的账号id下发给手环
 If the app has account management, issue the bracelet with the account ID after logging in to the app
 如果没有，自己保存/读取UUID到钥匙串已此下发给手环
 If not, save/read the UUID on your own until the keychain has been distributed to the bracelet
 或者自行定义id下发给手环，这个账号id看开发者定义获取
 Alternatively, you can define your own ID and send it to the bracelet. This account ID can be obtained based on the developer's definition
 
 
 @block result
 0:帐号一致 1:帐号不一致 2:无帐号
 0: Account consistency 1: Account inconsistency 2: No account
 
 @账号一致或者无账号，则通过连接
 If the account is consistent or there is no account, connect
 
 判断连接成功过后等待6秒钟后必须调用通话蓝牙配对，否则通话蓝牙无法开启配对
 After determining the successful connection, call Bluetooth pairing must be called, otherwise call Bluetooth pairing cannot be enabled
 
 @帐号不一致调用断开手环蓝牙接口
 Account inconsistency calls disconnect the Bluetooth interface of the bracelet
 
 @block errorCode
 请求成功:100000 其他:错误码
 Request successful: 100000 Other: Error code
 */
- (void)phoneSendWatchRYAccount:(NSString *)account block:(void(^)(NSInteger result,UTEErrorCode errorCode))block;

// App -> ble password: 6位数密码(000000-999999)
- (void)pairRYDevicePassword:(NSString *)password block:(void(^)(BOOL blePair,UTEErrorCode errorCode))block;

// ble -> App result 0:确认恢复出厂设置 1:取消配对
- (void)onNotifyAppSelectStatus:(void(^)(NSInteger result))block;

// ble -> App pair:YES 用户确认配对或链接成功，NO 取消配对
- (void)onNotifyAppPairStatus:(void(^)(BOOL pair))block;

// SDK -> App 是否需要读取配对状态
- (void)onNotifyAppNeedReadPairStatus:(void(^)(BOOL isNeedRead))block;

//app -> ble 读取配对状态，是否需要配对
- (void)readPairStatus:(void(^)(BOOL isNeedPair))block;

//app -> ble 发送配对状态
- (void)sendPairStatus:(BOOL)pairSuccess;

@end

NS_ASSUME_NONNULL_END
