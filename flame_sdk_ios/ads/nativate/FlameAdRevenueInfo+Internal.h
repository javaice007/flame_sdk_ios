//
//  FlameAdRevenueInfo+Internal.h
//  flame_sdk_ios
//
//  Internal initializer for FlameAdRevenueInfo. Not a public header.
//

#import "FlameAdRevenueInfo.h"

NS_ASSUME_NONNULL_BEGIN

@interface FlameAdRevenueInfo (Internal)

- (instancetype)initWithPlacementId:(NSString *)placementId
                      networkFirmId:(NSInteger)networkFirmId
                         networkName:(nullable NSString *)networkName
                            adFormat:(NSString *)adFormat
                        impressionId:(nullable NSString *)impressionId
                             revenue:(nullable NSDecimalNumber *)revenue
                            currency:(nullable NSString *)currency
                           precision:(nullable NSString *)precision;

@end

NS_ASSUME_NONNULL_END
