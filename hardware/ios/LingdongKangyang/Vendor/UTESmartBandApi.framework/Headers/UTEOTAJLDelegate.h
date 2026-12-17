//
//  UTEOTAJLDelegate.h
//  UTESmartBandApi
//
//  Created by 罗彪 on 2025/11/11.
//  Copyright © 2025 vv. All rights reserved.
//

#ifndef UTEOTAJLDelegate_h
#define UTEOTAJLDelegate_h
@class UTEModelRYBaseInfo;

@protocol UTEOTAJLDelegate;

@protocol UTEOTAJLDelegate <NSObject>

@required
/**
 *  @discussion Bluetooth status
 *   Device was not successfully upgraded before and must now be upgraded again
 *   Note: If force = YES, please invoke method ([UTEOTAMgr upgrade:callback:])
 */
- (void)uteForceJLUpdate:(BOOL)force model:(UTEModelRYBaseInfo *)model;

@end

#endif /* UTEOTAJLDelegate_h */
