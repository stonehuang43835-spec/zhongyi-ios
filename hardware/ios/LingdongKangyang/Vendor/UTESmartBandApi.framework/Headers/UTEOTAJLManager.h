//
//  UTEOTAJLMgr.h
//  UTEBluetoothRYApi
//
//  Created by V V on 2023/11/9.
//  Copyright © 2023 vv. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>

#define JLServerUUID_AE00 @"AE00"
#define JLCharaUUID_Write_AE01 @"AE01"
#define JLCharaUUID_Read_AE02 @"AE02"

@class JL_ManagerM;

typedef void (^upgradeBlock)(CGFloat process,NSInteger errorCode,BOOL success);

@interface UTEOTAJLManager : NSObject

+ (instancetype) sharedInstance;

@property(nonatomic, strong) CBCentralManager   *blueMgr;
@property(nonatomic, strong) CBPeripheral       *cbPer;
@property(nonatomic, strong) CBCharacteristic   *cbWrite;
@property(nonatomic, strong) CBCharacteristic   *cbRead;

@property(nonatomic, assign) BOOL               isUpdating;
@property(nonatomic, copy  ) upgradeBlock       upgradeBlock;
@property(nonatomic, assign) NSInteger          updateStatus;

@property(nonatomic, copy  ) NSString           *lastBleMacAddress;
@property(nonatomic, copy  ) NSString           *lastBleVersion;

- (void)receiveData:(NSData *)data;

- (void)otaJLFeatureResult:(JL_ManagerM *)manager status:(NSInteger)status;
- (void)otaJLFuncWithFilePath:(NSString *)otaFilePath;

- (void)JL_CentralManager:(CBCentralManager *)central didDiscoverPeripheral:(CBPeripheral *)peripheral advertisementData:(NSDictionary *)advertisementData RSSI:(NSNumber *)RSSI;

- (void)readProcessingJL_RYVersion:(void(^)(BOOL forceUpdate, NSString *version))block;
- (void)clearJLParam;

@end


