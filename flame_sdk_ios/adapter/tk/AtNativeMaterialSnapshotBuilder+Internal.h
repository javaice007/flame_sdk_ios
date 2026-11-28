//
//  AtNativeMaterialSnapshotBuilder+Internal.h
//  flame_sdk_ios
//
//  S3-R2：无 AnyThinkSDK 依赖的内部类型化声明——供测试目标直调生产 Builder
//  （避免测试端 import <AnyThinkSDK/AnyThinkSDK.h> 触发 Taku 运行时初始化链）
//

#import <Foundation/Foundation.h>
#import "FlameNativeAdMaterial.h"

NS_ASSUME_NONNULL_BEGIN

@interface AtNativeMaterialSnapshotBuilder : NSObject
+ (nullable FlameNativeAdMaterial *)snapshotFromMaterial:(id)material
                                                  firmId:(NSInteger)firmId
                                                firmName:(nullable NSString *)firmName;
@end

NS_ASSUME_NONNULL_END
