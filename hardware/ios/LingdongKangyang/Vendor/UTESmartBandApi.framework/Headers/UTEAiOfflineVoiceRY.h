//
//  UTEAiOfflineVoice.h
//  UTEBluetoothRYApi
//
//  Created by V V on 2024/8/27.
//  Copyright © 2024 vv. All rights reserved.
//

#import <Foundation/Foundation.h>

@protocol UTEAiOfflineVoiceDelegateRY <NSObject>

- (void)uteOVReceiveData:(NSData *)data;

@end


@interface UTEAiOfflineVoiceRY : NSObject

@property (nonatomic, weak) id<UTEAiOfflineVoiceDelegateRY> delegate;

+ (instancetype) sharedInstance;

- (void)initWithDict:(NSDictionary *)dict;
- (void)sendValue:(NSData *)data;

@end

