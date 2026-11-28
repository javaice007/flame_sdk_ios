//
//  FlameAdRevenueInfo.m
//  flame_sdk_ios
//
//  IOS-NATIVE-S1
//

#import "FlameAdRevenueInfo.h"
#import "FlameAdRevenueInfo+Internal.h"

@implementation FlameAdRevenueInfo

- (instancetype)initWithPlacementId:(NSString *)placementId
                      networkFirmId:(NSInteger)networkFirmId
                        networkName:(NSString *)networkName
                           adFormat:(NSString *)adFormat
                       impressionId:(NSString *)impressionId
                            revenue:(NSDecimalNumber *)revenue
                           currency:(NSString *)currency
                          precision:(NSString *)precision {
    self = [super init];
    if (self) {
        _placementId = [placementId copy];
        _networkFirmId = networkFirmId;
        _networkName = [networkName copy];
        _adFormat = [adFormat copy];
        _impressionId = [impressionId copy];
        _revenue = revenue;
        _currency = [currency copy];
        _precision = [precision copy];
    }
    return self;
}

@end
