//
//  UTERYMgrChatGPT.h
//  UTEBluetoothRYApi
//
//  Created by ute1205 on 2024/7/29.
//  Copyright © 2024 vv. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "UTEDefine.h"

NS_ASSUME_NONNULL_BEGIN

@interface UTERYModelChatGPTMemorandumInfo : NSObject
///时间戳
@property (nonatomic,assign) NSInteger              timeStamp;
///识别内容
@property (nonatomic,assign) NSString               *identifyContent;
///回答内容
@property (nonatomic,copy) NSString                 *answerContent;

@end

@interface UTERYModelIntelligentAgentType : NSObject
///类型
@property (nonatomic,assign) UTERYIntelligentAgentType       type;

@end

@interface UTERYModelAILargeModelType : NSObject
///类型
@property (nonatomic,assign) UTERYAILargeModelType       type;

@end

@interface UTERYModelAIChatLimitInfo: NSObject
///是否是会员
@property (nonatomic,assign) BOOL       isHasMember;
///最大使用次数(0-255)
@property (nonatomic,assign) NSInteger  maxUsageCount;
///剩余使用次数(0-255)
@property (nonatomic,assign) NSInteger  remUsageCount;
@end

@interface UTERYModelAIAuthorizationInfo: NSObject
///3元组-productId
@property (nonatomic,copy) NSString  *productId;
///3元组-triadId
@property (nonatomic,copy) NSString  *triadId;
///3元组-triadSecret
@property (nonatomic,copy) NSString  *triadSecret;
///deviceToken
@property (nonatomic,copy) NSString  *deviceToken;
@end


@interface UTERYMgrChatGPT : NSObject

+ (instancetype) sharedInstance;
/** 查询AI服务商,需支持"AI服务商查询功能"功能标志，不支持则默认为百度服务商 20241128
 *0:   百度文心一言
 *1：艾闪(非联网)
 *2：艾闪(联网)
 *3：豆包
 *4:  阿里通义千问
 *5:  百度文心一言2.0
 Required: isHasRYChatGPT=YES
 */
-(void)checkAISDK:(void(^)(NSInteger type))block;

///APP设置状态
-(void)setAPPChatGPTStatus:(UTERYChatGPTType)status Block:(void(^)(NSInteger errorCode))block;

///设置ChatGPT识别语音内容
-(void)setChatGPTVoiceContent:(NSString *)text Block:(void(^)(NSInteger errorCode))block;

///设置ChatGPT回答内容
-(void)setChatGPTAnswerContent:(NSString *)text Block:(void(^)(NSInteger errorCode))block;

///同步备忘录内容
-(void)setChatGPTMemorandumContent:(NSArray <UTERYModelChatGPTMemorandumInfo *>*)array Block:(void(^)(NSInteger errorCode))block;

///设备上报状态
- (void)onNotifyChatGPTStatus:(void(^)(UTERYChatGPTType status))block;

///设备上传录音数据，格式为opus
- (void)onNotifyChatGPTVoiceData:(void(^)(NSInteger errorCode,NSData *opus))block;

///设备实时上传录音数据 isHasAIRecordRealTime = YES，格式为opus,isCompleted=YES 表示数据传输完成 支持实时上报时onNotifyChatGPTVoiceData不会再结束录音上报数据了
-(void)onNotifyUploadVoiceDataBlock:(void(^)(BOOL isCompleted,NSData *opus))block;

///设置当前ai语言环境 0:中文 1:英文
-(void)setAICurrentLanguage:(NSInteger)language Block:(void(^)(NSInteger errorCode))block;

///设置当前智能体支持类型
-(void)setIntelligentAgentType:(NSArray <UTERYModelIntelligentAgentType *>*)array Block:(void(^)(NSInteger errorCode))block;

///同步智能体内容 复用备忘录模型
-(void)setIntelligentAgentContent:(NSArray <UTERYModelChatGPTMemorandumInfo *>*)array Block:(void(^)(NSInteger errorCode))block;

/*设备上报智能体类型
 dataType -1无模型不处理 0x00豆包 0x01DeepSeek 0x02智谱 0x03文心一言 0x04通义千问 0x05火星 0x06Kimi
 */
- (void)onNotifyIntelligentAgentType:(void(^)(NSInteger errorCode,NSArray <UTERYModelIntelligentAgentType *>*array,UTERYModelAILargeModelType *dataType))block;

///上报currentLanguage翻译前语言id，translateLanguage翻译后语言id（开始录音状态前上报，id参考手表支持多国语言）
- (void)onNotifyTranslateLanguage:(void(^)(UTEDeviceLanguage currentLanguage,UTEDeviceLanguage translateLanguage))block;

///上报APP开始播放翻译结果 1：播放
-(void)onNotifyPlayTranslateResults:(void(^)(NSInteger state))block;

///设置支持AI大模型类型 0x00豆包 0x01DeepSeek 0x02智谱 0x03文心一言 0x04通义千问 0x05火星 0x06Kimi
-(void)setAILargeModelType:(NSArray <UTERYModelAILargeModelType *>*)array Block:(void(^)(NSInteger errorCode))block;

///上报app，要求app使用 sendAIChatMaxLimitInfo 及时下发 AI问答，会员，使用次数，剩余次数等信息
- (void)onNotifyNeedSendAIChatMaxLimit:(void(^)(void))block;

///app下发， AI问答，会员，使用次数，剩余次数等信息
- (void)sendAIChatMaxLimitInfo:(UTERYModelAIChatLimitInfo *)model Block:(void(^)(UTEErrorCode errorCode))block;

///app查询百度2.0，设备3元组，devicetoken，需要固件支持，固件不支持，该指令不响应
- (void)readDeviceBDAuthorizationInfo:(void(^)(UTERYModelAIAuthorizationInfo *model,UTEErrorCode errorCode))block;

///app 设置百度2.0 devicetoken，需要固件支持，固件不支持，该指令不响应
- (void)sendDeviceBDDeviceToken:(NSString *)deviceToken Block:(void(^)(UTEErrorCode errorCode))block;

///app查询AI服务商(豆包)授权信息 status:0:授权通过,1:服务器授权失败,2:设备未授权
- (void)readAIServiceAuthorizationInfo:(void(^)(NSInteger status))block;

///app发送豆包SDK的透传数据给固件，用于授权设备
- (void)sendAIServiceTransparentDataTransmission:(NSData *)data block:(void(^)(UTEErrorCode errorCode))block;

///app发送给固件开始授权
- (void)startAIServiceAuthorization:(void(^)(UTEErrorCode errorCode))block;

///监听固件上报的透传数据，传给豆包SDK，用于授权设备
- (void)onNotifyAIServiceTransparentDataTransmission:(void(^)(NSData *data,UTEErrorCode errorCode))block;

+ (NSData *)stringToUnicodeData:(NSString *)str;

@end

NS_ASSUME_NONNULL_END
