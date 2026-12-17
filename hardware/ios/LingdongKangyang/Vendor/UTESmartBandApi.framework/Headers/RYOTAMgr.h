//
//  RYOTAMgr.h
//  UTESmartBandApi
//
//  Created by V V on 2023/11/1.
//  Copyright © 2023 vv. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import "UTESmartBandClient.h"
#import "UTEOTAJLDelegate.h"

#define JX_SERVICE_UUID_OTA       @"e49a25f8-f69a-11e8-8eb2-f2801f1b9fd1"
#define JX_CHAR_UUID_OTA_Write    @"e49a25e0-f69a-11e8-8eb2-f2801f1b9fd1"
#define JX_CHAR_UUID_OTA_Read     @"e49a28e1-f69a-11e8-8eb2-f2801f1b9fd1"

#define JX_SERVICE_UUID_LOG_001     @"e49a3001-f69a-11e8-8eb2-f2801f1b9fd1"
#define JX_CHAR_UUID_LOG_002        @"e49a3002-f69a-11e8-8eb2-f2801f1b9fd1"
#define JX_CHAR_UUID_LOG_003        @"e49a3003-f69a-11e8-8eb2-f2801f1b9fd1"

typedef void (^cancelUpgradeBlock)(NSInteger errorCode,NSDictionary *uteDict);

@interface RYOTAMgr : NSObject

@property(nonatomic, assign) BOOL           isUpdating;
@property(nonatomic, weak  ) id<UTEOTAJLDelegate> delegate;
@property(nonatomic, assign) BOOL           isUpdateStatusAC7012x;
@property(nonatomic, copy  ) NSString       *MAC;
@property(nonatomic, strong) CBPeripheral       *cbWrite;
@property(nonatomic, strong) CBCharacteristic   *writeCharacteristic;
@property(nonatomic, assign) BOOL   isAlwaysUpdate;
@property(nonatomic, copy  ) cancelUpgradeBlock     cancelUpgradeBlock;

+ (instancetype) sharedInstance;
- (void)initParam;
- (void)initJLParam;

/**9.1 查询设备是否允许OTA升级
 Check whether the device allows OTA upgrades
 
 @parma version
 升级包软件版本号,比如手环固件AT338V000109，那么发送低版本AT338V000108或者高版本AT338V000110
 Upgrade package software version number, such as AT338V000109
 
 @parma componentSize
 目前写0
 Currently writing 0
 
 @parma mode
 目前写0
 Currently writing 0
 
 @parma abilityList
 目前写nil
 Currently writing nil
 
 @block errorCode
 */
- (void)prepareUpgrade:(NSString *)version
         componentSize:(NSInteger)componentSize
                  mode:(NSInteger)mode
           abilityList:(NSArray *)abilityList
              callback:(void (^)(NSInteger errorCode ,NSDictionary *uteDict))callback;

//9.14
- (void)notifyNewVersion:(NSString *)versionNumber
                    size:(NSInteger)size
               checkTime:(NSInteger)checkTime
             checkResult:(BOOL)isNew
                   block:(void (^)(NSString *uuid ,NSInteger errorCode))block;

//9.17 通知事件ID 为固定的 2321
- (void)onNotifyOTAConfirmDownload:(void (^)(NSInteger errorCode ,NSDictionary *uteDict))callback;

- (void)checkJLFirmwareFromServer:(UTEModelRYBaseInfo *)model block:(void(^)(UTEModelFirmwareInfo *result,BOOL hasNew,NSInteger errCode))block;
- (void)downloadOTAFirmware:(NSString *)url block:(void(^)(NSURL *binURL ,NSInteger errCode))block;

//9.1001 filePath 可以传路径 xxxx/xxxx/xxxx.bin 或者  xxxx/xxxx/xxxx.zip
- (void)upgrade:(NSString *)filePath
       callback:(void (^)(CGFloat process,NSInteger errorCode,BOOL success))callback;
- (void)cancelUpgrade:(void (^)(NSInteger errorCode,NSDictionary *uteDict))callback;

- (void)receiveData:(CBCharacteristic *)cb;
- (void)OTAperipheral:(CBPeripheral *)peripheral service:(CBService *)service array:(NSArray *)arrayChara error:(NSError *)error;
- (BOOL)compareCharacteristic:(CBCharacteristic *)cb;
- (void)clearParams;

@end


