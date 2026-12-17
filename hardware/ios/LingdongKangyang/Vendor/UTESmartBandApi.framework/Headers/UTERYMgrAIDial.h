//
//  UTEMgrAIDial.h
//  UTEBluetoothRYApi
//
//  Created by ute1205 on 2024/7/29.
//  Copyright © 2024 vv. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "UTEDefine.h"

NS_ASSUME_NONNULL_BEGIN

@interface UTERYModelAIDialLimitInfo: NSObject
///是否是会员
@property (nonatomic,assign) BOOL       isHasMember;
///最大使用次数(0-255)
@property (nonatomic,assign) NSInteger  maxUsageCount;
///剩余使用次数(0-255)
@property (nonatomic,assign) NSInteger  remUsageCount;
@end

@interface UTERYMgrAIDial : NSObject

+ (instancetype) sharedInstance;

///设置AI表盘语音内容
-(void)setAIVoiceContent:(NSString *)text Block:(void(^)(NSInteger errorCode))block;

///APP设置状态
-(void)setAPPAIStatus:(UTERYAIDialStatus)status Block:(void(^)(NSInteger errorCode))block;

///设备上报状态
- (void)onNotifyAIStatus:(void(^)(UTERYAIDialStatus status))block;

///设备上传录音数据，格式为opus
- (void)onNotifyAIVoiceData:(void(^)(NSInteger errorCode,NSData *opus))block;

///设备上传实时录音数据 isHasAIRecordRealTime = YES，格式为opus，isCompleted=YES 表示数据传输完成 支持实时上报时onNotifyAIVoiceData不会再结束录音上报数据了
- (void)onNotifyAIDialUploadVoiceDataBlock:(void(^)(BOOL isCompleted,NSData *opus))block;

///设备上报开始生成 1:开始生成
- (void)onNotifyAIStartGenerating:(void(^)(NSInteger status))block;

///上报app，要求app及时下发 AI表盘，会员，使用次数，剩余次数等信息
- (void)onNotifyNeedSendAIDialMaxLimit:(void(^)(void))block;

///app下发， AI表盘，会员，使用次数，剩余次数等信息
- (void)sendAIDialMaxLimitInfo:(UTERYModelAIDialLimitInfo *)model Block:(void(^)(UTEErrorCode errorCode))block;

@end

NS_ASSUME_NONNULL_END
