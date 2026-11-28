//
//  AtNativeMaterialSnapshotBuilder.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S1: pure mapper from a Taku native material to the platform
//  independent FlameNativeAdMaterial snapshot. TK-internal ("At" prefix keeps
//  it out of TB builds via EXCLUDED_SOURCE_FILE_NAMES "At*.*").
//  Pure function — unit-testable with a fake conforming object.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AnyThinkSDK/AnyThinkSDK.h>
#import "FlameNativeAdMaterial.h"

NS_ASSUME_NONNULL_BEGIN

@interface AtNativeMaterialSnapshotBuilder : NSObject

/// 由 Taku 物料对象生成素材快照；material 为 nil 时返回 nil。
/// @param material  Taku 物料（id<ATNativeMaterialProtocol>）
/// @param firmId    广告平台 firm id（诊断字段）
/// @param firmName  广告平台名称（诊断字段，可空）
+ (nullable FlameNativeAdMaterial *)snapshotFromMaterial:(nullable id<ATNativeMaterialProtocol>)material
                                                 firmId:(NSInteger)firmId
                                               firmName:(nullable NSString *)firmName;

@end

NS_ASSUME_NONNULL_END
