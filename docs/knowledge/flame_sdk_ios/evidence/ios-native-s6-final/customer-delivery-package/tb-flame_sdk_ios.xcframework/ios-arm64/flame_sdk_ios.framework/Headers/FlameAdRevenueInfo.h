//
//  FlameAdRevenueInfo.h
//  flame_sdk_ios
//
//  IOS-NATIVE-S1: immutable revenue value object contract.
//  Full revenue event wiring lands in S3 (task D4); S1 provides the contract,
//  the attribution contract and the base forwarding path only.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/**
 * 原生广告收益快照（不可变值对象）。
 *
 * - placementId 恒为 Flame 平台广告位 ID（宿主契约，见 05 号文档 §6），
 *   非聚合平台侧广告位 ID；
 * - revenue/currency/precision 语义与 Taku 回调信息说明一致：
 *   publisher_revenue=本次展示收益、currency=币种（如 "USD"）、
 *   precision ∈ { publisher_defined, estimated, exact, ecpm_api }；
 * - scenario_id 官方注明仅激励视频/插屏支持，故不设场景字段。
 */
NS_SWIFT_NAME(FlameAdRevenueInfo)
@interface FlameAdRevenueInfo : NSObject

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

/// Flame 平台广告位 ID
@property (nonatomic, copy, readonly) NSString *placementId;
/// 广告平台 firm id
@property (nonatomic, assign, readonly) NSInteger networkFirmId;
/// 广告平台名称（平台未返回时为 nil）
@property (nonatomic, copy, readonly, nullable) NSString *networkName;
/// 广告类型（如 "Native"）
@property (nonatomic, copy, readonly) NSString *adFormat;
/// 本次展示唯一 ID（Taku kATADDelegateExtraIDKey；平台未返回时为 nil）
@property (nonatomic, copy, readonly, nullable) NSString *impressionId;
/// 本次展示收益（保留原始精度；平台未返回时为 nil）
@property (nonatomic, strong, readonly, nullable) NSDecimalNumber *revenue;
/// 币种（如 "USD"；未返回时为 nil）
@property (nonatomic, copy, readonly, nullable) NSString *currency;
/// 收益精度（未返回时为 nil）
@property (nonatomic, copy, readonly, nullable) NSString *precision;

@end

NS_ASSUME_NONNULL_END
